// SPDX-License-Identifier: GPL-2.0-or-later
//
// Where Konsole's profile files are, and a writer for single keys in them.

#pragma once

#include <QString>
#include <QStringList>

namespace ProfilePaths
{
/** Every directory that can hold profiles, the user's own first. */
QStringList dirs();
/** The directory new and edited profiles are written to. */
QString userDir();
/** The path of profile file @p id (a bare file name), or an empty string. */
QString find(const QString &id);
/** @p id with its file copied into userDir() if it only exists elsewhere; the user's path, or empty. */
QString ensureUserCopy(const QString &id);

/**
 * Set @p key in @p section of the INI file at @p path, leaving every other
 * line as it is. Konsole reads these files with KConfig, which does not
 * unquote values, so QSettings cannot be used to write them.
 */
bool setValue(const QString &path, const QString &section, const QString &key, const QString &value);
}
