// SPDX-License-Identifier: GPL-2.0-or-later
//
// The notes: a tab strip, an editor and a Markdown preview. Pinned notes are
// kept in the widget's configuration, with their text, and come back at the
// next start. They are saved a moment after each edit.

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

import io.github.cir0cuit.plasmaterminal.shell as Shell

Item {
    id: pane

    readonly property var cfg: Plasmoid.configuration
    property int tabIndex: 0
    property bool preview: false
    readonly property bool hasNote: tabIndex >= 0 && tabIndex < model.count

    ListModel {
        id: model
    }

    function load() {
        let saved = [];
        try {
            saved = JSON.parse(cfg.notes);
        } catch (error) {
            saved = [];
        }
        for (const note of saved) {
            model.append({
                title: String(note.title),
                text: String(note.text),
                iconName: "text-x-generic",
                pinned: true
            });
        }
        if (model.count === 0) {
            addNote();
        }
        tabIndex = Math.max(0, Math.min(cfg.current, model.count - 1));
        syncEditor();
    }

    // Only the pinned notes are written down; current is the open note's
    // place among them.
    function save() {
        const notes = [];
        let current = 0;
        for (let i = 0; i < model.count; ++i) {
            const note = model.get(i);
            if (!note.pinned) {
                continue;
            }
            if (i === tabIndex) {
                current = notes.length;
            }
            notes.push({
                title: note.title,
                text: note.text
            });
        }
        const text = JSON.stringify(notes);
        if (text !== cfg.notes) {
            cfg.notes = text;
        }
        if (current !== cfg.current) {
            cfg.current = current;
        }
    }

    function togglePinned(index) {
        model.setProperty(index, "pinned", !model.get(index).pinned);
        save();
    }

    function addNote(title, text) {
        model.append({
            title: title !== undefined ? title : i18n("Note %1", model.count + 1),
            text: text !== undefined ? text : "",
            iconName: "text-x-generic",
            pinned: false
        });
        tabIndex = model.count - 1;
        preview = false;
        saveTimer.restart();
        Qt.callLater(editor.forceActiveFocus);
    }

    function closeNote(index) {
        const wasPinned = model.get(index).pinned;
        model.remove(index);
        if (model.count === 0) {
            addNote();
        } else if (index < tabIndex || tabIndex >= model.count) {
            tabIndex = Math.max(0, Math.min(tabIndex - 1, model.count - 1));
        }
        syncEditor();
        if (wasPinned) {
            save();
        }
    }

    // A dropped text file opens in a new note named after the file. Anything
    // that is not text is skipped.
    function openFiles(urls) {
        for (const url of urls) {
            const text = Shell.TextFile.read(url);
            if (text === undefined) {
                continue;
            }
            const path = decodeURIComponent(String(url));
            addNote(path.substring(path.lastIndexOf("/") + 1), text);
        }
    }

    function askRename(index) {
        tabIndex = index;
        renameField.text = model.get(index).title;
        renamePopup.open();
        renameField.selectAll();
        renameField.forceActiveFocus();
    }

    // Shows the open note in the editor.
    function syncEditor() {
        editor.text = hasNote ? model.get(tabIndex).text : "";
    }

    Component.onCompleted: load()
    Component.onDestruction: save()
    onTabIndexChanged: {
        syncEditor();
        saveTimer.restart();
    }
    onHasNoteChanged: syncEditor()

    Timer {
        id: saveTimer
        interval: 600
        onTriggered: pane.save()
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        PlasmaExtras.PlasmoidHeading {
            Layout.fillWidth: true

            contentItem: RowLayout {
                spacing: Kirigami.Units.smallSpacing

                Shell.TabStrip {
                    Layout.fillWidth: true
                    tabs: model
                    current: pane.tabIndex
                    onSelected: index => pane.tabIndex = index
                    onCloseRequested: index => pane.closeNote(index)
                    onRenameRequested: index => pane.askRename(index)
                    onTabMenuRequested: (index, anchor) => {
                        tabMenu.index = index;
                        tabMenu.parent = anchor;
                        tabMenu.popup(0, anchor.height);
                    }
                    onNewTabRequested: anchor => pane.addNote()
                }

                PlasmaComponents.ToolButton {
                    icon.name: pane.preview ? "document-edit" : "view-preview"
                    display: PlasmaComponents.AbstractButton.IconOnly
                    text: pane.preview ? i18n("Edit") : i18n("Preview Markdown")
                    onClicked: pane.preview = !pane.preview
                    PlasmaComponents.ToolTip.text: text
                    PlasmaComponents.ToolTip.visible: hovered
                    PlasmaComponents.ToolTip.delay: Kirigami.Units.toolTipDelay
                }
            }
        }

        QQC2.ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true

            QQC2.TextArea {
                id: editor
                visible: !pane.preview
                enabled: pane.hasNote
                placeholderText: i18n("Write here. Markdown works in the preview.")
                wrapMode: TextEdit.Wrap
                selectByMouse: true
                background: null
                // Typing replaces any binding, so pane.syncEditor() sets the text.
                onTextChanged: {
                    if (pane.hasNote && text !== model.get(pane.tabIndex).text) {
                        model.setProperty(pane.tabIndex, "text", text);
                        saveTimer.restart();
                    }
                }
            }
        }

        QQC2.ScrollView {
            id: previewView
            visible: pane.preview
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: availableWidth

            QQC2.Label {
                width: previewView.availableWidth
                padding: Kirigami.Units.smallSpacing
                wrapMode: Text.Wrap
                textFormat: Text.MarkdownText
                text: pane.hasNote ? model.get(pane.tabIndex).text : ""
                onLinkActivated: link => Qt.openUrlExternally(link)
            }
        }
    }

    DropArea {
        id: dropArea
        anchors.fill: parent
        onDropped: drop => {
            if (drop.hasUrls) {
                pane.openFiles(drop.urls);
                drop.acceptProposedAction();
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        visible: dropArea.containsDrag
        color: Qt.alpha(Kirigami.Theme.highlightColor, 0.15)
        border.color: Kirigami.Theme.highlightColor
        border.width: 2
    }

    PlasmaComponents.Menu {
        id: tabMenu

        property int index: -1

        PlasmaComponents.MenuItem {
            text: i18n("Rename Note…")
            icon.name: "edit-rename"
            onTriggered: pane.askRename(tabMenu.index)
        }

        PlasmaComponents.MenuItem {
            readonly property bool pinned: tabMenu.index >= 0 && tabMenu.index < model.count && model.get(tabMenu.index).pinned
            text: pinned ? i18n("Unpin Note") : i18n("Pin Note")
            icon.name: pinned ? "window-unpin" : "pin"
            onTriggered: pane.togglePinned(tabMenu.index)
        }

        PlasmaComponents.MenuItem {
            text: i18n("Close Note")
            icon.name: "tab-close"
            onTriggered: pane.closeNote(tabMenu.index)
        }
    }

    QQC2.Popup {
        id: renamePopup
        anchors.centerIn: parent
        modal: true
        padding: Kirigami.Units.largeSpacing

        contentItem: QQC2.TextField {
            id: renameField
            implicitWidth: Kirigami.Units.gridUnit * 14
            onAccepted: {
                const title = text.trim();
                if (title.length > 0) {
                    model.setProperty(pane.tabIndex, "title", title);
                    saveTimer.restart();
                }
                renamePopup.close();
            }
        }
    }
}
