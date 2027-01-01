// Wi-Fi, through the service that Linux has for it (NetworkManager). Quickshell's own module
// reads an access point after it is gone, so there any network out of reach can end the desktop.
// A password goes straight to the service: never into a file of ours or the words of a program.
#pragma once
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusObjectPath>
#include <QDBusPendingCallWatcher>
#include <QDBusServiceWatcher>
#include <QDBusVariant>
#include <QObject>
#include <QTimer>
#include <QVariantList>
#include <functional>
#include <memory>

using RadioSettings = QMap<QString, QVariantMap>;

class Radio : public QObject {
    Q_OBJECT
    // A radio that its switch on the case has not turned off.
    Q_PROPERTY(bool there MEMBER there NOTIFY changed)
    Q_PROPERTY(bool on READ isOn WRITE setOn NOTIFY changed)
    // The network in use, or nothing.
    Q_PROPERTY(QString name MEMBER name NOTIFY changed)
    // Each: name, strength (0 to 1), connected, changing, known, lock ("open", "password", "other").
    Q_PROPERTY(QVariantList all MEMBER all NOTIFY changed)
    // Looking for networks costs power, so only while somebody looks.
    Q_PROPERTY(bool watching READ isWatching WRITE setWatching NOTIFY changed)

public:
    explicit Radio(QObject *parent = nullptr) : QObject(parent) {
        qDBusRegisterMetaType<RadioSettings>();
        soon.setSingleShot(true);
        soon.setInterval(200);
        scan.setInterval(12000);
        connect(&soon, &QTimer::timeout, this, &Radio::refresh);
        connect(&scan, &QTimer::timeout, this, &Radio::look);
        QDBusConnection bus = QDBusConnection::systemBus();
        bus.connect(HOME(), QString(), PROPERTIES(), QStringLiteral("PropertiesChanged"), this, SLOT(news(QString)));
        bus.connect(HOME(), QString(), DEVICE(), QStringLiteral("StateChanged"), this, SLOT(moved(uint, uint, uint, QDBusMessage)));
        connect(new QDBusServiceWatcher(HOME(), bus, QDBusServiceWatcher::WatchForOwnerChange, this), &QDBusServiceWatcher::serviceOwnerChanged, &soon, qOverload<>(&QTimer::start));
        refresh();
    }

    bool isOn() const { return on; }
    bool isWatching() const { return watching; }

    void setOn(bool to) {
        ask(ROOT(), PROPERTIES(), QStringLiteral("Set"), {HOME(), QStringLiteral("WirelessEnabled"), QVariant::fromValue(QDBusVariant(to))}, [this](const QDBusMessage &) { soon.start(); });
    }

    void setWatching(bool to) {
        if (watching == to)
            return;
        watching = to;
        emit changed();
        if (to) {
            scan.start();
            look();
            refresh();
        } else {
            scan.stop();
        }
    }

    // A known network, an open one, or a new one with its password.
    Q_INVOKABLE void join(const QString &which, const QString &password = {}) {
        const Place to = places.value(which);
        if (device.isEmpty() || (to.point.isEmpty() && to.saved.isEmpty()))
            return;
        wanted = which;
        made.clear();
        old.clear();
        if (!to.saved.isEmpty() && password.isEmpty()) {
            ask(ROOT(), HOME(), QStringLiteral("ActivateConnection"), {path(to.saved), path(device), path(QStringLiteral("/"))}, [this](const QDBusMessage &said) { begun(said); });
            return;
        }
        RadioSettings about{{QStringLiteral("connection"), {{QStringLiteral("id"), which}, {QStringLiteral("type"), QStringLiteral("802-11-wireless")}}}};
        if (!to.key.isEmpty()) {
            QVariantMap lock{{QStringLiteral("key-mgmt"), to.key}};
            if (!password.isEmpty())
                lock.insert(QStringLiteral("psk"), password);
            about.insert(QStringLiteral("802-11-wireless-security"), lock);
        }
        const QString before = to.saved;
        ask(ROOT(), HOME(), QStringLiteral("AddAndActivateConnection"), {QVariant::fromValue(about), path(device), path(to.point)}, [this, before](const QDBusMessage &said) {
            if (said.type() == QDBusMessage::ReplyMessage) {
                made = said.arguments().value(0).value<QDBusObjectPath>().path();
                old = before;
            }
            begun(said);
        });
    }

    Q_INVOKABLE void leave() {
        wanted.clear();
        ask(device, DEVICE(), QStringLiteral("Disconnect"), {}, [this](const QDBusMessage &) { soon.start(); });
    }

public slots:
    void refresh() {
        const int turn = ++asked;
        get(ROOT(), HOME(), [this, turn](const QVariantMap &root) {
            if (turn != asked)
                return;
            auto next = std::make_shared<Found>();
            next->on = root[QStringLiteral("WirelessEnabled")].toBool();
            const QStringList devices = paths(root[QStringLiteral("Devices")]);
            if (!root[QStringLiteral("WirelessHardwareEnabled")].toBool() || devices.isEmpty())
                return take(*next);
            auto left = std::make_shared<int>(int(devices.size()));
            auto kinds = std::make_shared<QMap<int, QVariantMap>>();
            for (int place = 0; place < devices.size(); ++place)
                get(devices[place], DEVICE(), [=](const QVariantMap &about) {
                    // 2: Wi-Fi
                    if (about[QStringLiteral("DeviceType")].toUInt() == 2)
                        kinds->insert(place, about);
                    if (--*left || turn != asked)
                        return;
                    if (kinds->isEmpty())
                        return take(*next);
                    next->device = devices[kinds->firstKey()];
                    next->state = kinds->first()[QStringLiteral("State")].toUInt();
                    points(turn, next, paths(kinds->first()[QStringLiteral("AvailableConnections")]));
                });
        });
    }

signals:
    void changed();
    // It did not work; "password" when that was the likely reason.
    void failed(const QString &which, bool password);

private slots:
    void news(const QString &face) {
        // The strength of each network changes all the time: only for somebody who looks.
        if ((watching || face == HOME() || face == DEVICE() || face == WIRELESS()) && !soon.isActive())
            soon.start();
    }

    void moved(uint now, uint, uint why, const QDBusMessage &from) {
        if (from.path() != device)
            return;
        soon.start();
        if (now == 100 && !wanted.isEmpty()) {
            // The new password works, so the entry with the wrong one can go.
            if (!old.isEmpty() && old != made)
                forget(old);
            wanted.clear();
            made.clear();
            old.clear();
        } else if (now == 120 && !wanted.isEmpty()) {
            // No secrets, the access point sent us away, or it did not answer the password.
            fail(why == 7 || why == 8 || why == 10 || why == 11);
        }
    }

private:
    struct Place {
        QString point, saved, key, lock;
        int strength = -1;
    };
    struct Found {
        bool on = false;
        QString device, active;
        uint state = 0;
        QMap<QString, Place> places;
    };
    using Then = std::function<void(const QDBusMessage &)>;
    static QString HOME() { return QStringLiteral("org.freedesktop.NetworkManager"); }
    static QString ROOT() { return QStringLiteral("/org/freedesktop/NetworkManager"); }
    static QString DEVICE() { return QStringLiteral("org.freedesktop.NetworkManager.Device"); }
    static QString WIRELESS() { return QStringLiteral("org.freedesktop.NetworkManager.Device.Wireless"); }
    static QString POINT() { return QStringLiteral("org.freedesktop.NetworkManager.AccessPoint"); }
    static QString SAVED() { return QStringLiteral("org.freedesktop.NetworkManager.Settings.Connection"); }
    static QString PROPERTIES() { return QStringLiteral("org.freedesktop.DBus.Properties"); }
    static QVariant path(const QString &text) { return QVariant::fromValue(QDBusObjectPath(text)); }

    static QStringList paths(const QVariant &from) {
        QStringList found;
        for (const QDBusObjectPath &one : qdbus_cast<QList<QDBusObjectPath>>(from))
            found.append(one.path());
        return found;
    }

    // What the access point asks for, and what the service calls it.
    static void lock(Place &to, const QVariantMap &about) {
        const uint keys = about[QStringLiteral("WpaFlags")].toUInt() | about[QStringLiteral("RsnFlags")].toUInt();
        if (keys & 0x100)
            to.key = QStringLiteral("wpa-psk");
        else if (keys & 0x400)
            to.key = QStringLiteral("sae");
        else if (keys & 0x1800)
            to.key = QStringLiteral("owe");
        if (keys & 0x500)
            to.lock = QStringLiteral("password");
        // Companies, schools, and the old kind that protects nothing.
        else if ((keys & 0x2200) || (!keys && (about[QStringLiteral("Flags")].toUInt() & 1)))
            to.lock = QStringLiteral("other");
        else
            to.lock = QStringLiteral("open");
    }

    void points(int turn, const std::shared_ptr<Found> &next, const QStringList &saved) {
        get(next->device, WIRELESS(), [=](const QVariantMap &about) {
            if (turn != asked)
                return;
            const QString active = about[QStringLiteral("ActiveAccessPoint")].value<QDBusObjectPath>().path();
            const QStringList near = paths(about[QStringLiteral("AccessPoints")]);
            auto left = std::make_shared<int>(int(near.size() + saved.size()));
            if (!*left)
                return take(*next);
            for (const QString &point : near)
                get(point, POINT(), [=](const QVariantMap &one) {
                    const QString called = QString::fromUtf8(one[QStringLiteral("Ssid")].toByteArray());
                    const int strength = one[QStringLiteral("Strength")].toInt();
                    // A network can have many access points: the one in use counts, or else the strongest.
                    if (!called.isEmpty() && (point == active || (next->active != called && strength > next->places[called].strength))) {
                        Place &to = next->places[called];
                        to.point = point;
                        to.strength = strength;
                        to.key.clear();
                        lock(to, one);
                        if (point == active)
                            next->active = called;
                    }
                    if (!--*left && turn == asked)
                        take(*next);
                });
            for (const QString &entry : saved)
                ask(entry, SAVED(), QStringLiteral("GetSettings"), {}, [=](const QDBusMessage &said) {
                    if (said.type() == QDBusMessage::ReplyMessage) {
                        const QVariantMap radio = qdbus_cast<RadioSettings>(said.arguments().value(0)).value(QStringLiteral("802-11-wireless"));
                        const QString called = QString::fromUtf8(radio[QStringLiteral("ssid")].toByteArray());
                        if (!called.isEmpty() && radio[QStringLiteral("mode")].toString() != QLatin1String("ap"))
                            next->places[called].saved = entry;
                    }
                    if (!--*left && turn == asked)
                        take(*next);
                });
        });
    }

    void take(const Found &next) {
        there = !next.device.isEmpty();
        on = next.on;
        device = next.device;
        places = next.places;
        const bool joined = next.state == 100, changing = next.state >= 40 && next.state < 100;
        const QString busy = !next.active.isEmpty() ? next.active : wanted;
        name = joined ? next.active : QString();
        all.clear();
        for (auto one = places.cbegin(); one != places.cend(); ++one) {
            // Known, but not near.
            if (one->point.isEmpty())
                continue;
            all.append(QVariantMap{{QStringLiteral("name"), one.key()}, {QStringLiteral("strength"), one->strength / 100.0}, {QStringLiteral("lock"), one->lock},
                                   {QStringLiteral("known"), !one->saved.isEmpty()}, {QStringLiteral("connected"), joined && one.key() == name},
                                   {QStringLiteral("changing"), changing && one.key() == busy}});
        }
        emit changed();
    }

    void begun(const QDBusMessage &said) {
        soon.start();
        if (said.type() != QDBusMessage::ReplyMessage)
            fail(false);
    }

    void fail(bool password) {
        const QString which = wanted;
        // A wrong password must not stay, or it would be tried again each time.
        if (!made.isEmpty())
            forget(made);
        wanted.clear();
        made.clear();
        old.clear();
        emit failed(which, password);
    }

    void forget(const QString &entry) { ask(entry, SAVED(), QStringLiteral("Delete"), {}, [this](const QDBusMessage &) { soon.start(); }); }

    void look() {
        if (!device.isEmpty() && on)
            ask(device, WIRELESS(), QStringLiteral("RequestScan"), {QVariantMap()}, [](const QDBusMessage &) {});
    }

    void get(const QString &place, const QString &face, const std::function<void(const QVariantMap &)> &then) {
        ask(place, PROPERTIES(), QStringLiteral("GetAll"), {face}, [then](const QDBusMessage &said) {
            // Gone meanwhile: then it has nothing to say.
            then(said.type() == QDBusMessage::ReplyMessage ? qdbus_cast<QVariantMap>(said.arguments().value(0)) : QVariantMap());
        });
    }

    void ask(const QString &place, const QString &face, const QString &what, const QVariantList &words, const Then &then) {
        if (place.isEmpty())
            return;
        QDBusMessage question = QDBusMessage::createMethodCall(HOME(), place, face, what);
        question.setArguments(words);
        question.setInteractiveAuthorizationAllowed(true);
        auto *wait = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(question), this);
        connect(wait, &QDBusPendingCallWatcher::finished, this, [then](QDBusPendingCallWatcher *ready) {
            ready->deleteLater();
            then(ready->reply());
        });
    }

    bool there = false, on = false, watching = false;
    QString name, device, wanted, made, old;
    QVariantList all;
    QMap<QString, Place> places;
    QTimer soon, scan;
    int asked = 0;
};
