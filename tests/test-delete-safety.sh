#!/usr/bin/env bash
# Regression: DELETE requires journal SUCCESS; DRY_RUN fails safe. Needs lib/ (IBM SDK) like test-producer-delete-scope.sh.
set -euo pipefail
cd "$(dirname "$0")/.."

javac_cmd="${JAVAC_CMD:-javac}"
java_cmd="${JAVA_CMD:-java}"

bash bin/compile.sh >/dev/null
work_dir="$(mktemp -d)"
trap 'rm -rf "$work_dir"' EXIT
"$javac_cmd" --release 11 -cp "bin/cm-migrator.jar:lib/*" -d "$work_dir" \
    tests/java/com/ibm/ecm/migration/DeleteSafetyTest.java
"$java_cmd" -cp "$work_dir:bin/cm-migrator.jar:lib/*" com.ibm.ecm.migration.DeleteSafetyTest
