// SPDX-License-Identifier: GPL-2.0-or-later
//
// One tab: one or more terminals side by side or stacked, split at will.
//
// The terminals are TerminalCells that live in one flat list for as long as
// they exist, and the layout is a tree of splits that only says where each
// one goes. Splitting or closing a terminal therefore moves the others but
// never recreates their sessions. See SplitTree.js for the tree.

import QtQuick

import org.kde.kirigami as Kirigami

import "SplitTree.js" as Tree

Item {
    id: tab

    // The profile of the tab's first terminal; empty means "the widget's settings".
    property string profileId
    property bool startNow: true
    // A name the user gave the tab; it replaces the focused terminal's title.
    property string customTitle
    // What serialize() returned earlier, to bring a saved tab back; null for a new one.
    property var initialState: null

    property var tree: ({
            cell: 0
        })
    property int revision: 0
    property int focusedCell: 0
    property int nextCellId: 1

    readonly property real dividerSize: Kirigami.Units.smallSpacing

    readonly property var focusedItem: {
        cells.count;
        return cellItem(focusedCell);
    }
    readonly property var view: focusedItem ? focusedItem.view : null
    readonly property var session: focusedItem ? focusedItem.session : null
    readonly property string iconName: focusedItem ? focusedItem.iconName : "utilities-terminal"
    readonly property string title: customTitle.length > 0 ? customTitle : (focusedItem ? focusedItem.title : i18n("Terminal"))
    readonly property int cellCount: cellModel.count

    signal bell(string title)
    signal contextMenuRequested(real x, real y)
    // Ctrl+N: a new tab with the profile of the focused terminal.
    signal newTabRequested(string profileId)
    signal newWindowRequested
    signal tabStepRequested(int delta)
    // The only terminal of the tab ended after @p lived milliseconds. With
    // several terminals the tab closes the one that ended by itself.
    signal ended(real lived)

    // ------------------------------------------------------------------

    function cellItem(id) {
        for (let i = 0; i < cells.count; i++) {
            const item = cells.itemAt(i);
            if (item && item.cellId === id) {
                return item;
            }
        }
        return null;
    }

    function cellRow(id) {
        for (let i = 0; i < cellModel.count; i++) {
            if (cellModel.get(i).cellId === id) {
                return i;
            }
        }
        return -1;
    }

    function focusTerminal() {
        if (focusedItem) {
            focusedItem.focusTerminal();
        }
    }

    function restartSession() {
        if (focusedItem) {
            focusedItem.restartSession();
        }
    }

    // The name of a program still running in any terminal of the tab, or "".
    function activeProcessName() {
        for (let i = 0; i < cells.count; i++) {
            const item = cells.itemAt(i);
            if (item && item.session && item.session.running && item.session.hasActiveProcess) {
                return item.session.foregroundProcess();
            }
        }
        return "";
    }

    // Everything needed to open this tab again: the layout, which profile and
    // folder each terminal had, and the tab's own name.
    function serialize() {
        const list = [];
        for (let i = 0; i < cellModel.count; i++) {
            const row = cellModel.get(i);
            const item = cellItem(row.cellId);
            list.push({
                cellId: row.cellId,
                profileId: row.profileId,
                dir: item && item.workingDir.length > 0 ? item.workingDir : row.dir
            });
        }
        return {
            customTitle: customTitle,
            tree: tree,
            focusedCell: focusedCell,
            nextCellId: nextCellId,
            cells: list
        };
    }

    // "h": the new terminal goes beside the focused one; "v": below it.
    function splitFocused(direction) {
        const row = cellRow(focusedCell);
        if (row < 0) {
            return;
        }
        const id = nextCellId++;
        const profile = cellModel.get(row).profileId;
        const dir = focusedItem ? focusedItem.workingDir : "";
        // The layout first: a terminal that starts without a size starts its
        // process with a zero-width screen.
        tree = Tree.split(tree, focusedCell, direction, id);
        cellModel.append({
            cellId: id,
            profileId: profile,
            startNow: true,
            dir: dir
        });
        focusedCell = id;
        Qt.callLater(focusTerminal);
    }

    function closeCell(id) {
        const row = cellRow(id);
        if (row < 0 || cellModel.count <= 1) {
            return;
        }
        tree = Tree.remove(tree, id);
        cellModel.remove(row);
        if (focusedCell === id) {
            focusedCell = Tree.firstCell(tree);
        }
        Qt.callLater(focusTerminal);
    }

    function closeFocused() {
        closeCell(focusedCell);
    }

    function cellEnded(id, lived) {
        // A process that exits at once leaves its output and a Start button.
        if (lived <= 3000) {
            return;
        }
        if (cellModel.count > 1) {
            closeCell(id);
        } else {
            ended(lived);
        }
    }

    // ------------------------------------------------------------------
    // layout

    readonly property var geometry: {
        revision;
        return Tree.layout(tree, width, height, dividerSize);
    }

    ListModel {
        id: cellModel
    }

    Component.onCompleted: {
        const state = tab.initialState;
        if (state && state.cells && state.cells.length > 0 && state.tree) {
            tab.customTitle = state.customTitle || "";
            tab.nextCellId = state.nextCellId;
            tab.tree = state.tree;
            for (const c of state.cells) {
                cellModel.append({
                    cellId: c.cellId,
                    profileId: c.profileId,
                    startNow: true,
                    dir: c.dir || ""
                });
            }
            tab.focusedCell = cellRow(state.focusedCell) >= 0 ? state.focusedCell : state.cells[0].cellId;
        } else {
            cellModel.append({
                cellId: 0,
                profileId: tab.profileId,
                startNow: tab.startNow,
                dir: ""
            });
        }
    }

    Repeater {
        id: cells
        model: cellModel

        delegate: TerminalCell {
            id: cell

            // TerminalCell has the profile and start properties already.
            property int cellId: model.cellId
            profileId: model.profileId
            startNow: model.startNow
            startDirectory: model.dir

            readonly property var box: tab.geometry.rects[cellId]

            x: box ? box.x : 0
            y: box ? box.y : 0
            width: box ? box.w : 0
            height: box ? box.h : 0

            onFocusedChanged: {
                if (focused) {
                    tab.focusedCell = cellId;
                }
            }
            onNewTabRequested: {
                const row = tab.cellRow(cellId);
                tab.newTabRequested(row >= 0 ? cellModel.get(row).profileId : tab.profileId);
            }
            onNewWindowRequested: tab.newWindowRequested()
            onTabStepRequested: delta => tab.tabStepRequested(delta)
            onBell: tab.bell(title)
            onEnded: lived => tab.cellEnded(cellId, lived)
            onContextMenuRequested: (x, y) => tab.contextMenuRequested(x, y)
        }
    }

    Repeater {
        // A count, not the list: the divider being dragged must survive the
        // layout changing under it.
        model: tab.geometry.dividers.length

        delegate: Rectangle {
            id: divider

            required property int index
            readonly property var spec: tab.geometry.dividers[index]

            visible: spec !== undefined
            x: spec ? spec.x : 0
            y: spec ? spec.y : 0
            width: spec ? spec.w : 0
            height: spec ? spec.h : 0
            color: handle.containsMouse || handle.pressed ? Kirigami.Theme.highlightColor : Kirigami.Theme.separatorColor

            MouseArea {
                id: handle
                // A wider grip than the visible line.
                anchors.fill: parent
                anchors.margins: -Kirigami.Units.smallSpacing
                hoverEnabled: true
                cursorShape: divider.spec && divider.spec.horizontal ? Qt.SplitHCursor : Qt.SplitVCursor
                onPositionChanged: mouse => {
                    if (!pressed || !divider.spec) {
                        return;
                    }
                    const p = mapToItem(tab, mouse.x, mouse.y);
                    const spec = divider.spec;
                    const at = spec.horizontal ? p.x : p.y;
                    Tree.setRatio(spec.node, (at - spec.start) / Math.max(1, spec.span - tab.dividerSize));
                    tab.revision++;
                }
            }
        }
    }
}
