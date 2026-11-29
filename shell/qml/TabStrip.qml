// SPDX-License-Identifier: GPL-2.0-or-later
//
// The tab buttons and the button that offers the profiles for a new tab.
// A tab closes with a middle click or from its context menu.

import QtQuick
import QtQuick.Layouts

import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

RowLayout {
    id: strip

    required property var tabs
    property int current: 0
    signal selected(int index)
    signal closeRequested(int index)
    signal renameRequested(int index)
    signal tabMenuRequested(int index, Item anchor)
    signal newTabRequested(Item anchor)

    spacing: Kirigami.Units.smallSpacing

    ListView {
        id: list
        Layout.fillWidth: true
        Layout.preferredHeight: Kirigami.Units.gridUnit * 2
        orientation: ListView.Horizontal
        clip: true
        model: strip.tabs
        spacing: Kirigami.Units.smallSpacing
        boundsBehavior: Flickable.StopAtBounds

        // Keep the selected tab in view when there are more than fit.
        onCountChanged: positionViewAtIndex(strip.current, ListView.Contain)

        delegate: RowLayout {
            id: entry

            required property int index
            required property string title
            required property string iconName
            required property bool pinned
            readonly property bool isCurrent: index === strip.current

            spacing: 0
            height: list.height

            PlasmaComponents.ToolButton {
                Layout.maximumWidth: Kirigami.Units.gridUnit * 12
                icon.name: entry.iconName
                text: entry.title
                checkable: true
                checked: entry.isCurrent
                // The check mark follows the selection, not the click.
                onClicked: strip.selected(entry.index)

                TapHandler {
                    acceptedButtons: Qt.MiddleButton
                    onTapped: strip.closeRequested(entry.index)
                }

                // The mark of a pinned tab. The selected tab is tinted with the
                // highlight colour, so the mark there takes the text colour.
                Rectangle {
                    visible: entry.pinned
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 3
                    color: entry.isCurrent ? Kirigami.Theme.textColor : Kirigami.Theme.highlightColor
                }

                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: strip.tabMenuRequested(entry.index, parent)
                }

                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onDoubleTapped: strip.renameRequested(entry.index)
                }
            }
        }
    }

    PlasmaComponents.ToolButton {
        id: plus
        icon.name: "tab-new"
        display: PlasmaComponents.AbstractButton.IconOnly
        text: i18n("New tab")
        onClicked: strip.newTabRequested(plus)
        PlasmaComponents.ToolTip.text: text
        PlasmaComponents.ToolTip.visible: hovered
        PlasmaComponents.ToolTip.delay: Kirigami.Units.toolTipDelay
    }
}
