# ADR 0001: Shell module

Status: accepted, step 1 in progress

## Context

The terminal widget is a popup frame (pin, sizing, tabs, splits, profiles,
settings) around a terminal. A notes widget (text editor and Markdown viewer)
needs the same frame with a different content item. More widgets may follow.

A Plasma applet package is a closed folder, so two applets cannot share loose
QML files. Shared code has to be a compiled QML module on Qt's import path.
The terminal already works this way.

What is generic today:
- `TabStrip`, `SplitTree.js`: data comes in through properties and signals.
  No terminal types.
- The `PlasmoidItem` frame in `main.qml`: popup, pin, sizing, background,
  compact icon, engine-missing message.
- Shell, behavior and appearance config pages (partly).

What is terminal-specific:
- `TerminalInfo`: fonts and color schemes, but also Konsole profiles and
  Konsole shortcuts (`konsolerc`). Profiles are Konsole's `.profile` files.
- `ProfileMenu`, `ProfileHint`, `ProfileEditor`, `ProfileManager`: they speak
  Konsole profiles.
- `TabScrollBar`: follows the terminal's scrollback and reads the applet's
  configuration.
- `TerminalPane`, `TerminalTab`, `TerminalCell`, `TerminalView`,
  `TerminalSession`, `lib/`.

## Decision

1. New QML module `io.github.cir0cuit.plasmaterminal.shell`, in `shell/`,
   next to `src/` (terminal) and `lib/` (vendored core). Same repo, one
   install script. It depends on neither terminal nor notes code.
2. The shell owns: the `PopupShell` frame, tab strip, split tree, a generic
   tab and split container that takes a cell component from the renderer,
   engine status, version check, shared config pages, and a small INI
   read/write helper.
3. A renderer supplies: a cell component, a profile source, and a profile
   editor form. The shell never reads Konsole files.
4. Profiles are a map `{id, name, icon, values}` behind a profile-source
   interface (list, get, save, create, delete). The terminal's source keeps
   reading and writing Konsole profiles. The notes source stores its own INI
   files under `~/.local/share/`.
5. `TerminalInfo` stays in the terminal module, and its profile and shortcut
   methods stay with it. The shell asks a profile source, not `TerminalInfo`.
6. The terminal module keeps its URI. Installed widgets keep working. The
   shell is a new module that the terminal imports.

7. Each applet's `main.qml` keeps the `PlasmoidItem` root and the `Loader`
   that explains a missing module. If the frame lived in the module, a
   missing module could not be explained. The sizing, pin and background
   logic moves into a `PopupShell` item that the `Loader` loads. The check
   for a missing module matches every `io.github.cir0cuit.plasmaterminal.*`
   URI, not only `core`.

## Order

1. Add `shell/` with the module and move `TabStrip`. The terminal imports
   it. `SplitTree.js` moves with the tab container (step 3). `EngineStatus`
   waits until the version check is generic.
2. Add the profile-source interface. Wrap Konsole profiles in it.
3. Move the tab and split container and `PopupShell`. `main.qml` shrinks.
4. Add the notes widget.

Each step builds, installs and runs the terminal unchanged.

## Consequences

- The installed engine and widget versions must match across two modules.
  `update.sh` and the version check cover both.
- Plasma caches imports: a restart is needed after install, as now.
- Each widget still has its own `main.xml`. The common keys are repeated.
- The shell's public QML types become long-lived API. Keep them few.

## Rejected

- One module for everything: the shell would depend on the terminal core.
- A separate repo now: the API is not settled until a second widget uses it.
- Moving Konsole profile code into the shell: it is Konsole-specific, and
  notes would need to bend around it.
