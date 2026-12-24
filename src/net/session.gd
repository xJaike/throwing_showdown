class_name NetSession
extends Node
## LAN session over ENet (UDP 47721). Lives under the Game autoload so it survives scene
## changes. The host decides everything; clients only send their profile and inputs.

static var PORT := 47721
const SNAP_EVERY := 2           # 30 snapshots per second

signal lobby_changed
signal join_result(ok: bool, reason: String)

var peer: ENetMultiplayerPeer
var host := false
var ended := false
var players := {}               # peer id -> {name, color, power, ready}
var bots := 0
var _tries: Array = []          # addresses still to try when joining
var _patience := Timer.new()
var stage := 0
var in_match := false
var match_node: Node = null
var discovery := LanDiscovery.new()
var peer_of := {}               # fighter id -> peer id
var queues := {}                # fighter id -> InputQueue
var _loaded := {}
var _tick := 0
var _sid := randi()             # tells one host apart when it is reachable at two addresses

func _init() -> void:
	name = "Net"

func _ready() -> void:
	add_child(discovery)
	_patience.one_shot = true
	_patience.timeout.connect(_next_address)
	add_child(_patience)
	multiplayer.peer_disconnected.connect(_on_left)
	multiplayer.connected_to_server.connect(func(): _hello.rpc_id(1, NetCodec.VERSION, Game.profile()))
	multiplayer.connection_failed.connect(_next_address)
	multiplayer.server_disconnected.connect(func(): end("The host closed the game."))

static func create() -> NetSession:
	if Game.net:
		Game.net.leave()
	var s := NetSession.new()
	Game.net = s
	Game.add_child(s)
	return s

func host_game() -> String:
	peer = ENetMultiplayerPeer.new()
	if peer.create_server(PORT, Tuning.MAX_PLAYERS) != OK:
		leave()
		return "Could not start a game here. Is another one already running?"
	multiplayer.multiplayer_peer = peer
	host = true
	players = {1: clean_profile(Game.profile())}
	players[1].ready = true
	discovery.start_host(_advert())
	return ""

## `others` are more addresses where the same game was heard (a PC with a VPN or two network
## cards has several, and not all of them can be joined): each gets a turn.
func join_game(ip: String, others: Array = []) -> void:
	_tries = [ip] + others.filter(func(a): return a != ip)
	discovery.stop()
	_next_address()

func _next_address() -> void:
	if ended or (peer and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED):
		return
	if _tries.is_empty():
		end("Could not reach that game. Check that both devices are on the same Wi-Fi; if a PC hosts, its firewall may be blocking the game.")
		return
	if peer:
		peer.close()
	peer = ENetMultiplayerPeer.new()
	if peer.create_client(_tries.pop_front(), PORT) != OK:
		_patience.start(0.1)
		return
	multiplayer.multiplayer_peer = peer
	_patience.start(7.0 if _tries.is_empty() else 2.5)

func leave() -> void:
	if ended:
		return
	ended = true
	discovery.stop()
	if peer:
		peer.close()
		multiplayer.multiplayer_peer = null
	if Game.net == self:
		Game.net = null
	name = "OldNet"
	queue_free()

## Session over for a reason the player should see.
func end(reason: String) -> void:
	if ended:
		return
	leave()
	Game.message = reason
	join_result.emit(false, reason)
	if match_node or players.size() > 0:
		Game.goto("res://scenes/menu.tscn")

func my_peer() -> int:
	return 1 if host else multiplayer.get_unique_id()

func _advert() -> Dictionary:
	return {"name": players[1].name, "players": players.size(), "busy": in_match, "sid": _sid, "v": NetCodec.VERSION}

# ------------------------------------------------------------------ lobby

## Never trust what arrives: fix types, ranges and names.
static func clean_profile(p: Dictionary) -> Dictionary:
	var n := ""
	for c in str(p.get("name", "")).left(40):
		if c.unicode_at(0) >= 32 and n.length() < 12:
			n += c
	n = n.strip_edges()
	var num := func(k: String, hi: int) -> int:
		var v = p.get(k, 0)
		return clampi(int(v), 0, hi) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else 0
	return {"name": n if n != "" else "Player", "color": num.call("color", Tuning.MAX_PLAYERS - 1),
		"power": num.call("power", Powers.COUNT - 1), "look": Look.clean(p.get("look", [])),
		"ready": p.get("ready", false) is bool and p.get("ready", false)}

## Keeps colours unique: the wanted one if free, else what they had, else the first free.
func _claim_color(id: int, want: int) -> int:
	var used := []
	for k in players:
		if k != id:
			used.append(players[k].color)
	for c in [want, players[id].color if players.has(id) else want] + range(Tuning.MAX_PLAYERS):
		if not c in used:
			return c
	return want

@rpc("any_peer", "reliable")
func _hello(version: int, profile: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not host or players.has(id):
		return
	if version != NetCodec.VERSION:
		_refuse.rpc_id(id, "Different game versions. Update both devices.")
	elif players.size() >= Tuning.MAX_PLAYERS:
		_refuse.rpc_id(id, "That game is full.")
	else:
		var p := clean_profile(profile)
		p.color = _claim_color(id, p.color)
		p.ready = false
		players[id] = p
		_set_timeout(id)
		push_lobby()

func _set_timeout(id: int) -> void:
	var pp := peer.get_peer(id)
	if pp:
		pp.set_timeout(32, 5000, 10000)

@rpc("authority", "reliable")
func _refuse(reason: String) -> void:
	end(reason)

func set_profile(p: Dictionary) -> void:
	if host:
		_apply_profile(1, p)
	else:
		_profile.rpc_id(1, p)

@rpc("any_peer", "reliable")
func _profile(p: Dictionary) -> void:
	if host:
		_apply_profile(multiplayer.get_remote_sender_id(), p)

func _apply_profile(id: int, raw: Dictionary) -> void:
	if not players.has(id) or in_match:
		return
	var p := clean_profile(raw)
	p.color = _claim_color(id, p.color)
	p.ready = p.ready or id == 1
	players[id] = p
	push_lobby()

func set_bots(n: int) -> void:
	bots = clampi(n, 0, Tuning.MAX_PLAYERS - players.size())
	push_lobby()

func set_stage(s: int) -> void:
	stage = Stages.clean(s)
	push_lobby()

func push_lobby() -> void:
	bots = clampi(bots, 0, Tuning.MAX_PLAYERS - players.size())
	discovery.info = _advert()
	_lobby.rpc(players, bots, in_match, stage)
	lobby_changed.emit()

@rpc("authority", "reliable")
func _lobby(list: Dictionary, bot_count: int, busy: bool, stage_id: int) -> void:
	var first := players.is_empty()
	players = list
	bots = bot_count
	stage = Stages.clean(stage_id)
	in_match = busy
	if first:
		_set_timeout(1)
		join_result.emit(true, "")
	lobby_changed.emit()

func can_start() -> bool:
	return host and players.size() + bots >= 2 and players.values().all(func(p): return p.ready)

func _on_left(id: int) -> void:
	if not host or ended:
		return
	players.erase(id)
	_loaded.erase(id)
	for fid in peer_of.keys():
		if peer_of[fid] == id:
			peer_of.erase(fid)
			queues.erase(fid)
			if match_node:
				match_node.sim.remove_player(fid)
	push_lobby()

# ------------------------------------------------------------------ match

func start_match() -> void:
	if not can_start():
		return
	var ids := players.keys()
	ids.sort()
	var roster := Game.build_roster(ids.map(func(i): return players[i]), bots)
	peer_of = {}
	queues = {}
	for i in ids.size():
		peer_of[i] = ids[i]
		if ids[i] != 1:
			queues[i] = InputQueue.new()
	_loaded = {}
	in_match = true
	_tick = 0
	discovery.info = _advert()
	var where: int = Game.pick_stage(stage)
	var seed_value := randi() & 0x7fffffff       # clients need it to foresee lightning
	for i in ids.size():
		if ids[i] != 1:
			_start.rpc_id(ids[i], roster, i, where, seed_value)
	_begin(roster, 0, where, seed_value)

@rpc("authority", "reliable")
func _start(roster: Array, id: int, where: int, seed_value: int) -> void:
	if where < 0 or where >= Stages.LIST.size() or roster.size() > Tuning.MAX_PLAYERS or id < 0 or id >= roster.size():
		return
	in_match = true
	_begin(roster, id, where, seed_value)

func _begin(roster: Array, id: int, where: int, seed_value: int) -> void:
	Game.match_stage = where
	Game.roster = roster
	Game.my_id = id
	Game.match_seed = seed_value
	Game.goto("res://scenes/match.tscn")

func match_ready(m: Node) -> void:
	match_node = m
	if not host:
		_ready_to_play.rpc_id(1)

@rpc("any_peer", "reliable")
func _ready_to_play() -> void:
	_loaded[multiplayer.get_remote_sender_id()] = true

func everyone_loaded() -> bool:
	for fid in queues:
		if not _loaded.has(peer_of[fid]):
			return false
	return true

func host_inputs(into: Dictionary) -> void:
	for fid in queues:
		into[fid] = queues[fid].next()

func host_send(sim: MatchSim, events: Array) -> void:
	_tick += 1
	var data := NetCodec.pack(sim, _tick) if _tick % SNAP_EVERY == 0 else PackedByteArray()
	for fid in queues:
		var id: int = peer_of[fid]
		if not _loaded.has(id):
			continue
		if not events.is_empty():
			_events.rpc_id(id, _tick, events)
		if not data.is_empty():
			_snap.rpc_id(id, queues[fid].ack, data)

@rpc("authority", "unreliable_ordered", "call_remote", 1)
func _snap(ack: int, data: PackedByteArray) -> void:
	if match_node and not host:
		match_node.on_snapshot(ack, NetCodec.unpack(data))

@rpc("authority", "reliable", "call_remote", 2)
func _events(tick: int, events: Array) -> void:
	if match_node and not host:
		match_node.on_net_events(tick, events)

func send_input(packet: PackedByteArray) -> void:
	_input_packet.rpc_id(1, packet)

@rpc("any_peer", "unreliable", "call_remote", 3)
func _input_packet(packet: PackedByteArray) -> void:
	if not host:
		return
	var id := multiplayer.get_remote_sender_id()
	for fid in queues:
		if peer_of[fid] == id:
			queues[fid].add(NetCodec.unpack_inputs(packet))

## Host: everyone returns to the lobby, where powers can change.
func back_to_lobby() -> void:
	in_match = false
	match_node = null
	queues = {}
	for id in players:
		players[id].ready = id == 1
	_to_lobby.rpc()
	push_lobby()
	Game.goto("res://scenes/lobby.tscn")

@rpc("authority", "reliable")
func _to_lobby() -> void:
	if match_node:
		match_node = null
		Game.goto("res://scenes/lobby.tscn")
