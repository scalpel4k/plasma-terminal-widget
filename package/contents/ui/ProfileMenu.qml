// SPDX-License-Identifier: GPL-2.0-or-later
//
// The Konsole profiles, offered when a new tab is opened. Without Konsole
// profiles it offers one entry that starts the widget's own settings.

import QtQuick
import QtQml

import org.kde.plasma.components as PlasmaComponents

import io.github.cir0cuit.plasmaterminal.core as PT

PlasmaComponents.Menu {
    id: menu

    // Emitted with the profile's id; empty means "the widget's settings".
    signal chosen(string profileId)
    signal editRequested

    property var entries: []

    // Read when the menu opens, so a profile made in Konsole a moment ago is there.
    onAboutToShow: {
        const found = PT.TerminalInfo.profiles();
        entries = found.length > 0 ? found : [
            {
                id: "",
                name: i18n("Terminal"),
                icon: "utilities-terminal"
            }
        ];
    }

    PlasmaComponents.MenuSeparator {}

    PlasmaComponents.MenuItem {
        text: i18n("Edit Profiles…")
        icon.name: "configure"
        onTriggered: menu.editRequested()
    }

    Instantiator {
        model: menu.entries
        delegate: PlasmaComponents.MenuItem {
            required property var modelData
            text: modelData.name
            icon.name: modelData.icon
            onTriggered: menu.chosen(modelData.id)
        }
        onObjectAdded: (index, object) => menu.insertItem(index, object)
        onObjectRemoved: (index, object) => menu.removeItem(object)
    }
}
