// The people who use this PC, through the service that Linux has for it (accountsservice).
// That service asks for an administrator's password itself; nothing here decides who may.
// A password is made unreadable here and goes straight to the service: never into a file
// and never into the words of a program, where other users could see it.
#pragma once
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QDBusPendingCallWatcher>
#include <QDBusReply>
#include <QObject>
#include <QVariantList>
#include <algorithm>
#include <crypt.h>
#include <cstdlib>
#include <functional>
#include <grp.h>
#include <memory>
#include <pwd.h>
#include <string.h>
#include <unistd.h>

class People : public QObject {
    Q_OBJECT
    // Each: id, name (to sign in), full, admin, me, locked.
    Q_PROPERTY(QVariantList all MEMBER all NOTIFY changed)
    Q_PROPERTY(bool busy MEMBER busy NOTIFY changed)

public:
    explicit People(QObject *parent = nullptr) : QObject(parent) {
        for (const char *news : {"UserAdded", "UserDeleted"})
            QDBusConnection::systemBus().connect(SERVICE(), HOME(), SERVICE(), QLatin1String(news), this, SLOT(refresh()));
    }

    // The name to sign in with, made from the real one; free, and no name the system uses.
    Q_INVOKABLE QString freeName(const QString &full) const {
        QString plain;
        const QString apart = full.normalized(QString::NormalizationForm_KD).toLower();
        for (const QChar one : apart) {
            if ((one >= QLatin1Char('a') && one <= QLatin1Char('z')) || (one.unicode() < 128 && one.isDigit() && !plain.isEmpty()))
                plain += one;
            else if (one.isSpace() && !plain.isEmpty())
                break;
        }
        plain = plain.isEmpty() ? QStringLiteral("person") : plain.left(24);
        QString name = plain;
        for (int number = 2; getpwnam(name.toLatin1().constData()) || getgrnam(name.toLatin1().constData()); ++number)
            name = plain + QString::number(number);
        return name;
    }

    Q_INVOKABLE void add(const QString &full, const QString &password, bool admin) {
        const QString hidden = hide(password), real = full.trimmed();
        if (real.isEmpty() || !fits(real) || hidden.isEmpty())
            return tell(false);
        // Without a password the new account is locked, so stopping halfway opens nothing.
        call(HOME(), SERVICE(), QStringLiteral("CreateUser"), {freeName(real), real, admin ? 1 : 0}, [this, hidden](const QDBusMessage &said) {
            const QString place = said.arguments().value(0).value<QDBusObjectPath>().path();
            call(place, USER(), QStringLiteral("SetPassword"), {hidden, QString()});
        });
    }

    Q_INVOKABLE void setPassword(const QString &id, const QString &password) {
        const QString hidden = hide(password);
        if (hidden.isEmpty() || one(id).isEmpty())
            return tell(false);
        call(path(id), USER(), QStringLiteral("SetPassword"), {hidden, QString()});
    }

    Q_INVOKABLE void setFull(const QString &id, const QString &full) {
        if (full.trimmed().isEmpty() || !fits(full) || one(id).isEmpty())
            return tell(false);
        call(path(id), USER(), QStringLiteral("SetRealName"), {full.trimmed()});
    }

    Q_INVOKABLE void setAdmin(const QString &id, bool on) {
        if (one(id).isEmpty() || (!on && last(id)))
            return tell(false);
        call(path(id), USER(), QStringLiteral("SetAccountType"), {on ? 1 : 0});
    }

    // Not the one who asks, and not the last one who may look after this PC.
    Q_INVOKABLE void remove(const QString &id, bool files) {
        const QVariantMap who = one(id);
        if (who.isEmpty() || who[QStringLiteral("me")].toBool() || last(id))
            return tell(false);
        call(HOME(), SERVICE(), QStringLiteral("DeleteUser"), {id.toLongLong(), files});
    }

    Q_INVOKABLE bool last(const QString &id) const {
        int others = 0;
        for (const QVariant &each : all) {
            const QVariantMap who = each.toMap();
            others += who[QStringLiteral("admin")].toBool() && !who[QStringLiteral("locked")].toBool() && who[QStringLiteral("id")] != id;
        }
        return others == 0;
    }

public slots:
    void refresh() {
        const int turn = ++asked;
        ask(HOME(), SERVICE(), QStringLiteral("ListCachedUsers"), {}, [this, turn](const QDBusMessage &said) {
            const QList<QDBusObjectPath> places = qdbus_cast<QList<QDBusObjectPath>>(said.arguments().value(0));
            auto found = std::make_shared<QVariantList>();
            auto left = std::make_shared<int>(int(places.size()));
            for (const QDBusObjectPath &place : places)
                ask(place.path(), QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("GetAll"), {USER()}, [this, turn, found, left](const QDBusMessage &about) {
                    if (about.type() == QDBusMessage::ReplyMessage)
                        take(qdbus_cast<QVariantMap>(about.arguments().value(0)), *found);
                    // A newer question makes this answer old.
                    if (--*left || turn != asked)
                        return;
                    std::sort(found->begin(), found->end(), [](const QVariant &a, const QVariant &b) { return a.toMap()[QStringLiteral("id")].toString().toLongLong() < b.toMap()[QStringLiteral("id")].toString().toLongLong(); });
                    all = *found;
                    emit changed();
                });
        });
    }

signals:
    void changed();
    void done(bool good);

private:
    using Then = std::function<void(const QDBusMessage &)>;
    static QString SERVICE() { return QStringLiteral("org.freedesktop.Accounts"); }
    static QString HOME() { return QStringLiteral("/org/freedesktop/Accounts"); }
    static QString USER() { return QStringLiteral("org.freedesktop.Accounts.User"); }
    static QString path(const QString &id) { return HOME() + QStringLiteral("/User") + id; }

    // These signs separate the columns in the file where Linux keeps the names.
    static bool fits(const QString &text) {
        return text.size() <= 100 && !text.contains(QLatin1Char(':')) && !text.contains(QLatin1Char(',')) && std::none_of(text.begin(), text.end(), [](QChar one) { return one.category() == QChar::Other_Control; });
    }

    // The same way in which Debian keeps passwords (yescrypt). Empty when it fails.
    static QString hide(const QString &password) {
        QByteArray open = password.toUtf8();
        if (open.isEmpty() || open.contains('\0') || open.size() > 500)
            return {};
        char salt[CRYPT_GENSALT_OUTPUT_SIZE] = {};
        QString hidden;
        auto *work = static_cast<crypt_data *>(std::calloc(1, sizeof(crypt_data)));
        if (work && crypt_gensalt_rn("$y$", 0, nullptr, 0, salt, sizeof salt)) {
            const char *made = crypt_r(open.constData(), salt, work);
            if (made && qstrncmp(made, "$y$", 3) == 0)
                hidden = QString::fromLatin1(made);
        }
        if (work)
            explicit_bzero(work, sizeof(crypt_data));
        std::free(work);
        explicit_bzero(open.data(), size_t(open.size()));
        return hidden;
    }

    static void take(const QVariantMap &about, QVariantList &found) {
        const QString name = about[QStringLiteral("UserName")].toString();
        const qulonglong id = about[QStringLiteral("Uid")].toULongLong();
        // The guest has a switch of its own.
        if (name.isEmpty() || about[QStringLiteral("SystemAccount")].toBool() || name == QLatin1String("wisos-guest"))
            return;
        const QString full = about[QStringLiteral("RealName")].toString();
        found.append(QVariantMap{{QStringLiteral("id"), QString::number(id)}, {QStringLiteral("name"), name}, {QStringLiteral("full"), full.isEmpty() ? name : full},
                                 {QStringLiteral("admin"), about[QStringLiteral("AccountType")].toInt() == 1}, {QStringLiteral("me"), id == getuid()},
                                 {QStringLiteral("locked"), about[QStringLiteral("Locked")].toBool()}});
    }

    QVariantMap one(const QString &id) const {
        for (const QVariant &each : all)
            if (each.toMap()[QStringLiteral("id")] == id)
                return each.toMap();
        return {};
    }

    void ask(const QString &place, const QString &face, const QString &what, const QVariantList &words, const Then &then) {
        QDBusMessage question = QDBusMessage::createMethodCall(SERVICE(), place, face, what);
        question.setArguments(words);
        question.setInteractiveAuthorizationAllowed(true);
        // Somebody has to find and type a password meanwhile.
        auto *wait = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(question, 300000), this);
        connect(wait, &QDBusPendingCallWatcher::finished, this, [then](QDBusPendingCallWatcher *ready) {
            ready->deleteLater();
            then(ready->reply());
        });
    }

    // One change; "then" goes on with it, otherwise it is done.
    void call(const QString &place, const QString &face, const QString &what, const QVariantList &words, const Then &then = {}) {
        busy = true;
        emit changed();
        ask(place, face, what, words, [this, then](const QDBusMessage &said) {
            const bool good = said.type() == QDBusMessage::ReplyMessage;
            if (good && then)
                then(said);
            else
                tell(good);
        });
    }

    void tell(bool good) {
        busy = false;
        emit changed();
        emit done(good);
        refresh();
    }

    QVariantList all;
    bool busy = false;
    int asked = 0;
};
