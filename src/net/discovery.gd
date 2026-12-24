class_name LanDiscovery
extends Node
## Finds games on the local network without internet.
## Hosts answer probes and broadcast beacons on UDP 47720. Clients both listen for
## beacons and actively probe every address in their /24 subnets with unicast packets,
## which works on phone hotspots even where broadcast packets are filtered.

static var PORT := 47720        # tests move this to run side by side
const MAGIC := "THROWSHOW1"

signal hosts_changed

var udp := PacketPeerUDP.new()
var mode := ""
var info := {}                  # host: what we advertise
var hosts := {}                 # client: ip -> {info..., "seen": msec}
var _beacon_t := 0.0
var _scan_queue: Array[String] = []
var _scan_t := 0.0

func start_host(advert: Dictionary) -> bool:
	stop()
	mode = "host"
	info = advert
	udp.set_broadcast_enabled(true)
	return udp.bind(PORT) == OK

func start_client() -> void:
	stop()
	mode = "client"
	udp.set_broadcast_enabled(true)
	if udp.bind(PORT) != OK:
		udp.bind(0)       # port busy (host on same device): rely on unicast replies
	_queue_scan()

func stop() -> void:
	if udp.is_bound():
		udp.close()
	udp = PacketPeerUDP.new()
	mode = ""
	hosts.clear()
	_scan_queue.clear()

static func local_ipv4() -> Array[String]:
	var out: Array[String] = []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			out.append(a)
	return out

func _queue_scan() -> void:
	_scan_queue.clear()
	_scan_queue.append("127.0.0.1")
	for ip in local_ipv4():
		var p := ip.split(".")
		var prefix := "%s.%s.%s." % [p[0], p[1], p[2]]
		# gateways first: on a hotspot the host phone is usually the gateway
		for last in [1, 254, 43]:
			_scan_queue.append(prefix + str(last))
		for i in range(2, 254):
			_scan_queue.append(prefix + str(i))

func _send(ip: String, msg: Dictionary) -> void:
	udp.set_dest_address(ip, PORT)
	udp.put_packet(JSON.stringify(msg).to_utf8_buffer())

func _process(dt: float) -> void:
	if mode == "":
		return
	while udp.get_available_packet_count() > 0:
		var pkt := udp.get_packet()
		var from := udp.get_packet_ip()
		var port := udp.get_packet_port()
		var msg = JSON.parse_string(pkt.get_string_from_utf8())
		if typeof(msg) != TYPE_DICTIONARY or msg.get("magic", "") != MAGIC:
			continue
		if mode == "host" and msg.get("type", "") == "probe":
			udp.set_dest_address(from, port)
			var reply := info.duplicate()
			reply["magic"] = MAGIC
			reply["type"] = "host"
			udp.put_packet(JSON.stringify(reply).to_utf8_buffer())
		elif mode == "client" and msg.get("type", "") == "host":
			var ip := from
			if ip == "127.0.0.1" or ip.begins_with("::"):
				ip = "127.0.0.1"
			msg = {"ip": ip, "name": str(msg.get("name", "?")).left(12), "players": int(msg.get("players", 0)),
				"busy": bool(msg.get("busy", false)), "v": int(msg.get("v", 0)), "sid": int(msg.get("sid", 0))}
			msg["seen"] = Time.get_ticks_msec()
			var is_new := not hosts.has(ip)
			hosts[ip] = msg
			if is_new:
				hosts_changed.emit()
	if mode == "host":
		_beacon_t -= dt
		if _beacon_t <= 0.0:
			_beacon_t = 0.8
			var msg := info.duplicate()
			msg["magic"] = MAGIC
			msg["type"] = "host"
			_send("255.255.255.255", msg)
			for ip in local_ipv4():
				var p := ip.split(".")
				_send("%s.%s.%s.255" % [p[0], p[1], p[2]], msg)
	elif mode == "client":
		# probe a slice of the subnet every frame, rescan every 3 s
		var probe := {"magic": MAGIC, "type": "probe"}
		var n := 0
		while not _scan_queue.is_empty() and n < 24:
			_send(_scan_queue.pop_front(), probe)
			n += 1
		_scan_t -= dt
		if _scan_t <= 0.0:
			_scan_t = 3.0
			_send("255.255.255.255", probe)
			if _scan_queue.is_empty():
				_queue_scan()
			# forget hosts not heard from for 7 s
			var now := Time.get_ticks_msec()
			var gone := hosts.keys().filter(func(k): return now - hosts[k].seen > 7000)
			for k in gone:
				hosts.erase(k)
			if not gone.is_empty():
				hosts_changed.emit()
