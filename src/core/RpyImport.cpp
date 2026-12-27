#include "RpyImport.h"
#include "AudioPath.h"
#include "Compiler.h"
#include "Tr.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QRegularExpression>
#include <QStringConverter>

namespace gb {
namespace {
using Re = QRegularExpression;

QString statement(QString line)
{
    QChar quote;
    bool escaped=false;
    for (int i=0; i<line.size(); ++i) {
        QChar c=line[i];
        if (escaped) { escaped=false; continue; }
        if (c=='\\') { escaped=true; continue; }
        if (!quote.isNull()) { if(c==quote) quote=QChar(); continue; }
        if (c=='"' || c=='\'') quote=c;
        if (c=='#') { line.truncate(i); break; }
    }
    return line.trimmed();
}

// Do not turn expressions in dialogue into executable interpolations.
QString literal(const QString& quoted)
{
    QString text;
    for (int i=1;i+1<quoted.size();++i) {
        QChar ch=quoted[i];
        if(ch=='\\' && i+2<quoted.size()) {
            ch=quoted[++i];
            if(ch=='n'||ch=='t'||ch=='r') ch=' ';
        }
        if(ch=='[') {
            if(i+1<quoted.size()&&quoted[i+1]=='[') ++i;
            text+='[';
        }
        text+=ch;
    }
    return text.trimmed();
}

bool inside(const QString& root,const QString& path)
{
    const QString rel=QDir(root).relativeFilePath(path);
    return !rel.isEmpty()&&!QDir::isAbsolutePath(rel)&&rel!=".."&&!rel.startsWith("../");
}
} // namespace

RpyImport readRpy(const QString& source)
{
    RpyImport out;
    const QFileInfo file(source);
    out.name=file.completeBaseName().simplified().left(72);
    if(file.suffix().compare("rpy",Qt::CaseInsensitive)!=0) {
        out.error=gbTr("Нужен исходный файл .rpy. Файл .rpyc уже собран для игры, смена кодировки или расширения не поможет.");
        return out;
    }
    QFile f(source);
    if(!file.isFile() || !f.open(QIODevice::ReadOnly)){
        out.error=gbTr("Не удалось прочитать сценарий. Проверь доступ к файлу.");
        return out;
    }
    constexpr qint64 limit=8*1024*1024;
    const auto bytes=f.read(limit+1);
    if(bytes.size()>limit) { out.error=gbTr("Сценарий больше 8 МБ. Раздели его на главы и открой одну из них.");return out; }
    const bool utf16=bytes.startsWith("\xff\xfe") || bytes.startsWith("\xfe\xff");
    QStringDecoder decoder(utf16?QStringConverter::Utf16:QStringConverter::Utf8,QStringConverter::Flag::Stateless);
    QString text=decoder.decode(bytes);
    if(decoder.hasError()||text.contains(QChar(0))||bytes.startsWith("RENPY RPC")){
        out.error=gbTr("Это не текстовый сценарий. Открой исходный .rpy в Блокноте и сохрани копию в UTF-8.");
        return out;
    }
    text.replace("\r\n","\n").replace('\r','\n').replace(QChar(0x2028),'\n').replace(QChar(0x2029),'\n');
    const QString root=file.canonicalPath();
    auto asset=[&](QString src,QString dest)->QString{
        src=src.replace('\\','/');
        if(src.startsWith("mods/"+QDir(root).dirName()+"/")) src=src.section('/',2);
        if(src.isEmpty()||src.startsWith('/')||src.contains(':')||src.split('/').contains("..")||src.contains('[')||src.contains('{')) return {};
        const QFileInfo actual(QDir(root).filePath(src));
        const QString path=actual.canonicalFilePath();
        if(!actual.isFile()||actual.isSymLink()||path.isEmpty()||!inside(root,path))return {};
        const QString ext=actual.suffix().toLower();
        if(dest.isEmpty()){
            static const QSet<QString> audio{"ogg","mp3","wav","opus","flac"};
            if(!audio.contains(ext)) return {};
            dest=src.startsWith("audio/")?QDir::cleanPath(src):"audio/"+actual.fileName();
        }else{
            static const QSet<QString> pictures{"jpg","jpeg","png","webp"};
            if(!pictures.contains(ext))return {};
            dest="images/"+dest.toLower()+"."+ext;
        }
        if(out.assets.contains(dest)&&out.assets.value(dest)!=path)return {};
        out.assets.insert(dest,path);
        return dest;
    };

    static const QString q=QStringLiteral(R"re(("(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*'))re");
    static const Re label(R"(^label\s+([a-zA-Z_]\w*)\s*:$)");
    static const Re go(R"(^(jump|call)\s+([a-zA-Z_]\w*)(?:\s+from\s+\w+)?$)");
    static const Re scene(R"(^(scene|show|hide)\s+([a-zA-Z_]\w*(?:\s+\w+)*?)(?:\s+at\s+(\w+))?(?:\s+with\s+(\w+))?$)");
    static const Re unsupportedShow(R"(\b(expression|screen|as|at|with|onlayer|behind|zorder)\b)");
    static const Re pause(R"(^pause(?:\s+(\d+(?:\.\d+)?))?$)");
    static const Re transition(R"(^with\s+([a-zA-Z_]\w*)$)");
    static const Re say("^([a-zA-Z_]\\w*\\s+)?"+q+"$");
    static const Re option("^"+q+"\\s*:$");
    static const Re defineImage("^image\\s+([a-zA-Z_]\\w*(?:\\s+\\w+)*)\\s*=\\s*"+q+"$");
    static const Re play("^(play|stop)\\s+(music|sound|ambience)(?:\\s+(.+))?$");
    static const Re builtin(R"(^([a-zA-Z_]\w*)(?:\s+(?:(?:fadein|fadeout)\s+[\d.]+|loop|noloop))*$)");
    const QMap<QString,QString> names{{"us","Ульяна"},{"dv","Алиса"},{"sl","Славя"},{"un","Лена"},
                                     {"mi","Мику"},{"me","Семён"},{"mt","Ольга Дмитриевна"}};
    QStringList script;
    bool labelled=false, fallthrough=false;
    const bool explicitStart=text.contains(Re(QStringLiteral("(?m)^label\\s+start\\s*:")));
    int skip=-1, number=0;
    struct Menu {int indent, start, choices;};
    QList<Menu> menus;
    auto append=[&](const QString& line){
        script << QString(menus.size()*4,' ')+line;
        if(menus.isEmpty())fallthrough=true;
        ++out.statements;
    };
    auto closeMenu=[&](){
        auto m=menus.takeLast();
        if(!m.choices)script[m.start]="# "+script[m.start].trimmed();
        else append("конецвыбора");
    };
    auto comment=[&](const QString& line, bool warn=true){
        const QString msg=QString::number(number)+"  "+line;
        script << "# Ren'Py "+msg;
        if(warn)out.warnings << msg;
    };
    for(const QString& raw:text.split('\n')){
        ++number;
        const QString s=statement(raw);
        if(s.isEmpty()) {
            if(raw.trimmed().startsWith('#'))script<<raw.trimmed();
            continue;
        }
        int indent=0;
        for(QChar c:raw) {if(!c.isSpace())break;indent+=c=='\t'?4:1;}
        if(skip>=0&&indent>skip){comment(s,false);continue;}
        skip=-1;
        while(!menus.isEmpty()&&indent<=menus.last().indent)closeMenu();
        if(const auto m=label.match(s);m.hasMatch()&&indent==0) {
            if(fallthrough)append("переход "+m.captured(1));
            const QString name=m.captured(1);
            if(!labelled&&!explicitStart&&name!="start")script<<": start"<<"переход "+name;
            script << "" << ": "+name;
            labelled=true;fallthrough=false;
            continue;
        }
        if(const auto m=defineImage.match(s);m.hasMatch()){
            const QString fileName=m.captured(2).sliced(1,m.captured(2).size()-2);
            if(asset(fileName,m.captured(1).simplified()).isEmpty())comment(s);
            continue;
        }
        if(s=="menu:"){
            menus.append({indent,int(script.size()),0});
            script<<QString((menus.size()-1)*4,' ')+"выбор";
            continue;
        }
        if(const auto m=option.match(s);m.hasMatch()&&!menus.isEmpty()){
            const QString caption=literal(m.captured(1));
            if(caption.isEmpty()||caption.contains("->")||caption.contains('|')||caption.contains('[')){
                skip=indent;comment(s);continue;
            }
            script<<QString((menus.size()-1)*4,' ')+"- "+caption;
            ++menus.last().choices;
            continue;
        }
        if(s.endsWith(':')){comment(s);skip=indent;continue;}
        if(const auto m=say.match(s);m.hasMatch()){
            const QString who=m.captured(1).trimmed(), t=literal(m.captured(2));
            if(t.isEmpty()){comment(s);continue;}
            if(who.isEmpty()||who=="narrator")append("текст "+t);
            else if(who=="th")append("мысль "+t);
            else if(isCommandName(normalizeCommand(who)))comment(s);
            else append(names.value(who,who)+": "+t);
            continue;
        }
        if(const auto m=go.match(s);m.hasMatch()){
            const bool jump=m.captured(1)=="jump";
            append((jump?QStringLiteral("переход "):QStringLiteral("вызов "))+m.captured(2));
            if(menus.isEmpty())fallthrough=!jump;
            continue;
        }
        if(s=="return"){append("конецсцены");if(menus.isEmpty())fallthrough=false;continue;}
        if(s=="window hide"||s=="window show"){append(s=="window hide"?"окноскрыть":"окнопоказать");continue;}
        if(const auto m=pause.match(s);m.hasMatch()){
            if(m.captured(1).isEmpty())append("текст {w}");
            else append("пауза "+m.captured(1));
            continue;
        }
        if(const auto m=transition.match(s);m.hasMatch()&&isEffect(m.captured(1))){
            append("эффект "+m.captured(1));continue;
        }
        if(const auto m=scene.match(s);m.hasMatch()){
            const QString cmd=m.captured(1), image=m.captured(2).simplified(), pos=m.captured(3), fx=m.captured(4);
            if(unsupportedShow.match(image).hasMatch()||(!pos.isEmpty()&&(!isPosition(pos)||cmd!="show"))||
               (!fx.isEmpty()&&!isEffect(fx))){comment(s);continue;}
            QString line;
            if(cmd=="show")line="показать "+image+(pos.isEmpty()?QString():" "+pos);
            else if(cmd=="hide")line="убрать "+image;
            else if(image.startsWith("bg "))line="фон "+image.mid(3);
            else if(image.startsWith("cg "))line="цг "+image.mid(3);
            else if(image=="black"||image=="white")line="фон "+image;
            else {comment(s);continue;}
            if(!fx.isEmpty())line+=' '+fx;
            else if(cmd=="show")line+=" none";
            append(line);
            continue;
        }
        if(const auto m=play.match(s);m.hasMatch()){
            const QString ch=m.captured(2), rest=m.captured(3);
            if(m.captured(1)=="stop"){append("stop"+ch);continue;}
            const auto arg=parseAudioPath(rest);
            const QString flags=ch=="sound"||arg.options.isEmpty()?QString():" "+arg.options;
            if(builtin.match(rest).hasMatch()){
                const QString word=rest.section(' ',0,0);
                if(ch=="music")append("музыка "+rest);
                else if(ch=="sound")append("звук "+word);
                else append("атмосфера "+rest);
                continue;
            }
            const auto rel=asset(arg.file,{});
            if(rel.isEmpty()){comment(s);continue;}
            const QString command=ch=="music"?"музыкафайл ":ch=="sound"?"звукфайл ":"атмосфера ";
            append(command+"\""+rel+"\""+flags);
            continue;
        }
        comment(s);
    }
    while(!menus.isEmpty())closeMenu();
    if(!out.statements){
        out.error=gbTr("Не нашёл реплик или команд истории. Выбери .rpy со сценами. Исходник остался на месте.");
        return out;
    }
    if(!labelled)script.prepend(": start");
    out.story=script.join('\n')+'\n';
    return out;
}
} // namespace gb
