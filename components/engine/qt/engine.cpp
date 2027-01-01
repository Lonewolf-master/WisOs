// The play keys and the Island for the Wis player: it tells the desktop what plays and
// hears what somebody wants, in the way every player on this system does (MPRIS).
//   import org.wisos.engine
//   PlayKeys { playing: ...; title: ...; onAskNext: ... }
#include "combos.h"
#include "fingers.h"
#include "held.h"
#include "people.h"
#include "pressed.h"
#include "radio.h"
#include <QDBusAbstractAdaptor>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QQmlExtensionPlugin>
#include <QQuickTextDocument>
#include <QTextDocument>
#include <QTimer>
#include <QUrl>
#include <qqml.h>

static const QString PLACE = QStringLiteral("/org/mpris/MediaPlayer2");
static const QString NAME = QStringLiteral("org.mpris.MediaPlayer2.wisos");

class PlayKeys : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool playing MEMBER playing NOTIFY changed)
    Q_PROPERTY(bool loaded MEMBER loaded NOTIFY changed)
    Q_PROPERTY(QString title MEMBER title NOTIFY changed)
    Q_PROPERTY(QString artist MEMBER artist NOTIFY changed)
    Q_PROPERTY(QString album MEMBER album NOTIFY changed)
    Q_PROPERTY(QString cover MEMBER cover NOTIFY changed)
    Q_PROPERTY(double length MEMBER length NOTIFY changed)
    Q_PROPERTY(double volume MEMBER volume NOTIFY changed)
    Q_PROPERTY(bool more MEMBER more NOTIFY changed)
    // In milliseconds, as length. It changes all the time, so nobody is told.
    Q_PROPERTY(double position MEMBER position NOTIFY moved)
    Q_PROPERTY(bool heard MEMBER heard CONSTANT)

public:
    explicit PlayKeys(QObject *parent = nullptr);
    ~PlayKeys() override {
        if (heard)
            QDBusConnection::sessionBus().unregisterService(NAME);
    }

    bool playing = false, loaded = false, more = false, heard = false;
    QString title, artist, album, cover;
    double length = 0, volume = 1, position = 0;

    // After a jump; otherwise others go on counting from the old place.
    Q_INVOKABLE void jumped() { emit jump(qlonglong(position * 1000)); }

signals:
    void changed();
    void moved();
    void jump(qlonglong place);
    void askPlay();
    void askPause();
    void askToggle();
    void askStop();
    void askNext();
    void askPrevious();
    void askPosition(double to);
    void askVolume(double to);
    void askOpen(const QUrl &file);
    void askWindow();
    void askEnd();
};

class Root : public QDBusAbstractAdaptor {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.mpris.MediaPlayer2")
    Q_PROPERTY(bool CanQuit READ yes CONSTANT)
    Q_PROPERTY(bool CanRaise READ yes CONSTANT)
    Q_PROPERTY(bool HasTrackList READ no CONSTANT)
    Q_PROPERTY(QString Identity READ identity CONSTANT)
    Q_PROPERTY(QString DesktopEntry READ entry CONSTANT)
    Q_PROPERTY(QStringList SupportedUriSchemes READ schemes CONSTANT)
    Q_PROPERTY(QStringList SupportedMimeTypes READ kinds CONSTANT)

public:
    explicit Root(PlayKeys *keys) : QDBusAbstractAdaptor(keys), keys(keys) {}
    bool yes() const { return true; }
    bool no() const { return false; }
    QString identity() const { return QStringLiteral("Wis Player"); }
    QString entry() const { return QStringLiteral("wisos-player"); }
    QStringList schemes() const { return {QStringLiteral("file")}; }
    QStringList kinds() const { return {}; }

public slots:
    void Raise() { emit keys->askWindow(); }
    void Quit() { emit keys->askEnd(); }

private:
    PlayKeys *keys;
};

class Player : public QDBusAbstractAdaptor {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.mpris.MediaPlayer2.Player")
    Q_PROPERTY(QString PlaybackStatus READ status)
    Q_PROPERTY(double Rate READ one WRITE nothing)
    Q_PROPERTY(double MinimumRate READ one)
    Q_PROPERTY(double MaximumRate READ one)
    Q_PROPERTY(QVariantMap Metadata READ about)
    Q_PROPERTY(double Volume READ volume WRITE setVolume)
    Q_PROPERTY(qlonglong Position READ position)
    Q_PROPERTY(bool CanGoNext READ more)
    Q_PROPERTY(bool CanGoPrevious READ loaded)
    Q_PROPERTY(bool CanPlay READ loaded)
    Q_PROPERTY(bool CanPause READ loaded)
    Q_PROPERTY(bool CanSeek READ seekable)
    Q_PROPERTY(bool CanControl READ yes)

public:
    explicit Player(PlayKeys *keys) : QDBusAbstractAdaptor(keys), keys(keys) {
        connect(keys, &PlayKeys::jump, this, &Player::Seeked);
        // Several values change together; the others are told once.
        soon.setSingleShot(true);
        soon.setInterval(0);
        connect(keys, &PlayKeys::changed, &soon, qOverload<>(&QTimer::start));
        connect(&soon, &QTimer::timeout, this, &Player::tell);
    }
    QString status() const { return keys->playing ? QStringLiteral("Playing") : keys->loaded ? QStringLiteral("Paused") : QStringLiteral("Stopped"); }
    double one() const { return 1; }
    void nothing(double) {}
    bool yes() const { return true; }
    bool more() const { return keys->more; }
    bool loaded() const { return keys->loaded; }
    bool seekable() const { return keys->length > 0; }
    double volume() const { return keys->volume; }
    void setVolume(double to) { emit keys->askVolume(qBound(0.0, to, 1.0)); }
    qlonglong position() const { return qlonglong(keys->position * 1000); }
    QVariantMap about() const {
        if (!keys->loaded)
            return {};
        QVariantMap all{{QStringLiteral("mpris:trackid"), QVariant::fromValue(QDBusObjectPath(QStringLiteral("/org/wisos/track/%1").arg(qHash(keys->title + keys->album))))},
                        {QStringLiteral("xesam:title"), keys->title}};
        if (keys->length > 0)
            all.insert(QStringLiteral("mpris:length"), qlonglong(keys->length * 1000));
        if (!keys->artist.isEmpty())
            all.insert(QStringLiteral("xesam:artist"), QStringList{keys->artist});
        if (!keys->album.isEmpty())
            all.insert(QStringLiteral("xesam:album"), keys->album);
        if (!keys->cover.isEmpty())
            all.insert(QStringLiteral("mpris:artUrl"), keys->cover);
        return all;
    }

public slots:
    void Next() { emit keys->askNext(); }
    void Previous() { emit keys->askPrevious(); }
    void Play() { emit keys->askPlay(); }
    void Pause() { emit keys->askPause(); }
    void PlayPause() { emit keys->askToggle(); }
    void Stop() { emit keys->askStop(); }
    void Seek(qlonglong by) { emit keys->askPosition(qBound(0.0, keys->position + by / 1000.0, keys->length)); }
    void SetPosition(const QDBusObjectPath &, qlonglong to) {
        if (to >= 0 && to / 1000.0 <= keys->length)
            emit keys->askPosition(to / 1000.0);
    }
    void OpenUri(const QString &text) {
        // Only files of this PC: a player that fetches from anywhere would tell others what is heard.
        const QUrl file = text.startsWith(QLatin1Char('/')) ? QUrl::fromLocalFile(text) : QUrl(text);
        if (file.isLocalFile())
            emit keys->askOpen(file);
    }

signals:
    void Seeked(qlonglong Position);

private:
    void tell() {
        QDBusMessage news = QDBusMessage::createSignal(PLACE, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("PropertiesChanged"));
        news << QStringLiteral("org.mpris.MediaPlayer2.Player")
             << QVariantMap{{QStringLiteral("PlaybackStatus"), status()}, {QStringLiteral("Metadata"), about()}, {QStringLiteral("Volume"), volume()},
                            {QStringLiteral("CanGoNext"), more()}, {QStringLiteral("CanGoPrevious"), loaded()}, {QStringLiteral("CanPlay"), loaded()},
                            {QStringLiteral("CanPause"), loaded()}, {QStringLiteral("CanSeek"), seekable()}}
             << QStringList();
        QDBusConnection::sessionBus().send(news);
    }

    PlayKeys *keys;
    QTimer soon;
};

PlayKeys::PlayKeys(QObject *parent) : QObject(parent) {
    new Root(this);
    new Player(this);
    QDBusConnection bus = QDBusConnection::sessionBus();
    heard = bus.registerObject(PLACE, this, QDBusConnection::ExportAdaptors) && bus.registerService(NAME);
}

// The text of a TextEdit as it really is. Its own "text" turns every no-break space
// into a common one, so a file would change where nobody wrote.
class WholeText : public QObject {
    Q_OBJECT

public:
    using QObject::QObject;
    Q_INVOKABLE QString of(QQuickTextDocument *document) const {
        if (!document || !document->textDocument())
            return {};
        QString text = document->textDocument()->toRawText();
        text.replace(QChar::ParagraphSeparator, QLatin1Char('\n'));
        return text;
    }
};

class Plugin : public QQmlExtensionPlugin {
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlExtensionInterface_iid)

public:
    void registerTypes(const char *uri) override {
        qmlRegisterType<Combos>(uri, 1, 0, "Combos");
        qmlRegisterType<Fingers>(uri, 1, 0, "Fingers");
        qmlRegisterType<HeldKey>(uri, 1, 0, "HeldKey");
        qmlRegisterType<PressedKey>(uri, 1, 0, "PressedKey");
        qmlRegisterType<PlayKeys>(uri, 1, 0, "PlayKeys");
        qmlRegisterType<People>(uri, 1, 0, "People");
        qmlRegisterType<Radio>(uri, 1, 0, "Radio");
        qmlRegisterType<WholeText>(uri, 1, 0, "WholeText");
    }
};

#include "engine.moc"
