// One chosen key, such as F9, that is held down in any program. KDE's service for key
// combinations watches it and tells only about this one: nobody can read here what is typed.
#pragma once
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QKeySequence>
#include <QObject>
#include <QStringList>

class PressedKey : public QObject {
    Q_OBJECT
    // In Qt's numbers. 0: none, and the key belongs to the programs again.
    Q_PROPERTY(int key READ wanted WRITE want NOTIFY changed)
    Q_PROPERTY(bool down MEMBER down NOTIFY changed)

public:
    explicit PressedKey(QObject *parent = nullptr) : QObject(parent) {
        qDBusRegisterMetaType<QList<int>>();
        const QString place = QStringLiteral("/component/wisos_speech"), face = QStringLiteral("org.kde.kglobalaccel.Component");
        auto bus = QDBusConnection::sessionBus();
        bus.connect(service(), place, face, QStringLiteral("globalShortcutPressed"), this, SLOT(pressed(QString, QString, qlonglong)));
        bus.connect(service(), place, face, QStringLiteral("globalShortcutReleased"), this, SLOT(released(QString, QString, qlonglong)));
    }

    int wanted() const { return key; }

    void want(int now) {
        if (now == key)
            return;
        key = now;
        down = false;
        emit changed();
        if (key)
            send(QStringLiteral("doRegister"), {me()});
        // 2: it is in use. 4: this key and not the one that was kept.
        send(QStringLiteral("setShortcut"), {me(), QVariant::fromValue(key ? QList<int>{key} : QList<int>{}), QVariant::fromValue(uint(key ? 6 : 4))});
        if (!key)
            send(QStringLiteral("setInactive"), {me()});
    }

    // Answers with "free" or "taken"; nothing is changed by it.
    Q_INVOKABLE void ask(int which) {
        auto *wait = new QDBusPendingCallWatcher(send(QStringLiteral("action"), {which}), this);
        connect(wait, &QDBusPendingCallWatcher::finished, this, [this, which](QDBusPendingCallWatcher *ready) {
            ready->deleteLater();
            const QDBusPendingReply<QStringList> said = *ready;
            const QStringList owner = said.isError() ? QStringList() : said.value();
            if (said.isError())
                emit taken(which, QString());
            else if (owner.size() >= 4 && owner[0] != me()[0])
                emit taken(which, owner[3].isEmpty() ? owner[2] : owner[3]);
            else
                emit free(which);
        });
    }

    Q_INVOKABLE QString words(int which) const { return QKeySequence(which).toString(QKeySequence::NativeText); }

signals:
    void changed();
    void free(int which);
    void taken(int which, const QString &owner);

private slots:
    void pressed(const QString &, const QString &what, qlonglong) { turn(what, true); }
    void released(const QString &, const QString &what, qlonglong) { turn(what, false); }

private:
    static QString service() { return QStringLiteral("org.kde.kglobalaccel"); }
    static QStringList me() { return {QStringLiteral("wisos-speech"), QStringLiteral("speak"), QStringLiteral("WisOs"), tr("Speak instead of typing")}; }

    void turn(const QString &what, bool now) {
        if (what != me()[1] || !key || now == down)
            return;
        down = now;
        emit changed();
    }

    static QDBusPendingCall send(const QString &what, const QVariantList &words) {
        QDBusMessage message = QDBusMessage::createMethodCall(service(), QStringLiteral("/kglobalaccel"), QStringLiteral("org.kde.KGlobalAccel"), what);
        message.setArguments(words);
        return QDBusConnection::sessionBus().asyncCall(message);
    }

    int key = 0;
    bool down = false;
};
