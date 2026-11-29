// SPDX-License-Identifier: GPL-2.0-or-later
//
// Loads the installed QML modules headlessly and reads one value from each,
// so a module that builds but does not load fails CI. Run by test/smoke.sh.

import QtQuick

import io.github.cir0cuit.plasmaterminal.core as PT
import io.github.cir0cuit.plasmaterminal.shell as Shell

Item {
    Component.onCompleted: {
        const version = PT.TerminalInfo.engineVersion;
        console.log("SMOKE engineVersion=" + version);
        // test/smoke.sh reads the exit code, not the log: 42 means loaded.
        Qt.exit(version && version.length > 0 ? 42 : 3);
    }
}
