#!/usr/bin/env bash
# Regression: bin/monitor.sh must not expose conf/, data/ or logs — only status/report HTML and reports/.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"
pid=""
cleanup() { [ -n "$pid" ] && kill "$pid" 2>/dev/null || true; rm -rf "$work"; }
trap cleanup EXIT

mkdir -p "$work/bin" "$work/conf" "$work/data" "$work/reports"
cp "$ROOT/bin/monitor.sh" "$work/bin/"
echo ok > "$work/status.html"
echo ok > "$work/reports/report.html"
echo SECRET > "$work/conf/migration.properties"
echo SECRET > "$work/data/journal.mv.db"
echo SECRET > "$work/migration.log"

port=$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1]); s.close()')
bash "$work/bin/monitor.sh" --port "$port" --bind 127.0.0.1 >/dev/null 2>&1 &
pid=$!

python3 - "$port" <<'PY'
import sys, time, urllib.request, urllib.error
base = f"http://127.0.0.1:{sys.argv[1]}"
def code(path):
    try:
        with urllib.request.urlopen(base + path, timeout=2) as r:
            return r.status
    except urllib.error.HTTPError as e:
        return e.code
for _ in range(50):
    try:
        code("/status.html"); break
    except Exception:
        time.sleep(0.1)
expect = {
    "/status.html": 200, "/reports/report.html": 200, "/": 200,
    "/conf/migration.properties": 404, "/data/journal.mv.db": 404, "/migration.log": 404,
    "/reports/../conf/migration.properties": 404, "/reports/%2e%2e/conf/migration.properties": 404,
    "/bin/monitor.sh": 404,
}
failed = [f"{p} -> {code(p)} (want {w})" for p, w in expect.items() if code(p) != w]
if failed:
    raise SystemExit("FAIL: " + "; ".join(failed))
print(f"MonitorAllowlistTest: {len(expect)} passed, 0 failed")
PY
