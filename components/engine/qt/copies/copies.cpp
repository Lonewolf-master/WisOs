// KDE's engine for files (KIO) asks its questions in the look of WisOs.
// The engine copies, moves and deletes as before. Only who asks is replaced: each question
// opens our question window (/usr/local/bin/kdialog). Without an answer nothing is replaced
// and nothing is deleted.
#include <KConfigGroup>
#include <KFileUtils>
#include <KIO/AskUserActionInterface>
#include <KIO/Global>
#include <KIO/JobUiDelegate>
#include <KIO/JobUiDelegateFactory>
#include <KSharedConfig>
#include <QHash>
#include <QLocale>
#include <QPointer>
#include <QProcess>
#include <QQmlEngine>
#include <QQmlExtensionPlugin>
#include <QWidget>
#include <functional>
#include <memory>

namespace WisOs {

using Answer = std::function<void(int code, const QString &said)>;

// A name may hold signs that would break the question apart.
QString plain(QString text) {
    for (QChar &one : text)
        if (one.category() == QChar::Other_Control && one != QLatin1Char('\n'))
            one = QLatin1Char(' ');
    return text;
}

QString named(const QUrl &url) {
    const QString name = url.adjusted(QUrl::StripTrailingSlash).fileName();
    return plain(name.isEmpty() ? url.toDisplayString(QUrl::PreferLocalFile) : name).replace(QLatin1Char('\n'), QLatin1Char(' '));
}

// What the engine says, in words that help.
QString clear(const QString &error) {
    if (error.contains(QLatin1String("error code 30")) || error.contains(QLatin1String("Read-only file system")))
        return QObject::tr("The disk can no longer be written to. It may have been taken out, or it is locked.");
    return plain(error);
}

void ask(QObject *owner, const QStringList &words, const Answer &answer) {
    auto *window = new QProcess(owner);
    auto done = std::make_shared<bool>(false);
    const auto end = [window, done, answer](int code, const QString &said) {
        if (*done)
            return;
        *done = true;
        window->deleteLater();
        answer(code, said);
    };
    QObject::connect(window, &QProcess::finished, owner, [window, end](int code, QProcess::ExitStatus how) {
        end(how == QProcess::NormalExit ? code : 1, QString::fromUtf8(window->readAllStandardOutput()).trimmed());
    });
    QObject::connect(window, &QProcess::errorOccurred, owner, [end](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart)
            end(1, QString());
    });
    window->setStandardErrorFile(QProcess::nullDevice());
    window->start(QStringLiteral("/usr/local/bin/kdialog"), words);
}

QString about(KIO::filesize_t size, const QDateTime &time) {
    QStringList parts;
    if (size != KIO::filesize_t(-1))
        parts << KIO::convertSize(size);
    if (time.isValid())
        parts << QLocale().toString(time, QLocale::ShortFormat);
    return parts.join(QStringLiteral(", "));
}

class Asker : public KIO::AskUserActionInterface {
    Q_OBJECT
public:
    using KIO::AskUserActionInterface::AskUserActionInterface;

    void askUserRename(KJob *job, const QString &, const QUrl &src, const QUrl &dest, KIO::RenameDialog_Options options, KIO::filesize_t sizeSrc, KIO::filesize_t sizeDest, const QDateTime &,
                       const QDateTime &, const QDateTime &mtimeSrc, const QDateTime &mtimeDest) override {
        const bool several = options & KIO::RenameDialog_MultipleItems;
        const bool folders = (options & KIO::RenameDialog_DestIsDirectory) && (options & KIO::RenameDialog_SourceIsDirectory);
        QString text = options & KIO::RenameDialog_OverwriteItself ? tr("“%1” is already here. It cannot be put on top of itself.").arg(named(src)) : tr("“%1” is already in this folder.").arg(named(dest));
        const QString old = about(sizeDest, mtimeDest), fresh = about(sizeSrc, mtimeSrc);
        if (!folders && !old.isEmpty() && !fresh.isEmpty() && !(options & KIO::RenameDialog_OverwriteItself))
            text += QStringLiteral("\n\n") + tr("Already here: %1\nNew: %2").arg(old, fresh);
        QStringList words{QStringLiteral("--title"), tr("Already there"), QStringLiteral("--menu"), text};
        const auto row = [&words](const char *tag, const QString &label) { words << QLatin1String(tag) << label; };
        // The first row is the chosen one, and it never loses anything.
        if (!(options & KIO::RenameDialog_NoRename))
            row("both", tr("Keep both"));
        if (options & KIO::RenameDialog_Overwrite)
            row("replace", folders ? tr("Put both folders together") : tr("Replace the one that is here"));
        if (several)
            row("skip", tr("Leave this one out"));
        if (several && !(options & KIO::RenameDialog_NoRename))
            row("both-all", tr("Keep both, also for all others"));
        if (several && (options & KIO::RenameDialog_Overwrite))
            row("replace-all", tr("Replace, also for all others"));
        if (several)
            row("skip-all", tr("Leave out all that are already here"));
        const QPointer<KJob> alive(job);
        ask(this, words, [this, alive, dest](int code, const QString &said) {
            if (!alive)
                return;
            KIO::RenameDialog_Result result = KIO::Result_Cancel;
            QUrl place;
            if (code == 0 && said == QLatin1String("both")) {
                const QUrl folder = dest.adjusted(QUrl::RemoveFilename | QUrl::StripTrailingSlash);
                place = dest.adjusted(QUrl::RemoveFilename);
                place.setPath(place.path() + KFileUtils::suggestName(folder, dest.fileName()));
                result = KIO::Result_Rename;
            } else if (code == 0) {
                static const QHash<QString, KIO::RenameDialog_Result> all{{QStringLiteral("replace"), KIO::Result_Overwrite},
                                                                          {QStringLiteral("skip"), KIO::Result_Skip},
                                                                          {QStringLiteral("both-all"), KIO::Result_AutoRename},
                                                                          {QStringLiteral("replace-all"), KIO::Result_OverwriteAll},
                                                                          {QStringLiteral("skip-all"), KIO::Result_AutoSkip}};
                result = all.value(said, KIO::Result_Cancel);
            }
            Q_EMIT askUserRenameResult(result, place, alive);
        });
    }

    void askUserSkip(KJob *job, KIO::SkipDialog_Options options, const QString &error) override {
        QStringList words{QStringLiteral("--title"), tr("This did not work"), QStringLiteral("--menu"), clear(error)};
        const auto row = [&words](const char *tag, const QString &label) { words << QLatin1String(tag) << label; };
        if (!(options & KIO::SkipDialog_Hide_Retry))
            row("again", tr("Try again"));
        if (options & KIO::SkipDialog_Replace_Invalid_Chars)
            row("letters", tr("Change the letters that this disk does not allow"));
        if (options & KIO::SkipDialog_MultipleItems) {
            row("skip", tr("Leave this one out"));
            row("skip-all", tr("Leave out all that do not work"));
        }
        if (words.size() == 4)
            row("stop", tr("Stop"));
        const QPointer<KJob> alive(job);
        ask(this, words, [this, alive](int code, const QString &said) {
            static const QHash<QString, KIO::SkipDialog_Result> all{{QStringLiteral("again"), KIO::Result_Retry},
                                                                    {QStringLiteral("letters"), KIO::Result_ReplaceInvalidChars},
                                                                    {QStringLiteral("skip"), KIO::Result_Skip},
                                                                    {QStringLiteral("skip-all"), KIO::Result_AutoSkip}};
            if (alive)
                Q_EMIT askUserSkipResult(code == 0 ? all.value(said, KIO::Result_Cancel) : KIO::Result_Cancel, alive);
        });
    }

    void askUserDelete(const QList<QUrl> &urls, DeletionType type, ConfirmationType confirm, QWidget *parent) override {
        // The same settings as KDE's own: the bin does not ask, deleting for good does.
        const QString key = type == Trash ? QStringLiteral("ConfirmTrash") : type == EmptyTrash ? QStringLiteral("ConfirmEmptyTrash") : QStringLiteral("ConfirmDelete");
        const auto settings = KSharedConfig::openConfig(QStringLiteral("kiorc"), KConfig::NoGlobals);
        if (confirm != ForceConfirmation && !settings->group(QStringLiteral("Confirmations")).readEntry(key, type != Trash)) {
            Q_EMIT askUserDeleteResult(true, urls, type, parent);
            return;
        }
        const QString what = urls.size() == 1 ? tr("“%1”").arg(named(urls.first())) : tr("%1 things").arg(urls.size());
        const QString text = type == EmptyTrash ? tr("Empty the bin? Everything in it is gone for good.")
            : type == Trash                     ? tr("Put %1 in the bin?").arg(what)
            : type == DeleteInsteadOfTrash      ? tr("The bin cannot take %1. Delete it for good?").arg(what)
                                                : tr("Delete %1 for good? This cannot be undone.").arg(what);
        const QString yes = type == EmptyTrash ? tr("Empty the bin") : type == Trash ? tr("Put in the bin") : tr("Delete");
        const QPointer<QWidget> window(parent);
        ask(this, {QStringLiteral("--title"), yes, QStringLiteral("--continue-label"), yes, QStringLiteral("--warningcontinuecancel"), text},
            [this, urls, type, window](int code, const QString &) { Q_EMIT askUserDeleteResult(code == 0, urls, type, window); });
    }

    void requestUserMessageBox(MessageDialogType type, const QString &text, const QString &title, const QString &first, const QString &second, const QString &, const QString &, const QString &,
                               const QString &details, QWidget *) override {
        // The numbers of KMessageBox: Ok 1, Cancel 2, first 3, second 4, Continue 5.
        QStringList words{QStringLiteral("--title"), title.isEmpty() ? QStringLiteral("WisOs") : plain(title)};
        const QString all = clear(details.isEmpty() ? text : text + QStringLiteral("\n\n") + details);
        QHash<int, int> codes{{0, 1}};
        if (type == Information || type == Error) {
            words << (type == Error ? QStringLiteral("--error") : QStringLiteral("--msgbox")) << all;
        } else if (type == WarningContinueCancel) {
            codes = {{0, 5}};
            if (!first.isEmpty())
                words << QStringLiteral("--continue-label") << plain(first);
            words << QStringLiteral("--warningcontinuecancel") << all;
        } else {
            const bool cancel = type == QuestionTwoActionsCancel || type == WarningTwoActionsCancel;
            codes = {{0, 3}, {1, 4}};
            words << QStringLiteral("--yes-label") << plain(first) << QStringLiteral("--no-label") << plain(second)
                  << (cancel ? QStringLiteral("--yesnocancel") : type == WarningTwoActions ? QStringLiteral("--warningyesno") : QStringLiteral("--yesno")) << all;
        }
        ask(this, words, [this, codes](int code, const QString &) { Q_EMIT messageBoxResult(codes.value(code, 2)); });
    }

    void askIgnoreSslErrors(const QVariantMap &, QWidget *) override {
        ask(this,
            {QStringLiteral("--title"), tr("Not a safe place"), QStringLiteral("--continue-label"), tr("Connect anyway"), QStringLiteral("--warningcontinuecancel"),
             tr("This computer cannot prove who it is. Others may be able to read what you send there.")},
            [this](int code, const QString &) { Q_EMIT askIgnoreSslErrorsResult(code == 0 ? 1 : 0); });
    }
};

class Delegate : public KIO::JobUiDelegate {
    Q_OBJECT
public:
    explicit Delegate(KJobUiDelegate::Flags flags = AutoHandlingDisabled, QWidget *window = nullptr) : KIO::JobUiDelegate(flags, window, {new Asker}) {}

    void showErrorMessage() override {
        if (job() && job()->error() != KJob::KilledJobError && job()->error() != KIO::ERR_USER_CANCELED)
            QProcess::startDetached(QStringLiteral("/usr/local/bin/kdialog"), {QStringLiteral("--title"), tr("This did not work"), QStringLiteral("--error"), clear(job()->errorString())});
    }
};

class Factory : public KIO::JobUiDelegateFactory {
public:
    Factory() = default;
    KJobUiDelegate *createDelegate() const override { return new Delegate; }
    KJobUiDelegate *createDelegate(KJobUiDelegate::Flags flags, QWidget *window) const override { return new Delegate(flags, window); }
};

} // namespace WisOs

// Nothing to use in a window: importing the module is enough.
class Copies : public QObject {
    Q_OBJECT
};

class CopiesPlugin : public QQmlExtensionPlugin {
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlExtensionInterface_iid)
public:
    void registerTypes(const char *uri) override {
        qmlRegisterUncreatableType<Copies>(uri, 1, 0, "Copies", QStringLiteral("Importing is enough"));
        // KDE sets its own when its library is loaded, which has happened by now.
        static WisOs::Factory ours;
        KIO::setDefaultJobUiDelegateFactory(&ours);
    }
};

#include "copies.moc"
