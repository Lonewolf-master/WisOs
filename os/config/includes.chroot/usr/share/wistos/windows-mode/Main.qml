// The "Windows mode" window. It only shows what /usr/lib/wistos/windows-mode
// reports, and sends it fixed words.
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as Support

Controls.ApplicationWindow {
    id: window

    property var now: ({ page: "", problem: "", percent: 0, file: "", downloading: 0, why: "" })
    // The user pressed "Set up": as soon as the file is there, go on.
    property bool wanted: false
    property bool started: false
    property bool details: false
    property bool stopping: false
    readonly property bool peeking: details && page === "install"
    property string picture: ""
    readonly property string page: {
        if (stopping || now.page === "")
            return "wait";
        if (now.page === "start" && now.why === "" && wanted)
            return started ? "prepare" : "download";
        return now.page;
    }

    function tell(word) {
        tool.connectSource("/usr/lib/wistos/windows-mode " + word);
    }
    function begin() {
        started = true;
        tell("begin");
    }

    title: qsTr("Windows mode")
    width: Kirigami.Units.gridUnit * 36
    height: Kirigami.Units.gridUnit * 27
    minimumWidth: Kirigami.Units.gridUnit * 28
    minimumHeight: Kirigami.Units.gridUnit * 24
    visible: true
    color: Kirigami.Theme.backgroundColor

    Support.DataSource {
        id: tool
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source);
            const word = source.split(" ").pop();
            if (word === "state") {
                try {
                    window.now = JSON.parse(data.stdout);
                } catch (error) {
                    return;
                }
                // It could not be started: back to the first page, with the reason.
                if (window.started && window.now.problem !== "")
                    window.wanted = false;
                if (window.now.page !== "start" || window.now.problem !== "")
                    window.started = false;
                if (window.page === "download" && window.now.file !== "" && window.now.problem === "")
                    window.begin();
            } else if (word === "look") {
                window.picture = "";
                window.picture = data.stdout.trim() === "" ? "" : "file://" + data.stdout.trim();
            } else {
                if (word === "stop") {
                    window.stopping = false;
                    window.wanted = false;
                }
                window.tell("state");
            }
        }
    }
    Timer {
        interval: 1500
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: window.tell("state")
    }
    Timer {
        interval: 4000
        running: window.peeking
        repeat: true
        triggeredOnStart: true
        onTriggered: window.tell("look")
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Kirigami.Units.gridUnit * 2
        spacing: Kirigami.Units.gridUnit

        Item {
            Layout.fillHeight: true
            visible: !window.peeking
        }
        Kirigami.Icon {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Kirigami.Units.iconSizes.huge
            Layout.preferredHeight: Kirigami.Units.iconSizes.huge
            visible: !window.peeking
            source: window.page === "done" ? "emblem-checked" : "computer"
        }
        Kirigami.Heading {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            level: 1
            text: ({
                    "wait": qsTr("One moment..."),
                    "start": qsTr("Use Windows programs on WistOS"),
                    "download": window.now.downloading > 0 ? qsTr("Downloading Windows") : qsTr("Get Windows from Microsoft"),
                    "prepare": qsTr("Getting ready"),
                    "install": qsTr("Installing Windows"),
                    "stopped": qsTr("Windows is not ready yet"),
                    "done": qsTr("Windows mode is ready")
                })[window.page]
        }
        Controls.Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            text: ({
                    "wait": "",
                    "start": qsTr("Your Windows programs open next to your other apps, each in its own window. WistOS sets everything up for you."),
                    "download": window.now.downloading > 0 ? qsTr("%1 GB of about 6 GB. Setup goes on by itself when it is finished. Keep this window open.").arg((window.now.downloading / 1e9).toFixed(1)) : qsTr("Microsoft's page is open in your browser. Choose Windows 11 for x64, then your language, then Download. Setup goes on by itself."),
                    "prepare": qsTr("WistOS may ask for your password, to add the parts it needs."),
                    "install": qsTr("This can take an hour. You can close this window and keep using your PC."),
                    "stopped": qsTr("Setup stopped before it was finished. It can go on where it was."),
                    "done": qsTr("Your Windows programs are in the Start menu. To add one, open its installer from your files. Enter your Windows key in the Settings program of Windows.")
                })[window.page]
        }

        Image {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: window.peeking
            fillMode: Image.PreserveAspectFit
            cache: false
            source: window.picture
            Accessible.name: qsTr("What Windows shows now")
        }
        Controls.ProgressBar {
            Layout.fillWidth: true
            visible: ["download", "prepare", "install", "wait"].includes(window.page)
            readonly property real part: window.page === "install" ? window.now.percent / 100 : window.page === "download" ? Math.min(0.95, window.now.downloading / 6e9) : 0
            indeterminate: part <= 0
            value: part
        }
        Controls.Label {
            Layout.alignment: Qt.AlignHCenter
            visible: window.page === "install" && window.now.percent > 0
            text: qsTr("About %1%").arg(window.now.percent)
        }
        Kirigami.InlineMessage {
            Layout.fillWidth: true
            type: window.now.why !== "" && window.page === "start" ? Kirigami.MessageType.Information : Kirigami.MessageType.Error
            text: window.page === "start" && window.now.why !== "" ? qsTr("Not possible on this PC now: %1").arg(window.now.why) : window.now.problem
            visible: text !== ""
        }
        ColumnLayout {
            Layout.alignment: Qt.AlignHCenter
            visible: window.page === "start" && window.now.why === ""
            Controls.CheckBox {
                id: licence
                text: qsTr("I have a Windows 11 Pro licence")
            }
            Controls.CheckBox {
                id: terms
                text: qsTr("I accept Microsoft's licence terms for Windows 11")
            }
            Controls.Label {
                text: "<a href=\"https://www.microsoft.com/useterms\">" + qsTr("Read the terms") + "</a>"
                onLinkActivated: link => Qt.openUrlExternally(link)
            }
        }
        Item {
            Layout.fillHeight: true
            visible: !window.peeking
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing
            Controls.Button {
                visible: ["install", "stopped", "prepare"].includes(window.page)
                text: qsTr("Cancel setup...")
                onClicked: sure.open()
            }
            Controls.Button {
                visible: window.page === "download"
                text: qsTr("Back")
                onClicked: window.wanted = false
            }
            Item {
                Layout.fillWidth: true
            }
            Controls.Button {
                visible: window.page === "download"
                text: qsTr("I already have the file...")
                onClicked: window.tell("choose")
            }
            Controls.Button {
                visible: window.page === "install"
                checkable: true
                checked: window.details
                text: qsTr("Details")
                onToggled: window.details = checked
            }
            Controls.Button {
                visible: window.page === "done"
                text: qsTr("Settings...")
                onClicked: window.tell("settings")
            }
            Controls.Button {
                visible: ["start", "download", "stopped", "done"].includes(window.page)
                enabled: window.page !== "start" || (window.now.why === "" && licence.checked && terms.checked)
                highlighted: true
                text: ({
                        "start": qsTr("Set up"),
                        "download": qsTr("Open Microsoft's page"),
                        "stopped": qsTr("Continue"),
                        "done": qsTr("Start Windows")
                    })[window.page] ?? ""
                onClicked: {
                    if (window.page === "start") {
                        window.wanted = true;
                        if (window.now.file !== "")
                            window.begin();
                        else
                            window.tell("page");
                    } else {
                        window.tell(({
                                "download": "page",
                                "stopped": "continue",
                                "done": "programs"
                            })[window.page]);
                    }
                }
            }
        }
    }

    Kirigami.PromptDialog {
        id: sure
        title: qsTr("Cancel setup?")
        subtitle: qsTr("What was installed so far is removed. The file from Microsoft stays in your Downloads folder.")
        standardButtons: Kirigami.Dialog.NoButton
        customFooterActions: [
            Kirigami.Action {
                text: qsTr("Keep going")
                onTriggered: sure.close()
            },
            Kirigami.Action {
                text: qsTr("Cancel setup")
                onTriggered: {
                    sure.close();
                    window.details = false;
                    window.stopping = true;
                    window.tell("stop");
                }
            }
        ]
    }
}
