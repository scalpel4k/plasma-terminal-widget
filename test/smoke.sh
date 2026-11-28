#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Load the QML modules installed under a staging directory.
#
#   smoke.sh <qml-dir>
#
# <qml-dir> is the PT_QMLDIR the project was installed to. Exits non-zero if
# the modules do not load or the expected line is not printed.
set -euo pipefail

qmldir=${1:?usage: smoke.sh <qml-dir>}
here=$(cd "$(dirname "$0")" && pwd)

runner=$(command -v qml6 || command -v qml-qt6 || command -v qml || true)
if [ -z "$runner" ]; then
    runner=$(find /usr/lib*/qt6/bin /usr/lib/qt6/bin -name qml -type f 2>/dev/null | head -n 1 || true)
fi
[ -n "$runner" ] || { echo "error: no qml runner found" >&2; exit 2; }

# Qt logs to the journal by default, which a container does not have.
out=$(QT_FORCE_STDERR_LOGGING=1 QT_QPA_PLATFORM=offscreen QML_IMPORT_PATH="$qmldir" "$runner" "$here/smoke.qml" 2>&1) || {
    echo "$out" >&2
    exit 1
}
echo "$out"
grep -q 'SMOKE engineVersion=' <<<"$out" || { echo "error: module did not report its version (runner: $runner)" >&2; exit 1; }
