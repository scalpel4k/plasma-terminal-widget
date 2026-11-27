// SPDX-License-Identifier: GPL-2.0-or-later
//
// Konsole Profiles - lists the Konsole profiles, starts Konsole with the one
// that is clicked, and edits them. The list and the editor come from the
// terminal widget's engine, which has to be installed.

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    Plasmoid.icon: "utilities-terminal"
    toolTipMainText: i18n("Konsole Profiles")

    // On the desktop the list is the widget; in a panel it opens as a popup.
    preferredRepresentation: Plasmoid.formFactor === PlasmaCore.Types.Planar ? fullRepresentation : compactRepresentation

    compactRepresentation: Item {
        Kirigami.Icon {
            anchors.fill: parent
            source: Plasmoid.icon
            active: mouse.containsMouse || root.expanded
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: root.expanded = !root.expanded
        }
    }

    // Loaded by hand so that a missing engine is explained, not reported as
    // Plasma's generic "error loading QML file".
    fullRepresentation: Loader {
        id: loader

        readonly property Component pane: Qt.createComponent(Qt.resolvedUrl("ProfilesPane.qml"), Component.PreferSynchronous, loader)
        readonly property bool failed: pane.status === Component.Error

        sourceComponent: pane.status === Component.Ready ? pane : null

        Layout.minimumWidth: Kirigami.Units.gridUnit * 14
        Layout.minimumHeight: Kirigami.Units.gridUnit * 10
        Layout.preferredWidth: Kirigami.Units.gridUnit * 20
        Layout.preferredHeight: Kirigami.Units.gridUnit * 24

        PlasmaExtras.PlaceholderMessage {
            anchors.centerIn: parent
            width: parent.width - Kirigami.Units.gridUnit * 2
            visible: loader.failed

            iconName: "utilities-terminal"
            text: i18n("Terminal engine not installed")
            explanation: i18n("The profile list comes from the engine of the Terminal widget. Build and install it, then restart Plasma; the project page has the commands.")

            helpfulAction: QQC2.Action {
                icon.name: "internet-services"
                text: i18n("Open the project page")
                onTriggered: Qt.openUrlExternally("https://github.com/Cir0cuit/plasma-terminal-widget#build-and-install")
            }
        }
    }
}
