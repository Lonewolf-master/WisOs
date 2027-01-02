// The key combinations that work everywhere, through the service that KDE has for them.
// That service keeps them; here they are only read and changed.
#pragma once
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusPendingCallWatcher>
#include <QKeySequence>
#include <QObject>
#include <QVariantList>
#include <functional>
#include <memory>

class Combos : public QObject {
    Q_OBJECT
    // Which ones to ask for. Each: part (the program), what (its name there).
    Q_PROPERTY(QVariantList wanted MEMBER wanted NOTIFY changed)
    // Those of them that are there: part, what, keys (for people), usual (not changed).
    Q_PROPERTY(QVariantList all MEMBER all NOTIFY changed)

public:
    explicit Combos(QObject *parent = nullptr) : QObject(parent) { qDBusRegisterMetaType<QList<int>>(); }

    // 0 takes the combination away. One that belongs to something else is not taken unasked.
    Q_INVOKABLE void set(const QString &part, const QString &what, int key, bool anyway) {
        if (!has(part, what))
            return;
        if (key == 0)
            return put({part, what, QString(), QString()}, {});
        ask(QStringLiteral("action"), {key}, [=](const QDBusMessage &said) {
            const QStringList owner = said.arguments().value(0).toStringList();
            const bool other = owner.size() >= 4 && !(owner[0] == part && owner[1] == what);
            if (other && !anyway) {
                emit taken(part, what, key, owner[1], owner[3].isEmpty() ? owner[2] : owner[3]);
                return;
            }
            const QStringList mine{part, what, QString(), QString()};
            if (!other)
                return put(mine, {key});
            // Its other combinations stay.
            ask(QStringLiteral("shortcut"), {owner}, [=](const QDBusMessage &has) {
                QList<int> rest = qdbus_cast<QList<int>>(has.arguments().value(0));
                rest.removeAll(key);
                rest.removeAll(0);
                ask(QStringLiteral("setForeignShortcut"), {owner, QVariant::fromValue(rest)}, [=](const QDBusMessage &) { put(mine, {key}); });
            });
        });
    }

    Q_INVOKABLE void reset(const QString &part, const QString &what) {
        if (!has(part, what))
            return;
        const QStringList mine{part, what, QString(), QString()};
        ask(QStringLiteral("defaultShortcut"), {mine}, [=](const QDBusMessage &said) {
            if (said.type() == QDBusMessage::ReplyMessage)
                put(mine, plain(said));
        });
    }

    Q_INVOKABLE QString words(int key) const { return QKeySequence(key).toString(QKeySequence::NativeText); }

public slots:
    void refresh() {
        const int turn = ++asked;
        QStringList parts;
        for (const QVariant &one : std::as_const(wanted)) {
            const QString part = one.toMap()[QStringLiteral("part")].toString();
            if (!parts.contains(part))
                parts.append(part);
        }
        auto there = std::make_shared<QStringList>();
        auto left = std::make_shared<int>(int(parts.size()));
        for (const QString &part : std::as_const(parts))
            ask(QStringLiteral("allActionsForComponent"), {QStringList{part, QString(), QString(), QString()}}, [=](const QDBusMessage &said) {
                for (const QStringList &one : qdbus_cast<QList<QStringList>>(said.arguments().value(0)))
                    there->append(part + QLatin1Char('\n') + one.value(1));
                if (!--*left && turn == asked)
                    fill(turn, *there);
            });
    }

signals:
    void changed();
    void taken(const QString &part, const QString &what, int key, const QString &owner, const QString &called);

private:
    using Then = std::function<void(const QDBusMessage &)>;

    static QList<int> plain(const QDBusMessage &said) {
        QList<int> keys = qdbus_cast<QList<int>>(said.arguments().value(0));
        keys.removeAll(0);
        return keys;
    }

    // Only what stands in the list can be changed from here.
    bool has(const QString &part, const QString &what) const {
        for (const QVariant &one : all)
            if (one.toMap()[QStringLiteral("part")] == part && one.toMap()[QStringLiteral("what")] == what)
                return true;
        return false;
    }

    void fill(int turn, const QStringList &there) {
        auto found = std::make_shared<QVariantList>();
        for (const QVariant &one : std::as_const(wanted)) {
            const QVariantMap about = one.toMap();
            if (there.contains(about[QStringLiteral("part")].toString() + QLatin1Char('\n') + about[QStringLiteral("what")].toString()))
                found->append(about);
        }
        auto left = std::make_shared<int>(int(found->size()));
        if (!*left) {
            all.clear();
            emit changed();
            return;
        }
        for (int place = 0; place < found->size(); ++place) {
            const QVariantMap about = found->at(place).toMap();
            const QStringList mine{about[QStringLiteral("part")].toString(), about[QStringLiteral("what")].toString(), QString(), QString()};
            ask(QStringLiteral("shortcut"), {mine}, [=](const QDBusMessage &said) {
                const QList<int> now = plain(said);
                ask(QStringLiteral("defaultShortcut"), {mine}, [=](const QDBusMessage &usual) {
                    QStringList keys;
                    for (const int key : now)
                        keys.append(words(key));
                    QVariantMap full = about;
                    full.insert(QStringLiteral("keys"), keys);
                    full.insert(QStringLiteral("usual"), now == plain(usual));
                    (*found)[place] = full;
                    if (--*left || turn != asked)
                        return;
                    all = *found;
                    emit changed();
                });
            });
        }
    }

    void put(const QStringList &mine, const QList<int> &keys) {
        ask(QStringLiteral("setForeignShortcut"), {mine, QVariant::fromValue(keys)}, [this](const QDBusMessage &) { refresh(); });
    }

    void ask(const QString &what, const QVariantList &words, const Then &then) {
        QDBusMessage question = QDBusMessage::createMethodCall(QStringLiteral("org.kde.kglobalaccel"), QStringLiteral("/kglobalaccel"), QStringLiteral("org.kde.KGlobalAccel"), what);
        question.setArguments(words);
        auto *wait = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(question), this);
        connect(wait, &QDBusPendingCallWatcher::finished, this, [then](QDBusPendingCallWatcher *ready) {
            ready->deleteLater();
            then(ready->reply());
        });
    }

    QVariantList wanted, all;
    int asked = 0;
};
