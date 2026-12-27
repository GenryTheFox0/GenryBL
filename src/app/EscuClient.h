#pragma once

#include <QJsonObject>
#include <QObject>
#include <QProcess>
#include <QSettings>
#include <QTemporaryDir>
#include <QTimer>
#include <QUrl>
#include <QVariantMap>
#include <memory>

// One ESCU session per editor. No Steam calls are made from this class.
// The public protocol belongs to the uploader and uses UTF-8 data.
class EscuClient final : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap state READ state NOTIFY changed)
public:
    explicit EscuClient(QSettings* settings, QObject* parent = nullptr);
    QVariantMap state() const { return state_; }
    bool busy() const { return proc_ != nullptr; }
    void prepare(const QVariantMap& entry, const QString& projectFile, const QString& gameRoot, bool previewOnly = false);
    Q_INVOKABLE void selectTool(const QUrl& file);
    Q_INVOKABLE void useInstalled();
    Q_INVOKABLE void loadItems();
    Q_INVOKABLE void selectItem(const QString& itemId);
    Q_INVOKABLE void execute(const QVariantMap& input, bool dryRun);
    Q_INVOKABLE QString localPath(const QUrl& url) const { return url.toLocalFile(); }
    Q_INVOKABLE QString imageUrl(const QString& path) const { return path.isEmpty() ? QString() : QUrl::fromLocalFile(path).toString(); }
    static bool validItem(const QString& id);
    static bool samePath(const QString& a, const QString& b);
    static bool validateResult(const QJsonObject& result, int code, const QString& command, bool dryRun,
                               const QString& requested, QString* why);
signals:
    void changed();
    void busyChanged();
private:
    QSettings* settings_;
    QVariantMap state_;
    QMap<QString,QStringList> capabilities_;
    QProcess* proc_ = nullptr;
    QTimer watchdog_;
    std::unique_ptr<QTemporaryDir> work_;
    QString command_, project_, gameRoot_, binary_, item_, journalKey_, observed_, resultPath_;
    QByteArray stdout_, stderr_, identifiedBinary_;
    bool dry_ = false, demo_ = false, badEvent_ = false, timedOut_ = false, waitingForCheck_ = false;
    bool supported(const QString& cmd, const QString& arg) const;
    void discover();
    void say(const QString& message, bool error = false);
    void startProcess(const QString& command,const QStringList& arguments,bool dryRun = false);
    void readStreams(bool final);
    void complete(int code,QProcess::ExitStatus exit);
    void applyCatalogue(const QJsonObject& result);
    void applyItems(const QJsonObject& result);
    void applyCapabilities(const QJsonObject& result);
    bool writeJournal(bool clear, const QString& confirmed = {});
    bool rememberStart();
    bool canReusePath(const QString& id) const;
    void cleanup(bool notify = true);
};
