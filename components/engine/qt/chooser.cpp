// Browsers and closed-off programs ask for files through a fixed question of the Linux
// desktop (org.freedesktop.impl.portal.FileChooser). This hands it to our own window for
// choosing files, and brings back the addresses of what was chosen.
#include <QCoreApplication>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusVariant>
#include <QDBusVirtualObject>
#include <QFileInfo>
#include <QHash>
#include <QProcess>
#include <QTimer>
#include <QUrl>

static const QString NAME = QStringLiteral("org.freedesktop.impl.portal.desktop.wisos"), PLACE = QStringLiteral("/org/freedesktop/portal/desktop");
static const QString FACE = QStringLiteral("org.freedesktop.impl.portal.FileChooser"), REQUEST = QStringLiteral("org.freedesktop.impl.portal.Request");

// A path arrives as bytes with a zero at the end.
static QString path(const QVariant &value) {
    QByteArray bytes = value.toByteArray();
    while (bytes.endsWith('\0'))
        bytes.chop(1);
    return QString::fromUtf8(bytes);
}

// Each filter: a name, and its rules as (0, "*.png") or (1, "image/png"). All are offered
// together; what fits none of them is pale.
static QStringList rules(const QVariant &value) {
    QStringList all;
    if (value.userType() != qMetaTypeId<QDBusArgument>())
        return all;
    const QDBusArgument in = value.value<QDBusArgument>();
    if (in.currentSignature() != QLatin1String("a(sa(us))"))
        return all;
    in.beginArray();
    while (!in.atEnd()) {
        QString name;
        in.beginStructure();
        in >> name;
        in.beginArray();
        while (!in.atEnd()) {
            uint kind = 0;
            QString rule;
            in.beginStructure();
            in >> kind >> rule;
            in.endStructure();
            all << rule;
        }
        in.endArray();
        in.endStructure();
    }
    in.endArray();
    return all;
}

class Chooser : public QDBusVirtualObject {
public:
    explicit Chooser(QTimer *idle) : idle(idle) {}

    QString introspect(const QString &at) const override {
        if (at != PLACE)
            return {};
        QString all = QStringLiteral("<interface name=\"%1\">").arg(FACE);
        for (const char *one : {"OpenFile", "SaveFile", "SaveFiles"})
            all += QStringLiteral("<method name=\"%1\"><arg name=\"handle\" type=\"o\" direction=\"in\"/><arg name=\"app_id\" type=\"s\" direction=\"in\"/>"
                                  "<arg name=\"parent_window\" type=\"s\" direction=\"in\"/><arg name=\"title\" type=\"s\" direction=\"in\"/>"
                                  "<arg name=\"options\" type=\"a{sv}\" direction=\"in\"/><arg name=\"response\" type=\"u\" direction=\"out\"/>"
                                  "<arg name=\"results\" type=\"a{sv}\" direction=\"out\"/></method>")
                       .arg(QLatin1String(one));
        return all + QStringLiteral("</interface>");
    }

    bool handleMessage(const QDBusMessage &asked, const QDBusConnection &bus) override {
        if (asked.interface() == REQUEST && asked.member() == QLatin1String("Close")) {
            // The program that asked is gone, so its window goes too.
            if (QProcess *one = open.value(asked.path()))
                one->terminate();
            bus.send(asked.createReply());
            return true;
        }
        const QString what = asked.member();
        const bool opens = what == QLatin1String("OpenFile"), many = what == QLatin1String("SaveFiles");
        if (asked.path() != PLACE || asked.interface() != FACE || asked.signature() != QLatin1String("osssa{sv}") || (!opens && !many && what != QLatin1String("SaveFile")))
            return false;
        const QString handle = asked.arguments().at(0).value<QDBusObjectPath>().path(), title = asked.arguments().at(3).toString();
        const QVariantMap options = qdbus_cast<QVariantMap>(asked.arguments().at(4));
        QString start = path(options.value(QStringLiteral("current_folder")));
        if (start.isEmpty())
            start = qEnvironmentVariable("HOME", QStringLiteral("/"));
        const bool folder = many || (opens && options.value(QStringLiteral("directory")).toBool());
        QStringList words;
        if (!title.isEmpty())
            words << QStringLiteral("--title=") + title;
        if (folder) {
            words << QStringLiteral("--getexistingdirectory") << start;
        } else if (opens) {
            words << QStringLiteral("--separate-output");
            if (options.value(QStringLiteral("multiple")).toBool())
                words << QStringLiteral("--multiple");
            words << QStringLiteral("--getopenfilename") << start << rules(options.value(QStringLiteral("filters"))).join(QLatin1Char(' '));
        } else {
            const QString file = path(options.value(QStringLiteral("current_file")));
            // Only a name: a program must not choose the folder with it.
            const QString name = options.value(QStringLiteral("current_name")).toString().section(QLatin1Char('/'), -1);
            words << QStringLiteral("--getsavefilename") << (file.isEmpty() ? start + QLatin1Char('/') + name : file);
        }
        QStringList names;
        if (many) {
            const QVariant files = options.value(QStringLiteral("files"));
            if (files.userType() == qMetaTypeId<QDBusArgument>()) {
                for (const QByteArray &one : qdbus_cast<QByteArrayList>(files))
                    names << path(one).section(QLatin1Char('/'), -1);
            }
        }
        asked.setDelayedReply(true);
        idle->stop();
        auto *window = new QProcess;
        open.insert(handle, window);
        auto end = [this, asked, bus, window, handle, many, names](uint code) {
            if (open.value(handle) != window)
                return;
            open.remove(handle);
            QStringList found;
            const QStringList lines = QString::fromUtf8(window->readAllStandardOutput()).split(QLatin1Char('\n'), Qt::SkipEmptyParts);
            for (const QString &line : lines) {
                if (!many)
                    found << QUrl::fromLocalFile(line).toString(QUrl::FullyEncoded);
            }
            if (many && !lines.isEmpty()) {
                for (const QString &name : names)
                    found << QUrl::fromLocalFile(free(lines.first(), name)).toString(QUrl::FullyEncoded);
            }
            QVariantMap results;
            if (code == 0 && found.isEmpty())
                code = 1;
            if (code == 0) {
                results.insert(QStringLiteral("uris"), found);
                results.insert(QStringLiteral("writable"), true);
            }
            bus.send(asked.createReply({QVariant::fromValue(code), QVariant::fromValue(results)}));
            window->deleteLater();
            if (open.isEmpty())
                idle->start();
        };
        QObject::connect(window, &QProcess::finished, this, [end](int code, QProcess::ExitStatus how) { end(how == QProcess::NormalExit ? (code == 0 ? 0 : code == 1 ? 1 : 2) : 2); });
        QObject::connect(window, &QProcess::errorOccurred, this, [end](QProcess::ProcessError what) {
            if (what == QProcess::FailedToStart)
                end(2);
        });
        window->setProcessChannelMode(QProcess::ForwardedErrorChannel);
        window->start(qEnvironmentVariable("WISOS_KDIALOG", QStringLiteral("/usr/local/bin/kdialog")), words);
        return true;
    }

private:
    // Several files into one folder: none may land on a file that is there.
    static QString free(const QString &folder, const QString &name) {
        const QString stem = name.contains(QLatin1Char('.')) ? name.section(QLatin1Char('.'), 0, -2) : name;
        const QString end = name.contains(QLatin1Char('.')) ? QLatin1Char('.') + name.section(QLatin1Char('.'), -1) : QString();
        QString one = folder + QLatin1Char('/') + name;
        for (int i = 1; QFileInfo::exists(one); i++)
            one = QStringLiteral("%1/%2 (%3)%4").arg(folder, stem, QString::number(i), end);
        return one;
    }

    QTimer *idle;
    QHash<QString, QProcess *> open;
};

int main(int count, char **words) {
    QCoreApplication app(count, words);
    QTimer idle;
    idle.setSingleShot(true);
    idle.setInterval(120000);
    QObject::connect(&idle, &QTimer::timeout, &app, &QCoreApplication::quit);
    Chooser chooser(&idle);
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.registerVirtualObject(PLACE, &chooser, QDBusConnection::SubPath) || !bus.registerService(NAME))
        return 1;
    idle.start();
    return app.exec();
}
