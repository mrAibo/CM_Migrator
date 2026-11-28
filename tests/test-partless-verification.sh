#!/usr/bin/env bash
# Regression: items without content parts must verify OK (same NO_PARTS marker on both sides),
# not MISMATCH forever (which looped with AUTO_MARK_FOR_REMIGRATION).
set -euo pipefail
cd "$(dirname "$0")/.."

python3 - <<'PY'
from pathlib import Path
src = Path("src/com/ibm/ecm/migration")
verifier = (src / "Verifier.java").read_text()
migrator = (src / "ItemMigrator.java").read_text()
item = (src / "MigrationItem.java").read_text()
get_hash = verifier[verifier.find("private static String getHash("):]
get_hash = get_hash[:get_hash.find("private static long getSize(") if "private static long getSize(" in get_hash else 6000]
checks = {
    "shared NO_PARTS marker exists": 'NO_PARTS_CHECKSUM = "NO_PARTS"' in item,
    "getHash never returns null for part-less items": "return null" not in get_hash,
    "getHash returns NO_PARTS marker": get_hash.count("MigrationItem.NO_PARTS_CHECKSUM") >= 3,
    "migrator journals NO_PARTS for part-less items":
        "if (item.getChecksum() == null) item.setChecksum(MigrationItem.NO_PARTS_CHECKSUM);" in migrator,
}
failed = [k for k, ok in checks.items() if not ok]
if failed:
    raise SystemExit("FAIL: " + ", ".join(failed))
print(f"PartlessVerificationContract: {len(checks)} passed, 0 failed")
PY
