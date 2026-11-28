#!/usr/bin/env bash
# Regression for fixes ported from the local 2.3.0 remediation (XFF trust, poison pills, version constant).
set -euo pipefail

cd "$(dirname "$0")/.."

work_dir="$(mktemp -d)"
trap 'rm -rf "$work_dir"' EXIT

javac_cmd="${JAVAC_CMD:-javac}"
java_cmd="${JAVA_CMD:-java}"

"$javac_cmd" -d "$work_dir" \
    tests/stubs/org/apache/logging/log4j/Logger.java \
    tests/stubs/org/apache/logging/log4j/LogManager.java \
    src/com/ibm/ecm/migration/AuthHandler.java \
    tests/java/com/ibm/ecm/migration/AuthHandlerProxyTrustTest.java

"$java_cmd" -cp "$work_dir" com.ibm.ecm.migration.AuthHandlerProxyTrustTest

python3 - <<'PY'
from pathlib import Path
import re

src = Path("src/com/ibm/ecm/migration")
producer = (src / "Producer.java").read_text()
pill = producer[producer.find("private void enqueuePoisonPill"):]
pill = pill[:pill.find("\n    }\n", 0) if "\n    }\n" in pill else len(pill)]
checks = {
    "poison pill retries until success": "while (true)" in pill and "attempt < 20" not in pill,
    "no hardcoded version in banners": not re.search(r'banner\("\d', (src / "Main.java").read_text() + (src / "Verifier.java").read_text()),
    "no hardcoded version in WebGUI": "v2.2.1" not in (src / "WebServer.java").read_text(),
}
failed = [k for k, ok in checks.items() if not ok]
if failed:
    raise SystemExit("FAIL: " + ", ".join(failed))
print(f"LocalRemediationPortContract: {len(checks)} passed, 0 failed")
PY
