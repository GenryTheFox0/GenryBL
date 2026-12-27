#pragma once
#include <QSet>
#include <QString>

namespace gb {
struct AudioPath {
    QString file;       // relative to the project's assets directory
    QString options;    // fadein/loop etc., without quotes or stream alternatives
    QString extra;      // the original | стрим=... clause, if any
};
QSet<QString> projectAudioFiles(const QString& assetsDir);
AudioPath parseAudioPath(const QString& rest, const QSet<QString>& files = {});
} // namespace gb
