#include "AudioPath.h"

#include <QDirIterator>
#include <QRegularExpression>

namespace gb {

QSet<QString> projectAudioFiles(const QString& assetsDir)
{
    QSet<QString> files;
    if (assetsDir.isEmpty()) return files;
    const QDir root(assetsDir);
    QDirIterator it(root.filePath(QStringLiteral("audio")), QDir::Files | QDir::NoSymLinks, QDirIterator::Subdirectories);
    while (it.hasNext()) files.insert(root.relativeFilePath(it.next()));
    return files;
}

AudioPath parseAudioPath(const QString& rest, const QSet<QString>& files)
{
    AudioPath arg;
    const auto bar = rest.indexOf(QLatin1Char('|'));
    QString path = rest.left(bar).trimmed();
    if (bar >= 0) arg.extra = rest.mid(bar);
    // Take options from the outside of the path only. 'The loop  2.ogg' is
    // a file name, including the repeated space. Quotes protect a leading option.
    static const QString option = QStringLiteral("(?:(?:fadein|fadeout)\\s+[+-]?(?:\\d+(?:[.,]\\d*)?|[.,]\\d+)|noloop|loop)");
    static const QRegularExpression leading(QStringLiteral("^(?:%1\\s+)+(?=(?:audio[/\\\\]|[\"']|mods/|sound/|assets[/\\\\]))").arg(option),
                                            QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression trailing(QStringLiteral("(?:\\s+%1)+$").arg(option), QRegularExpression::CaseInsensitiveOption);
    const auto prefix = leading.match(path);
    if (prefix.hasMatch()) {
        arg.options = prefix.captured().trimmed();
        path.remove(0, prefix.capturedLength());
    }
    const auto suffix = trailing.match(path);
    if (suffix.hasMatch()) {
        arg.options = (arg.options + suffix.captured()).trimmed();
        path.truncate(suffix.capturedStart());
    }
    if (path.size() >= 2 && ((path.front() == path.back() && (path.front() == '"' || path.front() == '\'')) ||
                             (path.front() == QChar(0xab) && path.back() == QChar(0xbb))))
        path = path.mid(1, path.size() - 2);

    path.replace(QLatin1Char('\\'), QLatin1Char('/'));
    while (path.startsWith(QLatin1String("./"))) path.remove(0, 2);
    if (path.startsWith(QLatin1String("assets/audio/"), Qt::CaseInsensitive)) path.remove(0, 7);
    if (path.startsWith(QLatin1String("audio/"), Qt::CaseInsensitive)) path.replace(0, 6, QStringLiteral("audio/"));
    arg.file = path;
    if (path.isEmpty() || files.isEmpty() || files.contains(path)) return arg;
    // Windows accepts different casing. The Workshop archive and Android need
    // the actual spelling. Don't guess when two subfolders contain the same name.
    const bool bare = !path.contains(QLatin1Char('/'));
    if (!bare && !path.startsWith(QLatin1String("audio/"))) return arg;
    if (bare && files.contains(QStringLiteral("audio/") + path)) {
        arg.file = QStringLiteral("audio/") + path;
        return arg;
    }
    QString match;
    for (const QString& file : files) {
        const QString candidate = bare ? file.section(QLatin1Char('/'), -1) : file;
        if (candidate.compare(path, Qt::CaseInsensitive) != 0) continue;
        if (!match.isEmpty()) return arg;
        match = file;
    }
    if (!match.isEmpty()) arg.file = match;
    return arg;
}

} // namespace gb
