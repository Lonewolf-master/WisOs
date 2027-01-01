// Whether Ctrl, Alt or Shift is held down alone, asked of KDE's window manager. It tells only about keys such as
// Ctrl, Alt and Shift: nobody can read here what somebody types. Only programs that are named
// for it may ask (see wisos-shell.desktop); for others this stays quiet.
#pragma once
#include "keystate.h"
#include <QGuiApplication>
#include <QObject>
#include <cstring>
#include <wayland-client.h>

class HeldKey : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool there READ isThere NOTIFY changed)
    // "ctrl", "alt" or "shift"; anything else: none.
    Q_PROPERTY(QString key MEMBER key NOTIFY changed)
    // With a second one of them it is a combination, and not this key alone.
    Q_PROPERTY(bool down READ isDown NOTIFY changed)

public:
    explicit HeldKey(QObject *parent = nullptr) : QObject(parent) {
        auto *app = qGuiApp ? qGuiApp->nativeInterface<QNativeInterface::QWaylandApplication>() : nullptr;
        if (!app || !app->display())
            return;
        // Qt itself reads what arrives on this line.
        registry = wl_display_get_registry(app->display());
        static const wl_registry_listener about = {found, gone};
        wl_registry_add_listener(registry, &about, this);
        wl_display_flush(app->display());
    }

    ~HeldKey() override {
        // At the very end Qt has closed the line already, and all this with it.
        if (!qGuiApp)
            return;
        if (keys)
            org_kde_kwin_keystate_destroy(keys);
        if (registry)
            wl_registry_destroy(registry);
    }

    bool isThere() const { return keys != nullptr; }
    bool isDown() const {
        const uint32_t mine = key == QLatin1String("ctrl") ? bit(ORG_KDE_KWIN_KEYSTATE_KEY_CONTROL) : key == QLatin1String("alt") ? bit(ORG_KDE_KWIN_KEYSTATE_KEY_ALT) : key == QLatin1String("shift") ? bit(ORG_KDE_KWIN_KEYSTATE_KEY_SHIFT) : 0;
        return mine && held == mine;
    }

signals:
    void changed();

private:
    static constexpr uint32_t bit(uint32_t which) { return 1u << which; }

    static void found(void *me, wl_registry *registry, uint32_t name, const char *face, uint32_t version) {
        auto *self = static_cast<HeldKey *>(me);
        // Older ones know only Caps Lock and the like.
        if (self->keys || version < 5 || std::strcmp(face, org_kde_kwin_keystate_interface.name) != 0)
            return;
        self->keys = static_cast<org_kde_kwin_keystate *>(wl_registry_bind(registry, name, &org_kde_kwin_keystate_interface, 5));
        static const org_kde_kwin_keystate_listener about = {state};
        org_kde_kwin_keystate_add_listener(self->keys, &about, self);
        org_kde_kwin_keystate_fetchStates(self->keys);
        emit self->changed();
    }

    static void gone(void *, wl_registry *, uint32_t) {}

    static void state(void *me, org_kde_kwin_keystate *, uint32_t key, uint32_t state) {
        auto *self = static_cast<HeldKey *>(me);
        const bool down = state == ORG_KDE_KWIN_KEYSTATE_STATE_PRESSED;
        if (key != ORG_KDE_KWIN_KEYSTATE_KEY_CONTROL && key != ORG_KDE_KWIN_KEYSTATE_KEY_ALT && key != ORG_KDE_KWIN_KEYSTATE_KEY_SHIFT && key != ORG_KDE_KWIN_KEYSTATE_KEY_META && key != ORG_KDE_KWIN_KEYSTATE_KEY_ALTGR)
            return;
        const uint32_t now = down ? self->held | bit(key) : self->held & ~bit(key);
        if (now == self->held)
            return;
        self->held = now;
        emit self->changed();
    }

    wl_registry *registry = nullptr;
    org_kde_kwin_keystate *keys = nullptr;
    QString key;
    uint32_t held = 0;
};
