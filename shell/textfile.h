// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once

#include <QObject>
#include <QUrl>
#include <QVariant>
#include <QtQml/qqmlregistration.h>

/** Reads small text files for the widgets, which cannot read files in QML. */
class TextFile : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    explicit TextFile(QObject *parent = nullptr);

    /** The UTF-8 text of a local file, or an invalid value when the URL is not
     *  a local file, the file is over 2 MiB, or it is not text. */
    Q_INVOKABLE QVariant read(const QUrl &url) const;
};
