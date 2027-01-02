// Our rules in Qt's own engine, which does not know everything that Node knows.
// Only for the loading test; it puts this beside the other windows.
import QtQuick
import Quickshell
import "sums.js" as Rules

ShellRoot {
    SideTab {}

    Item {
        PeekMedia {
            width: 400
            height: 300
        }
    }

    Item {
        SpeechWave {}

        SpeechCard {
            width: 400
        }
    }

    // Pages that a window only makes when somebody goes there.
    Item {
        HoursPage {
            width: 400
            choosing: true
        }

        Extras {
            width: 400
            name: "side"
        }

        Extras {
            width: 400
            name: "speak"
        }

        Extras {
            width: 400
            name: "island"
        }

        FingerPage {
            width: 400
            choosing: true
        }

        TonguePage {
            width: 400
            choosing: "country"
        }

        ScreensPage {
            width: 400
        }

        SendersPage {
            width: 400
        }

        LayoutsPage {
            width: 400
            adding: true
        }

        KeySign {}

        LinksPage {
            width: 400
        }

        RightsPage {
            width: 400
        }

        PrintersPage {
            width: 400
        }

        WallPage {
            width: 400
        }

        UpdatesPage {
            width: 400
        }

        SoundPage {
            width: 400
        }

        ShortcutsPage {
            width: 400
        }

        Networks {
            width: 400
            up: true
        }

        StartsPage {
            width: 400
            adding: true
        }

        PeoplePage {
            width: 400
            open: "new"
        }

        Devices {
            width: 400
        }
    }

    Component.onCompleted: {
        const names = text => Lately.find(text).map(one => one.name).join("|");
        const all = [["disturb", "Do not disturb: on or off|Settings: Messages and Focus"], ["DIST mess", "Do not disturb: on or off|Settings: Messages and Focus"], ["printer", "Settings: Printers and scanners"], ["timer 10 tea", "Start a timer: 10 minutes, tea"], ["reboot", "Restart…"], ["zzz", ""], ["di", ""]];
        for (const [asked, wanted] of all)
            if (names(asked) !== wanted)
                console.error(`typing "${asked}" finds "${names(asked)}"`);
        const sums = [["20% of 80", " (20/100) * 80"], ["1,000,000 ÷ 4", " 1000000/4"], ["80 + 20%", " (80) * (1 + 20/100)"], ["5 km to miles", " (5) km to -miles"]];
        for (const [asked, wanted] of sums)
            if (Rules.prepare(asked).words?.slice(-1)[0].replace(/ ?\/ ?/g, "/") !== wanted)
                console.error(`the sum "${asked}" becomes "${Rules.prepare(asked).words}"`);
        Jukebox.leave("file:///long", 60000, 700000);
        Jukebox.leave("file:///song", 60000, 200000);
        if (JSON.stringify(Jukebox.marks) !== '{"file:///long":60000}')
            console.error(`the player remembers ${JSON.stringify(Jukebox.marks)}`);
        if (Rules.prepare("12/0").trouble !== "zero" || Rules.prepare("rm -rf").trouble !== "words")
            console.error("what is no sum is taken for one");
    }
}
