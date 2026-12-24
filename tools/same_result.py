"""Exits 1 unless every RESULT line in the given logs has the same winner and KOs, and LP
within 0.2 (LP travels as rounded hundredths, so the last printed digit may differ)."""
import json
import re
import sys

seen = []
for path in sys.argv[1:]:
    with open(path, errors="replace") as f:
        for m in re.finditer(r"^RESULT (winner=\S+ kos=\[.*?\]) lp=(\[.*?\])", f.read(), re.M):
            seen.append((m[1], json.loads(m[2])))
ok = all(a == seen[0][0] and all(abs(x - y) <= 0.2 for x, y in zip(lp, seen[0][1])) for a, lp in seen)
sys.exit(0 if ok else 1)
