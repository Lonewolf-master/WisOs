// The fingers that open the lock screen, through the service that Linux has for readers
// (fprintd). It keeps the prints, compares them, and asks for the password itself before it
// takes or forgets one. No picture of a finger ever comes here: only names and "once more".
#pragma once
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QDBusPendingCallWatcher>
#include <QDBusVariant>
#include <QObject>
#include <QStringList>
#include <functional>

class Fingers : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool there READ isThere NOTIFY changed)
    // Names as the service has them, such as "right-index-finger".
    Q_PROPERTY(QStringList all MEMBER all NOTIFY changed)
    // "", ask (the password), touch, or drop (one is being forgotten).
    Q_PROPERTY(QString phase MEMBER phase NOTIFY changed)
    // The last answer of the reader, or why it ended.
    Q_PROPERTY(QString said MEMBER said NOTIFY changed)
    Q_PROPERTY(int stages MEMBER stages NOTIFY changed)
    Q_PROPERTY(int passed MEMBER passed NOTIFY changed)

public:
    explicit Fingers(QObject *parent = nullptr) : QObject(parent) {}

    // Somebody closed the page: the reader is for the lock screen again.
    ~Fingers() override {
        if (phase == QLatin1String("touch"))
            bus().send(message(device, DEVICE(), QStringLiteral("EnrollStop"), {}));
        if (!phase.isEmpty())
            bus().send(message(device, DEVICE(), QStringLiteral("Release"), {}));
    }

    bool isThere() const { return !device.isEmpty(); }

    Q_INVOKABLE void add(const QString &finger) {
        if (!claim(QStringLiteral("ask")))
            return;
        passed = 0;
        emit changed();
        call(DEVICE(), QStringLiteral("Claim"), {QString()}, [this, finger](const QDBusMessage &answer) {
            if (bad(answer))
                return end(QStringLiteral("busy"), false);
            call(DEVICE(), QStringLiteral("EnrollStart"), {finger}, [this](const QDBusMessage &begun) {
                if (bad(begun))
                    return end(QStringLiteral("refused"), true);
                phase = QStringLiteral("touch");
                emit changed();
            });
        });
    }

    Q_INVOKABLE void stop() {
        if (phase != QLatin1String("touch"))
            return;
        call(DEVICE(), QStringLiteral("EnrollStop"), {}, [this](const QDBusMessage &) { end(QString(), true); });
    }

    Q_INVOKABLE void remove(const QString &finger) {
        if (!all.contains(finger) || !claim(QStringLiteral("drop")))
            return;
        call(DEVICE(), QStringLiteral("Claim"), {QString()}, [this, finger](const QDBusMessage &answer) {
            if (bad(answer))
                return end(QStringLiteral("busy"), false);
            call(DEVICE(), QStringLiteral("DeleteEnrolledFinger"), {finger}, [this](const QDBusMessage &gone) { end(bad(gone) ? QStringLiteral("refused") : QString(), true); });
        });
    }

public slots:
    void refresh() {
        ask(QStringLiteral("/net/reactivated/Fprint/Manager"), QStringLiteral("net.reactivated.Fprint.Manager"), QStringLiteral("GetDefaultDevice"), {}, [this](const QDBusMessage &answer) {
            const QString now = bad(answer) ? QString() : answer.arguments().value(0).value<QDBusObjectPath>().path();
            if (now != device) {
                if (!device.isEmpty())
                    bus().disconnect(SERVICE(), device, DEVICE(), QStringLiteral("EnrollStatus"), this, SLOT(told(QString, bool)));
                device = now;
                if (!device.isEmpty())
                    bus().connect(SERVICE(), device, DEVICE(), QStringLiteral("EnrollStatus"), this, SLOT(told(QString, bool)));
            }
            if (device.isEmpty()) {
                all.clear();
                emit changed();
                return;
            }
            call(QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("Get"), {DEVICE(), QStringLiteral("num-enroll-stages")}, [this](const QDBusMessage &many) {
                stages = bad(many) ? 0 : many.arguments().value(0).value<QDBusVariant>().variant().toInt();
                emit changed();
            });
            // No finger yet counts as a fault there.
            call(DEVICE(), QStringLiteral("ListEnrolledFingers"), {QString()}, [this](const QDBusMessage &names) {
                all = bad(names) ? QStringList() : names.arguments().value(0).toStringList();
                emit changed();
            });
        });
    }

signals:
    void changed();

private slots:
    void told(const QString &result, bool done) {
        if (phase != QLatin1String("touch"))
            return;
        said = result;
        if (result == QLatin1String("enroll-stage-passed") || result == QLatin1String("enroll-completed"))
            ++passed;
        emit changed();
        if (done)
            call(DEVICE(), QStringLiteral("EnrollStop"), {}, [this, result](const QDBusMessage &) { end(result, true); });
    }

private:
    using Then = std::function<void(const QDBusMessage &)>;
    static QString SERVICE() { return QStringLiteral("net.reactivated.Fprint"); }
    static QString DEVICE() { return QStringLiteral("net.reactivated.Fprint.Device"); }
    static QDBusConnection bus() { return QDBusConnection::systemBus(); }
    static bool bad(const QDBusMessage &answer) { return answer.type() != QDBusMessage::ReplyMessage; }

    bool claim(const QString &what) {
        if (!phase.isEmpty() || device.isEmpty())
            return false;
        phase = what;
        said.clear();
        emit changed();
        return true;
    }

    void end(const QString &why, bool release) {
        if (release)
            call(DEVICE(), QStringLiteral("Release"), {}, [](const QDBusMessage &) {});
        phase.clear();
        said = why;
        emit changed();
        refresh();
    }

    static QDBusMessage message(const QString &place, const QString &face, const QString &what, const QVariantList &words) {
        QDBusMessage one = QDBusMessage::createMethodCall(SERVICE(), place, face, what);
        one.setArguments(words);
        one.setInteractiveAuthorizationAllowed(true);
        return one;
    }

    void call(const QString &face, const QString &what, const QVariantList &words, const Then &then) { ask(device, face, what, words, then); }

    void ask(const QString &place, const QString &face, const QString &what, const QVariantList &words, const Then &then) {
        // Somebody may need time to type the password.
        auto *wait = new QDBusPendingCallWatcher(bus().asyncCall(message(place, face, what, words), 180000), this);
        connect(wait, &QDBusPendingCallWatcher::finished, this, [then](QDBusPendingCallWatcher *ready) {
            ready->deleteLater();
            then(ready->reply());
        });
    }

    QString device, phase, said;
    QStringList all;
    int stages = 0, passed = 0;
};
