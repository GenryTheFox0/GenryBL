#pragma once
#include <QMap>
#include <QStringList>

namespace gb {
struct RpyImport {
    QString name;
    QString story;
    QString error;
    QStringList warnings;
    QMap<QString, QString> assets; // destination relative to assets/ -> absolute source
    int statements = 0;
};

// Import a single UTF source file as editable authoring commands. No Python
// evaluation or Ren'Py execution. Unrecognized syntax remains a comment.
RpyImport readRpy(const QString& source);
} // namespace gb
