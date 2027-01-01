// Draws every widget in every look and colour, and looks for what must not be in it.
const fs = require("fs"), vm = require("vm");
const code = fs.readFileSync(process.argv[2], "utf8").replace(".pragma library", "");
const box = vm.createContext({});
vm.runInContext(code + ";this.api={setup,svg,names,looks,colours}", box);
const { setup, svg, names, looks, colours } = box.api;
setup(t => t.toISOString().slice(11, 16), (t, o) => t.toLocaleDateString("en", o));
const own = { surface: "#eaf2ec", ink: "#0b3038", soft: "#4b6b6c", accent: "#0f766e", font: "Atkinson Hyperlegible" };
const full = { battery: 82, charging: false, cpu: [3, 50, 20], used: 3.1, memory: 8, free: 146, disk: 500, title: '<b>A & "B"', artist: "C", playing: true, player: "D", at: 74, length: 202 };
const empty = { battery: -1, charging: false, cpu: [], used: 0, memory: 0, free: 0, disk: 0, title: "", artist: "", playing: false, player: "", at: 0, length: 0 };
let count = 0;
for (const { name } of names()) for (const look of looks) for (const colour of Object.keys(colours)) {
    count++;
    for (const [now, values] of [[new Date(2027, 0, 1, 9, 5), full], [new Date(2028, 11, 31, 23, 59, 59), empty]]) {
        const out = svg(name, look, colour, now, values, own);
        if (/NaN|undefined|null|var\(|Infinity|<b>/.test(out) || !out.endsWith("</svg>")) { console.log("BAD", name, look, out.match(/.{30}(NaN|undefined|null|var\(|Infinity|<b>).{10}/)?.[0]); process.exit(1); }
        if (process.argv[3] && look === "Surface" && colour === "Own" && values === full) fs.writeFileSync(`${process.argv[3]}/${name}.svg`, out);
    }
}
for (const one of names()) for (const [what, x, y, wide, high, text] of one.keys) if (x < 0 || y < 0 || x + wide > (one.wide ? 340 : 160) || y + high > 160 || !what || !text) { console.log("BAD key", one.name, what); process.exit(1); }
console.log(names().length, "widgets,", count, "designs");
