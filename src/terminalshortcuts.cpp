// SPDX-License-Identifier: GPL-2.0-or-later
//
// Konsole's keyboard shortcuts: its defaults, with the user's own changes
// from the [Shortcuts] group of konsolerc on top.

#include "terminalinfo.h"

#include <QHash>
#include <QKeySequence>
#include <QRegularExpression>
#include <QSettings>
#include <QStandardPaths>

namespace
{
const QHash<QString, QString> &defaults()
{
    static const QHash<QString, QString> table{
        {QStringLiteral("new-tab"), QStringLiteral("Ctrl+Shift+T")},
        {QStringLiteral("new-window"), QStringLiteral("Ctrl+Shift+N")},
        {QStringLiteral("next-tab"), QStringLiteral("Shift+Right")},
        {QStringLiteral("previous-tab"), QStringLiteral("Shift+Left")},
    };
    return table;
}

constexpr Qt::KeyboardModifiers relevant = Qt::ShiftModifier | Qt::ControlModifier | Qt::AltModifier | Qt::MetaModifier;
}

QString TerminalInfo::konsoleShortcut(const QString &action) const
{
    const QString configHome = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation);
    QSettings konsolerc(configHome + QStringLiteral("/konsolerc"), QSettings::IniFormat);
    const QString key = QStringLiteral("Shortcuts/") + action;
    if (!konsolerc.contains(key)) {
        return defaults().value(action);
    }
    const QVariant value = konsolerc.value(key);
    return value.metaType().id() == QMetaType::QStringList ? value.toStringList().join(QLatin1Char(',')) : value.toString();
}

bool TerminalInfo::shortcutMatches(const QString &action, int key, int modifiers) const
{
    // A shortcut is a primary and an alternate one, split by a tab or by ";".
    static const QRegularExpression separator(QStringLiteral("\\t|\\\\t|;"));
    const QKeyCombination pressed(Qt::KeyboardModifiers(modifiers) & relevant, Qt::Key(key));
    const QStringList parts = konsoleShortcut(action).split(separator, Qt::SkipEmptyParts);
    for (const QString &part : parts) {
        if (part.compare(QLatin1String("none"), Qt::CaseInsensitive) == 0) {
            continue;
        }
        const QKeySequence sequence = QKeySequence::fromString(part.trimmed(), QKeySequence::PortableText);
        if (sequence.count() == 1 && sequence[0] == pressed) {
            return true;
        }
    }
    return false;
}
