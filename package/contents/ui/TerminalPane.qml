// SPDX-License-Identifier: GPL-2.0-or-later
//
// The full representation: a strip of tabs above a stack of terminals. Each
// tab is started from a Konsole profile; see TerminalTab.qml.
//
// Plasma's QML engine caches a widget folder's file listing, so after the
// package is updated a restart of Plasma is needed to see files the update
// added.

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

import io.github.cir0cuit.plasmaterminal.core as PT

import "text.js" as Str

Item {
    id: pane

    readonly property var cfg: Plasmoid.configuration

    property int tabIndex: 0

    // The tab on screen, or null while tabs are being created or removed.
    readonly property var currentTab: {
        repeater.count;
        return repeater.itemAt(tabIndex);
    }
    readonly property var terminal: currentTab ? currentTab.view : null
    readonly property var session: currentTab ? currentTab.session : null

    // ------------------------------------------------------------------
    // tabs

    ListModel {
        id: tabModel
    }

    function addTab(profileId, startNow) {
        tabModel.append({
            profileId: profileId,
            startNow: startNow,
            title: i18n("Terminal"),
            iconName: "utilities-terminal"
        });
        tabIndex = tabModel.count - 1;
        Qt.callLater(focusTerminal);
    }

    function addDefaultTab() {
        addTab(PT.TerminalInfo.defaultProfileId(), true);
    }

    function closeTab(index) {
        tabModel.remove(index);
        if (tabModel.count === 0) {
            addDefaultTab();
        } else if (index < tabIndex || tabIndex >= tabModel.count) {
            tabIndex = Math.max(0, Math.min(tabIndex - 1, tabModel.count - 1));
        }
        Qt.callLater(focusTerminal);
    }

    // A tab that still runs something is not closed without asking.
    function requestClose(index) {
        const t = repeater.itemAt(index);
        if (t && t.session && t.session.running && t.session.hasActiveProcess) {
            closeConfirm.index = index;
            closeConfirm.processName = t.session.foregroundProcess();
            closeConfirm.open();
        } else {
            closeTab(index);
        }
    }

    // What a finished process leads to is decided here, because it depends on
    // the other tabs: a tab among others closes, the last one is kept (and
    // started again if the widget is set to do that).
    function tabEnded(index, lived) {
        if (cfg.exitAction === 2) {
            return;
        }
        // A program that exits at once would respawn forever, and one that
        // fails should leave its output on screen: both get the restart
        // button instead.
        if (lived <= 3000) {
            return;
        }
        if (tabModel.count > 1) {
            closeTab(index);
        } else if (cfg.exitAction === 0) {
            repeater.itemAt(index).restartSession();
        }
    }

    Component.onCompleted: addTab(PT.TerminalInfo.defaultProfileId(), cfg.autoStart)

    function focusTerminal() {
        if (currentTab) {
            currentTab.focusTerminal();
        }
    }

    function openInKonsole() {
        let dir = session ? session.workingDirectory() : "";
        if (!dir || dir.length === 0) {
            dir = Str.expandPath(cfg.workingDirectory, PT.TerminalInfo.homeDirectory());
        }
        executable.exec("konsole --workdir " + Str.shellQuote(dir));
    }

    P5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: source => disconnectSource(source)
        function exec(command) {
            if (command) {
                connectSource(command);
            }
        }
    }

    // "Terminal bell: Notification". Plasma's own event, so the widget needs
    // no notification config of its own; one object per bell, gone once it
    // closes. The Notification type is looked up on the first bell rather
    // than imported: some distributions ship its QML module separately, and a
    // missing import would stop the whole terminal from loading.
    property var bellNotification: null
    property bool bellNotificationMissing: false

    function notifyBell(title) {
        if (bellNotification === null && !bellNotificationMissing) {
            try {
                bellNotification = Qt.createQmlObject("import QtQml\nimport org.kde.notification\nQtObject {\n    property Component notification: Component {\n        Notification {\n            onClosed: destroy()\n        }\n    }\n}\n", pane, "TerminalPane.qml/bellNotification").notification;
            } catch (error) {
                bellNotificationMissing = true;
                console.warn("Terminal bell: no notifications, because the QML module org.kde.notification cannot be loaded:", error.message);
                return;
            }
        }
        if (bellNotification !== null) {
            bellNotification.createObject(pane, {
                componentName: "plasma_workspace",
                eventId: "notification",
                iconName: "utilities-terminal",
                title: title,
                text: i18n("The terminal rang its bell")
            }).sendEvent();
        }
    }

    // ------------------------------------------------------------------
    // layout

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        PlasmaExtras.PlasmoidHeading {
            Layout.fillWidth: true

            contentItem: TabStrip {
                tabs: tabModel
                current: pane.tabIndex
                onSelected: index => {
                    pane.tabIndex = index;
                    pane.focusTerminal();
                }
                onCloseRequested: index => pane.requestClose(index)
                onNewTabRequested: anchor => {
                    profileMenu.parent = anchor;
                    profileMenu.popup(0, anchor.height);
                }
            }
        }

        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: pane.tabIndex

            Repeater {
                id: repeater
                model: tabModel

                delegate: TerminalTab {
                    id: tabItem

                    required property int index
                    required property string profileId
                    required property bool startNow

                    onTitleChanged: tabModel.setProperty(index, "title", title)
                    onIconNameChanged: tabModel.setProperty(index, "iconName", iconName)
                    Component.onCompleted: {
                        tabModel.setProperty(index, "title", title);
                        tabModel.setProperty(index, "iconName", iconName);
                    }

                    onBell: pane.notifyBell(title)
                    onEnded: lived => pane.tabEnded(index, lived)
                    onContextMenuRequested: (x, y) => {
                        const p = pane.mapFromItem(null, x, y);
                        contextMenu.x = p.x;
                        contextMenu.y = p.y;
                        contextMenu.open();
                    }
                }
            }
        }
    }

    ProfileMenu {
        id: profileMenu
        onChosen: profileId => pane.addTab(profileId, true)
        onClosed: pane.focusTerminal()
    }

    QQC2.Popup {
        id: closeConfirm

        property int index: -1
        property string processName

        parent: QQC2.Overlay.overlay
        anchors.centerIn: parent
        modal: true
        padding: Kirigami.Units.largeSpacing
        onClosed: pane.focusTerminal()

        ColumnLayout {
            spacing: Kirigami.Units.largeSpacing

            PlasmaComponents.Label {
                text: closeConfirm.processName.length > 0 ? i18n("“%1” is still running in this tab. Close it anyway?", closeConfirm.processName) : i18n("A process is still running in this tab. Close it anyway?")
                wrapMode: Text.Wrap
                Layout.maximumWidth: Kirigami.Units.gridUnit * 20
            }

            RowLayout {
                Layout.alignment: Qt.AlignRight

                PlasmaComponents.Button {
                    text: i18n("Keep open")
                    onClicked: closeConfirm.close()
                }
                PlasmaComponents.Button {
                    text: i18n("Close tab")
                    icon.name: "tab-close"
                    onClicked: {
                        pane.closeTab(closeConfirm.index);
                        closeConfirm.close();
                    }
                }
            }
        }
    }

    // ------------------------------------------------------------------
    // context menu

    PlasmaComponents.Menu {
        id: contextMenu

        onClosed: pane.focusTerminal()

        PlasmaComponents.MenuItem {
            text: i18n("Copy")
            icon.name: "edit-copy"
            enabled: pane.terminal !== null && pane.terminal.hasSelection
            onTriggered: pane.terminal.copy()
        }

        PlasmaComponents.MenuItem {
            text: i18n("Paste")
            icon.name: "edit-paste"
            enabled: pane.terminal !== null && !cfg.readOnly
            onTriggered: pane.terminal.paste()
        }

        PlasmaComponents.MenuSeparator {}

        PlasmaComponents.MenuItem {
            text: i18n("Clear Scrollback and Reset")
            icon.name: "edit-clear-history"
            enabled: pane.session !== null
            onTriggered: pane.session.clearAll()
        }

        PlasmaComponents.MenuItem {
            text: i18n("Restart Tab")
            icon.name: "view-refresh"
            onTriggered: pane.currentTab.restartSession()
        }

        PlasmaComponents.MenuItem {
            text: i18n("Open in Konsole")
            icon.name: "window"
            onTriggered: pane.openInKonsole()
        }

        PlasmaComponents.MenuSeparator {}

        PlasmaComponents.MenuItem {
            text: i18n("Configure Terminal…")
            icon.name: "configure"
            onTriggered: Plasmoid.internalAction("configure").trigger()
        }
    }

    // ------------------------------------------------------------------
    // actions offered in Plasma's own widget menu

    // That menu leaves keyboard focus on the desktop when it closes.
    Connections {
        target: Plasmoid
        function onContextualActionsAboutToShow() {
            Qt.callLater(pane.focusTerminal);
        }
    }

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18n("New Tab")
            icon.name: "tab-new"
            onTriggered: pane.addDefaultTab()
        },
        PlasmaCore.Action {
            text: i18n("Close Tab")
            icon.name: "tab-close"
            onTriggered: pane.requestClose(pane.tabIndex)
        },
        PlasmaCore.Action {
            text: i18n("Copy")
            icon.name: "edit-copy"
            enabled: pane.terminal !== null && pane.terminal.hasSelection
            onTriggered: pane.terminal.copy()
        },
        PlasmaCore.Action {
            text: i18n("Paste")
            icon.name: "edit-paste"
            enabled: pane.terminal !== null && !cfg.readOnly
            onTriggered: pane.terminal.paste()
        },
        PlasmaCore.Action {
            text: i18n("Clear Scrollback and Reset")
            icon.name: "edit-clear-history"
            enabled: pane.session !== null
            onTriggered: pane.session.clearAll()
        },
        PlasmaCore.Action {
            text: i18n("Open in Konsole")
            icon.name: "window"
            onTriggered: pane.openInKonsole()
        }
    ]
}
