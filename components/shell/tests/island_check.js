// Every shape of the Island, at every size and while it opens: a whole outline that stays in its window.
const fs = require("fs");
const source = fs.readFileSync(process.argv[2], "utf8").replace(".pragma library", "") + "\nmodule.exports = {all, gaps, sides, highs, known, outline, pill};";
const made = { exports: {} };
new Function("module", source)(made);
const I = made.exports;
const fail = text => { console.error(text); process.exit(1); };
if (I.all.length !== 10 || new Set(I.all).size !== 10) fail("not ten shapes");
if (I.known("nothing") || I.known(undefined) || !I.known("pebble")) fail("known");
const seen = new Set();
for (const name of I.all) {
    for (const part of [I.gaps, I.sides, I.highs]) if (typeof part[name] !== "number") fail(`${name}: a number is missing`);
    for (const size of [0.88, 1, 1.18]) for (const w of [0, 58, 104, 232, 440]) for (const up of [-0.2, 0, 0.3, 0.5, 1, 4]) {
        const high = I.highs[name] * size, h = high + Math.max(0, Math.min(1, up)) * 400, room = 620;
        const path = I.outline(name, room, w, h, up, high);
        if (!/^M[-0-9MLQCAZ. ]+Z$/.test(path)) fail(`${name} ${w}x${h} ${up}: ${path}`);
        // The numbers of a part of a circle (A) are no places.
        for (const point of path.replace(/A\S+ \S+ 0 0 1 /g, "L").match(/-?[0-9.]+ -?[0-9.]+/g)) {
            const [x, y] = point.split(" ").map(Number);
            if (!(x >= 0 && x <= room && y >= 0 && y <= I.gaps[name] + h + 1)) fail(`${name} ${w}x${h} ${up}: ${point} lies outside`);
        }
    }
    // The pearls have the pebble in their middle; their two round ones stand beside it.
    if (name !== "pearls") seen.add(I.outline(name, 620, 200, 40, 0, 40));
}
if (seen.size !== 9) fail("two shapes look the same");
