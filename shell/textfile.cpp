// SPDX-License-Identifier: GPL-2.0-or-later
#include "textfile.h"

#include <QFile>
#include <QStringDecoder>

namespace
{
constexpr qint64 MaxBytes = 2 * 1024 * 1024;
}

TextFile::TextFile(QObject *parent)
    : QObject(parent)
{
}

QVariant TextFile::read(const QUrl &url) const
{
    if (!url.isLocalFile()) {
        return {};
    }
    QFile file(url.toLocalFile());
    if (!file.open(QIODevice::ReadOnly) || file.size() > MaxBytes) {
        return {};
    }
    const QByteArray bytes = file.read(MaxBytes);
    if (bytes.contains('\0')) {
        return {};
    }
    QStringDecoder decoder(QStringDecoder::Utf8, QStringDecoder::Flag::Stateless);
    const QString text = decoder.decode(bytes);
    if (decoder.hasError()) {
        return {};
    }
    return text;
}
