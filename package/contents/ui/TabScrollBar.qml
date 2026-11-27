// SPDX-License-Identifier: GPL-2.0-or-later
//
// The scrollbar of one tab. It follows the terminal's scrollback and, while
// "auto-hide" is on, shows only when the pointer is over the tab or the view
// has just scrolled.

import QtQuick

import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

PlasmaComponents.ScrollBar {
    id: bar

    required property var owner
    property bool hovering: false
    property bool syncing: false

    readonly property var terminal: owner.view
    readonly property var cfg: Plasmoid.configuration

    // Computed on demand rather than bound: this is read from the same signal
    // handler that updates it, and binding evaluation order against that
    // handler is not guaranteed.
    function totalLines() {
        return terminal ? terminal.lines + terminal.scrollbarMaximum : 0;
    }

    function syncFromTerminal() {
        const total = totalLines();
        if (!terminal || total <= 0) {
            return;
        }
        if (cfg.scrollBarAutoHide && Math.abs(position * total - terminal.scrollbarCurrentValue) > 0.5) {
            owner.flashScrollBar();
        }
        syncing = true;
        size = Math.min(1, terminal.lines / total);
        position = Math.max(0, Math.min(1 - size, terminal.scrollbarCurrentValue / total));
        syncing = false;
    }

    orientation: Qt.Vertical
    interactive: true
    visible: cfg.showScrollBar && terminal !== null && terminal.scrollbarMaximum > 0
    opacity: !cfg.scrollBarAutoHide || hovering || owner.scrollBarActive || pressed || hovered ? 1 : 0

    Behavior on opacity {
        NumberAnimation {
            duration: Kirigami.Units.shortDuration
        }
    }

    onPositionChanged: {
        const total = totalLines();
        if (syncing || !terminal || total <= 0) {
            return;
        }
        const line = Math.round(position * total);
        if (line !== terminal.scrollbarCurrentValue) {
            terminal.scrollToLine(line);
        }
    }

    Connections {
        target: bar.terminal
        function onScrollbarParamsChanged() {
            bar.syncFromTerminal();
        }
        function onChangedContentSizeSignal(height, width) {
            bar.syncFromTerminal();
        }
    }
}
