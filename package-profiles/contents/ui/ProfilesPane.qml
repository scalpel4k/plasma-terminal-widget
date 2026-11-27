// SPDX-License-Identifier: GPL-2.0-or-later
//
// The profile manager from the terminal engine, set to start profiles in Konsole.
// It is in a file of its own so that a missing engine can be reported, see main.qml.

import QtQuick

import org.kde.plasma.plasma5support as P5Support

import io.github.cir0cuit.plasmaterminal.core as PT

PT.ProfileManager {
    launcher: true

    onLaunchRequested: (profileId, profileName) => launcher.connectSource("konsole --profile " + shellQuote(profileName))

    function shellQuote(text) {
        return "'" + text.replace(/'/g, "'\\''") + "'";
    }

    P5Support.DataSource {
        id: launcher
        engine: "executable"
        connectedSources: []
        onNewData: source => disconnectSource(source)
    }
}
