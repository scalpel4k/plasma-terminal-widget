// SPDX-License-Identifier: GPL-2.0-or-later
//
// The editor for one Konsole profile. It shows the settings the terminal
// widgets use and writes them into the profile file, which Konsole reads too.

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.kirigami as Kirigami

// The module's own types: these files sit in a subfolder, which does not
// see the module's root, where TerminalInfo is.
import io.github.cir0cuit.plasmaterminal.core

Item {
    id: editor

    // The file name of the profile being edited, e.g. "Default.profile".
    property string profileId

    signal saved
    signal cancelled

    readonly property var families: TerminalInfo.monospaceFamilies()
    readonly property var schemes: TerminalInfo.colorSchemes()
    readonly property var styles: TerminalInfo.fontStyles(familyBox.editText)

    // Reads the profile into the fields. Called when the editor is shown.
    function load() {
        const p = TerminalInfo.profile(profileId);
        nameField.text = p.name !== undefined ? p.name : "";
        commandField.text = p.command !== undefined ? p.command : "";
        directoryField.text = p.directory !== undefined ? p.directory : "";
        environmentArea.text = p.environment !== undefined ? p.environment.join("\n") : "";

        familyBox.editText = p.fontFamily !== undefined ? p.fontFamily : "";
        sizeBox.value = p.fontSize !== undefined ? p.fontSize : 10;
        const at = styles.indexOf(p.fontStyle);
        styleBox.currentIndex = at >= 0 ? at : 0;

        const scheme = schemes.indexOf(p.colorScheme);
        schemeBox.currentIndex = scheme >= 0 ? scheme : 0;
        spacingBox.value = p.lineSpacing !== undefined ? p.lineSpacing : 0;
        cursorBox.currentIndex = p.cursorShape !== undefined ? p.cursorShape : 0;

        const lines = p.scrollbackLines !== undefined ? p.scrollbackLines : 1000;
        historyBox.currentIndex = lines === 0 ? 0 : lines < 0 ? 2 : 1;
        historySize.value = lines > 0 ? lines : 1000;
        failed.visible = false;
    }

    function save() {
        const environment = environmentArea.text.split("\n").map(line => line.trim()).filter(line => line.indexOf("=") > 0);
        const ok = TerminalInfo.saveProfile(profileId, {
            name: nameField.text.trim(),
            command: commandField.text.trim(),
            directory: directoryField.text.trim(),
            environment: environment,
            fontFamily: familyBox.editText,
            fontSize: sizeBox.value,
            fontStyle: styleBox.currentIndex >= 0 && styles.length > 0 ? styles[styleBox.currentIndex] : "",
            colorScheme: schemeBox.currentIndex >= 0 ? schemes[schemeBox.currentIndex] : "",
            lineSpacing: spacingBox.value,
            cursorShape: cursorBox.currentIndex,
            scrollbackLines: historyBox.currentIndex === 0 ? 0 : historyBox.currentIndex === 2 ? -1 : historySize.value
        });
        if (ok) {
            saved();
        } else {
            failed.visible = true;
        }
    }

    onProfileIdChanged: load()
    Component.onCompleted: load()

    ColumnLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.smallSpacing

        Kirigami.InlineMessage {
            id: failed
            Layout.fillWidth: true
            type: Kirigami.MessageType.Error
            text: i18n("The profile could not be written.")
            visible: false
        }

        QQC2.ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: availableWidth

            Kirigami.FormLayout {
                width: parent.width

                QQC2.TextField {
                    id: nameField
                    Kirigami.FormData.label: i18n("Name:")
                    Layout.fillWidth: true
                }

                Item {
                    Kirigami.FormData.isSection: true
                    Kirigami.FormData.label: i18n("Process")
                }

                QQC2.TextField {
                    id: commandField
                    Kirigami.FormData.label: i18n("Command:")
                    Layout.fillWidth: true
                    placeholderText: i18n("The login shell, e.g. /bin/bash or ssh host")
                }

                QQC2.TextField {
                    id: directoryField
                    Kirigami.FormData.label: i18n("Start in:")
                    Layout.fillWidth: true
                    placeholderText: i18n("The home folder")
                }

                QQC2.TextArea {
                    id: environmentArea
                    Kirigami.FormData.label: i18n("Environment:")
                    Layout.fillWidth: true
                    Layout.preferredHeight: Kirigami.Units.gridUnit * 4
                    placeholderText: i18n("One NAME=value per line")
                    wrapMode: TextEdit.NoWrap
                    font.family: "monospace"
                }

                Item {
                    Kirigami.FormData.isSection: true
                    Kirigami.FormData.label: i18n("Look")
                }

                QQC2.ComboBox {
                    id: familyBox
                    Kirigami.FormData.label: i18n("Font:")
                    Layout.fillWidth: true
                    editable: true
                    model: editor.families
                }

                RowLayout {
                    Kirigami.FormData.label: i18n("Style and size:")

                    QQC2.ComboBox {
                        id: styleBox
                        Layout.fillWidth: true
                        model: editor.styles
                    }

                    QQC2.SpinBox {
                        id: sizeBox
                        from: 4
                        to: 96
                    }
                }

                QQC2.ComboBox {
                    id: schemeBox
                    Kirigami.FormData.label: i18n("Colors:")
                    Layout.fillWidth: true
                    model: editor.schemes
                }

                QQC2.SpinBox {
                    id: spacingBox
                    Kirigami.FormData.label: i18n("Line spacing:")
                    from: 0
                    to: 20
                }

                QQC2.ComboBox {
                    id: cursorBox
                    Kirigami.FormData.label: i18n("Cursor:")
                    // The widget's numbering, as TerminalInfo.profile() reports it.
                    model: [i18n("Block"), i18n("Underline"), i18n("I-beam")]
                }

                Item {
                    Kirigami.FormData.isSection: true
                    Kirigami.FormData.label: i18n("Scrollback")
                }

                RowLayout {
                    Kirigami.FormData.label: i18n("Keep:")

                    QQC2.ComboBox {
                        id: historyBox
                        model: [i18n("Nothing"), i18n("A number of lines"), i18n("Everything")]
                    }

                    QQC2.SpinBox {
                        id: historySize
                        from: 1
                        to: 1000000
                        stepSize: 1000
                        editable: true
                        visible: historyBox.currentIndex === 1
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true

            Item {
                Layout.fillWidth: true
            }

            QQC2.Button {
                text: i18n("Cancel")
                icon.name: "dialog-cancel"
                onClicked: editor.cancelled()
            }

            QQC2.Button {
                text: i18n("Save")
                icon.name: "document-save"
                onClicked: editor.save()
            }
        }
    }
}
