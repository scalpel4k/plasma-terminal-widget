// SPDX-License-Identifier: GPL-2.0-or-later
//
// Writing Konsole profiles: the editor in the widgets saves through this, into
// the same files Konsole reads.

#include "terminalinfo.h"

#include "profilepaths.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QFont>
#include <QRegularExpression>

namespace
{
// Konsole's cursor shapes are block, I-beam, underline; the widget's are
// block, underline, I-beam. The swap is its own inverse.
int cursorShapeFor(int shape)
{
    return shape == 1 ? 2 : shape == 2 ? 1 : 0;
}
} // namespace

bool TerminalInfo::saveProfile(const QString &id, const QVariantMap &values) const
{
    const QString path = ProfilePaths::ensureUserCopy(id);
    if (path.isEmpty()) {
        return false;
    }

    bool ok = true;
    auto write = [&](const QString &section, const QString &key, const QString &value) {
        ok = ProfilePaths::setValue(path, section, key, value) && ok;
    };
    auto has = [&](const char *name) {
        return values.contains(QLatin1String(name));
    };

    if (has("name")) {
        write(QStringLiteral("General"), QStringLiteral("Name"), values.value(QStringLiteral("name")).toString());
    }
    if (has("icon")) {
        write(QStringLiteral("General"), QStringLiteral("Icon"), values.value(QStringLiteral("icon")).toString());
    }
    if (has("command")) {
        write(QStringLiteral("General"), QStringLiteral("Command"), values.value(QStringLiteral("command")).toString());
    }
    if (has("directory")) {
        write(QStringLiteral("General"), QStringLiteral("Directory"), values.value(QStringLiteral("directory")).toString());
    }
    if (has("environment")) {
        write(QStringLiteral("General"), QStringLiteral("Environment"), values.value(QStringLiteral("environment")).toStringList().join(QLatin1Char(',')));
    }
    if (has("colorScheme")) {
        write(QStringLiteral("Appearance"), QStringLiteral("ColorScheme"), values.value(QStringLiteral("colorScheme")).toString());
    }
    if (has("lineSpacing")) {
        write(QStringLiteral("Appearance"), QStringLiteral("LineSpacing"), QString::number(values.value(QStringLiteral("lineSpacing")).toInt()));
    }
    if (has("cursorShape")) {
        write(QStringLiteral("Cursor Options"), QStringLiteral("CursorShape"), QString::number(cursorShapeFor(values.value(QStringLiteral("cursorShape")).toInt())));
    }

    if (has("fontFamily")) {
        const QString family = values.value(QStringLiteral("fontFamily")).toString();
        QFont font(family, qMax(1, values.value(QStringLiteral("fontSize"), 10).toInt()));
        const QString style = values.value(QStringLiteral("fontStyle")).toString();
        const QVariantMap styleInfo = style.isEmpty() ? QVariantMap() : fontStyleInfo(family, style);
        if (!styleInfo.isEmpty()) {
            font.setWeight(QFont::Weight(styleInfo.value(QStringLiteral("weight")).toInt()));
            font.setItalic(styleInfo.value(QStringLiteral("italic")).toBool());
            font.setStyleName(style);
        }
        write(QStringLiteral("Appearance"), QStringLiteral("Font"), font.toString());
    }

    if (has("scrollbackLines")) {
        const int lines = values.value(QStringLiteral("scrollbackLines")).toInt();
        // HistoryMode: 0 none, 1 a fixed number of lines, 2 unlimited.
        write(QStringLiteral("Scrolling"), QStringLiteral("HistoryMode"), lines == 0 ? QStringLiteral("0") : lines < 0 ? QStringLiteral("2") : QStringLiteral("1"));
        if (lines > 0) {
            write(QStringLiteral("Scrolling"), QStringLiteral("HistorySize"), QString::number(lines));
        }
    }
    return ok;
}

QString TerminalInfo::createProfile(const QString &name, const QString &baseId) const
{
    QString stem = name.trimmed();
    stem.replace(QRegularExpression(QStringLiteral("[/\\\\:*?\"<>|]")), QStringLiteral("_"));
    if (stem.isEmpty()) {
        stem = QStringLiteral("Profile");
    }

    QString id = stem + QStringLiteral(".profile");
    for (int n = 2; !ProfilePaths::find(id).isEmpty(); ++n) {
        id = stem + QLatin1Char(' ') + QString::number(n) + QStringLiteral(".profile");
    }

    const QString target = ProfilePaths::userDir() + QLatin1Char('/') + id;
    QDir().mkpath(ProfilePaths::userDir());
    const QString base = ProfilePaths::find(baseId);
    if (!base.isEmpty()) {
        if (!QFile::copy(base, target)) {
            return {};
        }
    } else if (!ProfilePaths::setValue(target, QStringLiteral("General"), QStringLiteral("Parent"), QStringLiteral("FALLBACK/"))) {
        return {};
    }
    return ProfilePaths::setValue(target, QStringLiteral("General"), QStringLiteral("Name"), name.trimmed().isEmpty() ? stem : name.trimmed()) ? id : QString();
}

bool TerminalInfo::deleteProfile(const QString &id) const
{
    // Only the user's own copy goes, and never the profile Konsole starts with.
    const QString path = ProfilePaths::userDir() + QLatin1Char('/') + id;
    if (id != QFileInfo(id).fileName() || id == defaultProfileId() || !QFileInfo::exists(path)) {
        return false;
    }
    return QFile::remove(path);
}
