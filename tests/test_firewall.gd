extends "res://tests/test_case.gd"

const OURS := "### tuple ### allow udp 47720:47721 0.0.0.0/0 any 192.168.1.0/24 in comment=54"

func test_only_private_networks() -> void:
	eq(Firewall.network_of("192.168.1.9"), "192.168.1.0/24")
	eq(Firewall.network_of("172.20.4.5"), "172.20.4.0/24")
	for a in ["8.8.8.8", "172.40.1.1", "fe80:0:0:0:0:0:0:1", "192.168.1", "x; rm", ""]:
		eq(Firewall.network_of(a), "", a)

func test_reads_ufw_rules() -> void:
	var net := "192.168.1.0/24"
	check(Firewall.ufw_allows("*filter\n" + OURS, net), "our rule")
	check(not Firewall.ufw_allows(OURS, "192.168.7.0/24"), "another network")
	check(not Firewall.ufw_allows(OURS.replace("allow", "deny"), net), "deny")
	check(not Firewall.ufw_allows(OURS.replace("47720:47721", "22"), net), "another port")
	check(not Firewall.ufw_allows(OURS.replace("udp", "tcp"), net), "tcp")
	check(Firewall.ufw_allows("### tuple ### allow any any 0.0.0.0/0 any 192.168.0.0/16 in", net), "wider rule")
	check(Firewall.ufw_allows("### tuple ### allow udp any 0.0.0.0/0 any 0.0.0.0/0 in", net), "from anywhere")
	check(not Firewall.ufw_allows(OURS.replace("0.0.0.0/0", "172.17.0.1"), net), "only for one destination")
	check(not Firewall.ufw_allows("", net), "no rules")

func test_command_opens_only_our_ports_to_the_local_network() -> void:
	var c := Firewall.commands("ufw", ["192.168.1.0/24"])
	eq(c.size(), 1)
	eq(c[0], ["pkexec", ["ufw", "allow", "proto", "udp", "from", "192.168.1.0/24", "to", "any", "port", "47720:47721", "comment", "Throwing Showdown"]])
	eq(Firewall.commands("firewalld", ["192.168.1.0/24"]).size(), 2, "now and after a restart")
	check("remoteip=localsubnet" in str(Firewall.commands("windows", ["localsubnet"])), "windows: local only")
	eq(Firewall.commands("", ["192.168.1.0/24"]), [])
