// Every shape of the Island, at every size and while it opens: a whole outline that stays in its window.
const fs = require("fs");
const source = fs.readFileSync(process.argv[2], "utf8").replace(".pragma library", "") + "\nmodule.exports = {all, gaps, sides, highs, known, outline, pill};";
const made = { exports: {} };
new Function("module", source)(made);
const I = made.exports;
const fail = text => { console.error(text); process.exit(1); };
if (I.all.length !== 10 || new Set(I.all).size !== 10) fail("not ten shapes");
if (I.known("nothing") || I.known(undefined) || !I.known("pebble")) fail("known");
const high = name => I.highs[name];
// The line as many points. A part of a circle counts as a straight line, which lies inside it.
function corners(path) {
    const points = [];
    let at = [0, 0];
    for (const [, kind, rest] of path.matchAll(/([MLQCA])([^MLQCAZ]*)/g)) {
        const n = rest.trim().split(" ").map(Number);
        if (kind === "Q" || kind === "C")
            for (let i = 1; i <= 20; i++) {
                const t = i / 20, u = 1 - t;
                points.push([0, 1].map(k => kind === "Q" ? u * u * at[k] + 2 * u * t * n[k] + t * t * n[2 + k] : u ** 3 * at[k] + 3 * u * u * t * n[k] + 3 * u * t * t * n[2 + k] + t ** 3 * n[4 + k]));
            }
        else
            points.push(n.slice(-2));
        at = n.slice(-2);
    }
    return points;
}
function within(points, x, y) {
    let yes = false;
    for (let i = 0, j = points.length - 1; i < points.length; j = i++) {
        const [a, b] = points[i], [c, d] = points[j];
        if ((b > y) !== (d > y) && x < (c - a) * (y - b) / (d - b) + a) yes = !yes;
    }
    return yes;
}
const seen = new Set();
for (const name of I.all) {
    for (const part of [I.gaps, I.sides, I.highs]) if (typeof part[name] !== "number") fail(`${name}: a number is missing`);
    for (const size of [0.88, 1, 1.18]) for (const w of [0, 58, 104, 232, 440]) for (const up of [-0.2, 0, 0.3, 0.5, 1, 4]) {
        const high = I.highs[name] * size, h = high + Math.max(0, Math.min(1, up)) * 400, room = 620;
        const path = I.outline(name, room, w, h, up, high);
        if (!/^M[-0-9MLQCAZ. ]+Z$/.test(path)) fail(`${name} ${w}x${h} ${up}: ${path}`);
        // The numbers of a part of a circle (A) are no places.
        for (const point of path.replace(/A\S+ \S+ 0 [01] 1 /g, "L").match(/-?[0-9.]+ -?[0-9.]+/g)) {
            const [x, y] = point.split(" ").map(Number);
            if (!(x >= 0 && x <= room && y >= 0 && y <= I.gaps[name] + h + 1)) fail(`${name} ${w}x${h} ${up}: ${point} lies outside`);
        }
    }
    // One closed line: where two overlap, Qt leaves a hole.
    if (I.outline(name, 620, 201, high(name), 0, high(name)).match(/M/g).length !== 1) fail(`${name}: more than one line`);
    // A message (340x124 with round corners, 18 from the edge) stays inside the opened shape.
    const inside = corners(I.outline(name, 620, 376, 160, 1, high(name)));
    const top = I.gaps[name] + 18, cut = 16 * (1 - Math.SQRT1_2);
    for (const x of [310 - 170 + cut, 310 + 170 - cut]) for (const y of [top + cut, top + 124 - cut])
        if (!within(inside, x, y)) fail(`${name}: a message sticks out at ${x} ${y}`);
    // The pearls have the pebble in their middle; their two round ones stand beside it.
    if (name !== "pearls") seen.add(I.outline(name, 620, 200, 40, 0, 40));
}
if (seen.size !== 9) fail("two shapes look the same");
