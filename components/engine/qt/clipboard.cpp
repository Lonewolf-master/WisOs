// Remembers copied text, for every desktop of ours. KDE has this inside its own desktop.
// Ours answers under the same name, so what asks KDE's (Android apps, for example) works
// with both. Kept in memory only, unless the user chose "Text I copied, also after I log
// out". What a password manager marks as secret is never kept.
#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusVirtualObject>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QProcess>
#include <QStandardPaths>
#include <QTimer>
#include <cstdio>

static const int MOST = 30, LONGEST = 200000;
static const QString NAME = QStringLiteral("org.kde.klipper"), PLACE = QStringLiteral("/klipper");
static const QString FACE = QStringLiteral("org.kde.klipper.klipper"), OURS = QStringLiteral("org.wisos.Clipboard");
static const char HELP[] =
    "Remembers copied text.\n"
    "  wisos-clipboard list        the copied texts as JSON, newest first\n"
    "  wisos-clipboard use NUMBER  puts one of them on the clipboard again\n"
    "  wisos-clipboard forget      forgets all of them\n"
    "  wisos-clipboard serve       the service itself (wisos-clipboard.service)\n";

// What a program says, or hears. One that hangs is ended after three seconds.
static QByteArray run(const QString &program, const QStringList &words, const QByteArray &heard = {}, bool listen = true) {
    QProcess one;
    one.setProcessChannelMode(QProcess::ForwardedErrorChannel);
    // wl-copy stays behind to hold the text; waiting for the end of its words would take forever.
    if (!listen)
        one.setStandardOutputFile(QProcess::nullDevice());
    one.start(program, words);
    if (!one.waitForStarted(3000))
        return {};
    one.write(heard);
    one.closeWriteChannel();
    if (!one.waitForFinished(3000)) {
        one.kill();
        one.waitForFinished(1000);
        return {};
    }
    return listen ? one.readAllStandardOutput() : QByteArray();
}

static void offer(const QString &text) {
    run(QStringLiteral("wl-copy"), {QStringLiteral("--type"), QStringLiteral("text/plain;charset=utf-8")}, text.toUtf8(), false);
}

class Memory {
public:
    Memory() : file(QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/wisos/clipboard.json")) {
        QFile old(file);
        if (!keep() || !old.open(QIODevice::ReadOnly))
            return;
        const QJsonArray found = QJsonDocument::fromJson(old.readAll()).array();
        for (const QJsonValue &one : found)
            if (one.isString() && texts.size() < MOST)
                texts.append(one.toString());
    }

    void add(const QString &text) {
        last = text;
        if (!text.trimmed().isEmpty() && text.size() <= LONGEST) {
            texts.removeAll(text);
            texts.prepend(text);
            texts = texts.mid(0, MOST);
        }
        save();
    }

    void forget() {
        texts.clear();
        last.clear();
        save();
    }

    QStringList texts;
    QString last;

private:
    static bool keep() {
        return run(QStringLiteral("kreadconfig6"), {QStringLiteral("--file"), QStringLiteral("klipperrc"), QStringLiteral("--group"), QStringLiteral("General"),
                                                     QStringLiteral("--key"), QStringLiteral("KeepClipboardContents"), QStringLiteral("--default"), QStringLiteral("false")})
                   .trimmed() == "true";
    }

    void save() const {
        if (texts.isEmpty() || !keep()) {
            QFile::remove(file);
            return;
        }
        QDir().mkpath(QFileInfo(file).path());
        const QString beside = file + QStringLiteral(".new");
        QFile::remove(beside);
        QFile next(beside);
        const QByteArray all = QJsonDocument(QJsonArray::fromStringList(texts)).toJson(QJsonDocument::Compact);
        // Only for this user, from the first moment on. A full disk leaves the old one whole.
        const bool good = next.open(QIODevice::WriteOnly | QIODevice::NewOnly, QFileDevice::ReadOwner | QFileDevice::WriteOwner) && next.write(all) == all.size() && next.flush();
        next.close();
        if (!good || std::rename(QFile::encodeName(beside).constData(), QFile::encodeName(file).constData()) != 0) {
            QFile::remove(beside);
            std::fprintf(stderr, "The copied texts could not be written down.\n");
        }
    }

    const QString file;
};

class Service : public QDBusVirtualObject {
public:
    QString introspect(const QString &) const override {
        return QStringLiteral("<interface name=\"org.kde.klipper.klipper\">"
                              "<method name=\"setClipboardContents\"><arg type=\"s\" direction=\"in\"/></method>"
                              "<method name=\"getClipboardContents\"><arg type=\"s\" direction=\"out\"/></method>"
                              "<method name=\"getClipboardHistoryMenu\"><arg type=\"as\" direction=\"out\"/></method>"
                              "<method name=\"clearClipboardHistory\"/></interface>");
    }

    bool handleMessage(const QDBusMessage &asked, const QDBusConnection &bus) override {
        const QString face = asked.interface(), what = asked.member();
        const QVariantList given = asked.arguments();
        QVariantList answer;
        if (face == OURS && what == QLatin1String("tell") && asked.signature() == QLatin1String("ss")) {
            tell(given[0].toString(), given[1].toString());
        } else if (!face.isEmpty() && face != FACE) {
            return false;
        } else if (what == QLatin1String("setClipboardContents") && asked.signature() == QLatin1String("s")) {
            memory.add(given[0].toString());
            offer(memory.last);
        } else if (what == QLatin1String("getClipboardContents")) {
            // Never "nothing": D-Bus has no such word.
            answer << (memory.last.isNull() ? QStringLiteral("") : memory.last);
        } else if (what == QLatin1String("getClipboardHistoryMenu")) {
            answer << memory.texts;
        } else if (what == QLatin1String("clearClipboardHistory")) {
            memory.forget();
            run(QStringLiteral("wl-copy"), {QStringLiteral("--clear")}, {}, false);
        } else {
            return false;
        }
        bus.send(asked.createReply(answer));
        return true;
    }

private:
    void tell(const QString &state, const QString &text) {
        if (state == QLatin1String("data"))
            memory.add(text);
        else if (state == QLatin1String("secret"))
            memory.last.clear();
        else if (!memory.last.isEmpty())
            // The program that had the text was closed. Keep it there to paste.
            offer(memory.last);
    }

    Memory memory;
};

static int serve() {
    Service service;
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.registerVirtualObject(PLACE, &service) || !bus.registerService(NAME)) {
        std::fprintf(stderr, "Somebody else remembers copied texts already.\n");
        return 1;
    }
    QProcess watching;
    watching.setProcessChannelMode(QProcess::ForwardedChannels);
    const auto watch = [&watching] {
        watching.start(QStringLiteral("wl-paste"), {QStringLiteral("--type"), QStringLiteral("text"), QStringLiteral("--watch"), QCoreApplication::applicationFilePath(), QStringLiteral("tell")});
    };
    // Only the watching starts again. What is remembered stays.
    QObject::connect(&watching, &QProcess::stateChanged, &watching, [&](QProcess::ProcessState now) {
        if (now != QProcess::NotRunning)
            return;
        std::fprintf(stderr, "The watching ended and starts again.\n");
        QTimer::singleShot(1000, &watching, watch);
    });
    watch();
    const int done = QCoreApplication::exec();
    watching.disconnect();
    return done;
}

// The answer of the service; an empty list of words is an answer too.
static bool call(const QString &what, const QVariantList &words, QVariantList *answer = nullptr, const QString &face = FACE) {
    QDBusMessage question = QDBusMessage::createMethodCall(NAME, PLACE, face, what);
    question.setArguments(words);
    const QDBusMessage said = QDBusConnection::sessionBus().call(question, QDBus::Block, 8000);
    if (said.type() != QDBusMessage::ReplyMessage) {
        std::fprintf(stderr, "%s\n", qPrintable(said.errorMessage()));
        return false;
    }
    if (answer)
        *answer = said.arguments();
    return true;
}

static bool remembered(QStringList *texts) {
    QVariantList answer;
    if (!call(QStringLiteral("getClipboardHistoryMenu"), {}, &answer) || answer.isEmpty())
        return false;
    *texts = answer[0].toStringList();
    return true;
}

// Called by wl-paste for each new text, which comes in from the front.
static bool tell() {
    QFile in;
    QByteArray all;
    if (in.open(stdin, QIODevice::ReadOnly)) {
        // A long text comes in several pieces.
        for (QByteArray piece; all.size() < LONGEST * 4 && !(piece = in.read(LONGEST * 4 - all.size())).isEmpty();)
            all += piece;
    }
    QString state = qEnvironmentVariable("CLIPBOARD_STATE", QStringLiteral("data")), text = QString::fromUtf8(all).remove(QChar(0));
    if (state == QLatin1String("data") && run(QStringLiteral("wl-paste"), {QStringLiteral("--list-types")}).contains("x-kde-passwordManagerHint")) {
        state = QStringLiteral("secret");
        text = QStringLiteral("");
    }
    return call(QStringLiteral("tell"), {state, text}, nullptr, OURS);
}

int main(int count, char **words) {
    QCoreApplication app(count, words);
    const QStringList asked = app.arguments().mid(1);
    const QString what = asked.value(0);
    if (asked.size() == 1 && what == QLatin1String("serve"))
        return serve();
    if (asked.size() == 1 && what == QLatin1String("tell"))
        return tell() ? 0 : 1;
    if (asked.size() == 1 && what == QLatin1String("forget"))
        return call(QStringLiteral("clearClipboardHistory"), {}) ? 0 : 1;
    QStringList texts;
    if (asked.size() == 1 && what == QLatin1String("list")) {
        if (!remembered(&texts))
            return 1;
        std::printf("%s\n", QJsonDocument(QJsonArray::fromStringList(texts)).toJson(QJsonDocument::Compact).constData());
        return 0;
    }
    bool number = false;
    const int which = asked.value(1).toInt(&number);
    if (asked.size() == 2 && what == QLatin1String("use") && number && which >= 0)
        return remembered(&texts) && which < texts.size() && call(QStringLiteral("setClipboardContents"), {texts[which]}) ? 0 : 1;
    std::fputs(HELP, stderr);
    return 2;
}
