#include "EscuClient.h"
#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonValue>
#include <QRegularExpression>
#include <QSaveFile>
#include <QSet>
#include <QStandardPaths>
#include <QUuid>

namespace {
constexpr int gameId = 331470;
constexpr qsizetype maxFile = 32 * 1024 * 1024;
bool compatible(const QString& v) {
    static const QRegularExpression supported(QStringLiteral("^1\\.[0-9]+\\.[0-9]+$"));
    return supported.match(v).hasMatch();
}
QJsonObject objectFrom(const QByteArray& bytes) {
    if (!bytes.isValidUtf8()) return {};
    return QJsonDocument::fromJson(bytes).object();
}
QJsonObject load(const QString& name) {
    if (name.isEmpty())return {};
    QFile f(name);
    if (!f.open(QIODevice::ReadOnly) || f.size()>maxFile) return {};
    return objectFrom(f.readAll());
}
bool save(const QString& path,const QByteArray& bytes) {
    QSaveFile f(path);
    return f.open(QIODevice::WriteOnly) && f.write(bytes)==bytes.size() && f.commit();
}
QByteArray binaryStamp(const QString& path) {
    QFile f(path);
    QCryptographicHash digest(QCryptographicHash::Sha256);
    if (!f.open(QIODevice::ReadOnly) || !digest.addData(&f)) return {};
    return digest.result().toHex();
}
QString normalized(const QString& input) {
    if (input.isEmpty()) return {};
    QFileInfo f(QDir::fromNativeSeparators(input));
    return QDir::cleanPath(f.canonicalFilePath().isEmpty()? f.absoluteFilePath():f.canonicalFilePath());
}
QString displayError(const QJsonObject& result, int code) {
    const auto error=result["error"].toObject();
    const QString detail=error["message"].toString().left(700);
    QString text;
    switch(code){
    case 2: text=QObject::tr("Проверь данные мода и обложку.");break;
    case 3: text=QObject::tr("Проверь вход в Steam и доступ к предмету.");break;
    case 4: text=QObject::tr("ESCU не дождался ответа Steam.");break;
    case 5: text=QObject::tr("ESCU не смог записать итог операции.");break;
    case 6: return QObject::tr("Действие отменено. Привязка проекта не менялась.");
    default:text=QObject::tr("Загрузчик не завершил операцию.");break;
    }
    return detail.isEmpty()?text:text+QStringLiteral(" ")+detail;
}
}

EscuClient::EscuClient(QSettings* settings,QObject* parent):QObject(parent),settings_(settings){
    watchdog_.setSingleShot(true);
    connect(&watchdog_,&QTimer::timeout,this,[this]{
        if(!proc_)return;
        // Never time out the author while the form is open. Non-interactive
        // discovery and local validation are the only operations we stop.
        if(command_=="capabilities"||command_=="tags"||command_=="list"||dry_){
            timedOut_=true;
            proc_->kill();
        }
    });
}

bool EscuClient::validItem(const QString& id){
    static const QRegularExpression decimal(QStringLiteral("^[1-9][0-9]{0,19}\\z"));
    bool ok=false;
    return decimal.match(id).hasMatch() && id.toULongLong(&ok)>0 && ok;
}
bool EscuClient::samePath(const QString& a,const QString& b) {
    if(a.isEmpty()||b.isEmpty())return false;
#ifdef Q_OS_WIN
    return normalized(a).compare(normalized(b),Qt::CaseInsensitive)==0;
#else
    return normalized(a)==normalized(b);
#endif
}
void EscuClient::say(const QString& message,bool error){
    state_["message"]=message;
    state_["error"]=error;
    state_["busy"]=busy();
    emit changed();
}
void EscuClient::prepare(const QVariantMap& entry,const QString& projectFile,const QString& gameRoot,bool previewOnly){
    if(busy())return;
    demo_=previewOnly;
    project_=projectFile;
    gameRoot_=gameRoot;
    state_=entry;
    state_["demo"]=demo_;
    state_["progress"]=-1;
    state_["items"]=QVariantList{};
    state_["listed"]=false;
    state_["uncertain"]=false;
    state_["selected"]=QString();
    state_["fixed"]=false;
    state_["ready"]=false;
    waitingForCheck_=false;
    journalKey_.clear();
    const auto saved=load(project_);
    const auto id=saved["workshopItem"].toString();
    const auto hint=entry.value("escuItem").toString();
    if(!demo_&&validItem(id)){
        state_["selected"]=id;state_["fixed"]=true;
    }else if(!demo_&&(saved.contains("escuPending")||saved.contains("workshopItem")&&!saved.value("workshopItem").isNull()&&
              (!saved.value("workshopItem").isString()||!id.isEmpty())||validItem(hint))){
        waitingForCheck_=true;
        state_["uncertain"]=true;
        const auto pending=saved["escuPending"].toObject()["itemId"].toString();
        state_["candidate"]=validItem(pending)?pending:validItem(hint)?hint:QString();
    }
    discover();
}
void EscuClient::useInstalled(){
    if(busy())return;
    settings_->remove("escu/program");settings_->sync();
    discover();
}
void EscuClient::selectTool(const QUrl& file){
    if(busy()||!file.isLocalFile())return;
    const auto path=normalized(file.toLocalFile());
    if(!QFileInfo(path).isFile()||QFileInfo(path).fileName().compare(QStringLiteral("ES_Content_Uploader.exe"),Qt::CaseInsensitive)!=0){
        say(tr("Выбери файл ES_Content_Uploader.exe из комплекта ESCU."),true);return;
    }
    settings_->setValue("escu/program",path);settings_->sync();
    discover();
}
void EscuClient::discover(){
    if(busy())return;
    capabilities_.clear();
    state_["groups"]=QVariantList{};state_["ready"]=false;state_["version"]=QString();
    state_["success"]=false;state_["checked"]=false;state_["classic"]=false;
    QString configured=settings_->value(QStringLiteral("escu/program")).toString();
    binary_=!configured.isEmpty()?configured:gameRoot_.isEmpty()?QString():QDir(gameRoot_).filePath("game/mods/ES_Content_Uploader.exe");
    state_["program"]=QDir::toNativeSeparators(binary_);
    if(binary_.isEmpty()||!QFileInfo(binary_).isFile()||
            QFileInfo(binary_).fileName().compare("ES_Content_Uploader.exe",Qt::CaseInsensitive)!=0){
        state_["classic"]=configured.isEmpty();
        say(tr("Укажи ES_Content_Uploader.exe. Можно выбрать тестовую версию отдельно от игры."),true);return;
    }
    // Steam's pre-CLI 2.2 Win64 ignores command-line arguments and opens
    // the old interactive uploader. Recognize this specific build, as the
    // CLI release candidate also reports 2.2 in its Windows file version.
    identifiedBinary_=binaryStamp(binary_);
    if(identifiedBinary_=="99f5df7c811f6ea87609c3dfb9ad7de6a31c8be8e557a8345bed744b0192af7f"){
        state_["classic"]=true;
        say(tr("В игре пока установлен ESCU 2.2. Нажми «Назад» для обычной публикации или выбери более новый ESCU."),true);
        return;
    }
    startProcess("capabilities",{"--capabilities"});
}
bool EscuClient::supported(const QString& command,const QString& arg) const {
    return capabilities_.value(command).contains(arg);
}
void EscuClient::applyCapabilities(const QJsonObject& cap){
    const QString v=cap["cliVersion"].toString();
    if(!cap["ok"].toBool()||cap["app"].toString()!="ESCU"||!compatible(v)||cap["appVersion"].toString().isEmpty()){
        say(tr("Этот загрузчик не поддерживает ESCU CLI 1.x. Выбери совместимую версию."),true);return;
    }
    QMap<QString,QStringList> checked;
    const QStringList commands{"tags","list","create","update"};
    for(const QJsonValue& value:cap["commands"].toArray()){
        const auto info=value.toObject();const auto cmd=info["name"].toString();
        if(!commands.contains(cmd))continue;
        if(!info["options"].isArray()||!info["requiredOptions"].isArray()||!info["opensUi"].isBool()||
            info["opensUi"].toBool()!=(cmd=="create"||cmd=="update")||checked.contains(cmd)){
            say(tr("Неполное описание команд ESCU."),true);return;
        }
        QStringList options;
        for(auto opt:info["options"].toArray())options.append(opt.toString());
        QStringList required;
        for(auto opt:info["requiredOptions"].toArray())required.append(opt.toString());
        QStringList expected;
        if(cmd=="create")expected.append("--content");
        if(cmd=="update")expected.append("--id");
        if(required!=expected||!options.contains("--result-file")||!options.contains("--workshop-app-id")||
            ((cmd=="create"||cmd=="update")&&(!options.contains("--dry-run")||!options.contains("--content")||
                                               !options.contains("--made-with")||!options.contains("--tags")))||
            (cmd=="update"&&!options.contains("--id"))){
            say(tr("В этой версии ESCU нет необходимых параметров."),true);return;
        }
        checked.insert(cmd,options);
    }
    if(checked.size()!=4){say(tr("Нужны команды create, update, list и tags."),true);return;}
    capabilities_=checked;
    state_["version"]=cap["appVersion"].toString()+"  ·  CLI "+v;
    startProcess("tags",{});
}

void EscuClient::applyCatalogue(const QJsonObject& result){
    if(result["appId"].toInt()!=gameId||!result["groups"].isArray()){
        say(tr("Каталог тегов не относится к Бесконечному лету."),true);return;
    }
    QVariantList groups;QSet<QString> seen;
    const QStringList wanted=state_.value("tags").toStringList();
    QStringList suggested;
    for(const auto& section:result["groups"].toArray()){
        auto group=section.toObject();
        QVariantList values;
        int maximum=group["maxSelected"].isNull()?-1:group["maxSelected"].toInt(-2);
        if(maximum < -1||!group["tags"].isArray()){say(tr("Неверные ограничения тегов ESCU."),true);return;}
        int selected=0;
        for(const auto& v:group["tags"].toArray()){
            const auto o=v.toObject();
            const auto tag=o["value"].toString();
            if(!o["selectable"].toBool()||tag.trimmed().isEmpty()||seen.contains(tag)||tag.contains(','))continue;
            seen.insert(tag);
            values.append(QVariantMap{{"value",tag},{"label",o["label"].toString(tag)}});
            if(wanted.contains(tag)&&(maximum<0||selected<maximum)){suggested.append(tag);++selected;}
        }
        if(!values.isEmpty()) groups.append(QVariantMap{{"name",group["label"].toString(group["id"].toString())},
                                                        {"limit",maximum},{"options",values}});
    }
    if(groups.isEmpty()){say(tr("Загрузчик не вернул доступных тегов."),true);return;}
    state_["groups"]=groups;state_["suggested"]=suggested;state_["ready"]=true;
    if(waitingForCheck_)say(tr("Похоже, этот мод уже есть в Мастерской. Сначала проверь «Мои работы»."),true);
    else say(demo_?tr("Здесь можно проверить передачу без Steam. Создание предметов отключено."):
                tr("Теги получены из ESCU. Описание и видимость можно выбрать в загрузчике."));
}
void EscuClient::loadItems(){
    if(busy()||demo_||!state_.value("ready").toBool()||state_["fixed"].toBool())return;
    state_["items"]=QVariantList{};state_["listed"]=false;state_["selected"]=QString();
    startProcess("list",{});
}
void EscuClient::applyItems(const QJsonObject& result){
    if(!result["items"].isArray()||(result.contains("appId")&&result["appId"].toInt()!=gameId)){
        say(tr("Получен неполный список работ."),true);return;
    }
    QVariantList rows;QSet<QString> ids;
    for(const auto& value:result["items"].toArray()){
        const auto obj=value.toObject();const QString id=obj["itemId"].toString();
        if(!validItem(id)||obj["appId"].toInt()!=gameId||ids.contains(id))continue;
        ids.insert(id);rows.append(QVariantMap{{"itemId",id},{"title",obj["title"].toString().left(240)}});
    }
    state_["items"]=rows;state_["listed"]=true;
    say(rows.isEmpty()?tr("В этом аккаунте не найдено работ."):tr("Выбери свой предмет для обновления или создай новый."));
}
void EscuClient::selectItem(const QString& id){
    if(busy()||demo_||state_["fixed"].toBool())return;
    if(!id.isEmpty()){
        bool found=false;
        for(auto row:state_["items"].toList())if(row.toMap()["itemId"].toString()==id)found=true;
        if(!found||!validItem(id))return;
    }
    if(!state_["listed"].toBool())return;
    state_["selected"]=id;
    waitingForCheck_=false;state_["uncertain"]=false;state_["checked"]=false;
    say(id.isEmpty()?tr("Выбрано создание нового предмета."):tr("Выбрано обновление предмета %1.").arg(id));
}
bool EscuClient::canReusePath(const QString& id) const {
    const auto folder=state_["folder"].toString();
    const auto cache=load(QFileInfo(binary_).dir().filePath("cache/items.json"));
    const auto local=cache[id].toObject()["localPath"].toString();
    // Only an exact content root is reusable. Matching just the final mod ID can
    // pick another copy of the same mod or a different Steam library.
    return !local.isEmpty() && QFileInfo(local).isDir() && samePath(local,folder);
}

// Preflight is not confirmation. A create request stays marked until we
// receive a final, consistent response or the author reviews the account.
bool EscuClient::rememberStart(){
    if(demo_||project_.isEmpty()||!QFileInfo(project_).isFile())return false;
    auto project=load(project_);
    if(project.isEmpty())return false;
    const auto previous=project.value("workshopItem").toString();
    if(!previous.isEmpty()&&previous!=item_)return false;
    if(command_=="update")return true;
    if(project.contains("escuPending")&&!state_["listed"].toBool())return false;
    journalKey_=QUuid::createUuid().toString(QUuid::WithoutBraces);
    project["escuPending"]=QJsonObject{{"request",journalKey_}};
    return save(project_,QJsonDocument(project).toJson());
}

bool EscuClient::writeJournal(bool clear,const QString& confirmed){
    if(demo_||dry_||project_.isEmpty())return false;
    auto project=load(project_);
    if(project.isEmpty())return false;
    if(command_=="create" && project["escuPending"].toObject()["request"].toString()!=journalKey_)return false;
    if(!confirmed.isEmpty()){
        const QString current=project["workshopItem"].toString();
        if(!validItem(confirmed)||(!current.isEmpty()&&current!=confirmed))return false;
        project["workshopItem"]=confirmed;
    }
    if(clear)project.remove("escuPending");
    else if(command_=="create")project["escuPending"]=QJsonObject{{"request",journalKey_},{"itemId",observed_}};
    return save(project_,QJsonDocument(project).toJson());
}

void EscuClient::execute(const QVariantMap& input,bool dryRun){
    if(busy())return;
    state_["checked"]=false;
    if(!state_["ready"].toBool()||capabilities_.isEmpty()){say(tr("Сначала выбери совместимый ESCU."),true);return;}
    if(!dryRun&&demo_){say(tr("В примере доступна только проверка без Steam."),true);return;}
    if(!dryRun&&waitingForCheck_){say(tr("Проверь список предметов перед созданием нового."),true);return;}
    if(!dryRun&&state_["success"].toBool())return;
    item_=state_["selected"].toString();
    if(!item_.isEmpty()&&!validItem(item_)){say(tr("Неверный номер предмета."),true);return;}
    const bool update=!item_.isEmpty();
    const QString cmd=update?"update":"create";
    const auto folder=state_["folder"].toString();
    const auto mod=state_.value("modId").toString();
    if(!QDir(folder+"/mods").exists()||!QFileInfo(folder).isAbsolute()||
       (!mod.isEmpty()&&!QFileInfo(folder+"/mods/"+mod+"/"+mod+".rpy").isFile())){
        say(tr("Папка мода исчезла. Повтори экспорт."),true);return;
    }
    QStringList args;
    if(update)args<<"--id"<<item_;
    if(!update||!canReusePath(item_))args<<"--content"<<QDir::toNativeSeparators(folder);
    const auto cover=input["cover"].toString();
    if(!cover.isEmpty()){
        if(!QFileInfo(cover).isAbsolute()||!QFileInfo(cover).isFile()||!supported(cmd,"--preview")){
            say(tr("Не удалось передать выбранную обложку в ESCU."),true);return;
        }
        args<<"--preview"<<QDir::toNativeSeparators(cover);
    }
    const bool meta=!update||input["replaceText"].toBool();
    QString desc;
    if(meta){
        const auto title=input["title"].toString().trimmed();
        desc=input["description"].toString();
        if(title.contains(QChar(0))||desc.contains(QChar(0))){
            say(tr("В названии или описании найден нулевой символ."),true);return;
        }
        if(!title.isEmpty()){
            if(!supported(cmd,"--title")){say(tr("ESCU не принимает название."),true);return;}
            args<<"--title"<<title;
        }
        const auto language=input["language"].toString();
        if(!language.isEmpty()){
            if(!supported(cmd,"--language")){say(tr("ESCU не принимает код языка."),true);return;}
            args<<"--language"<<language;
        }
    }
    if(!update||input["replaceTags"].toBool()){
        QStringList selected=input["tags"].toStringList();
        selected.removeDuplicates();QSet<QString> allowed;
        for(const auto& section:state_["groups"].toList()){
            int picked=0;
            const auto group=section.toMap();
            for(auto value:group["options"].toList()){
                const auto tag=value.toMap()["value"].toString();
                allowed.insert(tag);
                if(selected.contains(tag))++picked;
            }
            int limit=group["limit"].toInt();
            if(limit>=0&&picked>limit){
                say(tr("В группе «%1» можно выбрать до %2.").arg(group["name"].toString()).arg(limit),true);return;
            }
        }
        for(const auto& tag:selected){
            if(!allowed.contains(tag)){say(tr("Тег «%1» недоступен. Проверь список.").arg(tag),true);return;}
            args<<"--tags"<<tag;
        }
    }
    args<<"--made-with"<<"GenryBL";
    if(dryRun)args<<"--dry-run";
    if(!desc.trimmed().isEmpty()){
        if(supported(cmd,"--description-file")){
            work_=std::make_unique<QTemporaryDir>(QDir::tempPath()+"/GenryBL-ESCU-XXXXXX");
            if(!work_->isValid()||!save(work_->filePath("description.txt"),desc.toUtf8())){
                work_.reset();say(tr("Не удалось записать описание мода."),true);return;
            }
            args<<"--description-file"<<QDir::toNativeSeparators(work_->filePath("description.txt"));
        }else if(supported(cmd,"--description"))args<<"--description"<<desc;
        else{say(tr("ESCU не принимает описание."),true);return;}
    }
    startProcess(cmd,args,dryRun);
}

void EscuClient::startProcess(const QString& command,const QStringList& arguments,bool dryRun){
    if(busy())return;
    if(identifiedBinary_.isEmpty()||identifiedBinary_!=binaryStamp(binary_)){
        state_["ready"]=false;work_.reset();
        say(tr("Загрузчик изменился. Выбери его заново, чтобы проверить совместимость."),true);return;
    }
    command_=command;dry_=dryRun;timedOut_=false;badEvent_=false;
    observed_.clear();stdout_.clear();stderr_.clear();resultPath_.clear();
    QStringList args=arguments;
    if(command!="capabilities"){
        if(!work_)work_=std::make_unique<QTemporaryDir>(QDir::tempPath()+"/GenryBL-ESCU-XXXXXX");
        if(!work_->isValid()){work_.reset();say(tr("Не удалось подготовить временную папку."),true);return;}
        resultPath_=work_->filePath("result.json");
        args<<"--workshop-app-id"<<QString::number(gameId)<<"--result-file"<<QDir::toNativeSeparators(resultPath_);
        args.prepend(command);
    }
    if((command=="create"||command=="update")&&!dry_&&!rememberStart()){
        work_.reset();
        say(tr("Данные проекта изменились или недоступны. Открой проект заново."),true);return;
    }
    proc_=new QProcess(this);auto* p=proc_;
    p->setWorkingDirectory(QFileInfo(binary_).absolutePath());
    p->setProgram(binary_);p->setArguments(args);
    auto env=QProcessEnvironment::systemEnvironment();
    for(auto name:{"QT_PLUGIN_PATH","QML_IMPORT_PATH","QML2_IMPORT_PATH","QT_QPA_PLATFORM_PLUGIN_PATH","QT_QPA_PLATFORM"})env.remove(name);
    p->setProcessEnvironment(env);
    connect(p,&QProcess::readyReadStandardOutput,this,[this,p]{if(p==proc_)readStreams(false);});
    connect(p,&QProcess::readyReadStandardError,this,[this,p]{if(p==proc_)readStreams(false);});
    connect(p,&QProcess::finished,this,[this,p](int code,QProcess::ExitStatus exit){if(p==proc_)complete(code,exit);});
    connect(p,&QProcess::errorOccurred,this,[this,p](QProcess::ProcessError error){
        if(p!=proc_||error!=QProcess::FailedToStart)return;
        if(!dry_&&command_=="create")writeJournal(true);
        const auto message=p->errorString();cleanup();
        say(tr("ESCU не запустился. %1").arg(message),true);
    });
    state_["progress"]=-1;state_["stage"]=command;state_["busy"]=true;
    emit busyChanged();
    say(command=="capabilities"?tr("Проверяю версию ESCU…"):command=="tags"?tr("Получаю теги из ESCU…"):
        command=="list"?tr("Запрашиваю твои работы в Steam…"):dryRun?tr("Проверяю передачу без Steam…"):tr("Открываю форму ESCU…"));
    if(command=="capabilities"||command=="tags"||dry_)watchdog_.start(20000);
    else if(command=="list")watchdog_.start(130000);
    p->start();
}

void EscuClient::readStreams(bool final){
    if(!proc_)return;
    const auto errors=proc_->readAllStandardError();
    if(stderr_.size()<8192)stderr_+=errors.left(8192-stderr_.size());
    stdout_+=proc_->readAllStandardOutput();
    if(stdout_.size()>1024*1024){badEvent_=true;stdout_.clear();return;}
    if(command_=="capabilities")return;
    while(true){
        qsizetype i=stdout_.indexOf('\n');
        if(i<0){if(!final||stdout_.isEmpty())break;i=stdout_.size();}
        auto bytes=stdout_.left(i).trimmed();
        stdout_.remove(0,qMin(i+1,stdout_.size()));
        if(bytes.isEmpty())continue;
        const auto event=objectFrom(bytes);const QString type=event["type"].toString();
        if(event.isEmpty()||type=="result"){badEvent_=true;continue;}
        if(type!="stage"&&type!="progress")continue; // optional additions to CLI 1.x
        if(event["command"].toString()!=command_||!compatible(event["cliVersion"].toString())){
            badEvent_=true;continue;
        }
        const auto id=event["itemId"].toString();
        if(!id.isEmpty()){
            if(!validItem(id)||(!observed_.isEmpty()&&observed_!=id)||(command_=="update"&&id!=item_)){
                badEvent_=true;continue;
            }
            observed_=id;
        }
        auto stage=event["stage"].toString();
        if(stage.isEmpty())continue;
        state_["stage"]=stage;
        state_["progress"]=type=="progress"&&event["percent"].isDouble()?qBound(0.,event["percent"].toDouble(),100.):-1.;
        say(stage=="open-ui"?tr("Форма открыта. Проверь данные и подтверди загрузку в ESCU."):
            stage=="uploading"?tr("ESCU загружает файлы…"):stage=="localizations"?tr("Обновляю переводы…"):
            tr("ESCU готовит данные…"));
    }
}
void EscuClient::cleanup(bool notify){
    watchdog_.stop();
    auto* p=proc_;proc_=nullptr;work_.reset();
    if(p){p->disconnect(this);p->deleteLater();}
    state_["progress"]=-1;state_["busy"]=false;
    if(notify)emit busyChanged();
}

bool EscuClient::validateResult(const QJsonObject& r,int code,const QString& command,bool dryRun,
                                const QString& requested,QString* why){
    auto bad=[&](const QString& s){if(why)*why=s;return false;};
    if(r["type"].toString()!="result"||r["command"].toString()!=command||
       !compatible(r["cliVersion"].toString())||r["exitCode"].toInt(-99)!=code||
       (r.contains("appId")&&r["appId"].toInt()!=gameId))return bad(tr("Нет согласованного результата от ESCU."));
    if(code!=0||!r["ok"].toBool()||r["status"].toString()!="success"||
       !r["error"].isNull()||r["dryRun"].toBool()!=dryRun)
        return bad(displayError(r,code));
    if(command!="create"&&command!="update")return true;
    const QString actual=r["itemId"].toString();
    if(command=="update"&&(!validItem(requested)||actual!=requested))return bad(tr("ESCU вернул другой номер предмета."));
    if(dryRun){
        if(r["created"].toBool()||r["itemDeleted"].toBool()||r["uploadState"].toString()!="not-started")
            return bad(tr("Некорректный ответ на проверку без Steam."));
        return true;
    }
    if(!r["created"].isBool()||!validItem(actual)||r["uploadState"].toString()!="completed"||
       r["itemDeleted"].toBool(true)||r["created"].toBool()!=(command=="create"))
        return bad(tr("Нет подтверждения полной загрузки в Steam."));
    return true;
}

void EscuClient::complete(int code,QProcess::ExitStatus exit){
    readStreams(true);
    const auto cmd=command_;
    const bool normal=exit==QProcess::NormalExit&&!timedOut_&&!badEvent_;
    const auto result=cmd=="capabilities"?objectFrom(stdout_):load(resultPath_);
    auto err=QString::fromUtf8(stderr_).trimmed().left(450);
    cleanup();
    if(cmd=="capabilities"){
        if(!normal||code!=0||result.isEmpty()){
            say(tr("ESCU не ответил на запрос версии. Проверь путь и версию загрузчика."),true);return;
        }
        applyCapabilities(result);return;
    }
    QString reason;
    const auto id=result["itemId"].toString();
    const bool ok=normal&&validateResult(result,code,cmd,dry_,item_,&reason)
                  &&(observed_.isEmpty()||observed_==id);
    if(!ok){
        if(reason.isEmpty())reason=timedOut_?tr("ESCU не ответил вовремя."):tr("ESCU закрылся без подтверждения.");
        if(result.isEmpty()&&!err.isEmpty())reason+=" "+err;
        if(!dry_&&cmd=="create"){
            const bool final=normal&&result["type"].toString()=="result"&&result["command"].toString()==cmd
                &&compatible(result["cliVersion"].toString())&&result["exitCode"].toInt(-1)==code&&code!=0
                &&!result["ok"].toBool(true)&&!result["dryRun"].toBool();
            const bool consistent=(observed_.isEmpty()||observed_==id)&&(!result.contains("appId")||result["appId"].toInt()==gameId);
            const bool safe=final&&consistent&&(result["itemDeleted"].toBool()||
                (!result["created"].toBool(true)&&id.isEmpty()&&observed_.isEmpty()
                 &&result["uploadState"].toString()=="not-started"));
            if(!safe){
                if(observed_.isEmpty()&&validItem(id))observed_=id;
                waitingForCheck_=true;state_["uncertain"]=true;state_["listed"]=false;
                state_["candidate"]=observed_;state_["items"]=QVariantList{};
                reason+=" "+tr("Сначала проверь «Мои работы», чтобы не создать дубль.");
            }
            writeJournal(safe);
        }
        say(reason,code!=6||waitingForCheck_);return;
    }
    if(cmd=="tags"){applyCatalogue(result);return;}
    if(cmd=="list"){applyItems(result);return;}
    if(dry_){
        state_["checked"]=true;
        say(tr("Проверка пройдена. Ничего в Steam не отправлено."));return;
    }
    state_["selected"]=id;state_["fixed"]=true;state_["success"]=true;
    if(!writeJournal(true,id)){
        say(tr("Steam принял мод. Запиши ID %1 — не удалось сохранить его в проекте.").arg(id),true);
        return;
    }
    say(tr("Мод загружен. ID %1 сохранён в проекте.").arg(id));
}
