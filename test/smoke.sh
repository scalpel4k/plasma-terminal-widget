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
# The result is the exit code: 42 means the module loaded and reported a
# version. Anything else prints what the runner said.
set +e
out=$(QT_FORCE_STDERR_LOGGING=1 QT_QPA_PLATFORM=offscreen QML_IMPORT_PATH="$qmldir" "$runner" "$here/smoke.qml" 2>&1)
code=$?
set -e
echo "runner: $runner"
echo "$out"
if [ "$code" -ne 42 ]; then
    echo "error: smoke test failed, exit code $code (42 expected)" >&2
    exit 1
fi
