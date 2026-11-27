// SPDX-License-Identifier: GPL-2.0-or-later
//
// A note for the settings pages: what the widget's settings are for, and where
// profiles are edited.

import QtQuick

import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

Kirigami.InlineMessage {
    visible: true
    type: Kirigami.MessageType.Information
    text: i18n("Every tab starts from a Konsole profile, and what the profile sets wins. These settings apply to whatever the profile leaves out, and to tabs without a profile. Edit profiles in Konsole.")

    actions: [
        Kirigami.Action {
            icon.name: "utilities-terminal"
            text: i18n("Open Konsole")
            onTriggered: launcher.connectSource("konsole")
        }
    ]

    P5Support.DataSource {
        id: launcher
        engine: "executable"
        connectedSources: []
        onNewData: source => disconnectSource(source)
    }
}
