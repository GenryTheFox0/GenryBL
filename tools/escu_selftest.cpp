// Command-line integration test. Running this binary with no arguments uses
// only its own copy as an uploader. A supplied real ESCU only gets capability
// discovery, tags and --dry-run. Never request a Steam item in the real test.
#include "EscuClient.h"
#include <QCoreApplication>
#include <QDir>
#include <QElapsedTimer>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QThread>
#include <cstdio>

namespace {
const QString remote = QStringLiteral("18446744073709551614");
int passed = 0, failed = 0;
void check(bool yes, const char* text) {
    std::printf("%s %s\n", yes ? "PASS" : "FAIL", text);
    std::fflush(stdout);
    if (yes) ++passed; else ++failed;
}
QByteArray read(const QString& path) {
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly)) return {};
    return f.readAll();
}
QJsonObject object(const QString& path) { return QJsonDocument::fromJson(read(path)).object(); }
bool write(const QString& name, const QJsonObject& value) {
    QFile f(name);
    const auto data=QJsonDocument(value).toJson();
    return f.open(QIODevice::WriteOnly|QIODevice::Truncate) && f.write(data)==data.size();
}
void output(const QJsonObject& value, bool split=false) {
    auto line = QJsonDocument(value).toJson(QJsonDocument::Compact) + '\n';
    if (split) {
        const auto n = line.indexOf("я") + 1;
        std::fwrite(line.data(),1,n,stdout);
        std::fflush(stdout);
        line.remove(0,n);
        QThread::msleep(15);
    }
    std::fwrite(line.data(),1,line.size(),stdout);
    std::fflush(stdout);
}
QJsonObject reply(QString cmd) {
    return {{"type","result"},{"command",cmd},{"cliVersion","1.1.0"},{"ok",true},{"status","success"},
            {"exitCode",0},{"error",QJsonValue::Null},{"created",cmd=="create"},{"itemDeleted",false},
            {"itemId",remote},{"uploadState","completed"}};
}
int fixture(QStringList a) {
    a.removeFirst();
    QString cmd = a.value(0);
    const auto mode=qEnvironmentVariable("GENRYBL_TEST_REPLY");
    if (cmd=="--capabilities") {
        QJsonArray commands;
        for (const QString& name:QStringList{"tags","list","create","update"}) {
            QJsonArray options{"--result-file","--workshop-app-id","--id","--content","--preview","--title",
                               "--language","--description","--made-with","--tags","--dry-run"};
            if (mode!="v10") options.append("--description-file");
            QJsonArray required;
            if (name=="create") required.append("--content");
            if (name=="update") required.append("--id");
            commands.append(QJsonObject{{"name",name},{"requiredOptions",required},{"options",options},
                                        {"opensUi",name=="update" || name=="create"}});
        }
        output({{"app","ESCU"},{"ok",true},{"appVersion","fixture"},{"cliVersion",mode=="unsupported"?"2.0.0":mode=="v10"?"1.0.0":"1.1.0"},{"commands",commands}});
        return 0;
    }
    auto opt=[&](const QString& name){int n=a.indexOf(name);return n<0?QString():a.value(n+1);};
    if(opt("--workshop-app-id")!="331470"||!a.contains("--result-file")) return 21;
    auto r=reply(cmd);
    if(cmd=="tags"){
        QJsonArray tags;
        for(const auto& tag:QStringList{"Alisa","Lena","Service"})
            tags.append(QJsonObject{{"label",tag},{"value",tag},{"selectable",tag!="Service"}});
        r["groups"]=QJsonArray{QJsonObject{{"label","Герои"},{"maxSelected",1},{"tags",tags}}};
        r["appId"]=331470;
    }else if(cmd=="list"){
        r["items"]=QJsonArray{QJsonObject{{"title","Новая смена"},{"itemId",remote},{"appId",331470}},
                              QJsonObject{{"title","Другая игра"},{"itemId","54321"},{"appId",7}}};
        if(mode=="partial-list"){
            r["ok"]=false;r["status"]="error";r["exitCode"]=4;r["error"]=QJsonObject{{"message","timeout"}};
        }
    }else{
        const bool dry=a.contains("--dry-run");
        write("received.json", {{"args",QJsonArray::fromStringList(a)},
             {"desc",a.contains("--description-file")?QString::fromUtf8(read(opt("--description-file"))):opt("--description")}});
        if(dry){
            r["dryRun"]=true;r["uploadState"]="not-started";r["created"]=false;
            if(cmd=="create")r["itemId"]=QJsonValue::Null;
        }else{
            output({{"type","stage"},{"stage","open-ui"},{"command",cmd},{"cliVersion","1.1.0"},
                    {"created",cmd=="create"},{"itemId",remote},{"note","я"}},true);
            output({{"type","progress"},{"stage","uploading"},{"command",cmd},{"cliVersion","1.1.0"},
                    {"percent",100},{"itemId",remote}});
            if(mode=="missing")return 0;
            if(mode=="cancel"){
                r["ok"]=false;r["status"]="canceled";r["itemDeleted"]=true;r["exitCode"]=6;r["uploadState"]="not-started";
            }else if(mode=="partial"){
                r["ok"]=false;r["status"]="error";r["exitCode"]=3;r["uploadState"]="partial";
            }else if(mode=="wrong") r["itemId"]="54321";
        }
    }
    return write(opt("--result-file"),r)?r.value("exitCode").toInt():5;
}

bool settle(EscuClient& cli) {
    QElapsedTimer timer;
    timer.start();
    while(cli.busy() && timer.elapsed()<30000) {
        QCoreApplication::processEvents(QEventLoop::AllEvents,20);
        QThread::msleep(5);
    }
    return !cli.busy();
}
void scenario(const char* mode){ qputenv("GENRYBL_TEST_REPLY",mode); }
void run(const QStringList& args){
    const bool real=args.size()==3;
    QTemporaryDir tmp;
    if(!tmp.isValid()){check(false,"initial directory");return;}
    const QString toolDir=tmp.filePath("Загрузчик с пробелами");
    const QString exe=real?QFileInfo(args.at(1)).absoluteFilePath():toolDir+"/ES_Content_Uploader.exe";
    const QString content=real?QFileInfo(args.at(2)).absoluteFilePath():tmp.filePath("Смена 2");
    const QString project=tmp.filePath("проект.json");
    const QJsonObject original{{"id","qa"},{"author","А. Б."}};
    if(!real){
        if(!QDir().mkpath(toolDir+"/cache") || !QFile::copy(QCoreApplication::applicationFilePath(),exe) ||
           !QDir().mkpath(content+"/mods/qa") || !write(content+"/mods/qa/qa.rpy",{{"fixture",true}}) ||
           !write(content+"/preview.jpg",{{"fixture",true}})){check(false,"create test fixture");return;}
    }
    QSettings settings(tmp.filePath("editor.ini"),QSettings::IniFormat);
    settings.setValue("escu/program",exe);
    EscuClient cli(&settings);
    QVariantMap entry{{"folder",content},{"tags",QStringList{"Alisa","Lena","Service"}}};
    auto prepare=[&](){cli.prepare(entry,project,{});return settle(cli)&&cli.state().value("ready").toBool();};
    auto flag=[&](const QString& key){return cli.state().value(key).toBool();};
    check(write(project,original)&&prepare(),"capabilities and tags");
    if(!flag("ready")){std::puts(cli.state()["message"].toString().toUtf8().constData());return;}
    int total=0;
    for(const auto& group:cli.state()["groups"].toList()) total+=int(group.toMap()["options"].toList().size());
    std::printf("Selectable tags = %d\n",total);
    check(real?total>0:total==2&&cli.state()["suggested"].toStringList()==QStringList{"Alisa"},"only selectable tags within group limits");
    const auto cover=content+"/preview.jpg";
    const QString description=QString::fromUtf8("[b]Проверка[/b]\nКавычки \"и пробелы\" — лето!");
    QVariantMap input{{"title",QString::fromUtf8("Моя смена «Июль»")},{"description",description},
                      {"language","russian"},{"tags",QStringList{"Alisa"}}};
    if (QFileInfo(cover).isFile()) input["cover"]=cover;
    const auto sent=[&](){return object(toolDir+"/received.json");};
    cli.execute(input,true);
    check(settle(cli)&&flag("checked")&&object(project)==original,"create dry run preserves project");
    if(!flag("checked"))std::puts(cli.state()["message"].toString().toUtf8().constData());
    if(!real){
        const auto sentArgs=sent()["args"].toArray();
        check(sent()["desc"].toString()==description && sentArgs.contains("--description-file") &&
              sentArgs.contains("--preview")&&sentArgs.contains("--made-with")&&sentArgs.contains("GenryBL")&&
              sentArgs.contains("russian")&&sentArgs.contains("Alisa"),"cover, UTF-8 description, attribution, language, tags");
    }
    auto saved=original;saved["workshopItem"]=remote;
    check(write(project,saved)&&prepare()&&flag("fixed")&&cli.state()["selected"].toString()==remote,"64-bit item restored as a string");
    input.remove("cover");
    cli.execute(input,true);
    check(settle(cli)&&flag("checked")&&object(project)==saved,"update dry run retains existing item");
    if(!flag("checked")) std::puts(cli.state()["message"].toString().toUtf8().constData());
    // No calls to the external uploader below this point.
    if(real)return;
    auto params=sent()["args"].toArray();
    check(params.contains("--content")&&params.contains("--id")&&params.contains(remote)&&!params.contains("--title")
          &&!params.contains("--tags")&&!params.contains("--description-file"),"update with moved content leaves Steam fields alone");
    write(toolDir+"/cache/items.json",QJsonObject{{remote,QJsonObject{{"localPath",content}}}});
    cli.execute(input,true);
    check(settle(cli)&&flag("checked")&&!sent()["args"].toArray().contains("--content"),"matching cache uses ID only");
    scenario("wrong");
    cli.execute(input,false);
    check(settle(cli)&&!flag("success")&&flag("error")&&object(project)==saved,"mismatched result never replaces the ID");
    auto fresh=[&](){return write(project,original)&&prepare();};
    scenario("v10");
    check(fresh(),"CLI 1.0 discovered");
    cli.execute(input,true);
    check(settle(cli)&&flag("checked")&&sent()["args"].toArray().contains("--description")&&sent()["desc"]==description,"1.0 literal description fallback");
    auto invalid=input;invalid["tags"]=QStringList{"Lena","Alisa"};cli.execute(invalid,true);
    check(!cli.busy()&&flag("error")&&!flag("checked"),"group limit invalidates the previous check");
    invalid["tags"]=QStringList{"Service"};cli.execute(invalid,true);
    check(!cli.busy()&&flag("error"),"hidden tag rejected");
    scenario("cancel");
    check(fresh(),"new item fixture");
    cli.execute(input,false);
    check(settle(cli)&&!flag("success")&&!flag("uncertain")&&object(project)==original,"cancel with deleted draft restores project untouched");
    scenario("missing");
    cli.execute(input,false);
    check(settle(cli)&&flag("uncertain")&&!flag("success")&&object(project)["escuPending"].toObject()["itemId"]==remote
          &&!object(project).contains("workshopItem"),"no result despite 100 percent leaves recoverable draft only");
    check(prepare()&&flag("uncertain"),"reopening after interruption cannot duplicate a draft");
    cli.execute(input,false);
    check(!cli.busy()&&flag("error"),"repeat create blocked");
    scenario("partial-list");
    cli.loadItems();
    check(settle(cli)&&!flag("listed")&&cli.state()["items"].toList().isEmpty(),"incomplete account list rejected");
    scenario("ok");
    cli.loadItems();
    check(settle(cli)&&flag("listed")&&cli.state()["items"].toList().size()==1,"only the correct app is offered");
    cli.selectItem("54321");
    check(cli.state()["selected"].toString().isEmpty()&&flag("uncertain"),"unlisted ID is ignored");
    cli.selectItem(remote);
    cli.execute(input,false);
    check(settle(cli)&&flag("success")&&object(project)==saved,"explicit recovery writes confirmed ID, clears journal");
    scenario("partial");
    check(fresh(),"partial fixture");
    cli.execute(input,false);
    check(settle(cli)&&flag("uncertain")&&!flag("success")&&!object(project).contains("workshopItem"),"partial localization is not success");
    scenario("ok");
    check(fresh(),"create fixture");
    cli.execute(input,false);
    check(settle(cli)&&flag("success")&&object(project)==saved,"confirmed create stores exact ID, preserves other fields");
    entry["escuItem"]=remote;
    check(fresh()&&flag("uncertain")&&cli.state()["candidate"]==remote,"old cache suggests recovery before a second create");
    entry.remove("escuItem");
    cli.prepare(entry,{}, {},true);
    check(settle(cli)&&flag("ready"),"demo discovered");
    cli.execute(input,false);
    check(!cli.busy()&&flag("error"),"demo blocks real creation");
    scenario("unsupported");
    check(!prepare()&&flag("error"),"incompatible major version rejected");
    check(!EscuClient::validItem("0")&&!EscuClient::validItem("-5")&&!EscuClient::validItem("18446744073709551616")&&
          !EscuClient::validItem("112\n")&&EscuClient::validItem(remote),"strict uint64 validation");
}
} // namespace

int main(int argc, char** argv) {
    QCoreApplication app(argc,argv);
    if(QCoreApplication::applicationName().compare("ES_Content_Uploader",Qt::CaseInsensitive)==0)
        return fixture(app.arguments());
    if(argc!=1&&argc!=3)return 2;
    run(app.arguments());
    std::printf("RESULT: %d passed, %d failed\n",passed,failed);
    return failed?1:0;
}
