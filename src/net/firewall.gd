class_name Firewall
## Finds out whether this PC's firewall keeps other devices from joining, and builds the
## command that lets them in. Nothing runs until the player presses Allow (see FirewallDialog),
## and then the system itself asks for a password or an administrator's yes.
## The rule covers only the game's two UDP ports, and only devices on the same network.

const RULE := "Throwing Showdown"
const VIRTUAL := ["lo", "docker", "br-", "veth", "virbr", "vmnet", "tun", "tap", "wg", "tailscale", "zt"]

static var UFW_CONF := "/etc/ufw/ufw.conf"          # tests use their own files
static var UFW_DEFAULTS := "/etc/default/ufw"
static var UFW_RULES := "/etc/ufw/user.rules"

static func ports(sep: String) -> String:
	return "%d%s%d" % [LanDiscovery.PORT, sep, NetSession.PORT]

## "ufw", "firewalld", "windows" or "" when there is nothing we can do.
static func kind() -> String:
	if OS.get_name() == "Windows":
		return "windows"
	if OS.get_name() != "Linux":
		return ""
	if "ENABLED=yes" in _read(UFW_CONF) and not 'DEFAULT_INPUT_POLICY="ACCEPT"' in _read(UFW_DEFAULTS):
		return "ufw"
	if FileAccess.file_exists("/usr/bin/firewall-cmd") and OS.execute("firewall-cmd", ["--state"]) == 0:
		return "firewalld"
	return ""

static func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""

## The /24 networks of real (not VPN or container) adapters, like discovery scans.
static func networks() -> Array:
	var out := []
	for i in IP.get_local_interfaces():
		if VIRTUAL.any(func(v): return str(i.name).begins_with(v)):
			continue
		for a in i.addresses:
			var n := network_of(a)
			if n != "" and not n in out:
				out.append(n)
	return out

## "192.168.1.9" -> "192.168.1.0/24"; "" for anything but a private IPv4 address.
static func network_of(address: String) -> String:
	var p := address.split(".")
	if p.size() != 4 or not address.is_valid_ip_address():
		return ""
	var second := int(p[1])
	if p[0] == "10" or (p[0] == "192" and second == 168) or (p[0] == "172" and second >= 16 and second <= 31):
		return "%s.%s.%s.0/24" % [p[0], p[1], p[2]]
	return ""

## Networks whose devices cannot join. `allowed` are ones already let in through the game,
## for systems where the rules cannot be read.
static func blocked(which: String, allowed: Array) -> Array:
	match which:
		"windows":
			var there := OS.execute("netsh", ["advfirewall", "firewall", "show", "rule", "name=" + RULE]) == 0
			return [] if there else ["localsubnet"]
		"ufw":
			var rules := _read(UFW_RULES)
			if rules != "":
				return networks().filter(func(n): return not ufw_allows(rules, n))
		"":
			return []
	return networks().filter(func(n): return not n in allowed)

## Rule lines look like: ### tuple ### allow udp 47720:47721 0.0.0.0/0 any 192.168.1.0/24 in
static func ufw_allows(rules: String, net: String) -> bool:
	for line in rules.split("\n"):
		var f := line.split(" ", false)
		if f.size() < 10 or f[1] != "tuple" or not f[3].begins_with("allow") or not f[9].begins_with("in"):
			continue
		if f[6] == "0.0.0.0/0" and f[4] in ["any", "udp"] and f[5] in ["any", ports(":")] and _covers(f[8], net):
			return true
	return false

static func _covers(outer: String, inner: String) -> bool:
	var bits := int(outer.get_slice("/", 1)) if "/" in outer else 32
	if outer.count(".") != 3 or bits > int(inner.get_slice("/", 1)):
		return false
	var shift := 32 - bits
	return _number(outer) >> shift == _number(inner) >> shift

static func _number(net: String) -> int:
	var n := 0
	for p in net.get_slice("/", 0).split("."):
		n = n * 256 + int(p)
	return n

## Programs to run, one after another: [[program, arguments], ...]
static func commands(which: String, nets: Array) -> Array:
	var out := []
	match which:
		"ufw":
			for n in nets:
				out.append(["pkexec", ["ufw", "allow", "proto", "udp", "from", n, "to", "any", "port", ports(":"), "comment", RULE]])
		"firewalld":
			for n in nets:
				var rule := 'rule family="ipv4" source address="%s" port port="%s" protocol="udp" accept' % [n, ports("-")]
				out.append(["pkexec", ["firewall-cmd", "--add-rich-rule=" + rule]])
				out.append(["pkexec", ["firewall-cmd", "--permanent", "--add-rich-rule=" + rule]])
		"windows":
			# Windows adds blocking rules for the game if its own question was dismissed: those go first
			var exe := OS.get_executable_path().replace("/", "\\")
			var line := '/c "netsh advfirewall firewall delete rule name=all program="%s" & netsh advfirewall firewall add rule name="%s" dir=in action=allow protocol=UDP localport=%s remoteip=localsubnet"' % [exe, RULE, ports("-")]
			out.append(["powershell", ["-NoProfile", "-WindowStyle", "Hidden", "-Command",
				"$p = Start-Process cmd -Verb RunAs -WindowStyle Hidden -Wait -PassThru -ErrorAction Stop -ArgumentList '%s'; exit $p.ExitCode" % line.replace("'", "''")]])
	return out

## What to type by hand if the password window cannot open.
static func by_hand(which: String, nets: Array) -> String:
	if which == "windows":
		return ""
	return "\n".join(commands(which, nets).map(func(c):
		return "sudo " + " ".join(c[1].map(func(a): return "'%s'" % a if " " in a else a))))
