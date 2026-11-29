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
import io.github.cir0cuit.plasmaterminal.shell as Shell

import "text.js" as Str

Item {
    id: pane

    readonly property var cfg: Plasmoid.configuration

    property int tabIndex: 0
    property bool managingProfiles: false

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

    // Saved tabs waiting to be opened, and which one a new tab takes.
    property var restoreStates: []

    function addTab(profileId, startNow, restoreIndex) {
        tabModel.append({
            profileId: profileId,
            startNow: startNow,
            // A tab that comes back from the saved state was pinned.
            pinned: restoreIndex !== undefined && restoreIndex >= 0,
            restoreIndex: restoreIndex === undefined ? -1 : restoreIndex,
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
        const wasPinned = tabModel.get(index).pinned;
        tabModel.remove(index);
        if (tabModel.count === 0) {
            addDefaultTab();
        } else if (index < tabIndex || tabIndex >= tabModel.count) {
            tabIndex = Math.max(0, Math.min(tabIndex - 1, tabModel.count - 1));
        }
        if (wasPinned) {
            Qt.callLater(savePinned);
        }
        Qt.callLater(focusTerminal);
    }

    // A tab that still runs something is not closed without asking.
    function requestClose(index) {
        const t = repeater.itemAt(index);
        const running = t ? t.activeProcessName() : "";
        if (running.length > 0) {
            closeConfirm.index = index;
            closeConfirm.processName = running;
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

    function togglePinned(index) {
        tabModel.setProperty(index, "pinned", !tabModel.get(index).pinned);
        savePinned();
    }

    // The pinned tabs come back, with their layout, profiles and folders.
    function restoreTabs() {
        let saved = null;
        try {
            saved = JSON.parse(cfg.pinnedTabs);
        } catch (error) {
            saved = null;
        }
        if (!saved || !saved.tabs || saved.tabs.length === 0) {
            return false;
        }
        restoreStates = saved.tabs;
        for (let i = 0; i < saved.tabs.length; i++) {
            addTab("", true, i);
        }
        tabIndex = Math.max(0, Math.min(saved.current || 0, tabModel.count - 1));
        return true;
    }

    Component.onCompleted: {
        if (!restoreTabs()) {
            addTab(PT.TerminalInfo.defaultProfileId(), cfg.autoStart);
        }
    }

    // The pinned tabs are written down when the widget goes away, and when a
    // tab is pinned, unpinned or closed. A terminal's folder changes without
    // any signal, so it is read here, at the end.
    function savePinned() {
        const tabs = [];
        let current = 0;
        for (let i = 0; i < repeater.count; i++) {
            const t = repeater.itemAt(i);
            if (!t) {
                // Tabs are being created or removed; what is saved stays.
                return;
            }
            if (!tabModel.get(i).pinned) {
                continue;
            }
            if (i === pane.tabIndex) {
                current = tabs.length;
            }
            tabs.push(t.serialize());
        }
        const text = tabs.length > 0 ? JSON.stringify({
            current: current,
            tabs: tabs
        }) : "";
        if (text !== cfg.pinnedTabs) {
            cfg.pinnedTabs = text;
        }
    }

    Component.onDestruction: savePinned()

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

            contentItem: RowLayout {
                spacing: Kirigami.Units.smallSpacing

                Shell.TabStrip {
                    Layout.fillWidth: true
                    tabs: tabModel
                    current: pane.tabIndex
                    onSelected: index => {
                        pane.tabIndex = index;
                        pane.focusTerminal();
                    }
                    onCloseRequested: index => pane.requestClose(index)
                    onRenameRequested: index => pane.askRename(index)
                    onTabMenuRequested: (index, anchor) => {
                        tabMenu.index = index;
                        tabMenu.parent = anchor;
                        tabMenu.popup(0, anchor.height);
                    }
                    onNewTabRequested: anchor => {
                        profileMenu.parent = anchor;
                        profileMenu.popup(0, anchor.height);
                    }
                }

                // Only a popup can close on its own; on the desktop there is nothing to pin.
                PlasmaComponents.ToolButton {
                    visible: Plasmoid.formFactor !== PlasmaCore.Types.Planar
                    icon.name: "window-pin"
                    display: PlasmaComponents.AbstractButton.IconOnly
                    text: i18n("Keep open")
                    checkable: true
                    checked: cfg.keepOpen
                    onToggled: {
                        cfg.keepOpen = checked;
                        pane.focusTerminal();
                    }
                    PlasmaComponents.ToolTip.text: text
                    PlasmaComponents.ToolTip.visible: hovered
                    PlasmaComponents.ToolTip.delay: Kirigami.Units.toolTipDelay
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

                    profileId: model.profileId
                    startNow: model.startNow
                    initialState: model.restoreIndex >= 0 ? pane.restoreStates[model.restoreIndex] : null

                    onTitleChanged: tabModel.setProperty(index, "title", title)
                    onIconNameChanged: tabModel.setProperty(index, "iconName", iconName)
                    Component.onCompleted: {
                        tabModel.setProperty(index, "title", title);
                        tabModel.setProperty(index, "iconName", iconName);
                    }

                    onNewTabRequested: profileId => pane.addTab(profileId, true)
                    onNewWindowRequested: pane.openInKonsole()
                    onTabStepRequested: delta => {
                        pane.tabIndex = (pane.tabIndex + delta + tabModel.count) % tabModel.count;
                        pane.focusTerminal();
                    }
                    onBell: title => pane.notifyBell(title)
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

    // The profile manager over the terminals, until it is closed.
    Rectangle {
        anchors.fill: parent
        visible: pane.managingProfiles
        color: Kirigami.Theme.backgroundColor
        z: 10

        // Clicks must not reach the terminals underneath.
        MouseArea {
            anchors.fill: parent
        }

        PT.ProfileManager {
            anchors.fill: parent
            onClosed: {
                pane.managingProfiles = false;
                pane.focusTerminal();
            }
        }
    }

    ProfileMenu {
        id: profileMenu
        onChosen: profileId => pane.addTab(profileId, true)
        onClosed: pane.focusTerminal()
    }

    function askRename(index) {
        const t = repeater.itemAt(index);
        if (!t) {
            return;
        }
        tabIndex = index;
        renamePopup.index = index;
        renameField.text = t.title;
        renamePopup.open();
        renameField.selectAll();
        renameField.forceActiveFocus();
    }

    PlasmaComponents.Menu {
        id: tabMenu

        property int index: -1

        PlasmaComponents.MenuItem {
            text: i18n("Rename Tab…")
            icon.name: "edit-rename"
            onTriggered: pane.askRename(tabMenu.index)
        }

        PlasmaComponents.MenuItem {
            readonly property bool pinned: tabMenu.index >= 0 && tabMenu.index < tabModel.count && tabModel.get(tabMenu.index).pinned
            text: pinned ? i18n("Unpin Tab") : i18n("Pin Tab")
            icon.name: pinned ? "window-unpin" : "pin"
            onTriggered: pane.togglePinned(tabMenu.index)
        }

        PlasmaComponents.MenuItem {
            text: i18n("Close Tab")
            icon.name: "tab-close"
            onTriggered: pane.requestClose(tabMenu.index)
        }
    }

    // An empty name gives the tab back its own title.
    QQC2.Popup {
        id: renamePopup

        property int index: -1

        parent: QQC2.Overlay.overlay
        anchors.centerIn: parent
        modal: true
        padding: Kirigami.Units.largeSpacing
        onClosed: pane.focusTerminal()

        PlasmaComponents.TextField {
            id: renameField
            implicitWidth: Kirigami.Units.gridUnit * 16
            placeholderText: i18n("Tab name")
            onAccepted: {
                const t = repeater.itemAt(renamePopup.index);
                if (t) {
                    t.customTitle = text.trim();
                }
                renamePopup.close();
            }
        }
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
            text: i18n("Split Left/Right")
            icon.name: "view-split-left-right"
            onTriggered: pane.currentTab.splitFocused("h")
        }

        PlasmaComponents.MenuItem {
            text: i18n("Split Top/Bottom")
            icon.name: "view-split-top-bottom"
            onTriggered: pane.currentTab.splitFocused("v")
        }

        PlasmaComponents.MenuItem {
            text: i18n("Close Terminal")
            icon.name: "view-close"
            enabled: pane.currentTab !== null && pane.currentTab.cellCount > 1
            onTriggered: pane.currentTab.closeFocused()
        }

        PlasmaComponents.MenuSeparator {}

        PlasmaComponents.MenuItem {
            text: i18n("Clear Scrollback and Reset")
            icon.name: "edit-clear-history"
            enabled: pane.session !== null
            onTriggered: pane.session.clearAll()
        }

        PlasmaComponents.MenuItem {
            text: i18n("Restart Terminal")
            icon.name: "view-refresh"
            onTriggered: pane.currentTab.restartSession()
        }

        PlasmaComponents.MenuItem {
            text: i18n("Open in Konsole")
            icon.name: "window"
            onTriggered: pane.openInKonsole()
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
            text: i18n("Split Left/Right")
            icon.name: "view-split-left-right"
            onTriggered: pane.currentTab.splitFocused("h")
        },
        PlasmaCore.Action {
            text: i18n("Split Top/Bottom")
            icon.name: "view-split-top-bottom"
            onTriggered: pane.currentTab.splitFocused("v")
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
            text: i18n("Edit Profiles…")
            icon.name: "configure"
            onTriggered: pane.managingProfiles = true
        },
        PlasmaCore.Action {
            text: i18n("Open in Konsole")
            icon.name: "window"
            onTriggered: pane.openInKonsole()
        }
    ]
}
