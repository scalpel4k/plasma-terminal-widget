// SPDX-License-Identifier: GPL-2.0-or-later
//
// A read of one profile file, straight from disk.

#pragma once

#include <QHash>
#include <QString>
#include <QVariant>

/**
 * The keys of a Konsole profile file, as "Section/Key". The file is read each
 * time one is made, so a profile that was just written is seen as written;
 * QSettings keeps files in a cache and may return the old content. Values are
 * taken as they are, like Konsole's KConfig does: no unquoting, no splitting.
 */
class ProfileFile
{
public:
    explicit ProfileFile(const QString &path);

    bool contains(const QString &key) const;
    QVariant value(const QString &key, const QVariant &fallback = {}) const;

private:
    QHash<QString, QString> m_values;
};
