// SPDX-License-Identifier: GPL-2.0-or-later
//
// Loads the installed QML modules headlessly and reads one value from each,
// so a module that builds but does not load fails CI. Run by test/smoke.sh.

import QtQuick

import io.github.cir0cuit.plasmaterminal.core as PT

Item {
    Component.onCompleted: {
        console.log("SMOKE engineVersion=" + PT.TerminalInfo.engineVersion);
        Qt.quit();
    }
}
