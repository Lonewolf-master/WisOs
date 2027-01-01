// "Show in folder", asked by browsers and other programs: opens our Files there.
// The question has a fixed name on every Linux desktop (org.freedesktop.FileManager1).
// Started by the session when somebody asks, and gone again after a while.
#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusVirtualObject>
#include <QProcess>
#include <QTimer>
#include <QUrl>

static const QString NAME = QStringLiteral("org.freedesktop.FileManager1"), PLACE = QStringLiteral("/org/freedesktop/FileManager1");
static const int MOST = 10;

class Folders : public QDBusVirtualObject {
public:
    explicit Folders(QTimer *idle) : idle(idle) {}

    QString introspect(const QString &) const override {
        QString all = QStringLiteral("<interface name=\"%1\">").arg(NAME);
        for (const char *one : {"ShowFolders", "ShowItems", "ShowItemProperties"})
            all += QStringLiteral("<method name=\"%1\"><arg name=\"URIs\" type=\"as\" direction=\"in\"/><arg name=\"StartupId\" type=\"s\" direction=\"in\"/></method>").arg(QLatin1String(one));
        return all + QStringLiteral("</interface>");
    }

    bool handleMessage(const QDBusMessage &asked, const QDBusConnection &bus) override {
        const QString what = asked.member();
        const bool folders = what == QLatin1String("ShowFolders");
        if (asked.interface() != NAME || asked.signature() != QLatin1String("ass") || (!folders && what != QLatin1String("ShowItems") && what != QLatin1String("ShowItemProperties")))
            return false;
        idle->start();
        // A program that asks for a thousand folders gets ten windows.
        const QStringList all = asked.arguments().value(0).toStringList().mid(0, MOST);
        for (const QString &one : all) {
            const QUrl url(one);
            if (!url.isValid() || url.scheme().isEmpty())
                continue;
            const QString address = url.toString(QUrl::FullyEncoded);
            QProcess::startDetached(QStringLiteral("wisos-files"), folders ? QStringList{address} : QStringList{QStringLiteral("--show"), address});
        }
        bus.send(asked.createReply());
        return true;
    }

private:
    QTimer *idle;
};

int main(int count, char **words) {
    QCoreApplication app(count, words);
    QTimer idle;
    idle.setSingleShot(true);
    idle.setInterval(60000);
    QObject::connect(&idle, &QTimer::timeout, &app, &QCoreApplication::quit);
    Folders folders(&idle);
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.registerVirtualObject(PLACE, &folders) || !bus.registerService(NAME))
        return 1;
    idle.start();
    return app.exec();
}
