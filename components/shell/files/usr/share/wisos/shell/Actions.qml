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
        ourSettings("");
    }

    // Opens a part of the desktop that runs, also from another program such as Settings.
    function panel(what: string): void {
        Quickshell.execDetached(["/usr/lib/wisos/desktop-open", what]);
    }

    // One page of KDE's that still does the work, without the rest of its window.
    function settingsPage(page: string): void {
        Quickshell.execDetached(["kstart", "kcmshell6", page]);
    }

    function networkSettings(): void {
        settingsPage("kcm_networkmanagement");
    }

    function bin(): void {
        Quickshell.execDetached(["wisos-files", "trash:/"]);
    }

    function lock(): void {
        Quickshell.execDetached(["loginctl", "lock-session"]);
    }

    function turnOff(): void {
        Quickshell.execDetached(["busctl", "--user", "call", "org.kde.LogoutPrompt", "/LogoutPrompt", "org.kde.LogoutPrompt", "promptAll"]);
    }

    function prompt(what: string): void {
        Quickshell.execDetached(["busctl", "--user", "call", "org.kde.LogoutPrompt", "/LogoutPrompt", "org.kde.LogoutPrompt", what]);
    }

    function restart(): void {
        prompt("promptReboot");
    }

    function signOut(): void {
        prompt("promptLogout");
    }

    // The screen is locked first, so that nobody can come back without a password.
    function otherUser(): void {
        lock();
        Quickshell.execDetached(["sh", "-c", "sleep 1; exec busctl call org.freedesktop.DisplayManager \"${XDG_SEAT_PATH:-/org/freedesktop/DisplayManager/Seat0}\" org.freedesktop.DisplayManager.Seat SwitchToGreeter"]);
    }

    // Only when somebody chooses it: the words leave this PC.
    function searchWeb(words: string): void {
        Quickshell.execDetached(["xdg-open", "https://duckduckgo.com/?q=" + encodeURIComponent(words)]);
    }

    function sleep(): void {
        Quickshell.execDetached(["systemctl", "suspend"]);
    }

    // Something that KDE's window manager does on a key.
    function windowManager(what: string): void {
        Quickshell.execDetached(["busctl", "--user", "call", "org.kde.kglobalaccel", "/component/kwin", "org.kde.kglobalaccel.Component", "invokeShortcut", "s", what]);
    }

    function allWindows(): void {
        windowManager("Overview");
    }

    function allDesktops(): void {
        windowManager("Grid View");
    }

    function programWindows(): void {
        windowManager("ExposeClass");
    }

    function endProgram(): void {
        windowManager("Kill Window");
    }

    function ourSettings(page: string): void {
        Quickshell.execDetached(["wisos-settings", ...(page ? [page] : [])]);
    }

    function folder(url: string): void {
        Quickshell.execDetached(["xdg-open", url]);
    }
}
