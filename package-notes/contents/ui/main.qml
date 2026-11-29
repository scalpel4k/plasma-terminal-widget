// SPDX-License-Identifier: GPL-2.0-or-later
//
// Notes - tabs of text with a Markdown preview. The tab strip comes from the
// shell module, which has to be installed. On the desktop the notes are the
// widget; in a panel they open as a popup.

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    Plasmoid.icon: "text-x-generic"
    toolTipMainText: i18n("Notes")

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

    // Loaded by hand so that a missing shell module is explained, not
    // reported as Plasma's generic "error loading QML file".
    fullRepresentation: Loader {
        id: loader

        readonly property Component pane: Qt.createComponent(Qt.resolvedUrl("NotesPane.qml"), Component.PreferSynchronous, loader)
        readonly property string paneError: pane.status === Component.Error ? pane.errorString() : ""
        readonly property bool engineMissing: /io\.github\.cir0cuit\.plasmaterminal\.(core|shell)/.test(paneError)

        sourceComponent: pane.status === Component.Ready ? pane : null

        Layout.minimumWidth: Kirigami.Units.gridUnit * 12
        Layout.minimumHeight: Kirigami.Units.gridUnit * 8
        Layout.preferredWidth: Kirigami.Units.gridUnit * 24
        Layout.preferredHeight: Kirigami.Units.gridUnit * 20

        PlasmaExtras.PlaceholderMessage {
            anchors.centerIn: parent
            width: parent.width - Kirigami.Units.gridUnit * 2
            visible: loader.paneError.length > 0

            iconName: "text-x-generic"
            text: loader.engineMissing ? i18n("Terminal engine not installed") : i18n("The notes could not be loaded")
            explanation: loader.engineMissing
                ? i18n("The tab strip comes from the engine of the Terminal widget. Build and install it, then restart Plasma; the project page has the commands.")
                : i18n("If the widget was updated a moment ago, restart Plasma.") + "\n\n" + loader.paneError.split("\n")[0].replace(/file:\/\/\S*\//g, "")

            helpfulAction: QQC2.Action {
                visible: loader.engineMissing
                icon.name: "internet-services"
                text: i18n("Open the project page")
                onTriggered: Qt.openUrlExternally("https://github.com/Cir0cuit/plasma-terminal-widget#build-and-install")
            }
        }
    }
}
