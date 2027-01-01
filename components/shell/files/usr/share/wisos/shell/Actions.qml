// What the system can be asked to do. Designs only call these: a button may look
// different in each of them, but it always does the same.
pragma Singleton

import QtQuick
import Quickshell

Singleton {
    // KDE starts it on its own, so it does not end together with the shell.
    function start(program: string): void {
        Quickshell.execDetached(["kstart", "--application", program]);
    }

    function settings(): void {
        start("systemsettings");
    }

    // Opens a part of the desktop that runs, also from another program such as Settings.
    function panel(what: string): void {
        Quickshell.execDetached(["/usr/lib/wisos/desktop-open", what]);
    }

    function settingsPage(page: string): void {
        Quickshell.execDetached(["kstart", "systemsettings", page]);
    }

    function networkSettings(): void {
        settingsPage("kcm_networkmanagement");
    }

    function bin(): void {
        Quickshell.execDetached(["kstart", "dolphin", "trash:/"]);
    }

    function lock(): void {
        Quickshell.execDetached(["loginctl", "lock-session"]);
    }

    function turnOff(): void {
        Quickshell.execDetached(["busctl", "--user", "call", "org.kde.LogoutPrompt", "/LogoutPrompt", "org.kde.LogoutPrompt", "promptAll"]);
    }

    function allWindows(): void {
        Quickshell.execDetached(["busctl", "--user", "call", "org.kde.kglobalaccel", "/component/kwin", "org.kde.kglobalaccel.Component", "invokeShortcut", "s", "Overview"]);
    }
}
