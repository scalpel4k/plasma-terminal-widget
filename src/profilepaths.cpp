// SPDX-License-Identifier: GPL-2.0-or-later

#include "profilepaths.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QStandardPaths>

namespace ProfilePaths
{
QStringList dirs()
{
    QStringList list;
    const QStringList bases = QStandardPaths::standardLocations(QStandardPaths::GenericDataLocation);
    for (const QString &base : bases) {
        list << base + QStringLiteral("/konsole");
    }
    return list;
}

QString userDir()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/konsole");
}

QString find(const QString &id)
{
    // An id is a bare file name; anything with a path in it is not one.
    if (id.isEmpty() || id != QFileInfo(id).fileName()) {
        return {};
    }
    const QStringList all = dirs();
    for (const QString &dir : all) {
        const QString path = dir + QLatin1Char('/') + id;
        if (QFileInfo::exists(path)) {
            return path;
        }
    }
    return {};
}

QString ensureUserCopy(const QString &id)
{
    const QString source = find(id);
    if (source.isEmpty()) {
        return {};
    }
    const QString target = userDir() + QLatin1Char('/') + id;
    if (source == target) {
        return target;
    }
    QDir().mkpath(userDir());
    return QFile::copy(source, target) ? target : QString();
}

bool setValue(const QString &path, const QString &section, const QString &key, const QString &value)
{
    QStringList lines;
    QFile in(path);
    if (in.exists()) {
        if (!in.open(QIODevice::ReadOnly | QIODevice::Text)) {
            return false;
        }
        lines = QString::fromUtf8(in.readAll()).split(QLatin1Char('\n'));
        in.close();
        // The text ends in a newline; the empty piece after it is not a line.
        if (!lines.isEmpty() && lines.last().isEmpty()) {
            lines.removeLast();
        }
    }

    const QString header = QLatin1Char('[') + section + QLatin1Char(']');
    const QString entry = key + QLatin1Char('=') + value;
    int sectionStart = -1;
    int sectionEnd = lines.size();
    for (int i = 0; i < lines.size(); ++i) {
        const QString line = lines.at(i).trimmed();
        if (line.startsWith(QLatin1Char('['))) {
            if (sectionStart >= 0) {
                sectionEnd = i;
                break;
            }
            if (line == header) {
                sectionStart = i;
            }
        }
    }

    if (sectionStart < 0) {
        if (!lines.isEmpty() && !lines.last().isEmpty()) {
            lines << QString();
        }
        lines << header << entry;
    } else {
        bool replaced = false;
        for (int i = sectionStart + 1; i < sectionEnd; ++i) {
            if (lines.at(i).startsWith(key + QLatin1Char('='))) {
                lines[i] = entry;
                replaced = true;
                break;
            }
        }
        if (!replaced) {
            // After the section's last entry, not after its trailing blank line.
            int at = sectionEnd;
            while (at > sectionStart + 1 && lines.at(at - 1).trimmed().isEmpty()) {
                --at;
            }
            lines.insert(at, entry);
        }
    }

    QDir().mkpath(QFileInfo(path).absolutePath());
    QFile out(path);
    if (!out.open(QIODevice::WriteOnly | QIODevice::Truncate | QIODevice::Text)) {
        return false;
    }
    out.write(lines.join(QLatin1Char('\n')).toUtf8());
    out.write("\n");
    return true;
}
} // namespace ProfilePaths
