// SPDX-License-Identifier: GPL-2.0-or-later
//
// The list of Konsole profiles, with the editor one click away. The terminal
// widget shows it over the terminal; the profile launcher widget is made of it.

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.kirigami as Kirigami

// The module's own types: these files sit in a subfolder, which does not
// see the module's root, where TerminalInfo is.
import io.github.cir0cuit.plasmaterminal.core

Item {
    id: manager

    // In the launcher, clicking a profile starts it.
    property bool launcher: false

    signal launchRequested(string profileId, string profileName)
    // Only the terminal widget uses this: it shows the manager over its terminal.
    signal closed

    property var entries: []
    property bool editing: false
    property string confirmingId

    function refresh() {
        entries = TerminalInfo.profiles();
    }

    function edit(id) {
        editor.profileId = id;
        editor.load();
        editing = true;
    }

    function addProfile() {
        const id = TerminalInfo.createProfile(i18n("New profile"), TerminalInfo.defaultProfileId());
        refresh();
        if (id.length > 0) {
            edit(id);
        }
    }

    Component.onCompleted: refresh()

    // Read again whenever the page is shown: a profile may have been made in Konsole meanwhile.
    onVisibleChanged: {
        if (visible) {
            refresh();
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Kirigami.Units.smallSpacing
        spacing: Kirigami.Units.smallSpacing
        visible: !manager.editing

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: manager.entries
            spacing: Kirigami.Units.smallSpacing
            Layout.minimumHeight: Kirigami.Units.gridUnit * 6

            Kirigami.PlaceholderMessage {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.gridUnit * 2
                visible: list.count === 0
                text: i18n("No profiles found")
                explanation: i18n("Looked in: %1", TerminalInfo.profileDirectories().join(", "))
            }

            delegate: QQC2.ItemDelegate {
                id: row

                required property var modelData
                readonly property bool confirming: manager.confirmingId === modelData.id

                width: ListView.view.width
                icon.name: modelData.icon
                text: modelData.name + (modelData.id === TerminalInfo.defaultProfileId() ? i18n(" (default)") : "")
                onClicked: manager.launcher ? manager.launchRequested(modelData.id, modelData.name) : manager.edit(modelData.id)

                contentItem: RowLayout {
                    spacing: Kirigami.Units.smallSpacing

                    Kirigami.Icon {
                        source: row.icon.name
                        implicitWidth: Kirigami.Units.iconSizes.smallMedium
                        implicitHeight: Kirigami.Units.iconSizes.smallMedium
                    }

                    QQC2.Label {
                        Layout.fillWidth: true
                        text: row.text
                        elide: Text.ElideRight
                    }

                    QQC2.Label {
                        visible: row.confirming
                        text: i18n("Delete?")
                    }

                    QQC2.ToolButton {
                        visible: row.confirming
                        text: i18n("Delete")
                        icon.name: "edit-delete"
                        onClicked: {
                            TerminalInfo.deleteProfile(row.modelData.id);
                            manager.confirmingId = "";
                            manager.refresh();
                        }
                    }

                    QQC2.ToolButton {
                        visible: row.confirming
                        text: i18n("Keep")
                        onClicked: manager.confirmingId = ""
                    }

                    QQC2.ToolButton {
                        visible: !row.confirming
                        icon.name: "document-edit"
                        display: QQC2.AbstractButton.IconOnly
                        text: i18n("Edit profile")
                        onClicked: manager.edit(row.modelData.id)
                        QQC2.ToolTip.text: text
                        QQC2.ToolTip.visible: hovered
                        QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                    }

                    QQC2.ToolButton {
                        // The profile Konsole starts with cannot be removed.
                        visible: !row.confirming && row.modelData.id !== TerminalInfo.defaultProfileId()
                        icon.name: "edit-delete"
                        display: QQC2.AbstractButton.IconOnly
                        text: i18n("Delete profile")
                        onClicked: manager.confirmingId = row.modelData.id
                        QQC2.ToolTip.text: text
                        QQC2.ToolTip.visible: hovered
                        QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true

            QQC2.Button {
                text: i18n("New profile")
                icon.name: "list-add"
                onClicked: manager.addProfile()
            }

            Item {
                Layout.fillWidth: true
            }

            QQC2.Button {
                visible: !manager.launcher
                text: i18n("Done")
                icon.name: "dialog-ok"
                onClicked: manager.closed()
            }
        }
    }

    ProfileEditor {
        id: editor
        anchors.fill: parent
        anchors.margins: Kirigami.Units.smallSpacing
        visible: manager.editing
        onSaved: {
            manager.editing = false;
            manager.refresh();
        }
        onCancelled: manager.editing = false
    }
}
