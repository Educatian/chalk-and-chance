"""Compare the telemetry of two EventStream runs: compare_events.py BEFORE.jsonl AFTER.jsonl

Identifiers and clock stamps are dropped. Every other field is compared event by event.
Measured durations are compared separately and reported as their largest difference."""
import json, re, sys
IDS = {"session_id", "anon_id", "t_ms", "unix", "attempt_id", "engine", "client"}
CLOCK = re.compile(r"(_ms|_s|_sec|seconds|elapsed|unix|time)$")

def load(p):
    out = []
    for line in open(p, encoding="utf-8"):
        d = json.loads(line)
        if d.get("event") == "heartbeat":
            continue
        out.append({k: v for k, v in d.items() if k not in IDS})
    return out

def split(d, pre=""):
    same, clock = {}, {}
    for k, v in d.items():
        if isinstance(v, dict):
            s, c = split(v, pre + k + ".")
            same.update(s); clock.update(c)
            continue
        (clock if CLOCK.search(k) and isinstance(v, (int, float)) and not isinstance(v, bool) else same)[pre + k] = v
    return same, clock

a, b = load(sys.argv[1]), load(sys.argv[2])
print("events before %d, after %d" % (len(a), len(b)))
na, nb = [e["event"] for e in a], [e["event"] for e in b]
print("same event order:", na == nb)
diffs, worst = {}, {}
if na != nb:
    import difflib
    for op in difflib.SequenceMatcher(None, na, nb).get_opcodes():
        if op[0] != "equal":
            print("  ", op[0], [(e["event"], e.get("text", e.get("kind", ""))) for e in a[op[1]:op[2]]], "->", [(e["event"], e.get("text", e.get("kind", ""))) for e in b[op[3]:op[4]]])
for i, (x, y) in enumerate(zip(a, b)):
    if x["event"] != y["event"]:
        break
    (sx, cx), (sy, cy) = split(x), split(y)
    if set(x) != set(y):
        print("  FIELDS DIFFER", i, x["event"], set(x) ^ set(y))
    for k in sorted(set(sx) | set(sy)):
        if sx.get(k) != sy.get(k):
            diffs.setdefault((x["event"], k), []).append((i, sx.get(k), sy.get(k)))
    for k in set(cx) & set(cy):
        key = (x["event"], k)
        worst[key] = max(worst.get(key, 0), abs(cx[k] - cy[k]))
from collections import Counter
print("event counts:", dict(Counter(na)))
print("fields that differ:", "none" if not diffs else "")
for (ev, k), v in diffs.items():
    print("  %s.%s x%d  e.g. #%d %s -> %s" % (ev, k, len(v), v[0][0], str(v[0][1])[:90], str(v[0][2])[:90]))
print("largest difference in measured durations:", {"%s.%s" % k: round(v, 3) for k, v in sorted(worst.items())} or "none")
if len(sys.argv) > 4:      # the two run logs: final saved state (xp, level, badges, attempts, scores)
    st = []
    for p in sys.argv[3:5]:
        line = next(l for l in open(p, encoding="utf-8", errors="replace") if l.startswith("STATE "))
        st.append(re.sub(r'"[a-z_]*(unix|_ms|time|date|run_id|session)[a-z_]*":("[^"]*"|[-0-9.e+]+)', '"clock":0', line))
    print("final saved state identical:", st[0] == st[1])
