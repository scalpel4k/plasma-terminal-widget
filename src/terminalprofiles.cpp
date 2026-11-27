// SPDX-License-Identifier: GPL-2.0-or-later
//
// Konsole profiles: reads the .profile files Konsole writes, so a tab can be
// started from the same profile the user already maintains there.

#include "terminalinfo.h"

#include <QDir>
#include <QFileInfo>
#include <QFont>
#include <QSettings>
#include <QStandardPaths>

#include <algorithm>

namespace
{
// Where Konsole keeps profiles, the user's own directory first.
QStringList profileDirs()
{
    QStringList dirs;
    const QStringList bases = QStandardPaths::standardLocations(QStandardPaths::GenericDataLocation);
    for (const QString &base : bases) {
        dirs << base + QStringLiteral("/konsole");
    }
    return dirs;
}

QString findProfile(const QString &id)
{
    // An id is a bare file name; anything with a path in it is not one.
    if (id.isEmpty() || id != QFileInfo(id).fileName()) {
        return {};
    }
    const QStringList dirs = profileDirs();
    for (const QString &dir : dirs) {
        const QString path = dir + QLatin1Char('/') + id;
        if (QFileInfo::exists(path)) {
            return path;
        }
    }
    return {};
}

// QSettings splits an unquoted value that contains commas into a list.
QString joined(const QVariant &value)
{
    if (value.metaType().id() == QMetaType::QStringList) {
        return value.toStringList().join(QLatin1Char(','));
    }
    return value.toString();
}

// Konsole's cursor shapes are block, I-beam, underline; the terminal item's
// are block, underline, I-beam.
int cursorShapeFor(int konsoleShape)
{
    switch (konsoleShape) {
    case 1:
        return 2;
    case 2:
        return 1;
    default:
        return 0;
    }
}

void readFont(QVariantMap &out, const QString &fontString, const TerminalInfo &info)
{
    QFont font;
    if (fontString.isEmpty() || !font.fromString(fontString)) {
        return;
    }
    out[QStringLiteral("fontFamily")] = font.family();
    if (font.pointSize() > 0) {
        out[QStringLiteral("fontSize")] = font.pointSize();
    }

    // Konsole saves the style both as a weight and slant and, when one was
    // picked by name, as a style name. The weight and slant are what the
    // terminal is given; the name only tells the settings page what to show.
    const QStringList styles = info.fontStyles(font.family());
    QString styleName = font.styleName();
    bool slanted = font.style() != QFont::StyleNormal;
    int weight = font.weight();
    if (!styleName.isEmpty() && styles.contains(styleName)) {
        const QVariantMap styleInfo = info.fontStyleInfo(font.family(), styleName);
        weight = styleInfo.value(QStringLiteral("weight"), weight).toInt();
        slanted = styleInfo.value(QStringLiteral("italic"), slanted).toBool();
    } else {
        // Older profiles carry only the weight and slant: name the installed
        // style that has exactly those, if there is one.
        styleName.clear();
        for (const QString &style : styles) {
            const QVariantMap styleInfo = info.fontStyleInfo(font.family(), style);
            if (styleInfo.value(QStringLiteral("weight")).toInt() == weight && styleInfo.value(QStringLiteral("italic")).toBool() == slanted) {
                styleName = style;
                break;
            }
        }
    }
    out[QStringLiteral("fontWeight")] = weight;
    out[QStringLiteral("fontItalic")] = slanted;
    if (!styleName.isEmpty()) {
        out[QStringLiteral("fontStyle")] = styleName;
    }
}
} // namespace

QVariantList TerminalInfo::profiles() const
{
    QVariantList list;
    QStringList seen;
    const QStringList dirs = profileDirs();
    for (const QString &dir : dirs) {
        const QStringList files = QDir(dir).entryList({QStringLiteral("*.profile")}, QDir::Files);
        for (const QString &file : files) {
            if (seen.contains(file)) {
                continue;
            }
            seen << file;
            QSettings settings(dir + QLatin1Char('/') + file, QSettings::IniFormat);
            QVariantMap entry;
            entry[QStringLiteral("id")] = file;
            entry[QStringLiteral("name")] = settings.value(QStringLiteral("General/Name"), QFileInfo(file).completeBaseName()).toString();
            entry[QStringLiteral("icon")] = settings.value(QStringLiteral("General/Icon"), QStringLiteral("utilities-terminal")).toString();
            list << entry;
        }
    }
    std::sort(list.begin(), list.end(), [](const QVariant &a, const QVariant &b) {
        return a.toMap().value(QStringLiteral("name")).toString().localeAwareCompare(b.toMap().value(QStringLiteral("name")).toString()) < 0;
    });
    return list;
}

QString TerminalInfo::defaultProfileId() const
{
    const QString configHome = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation);
    QSettings konsolerc(configHome + QStringLiteral("/konsolerc"), QSettings::IniFormat);
    QString id = konsolerc.value(QStringLiteral("Desktop Entry/DefaultProfile")).toString();
    if (id.isEmpty()) {
        id = QStringLiteral("Default.profile");
    } else if (!id.endsWith(QLatin1String(".profile"))) {
        id += QStringLiteral(".profile");
    }
    return findProfile(id).isEmpty() ? QString() : id;
}

QVariantMap TerminalInfo::profile(const QString &id) const
{
    QVariantMap out;
    const QString path = findProfile(id);
    if (path.isEmpty()) {
        return out;
    }

    // The parent is read first so the profile's own keys replace its values.
    // Konsole writes "FALLBACK/" for "no parent".
    QStringList chain;
    QString current = path;
    for (int depth = 0; depth < 4 && !current.isEmpty() && !chain.contains(current); ++depth) {
        chain.prepend(current);
        QSettings settings(current, QSettings::IniFormat);
        const QString parent = QFileInfo(settings.value(QStringLiteral("General/Parent")).toString()).fileName();
        current = parent.endsWith(QLatin1String(".profile")) ? findProfile(parent) : QString();
    }

    for (const QString &file : std::as_const(chain)) {
        QSettings s(file, QSettings::IniFormat);
        auto set = [&](const QString &key, const QString &name) {
            if (s.contains(key)) {
                out[name] = s.value(key);
            }
        };

        if (s.contains(QStringLiteral("General/Name"))) {
            out[QStringLiteral("name")] = s.value(QStringLiteral("General/Name")).toString();
        }
        set(QStringLiteral("General/Icon"), QStringLiteral("icon"));
        if (s.contains(QStringLiteral("General/Command"))) {
            out[QStringLiteral("command")] = joined(s.value(QStringLiteral("General/Command"))).trimmed();
        }
        if (s.contains(QStringLiteral("General/Directory"))) {
            out[QStringLiteral("directory")] = joined(s.value(QStringLiteral("General/Directory")));
        }
        if (s.contains(QStringLiteral("General/Environment"))) {
            out[QStringLiteral("environment")] = s.value(QStringLiteral("General/Environment")).toStringList();
        }

        readFont(out, joined(s.value(QStringLiteral("Appearance/Font"))), *this);
        set(QStringLiteral("Appearance/ColorScheme"), QStringLiteral("colorScheme"));
        if (s.contains(QStringLiteral("Appearance/LineSpacing"))) {
            out[QStringLiteral("lineSpacing")] = s.value(QStringLiteral("Appearance/LineSpacing")).toInt();
        }
        if (s.contains(QStringLiteral("Appearance/BoldIntense"))) {
            out[QStringLiteral("boldIntense")] = s.value(QStringLiteral("Appearance/BoldIntense")).toBool();
        }
        if (s.contains(QStringLiteral("Appearance/AntiAliasFonts"))) {
            out[QStringLiteral("antialias")] = s.value(QStringLiteral("Appearance/AntiAliasFonts")).toBool();
        }
        if (s.contains(QStringLiteral("Cursor Options/CursorShape"))) {
            out[QStringLiteral("cursorShape")] = cursorShapeFor(s.value(QStringLiteral("Cursor Options/CursorShape")).toInt());
        }
        if (s.contains(QStringLiteral("Interaction Options/WordCharacters"))) {
            out[QStringLiteral("wordCharacters")] = joined(s.value(QStringLiteral("Interaction Options/WordCharacters")));
        }

        // HistoryMode: 0 none, 1 a fixed number of lines, 2 unlimited.
        if (s.contains(QStringLiteral("Scrolling/HistoryMode")) || s.contains(QStringLiteral("Scrolling/HistorySize"))) {
            const int mode = s.value(QStringLiteral("Scrolling/HistoryMode"), 1).toInt();
            const int size = s.value(QStringLiteral("Scrolling/HistorySize"), 1000).toInt();
            out[QStringLiteral("scrollbackLines")] = mode == 0 ? 0 : mode == 2 ? -1 : size;
        }
    }
    return out;
}

QVariantMap TerminalInfo::konsoleProfile() const
{
    return profile(defaultProfileId());
}
