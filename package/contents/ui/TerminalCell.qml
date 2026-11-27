// SPDX-License-Identifier: GPL-2.0-or-later
//
// One terminal: a view, the session behind it, its scrollbar and the
// message shown while no process is running.
//
// A setting comes from the Konsole profile when the profile has it, and
// from the widget's own settings otherwise. The default Konsole profile is
// the last resort for the look, so an unset font still matches Konsole.

import QtQuick
import QtQuick.Layouts

import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

import io.github.cir0cuit.plasmaterminal.core as PT

import "text.js" as Str

Item {
    id: tab

    // Empty means "no profile": the widget's settings alone decide.
    property string profileId
    // False for the first tab while "Start on load" is off.
    property bool startNow: true
    // Where this terminal starts instead of the profile's directory, when
    // that directory still exists: the folder it was in when the tab was saved.
    property string startDirectory

    readonly property var cfg: Plasmoid.configuration
    readonly property var profile: profileId.length > 0 ? PT.TerminalInfo.profile(profileId) : ({})
    readonly property var lookProfile: PT.TerminalInfo.konsoleProfile()
    readonly property var availableSchemes: PT.TerminalInfo.colorSchemes()
    readonly property string home: PT.TerminalInfo.homeDirectory()

    // Null while the terminal is being recreated.
    readonly property var view: loader.item ? loader.item.view : null
    readonly property var session: loader.item ? loader.item.session : null
    // "program · folder": what runs here and where.
    readonly property string title: (processName.length > 0 ? processName : profileName) + (dirName.length > 0 ? " · " + dirName : "")
    readonly property bool focused: view !== null && view.activeFocus
    readonly property string profileName: profile.name !== undefined ? profile.name : i18n("Terminal")
    readonly property string iconName: profile.icon !== undefined ? profile.icon : "utilities-terminal"

    property string processName
    property string dirName
    property string fullDir
    // The folder the terminal is in now, as the system reports it.
    property string workingDir
    property bool sessionEnded: false
    // start() is synchronous: a program that cannot be started never emits
    // started() or finished(), so the result is checked right after it.
    property bool startFailed: false
    property string startError
    property bool startRequested: false
    property int zoomDelta: 0

    signal bell
    signal contextMenuRequested(real x, real y)
    signal newTabRequested
    signal newWindowRequested
    signal tabStepRequested(int delta)
    // The process ended after running for @p lived milliseconds. What follows
    // (close the tab, start again, keep the screen) is the pane's call.
    signal ended(real lived)

    // ------------------------------------------------------------------
    // what the profile, the widget and Konsole's default say

    function familyInstalled(family) {
        return PT.TerminalInfo.hasFamily(family) || Qt.fontFamilies().some(f => f === family || f.startsWith(family + " ["));
    }

    // The first of the profile, the widget and the default profile that has a
    // usable family; the style belongs to whichever family won.
    readonly property var fontSource: {
        if (profile.fontFamily !== undefined && familyInstalled(profile.fontFamily)) {
            return profile;
        }
        if (cfg.fontFamily.length > 0 && familyInstalled(cfg.fontFamily)) {
            return {
                fontFamily: cfg.fontFamily,
                fontStyle: cfg.fontStyle || ""
            };
        }
        if (lookProfile.fontFamily !== undefined && familyInstalled(lookProfile.fontFamily)) {
            return lookProfile;
        }
        return {
            fontFamily: "Monospace"
        };
    }
    readonly property string fontFamily: fontSource.fontFamily

    readonly property var fontStyleInfo: {
        if (fontSource.fontWeight !== undefined) {
            return {
                weight: fontSource.fontWeight,
                italic: fontSource.fontItalic === true
            };
        }
        if (fontSource.fontStyle !== undefined && fontSource.fontStyle.length > 0) {
            return PT.TerminalInfo.fontStyleInfo(fontFamily, fontSource.fontStyle);
        }
        return {};
    }

    readonly property string colorScheme: {
        const candidates = [profile.colorScheme, cfg.colorScheme, lookProfile.colorScheme];
        for (let i = 0; i < candidates.length; i++) {
            if (candidates[i] !== undefined && candidates[i].length > 0 && availableSchemes.indexOf(candidates[i]) >= 0) {
                return candidates[i];
            }
        }
        return "BreezeModified";
    }

    readonly property int baseFontSize: {
        if (profile.fontSize !== undefined) {
            return profile.fontSize;
        }
        if (cfg.fontSize > 0) {
            return cfg.fontSize;
        }
        return lookProfile.fontSize !== undefined ? lookProfile.fontSize : 10;
    }

    function pick(name, fallbackValue) {
        return profile[name] !== undefined ? profile[name] : fallbackValue;
    }

    // A profile's command is one string: the program, then its arguments.
    readonly property var commandWords: profile.command !== undefined && profile.command.length > 0 ? Str.parseArguments(profile.command) : []
    readonly property bool hasCommand: commandWords.length > 0

    // ------------------------------------------------------------------
    // lifecycle

    function restartSession() {
        tab.startRequested = true;
        tab.sessionEnded = false;
        tab.startFailed = false;
        loader.active = false;
        loader.active = true;
    }

    function focusTerminal() {
        if (view) {
            view.forceActiveFocus();
        }
    }

    function updateTitle() {
        if (!session) {
            return;
        }
        const dir = session.workingDirectory();
        tab.workingDir = dir;
        tab.processName = session.foregroundProcess();
        tab.fullDir = Str.shortPath(dir, home);
        tab.dirName = dir === home ? "~" : dir === "/" ? "/" : dir.substring(dir.lastIndexOf("/") + 1);
    }

    Timer {
        interval: 2000
        repeat: true
        running: tab.session !== null && tab.session.running
        triggeredOnStart: true
        onTriggered: tab.updateTitle()
    }

    // A session that ends must not tear its own item down from inside its
    // finished() handler, so what follows is deferred by one event loop pass.
    property real lastLived: 0

    Timer {
        id: endedTimer
        interval: 60
        onTriggered: tab.ended(tab.lastLived)
    }

    // ------------------------------------------------------------------
    // layout

    property bool scrollBarActive: false

    Timer {
        id: scrollBarFade
        interval: 1500
        onTriggered: tab.scrollBarActive = false
    }

    function flashScrollBar() {
        tab.scrollBarActive = true;
        scrollBarFade.restart();
    }

    // Focus follows the pointer. A handler, not a MouseArea, so the terminal
    // underneath still gets every click and wheel event.
    HoverHandler {
        onHoveredChanged: {
            if (!hovered || !cfg.focusOnHover) {
                return;
            }
            tab.focusTerminal();
            // The window itself may not be the active one: a widget on the desktop.
            if (tab.Window.window && !tab.Window.window.active) {
                tab.Window.window.requestActivate();
            }
        }
    }

    MouseArea {
        id: hover
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        hoverEnabled: true
        z: -1
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        Loader {
            id: loader
            Layout.fillWidth: true
            Layout.fillHeight: true
            sourceComponent: terminalComponent
        }

        Item {
            id: scrollGutter
            Layout.fillHeight: true
            Layout.preferredWidth: cfg.showScrollBar ? scrollBar.implicitWidth : 0
            visible: cfg.showScrollBar
        }
    }

    TabScrollBar {
        id: scrollBar
        parent: scrollGutter
        owner: tab
        anchors {
            right: parent.right
            top: parent.top
            bottom: parent.bottom
        }
        hovering: hover.containsMouse
    }

    // The message has the Plasma theme's text colour, so it needs that theme's background.
    Rectangle {
        anchors.fill: placeholder
        anchors.margins: -Kirigami.Units.largeSpacing
        radius: Kirigami.Units.cornerRadius !== undefined ? Kirigami.Units.cornerRadius : Kirigami.Units.smallSpacing
        color: Kirigami.Theme.backgroundColor
        visible: placeholder.visible
    }

    Loader {
        id: placeholder
        anchors.centerIn: parent
        width: Math.min(parent.width - Kirigami.Units.gridUnit * 2, Kirigami.Units.gridUnit * 20)
        active: tab.sessionEnded || tab.startFailed || (tab.session !== null && tab.session.startedAt === 0)
        visible: active
        sourceComponent: PlasmaExtras.PlaceholderMessage {
            iconName: tab.iconName
            text: {
                if (tab.startFailed) {
                    return tab.startError;
                }
                return tab.sessionEnded ? i18n("The process exited") : i18n("Terminal is not running");
            }
            helpfulAction: Kirigami.Action {
                icon.name: "system-run"
                text: tab.sessionEnded ? i18n("Start again") : i18n("Start")
                onTriggered: tab.restartSession()
            }
        }
    }

    // ------------------------------------------------------------------
    // terminal

    Component {
        id: terminalComponent

        Item {
            property alias view: view
            property alias session: shellSession

            PT.TerminalView {
                id: view
                anchors.fill: parent
                focus: true

                font.family: tab.fontFamily
                font.pointSize: Math.max(4, Math.min(96, tab.baseFontSize + tab.zoomDelta))
                font.weight: tab.fontStyleInfo.weight !== undefined ? tab.fontStyleInfo.weight : Font.Normal
                font.italic: tab.fontStyleInfo.italic === true
                lineSpacing: tab.pick("lineSpacing", cfg.lineSpacing)
                colorScheme: tab.colorScheme
                backgroundOpacity: cfg.terminalOpacity
                padding: cfg.padding
                cursorShape: tab.pick("cursorShape", cfg.cursorShape)
                blinkingCursor: cfg.blinkingCursor
                fullCursorHeight: cfg.fullCursorHeight
                enableBold: tab.pick("boldIntense", cfg.boldIntense)
                antialiasText: tab.pick("antialias", cfg.antialiasText)
                bellMode: cfg.bellMode
                wordCharacters: tab.pick("wordCharacters", cfg.wordCharacters)
                middleClickPaste: cfg.middleClickPaste
                copyOnSelect: cfg.copyOnSelect
                builtInShortcuts: cfg.builtInShortcuts
                wheelZoom: cfg.wheelZoom
                wheelMode: cfg.wheelMode
                focusOnClick: cfg.focusOnClick
                readOnly: cfg.readOnly

                session: PT.TerminalSession {
                    id: shellSession

                    shellProgram: tab.hasCommand ? tab.commandWords[0] : (cfg.shellProgram.length > 0 ? cfg.shellProgram : PT.TerminalInfo.defaultShell())
                    shellProgramArgs: tab.hasCommand ? tab.commandWords.slice(1) : Str.parseArguments(cfg.shellArgs)
                    initialWorkingDirectory: PT.TerminalInfo.directoryExists(tab.startDirectory) ? tab.startDirectory : Str.expandPath(tab.pick("directory", cfg.workingDirectory), tab.home)
                    environment: tab.profile.environment !== undefined ? tab.profile.environment : Str.parseEnvironment(cfg.environmentVars)
                    scrollbackLines: tab.pick("scrollbackLines", cfg.unlimitedScrollback ? -1 : cfg.scrollbackLines)
                    flowControl: cfg.flowControl

                    property double startedAt: 0
                    onStarted: startedAt = Date.now()
                    onFinished: {
                        tab.lastLived = Date.now() - startedAt;
                        tab.sessionEnded = cfg.exitAction !== 2;
                        endedTimer.restart();
                    }
                }

                // Konsole's own keys, the user's changes included: new tab
                // with this terminal's profile, new window, next and
                // previous tab.
                Keys.onPressed: event => {
                    if (!cfg.builtInShortcuts) {
                        return;
                    }
                    const info = PT.TerminalInfo;
                    if (info.shortcutMatches("new-tab", event.key, event.modifiers)) {
                        tab.newTabRequested();
                    } else if (info.shortcutMatches("new-window", event.key, event.modifiers)) {
                        tab.newWindowRequested();
                    } else if (info.shortcutMatches("next-tab", event.key, event.modifiers)) {
                        tab.tabStepRequested(1);
                    } else if (info.shortcutMatches("previous-tab", event.key, event.modifiers)) {
                        tab.tabStepRequested(-1);
                    } else {
                        return;
                    }
                    event.accepted = true;
                }

                onNotifyBell: tab.bell()
                onZoomRequested: delta => tab.zoomDelta += delta
                onZoomResetRequested: tab.zoomDelta = 0
                onTextDropped: text => {
                    shellSession.sendText(text);
                    view.forceActiveFocus();
                }
                onContextMenuRequested: position => {
                    const scene = view.mapToItem(null, position.x, position.y);
                    tab.contextMenuRequested(scene.x, scene.y);
                }

                Component.onCompleted: {
                    if (tab.startNow || tab.startRequested) {
                        shellSession.start();
                        tab.startFailed = !shellSession.running;
                        if (tab.startFailed) {
                            tab.startError = i18n("Could not start %1 in %2", shellSession.shellProgram, shellSession.initialWorkingDirectory);
                        } else if (!tab.hasCommand && cfg.startupCommand.length > 0) {
                            startupTimer.start();
                        }
                    }
                    view.forceActiveFocus();
                    scrollBar.syncFromTerminal();
                }

                Timer {
                    id: startupTimer
                    interval: 250
                    onTriggered: shellSession.sendText(cfg.startupCommand + "\n")
                }
            }
        }
    }
}
