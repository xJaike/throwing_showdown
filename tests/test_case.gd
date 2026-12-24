extends RefCounted
## Base class for tests: records assertion failures instead of aborting.

var failures: Array[String] = []

func check(cond: bool, msg: String = "check failed") -> void:
	if not cond:
		failures.append(msg)

func eq(a, b, msg: String = "") -> void:
	if a != b:
		failures.append("%s expected %s == %s" % [msg, str(a), str(b)])

func near(a: float, b: float, eps: float = 0.001, msg: String = "") -> void:
	if absf(a - b) > eps:
		failures.append("%s expected %f ≈ %f (eps %f)" % [msg, a, b, eps])
