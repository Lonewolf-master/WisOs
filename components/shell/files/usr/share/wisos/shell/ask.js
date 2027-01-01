.pragma library
// Reads a question in the words of KDE's small helper (see /usr/local/bin/kdialog).
const WITH_WORD = ["title", "icon", "desktopfile", "default", "yes-label", "no-label", "cancel-label", "ok-label", "continue-label", "attach", "geometry", "dontagain"];
const KINDS = ["msgbox", "error", "sorry", "yesno", "warningyesno", "warningcontinuecancel", "yesnocancel", "inputbox", "password", "menu", "checklist", "textbox"];

function read(all) {
    const words = all.split("\x1f").slice(0, -1);
    const asked = { kind: "msgbox", title: "WisOs", text: "", start: "", usual: "", lines: false, rows: [], labels: {} };
    const rest = [];
    for (let i = 0; i < words.length; i++) {
        const name = words[i].startsWith("--") ? words[i].slice(2) : "";
        if (KINDS.includes(name) && !rest.length)
            asked.kind = name;
        else if (name === "separate-output")
            asked.lines = true;
        else if (WITH_WORD.includes(name)) {
            const word = words[++i] ?? "";
            if (name === "title")
                asked.title = word;
            else if (name === "default")
                asked.usual = word;
            else if (name.endsWith("-label"))
                asked.labels[name.slice(0, -6)] = word;
        } else
            rest.push(words[i]);
    }
    // That helper also takes the two signs "\n" for a new line.
    asked.text = (rest.shift() ?? "").replace(/\\n/g, "\n");
    if (asked.kind === "inputbox")
        asked.start = rest[0] ?? "";
    const step = asked.kind === "menu" ? 2 : asked.kind === "checklist" ? 3 : 0;
    for (let i = 0; step && i + step <= rest.length; i += step)
        asked.rows.push({ tag: rest[i], text: rest[i + 1], on: step === 3 && rest[i + 2] === "on" });
    return asked;
}

// The row that is chosen at the start.
function first(asked) {
    return Math.max(0, asked.rows.findIndex(one => asked.usual && (one.tag === asked.usual || one.text === asked.usual)));
}

// The next row that starts with this letter, or -1.
function next(asked, row, letter) {
    const all = asked.rows.length, small = letter.toLowerCase();
    for (let i = 1; small.trim() && i <= all; i++)
        if (asked.rows[(row + i) % all].text.toLowerCase().startsWith(small))
            return (row + i) % all;
    return -1;
}

// What the program that asked gets to read.
function said(asked, row, ticks, text) {
    switch (asked.kind) {
    case "inputbox":
    case "password":
        return text + "\n";
    case "menu":
        return asked.rows[row] ? asked.rows[row].tag + "\n" : "";
    case "checklist": {
        const chosen = asked.rows.filter((one, i) => ticks[i]).map(one => one.tag);
        return asked.lines ? chosen.map(one => one + "\n").join("") : chosen.map(one => `"${one}"`).join(" ") + "\n";
    }
    }
    return "";
}
if (typeof module !== "undefined")
    module.exports = { read, first, next, said };
