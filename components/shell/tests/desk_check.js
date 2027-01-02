// The stage, the stacks and the full-screen script, with a pretend window manager.
const fs = require("fs"), vm = require("vm"), assert = require("assert");
const same = (a, b) => assert.deepStrictEqual(JSON.parse(JSON.stringify(a)), b);
const box = vm.createContext({});
vm.runInContext(fs.readFileSync(process.argv[2], "utf8").replace(".pragma library", "") + ";this.api={stage,together,apart,kind,stacks}", box);
const { stage, together, apart, kind, stacks } = box.api;
const win = (id, app = id, minimized = false) => ({ id, app, minimized });

let now = stage([], [win("a"), win("b"), win("c")], "a", "");
same([now.groups, now.hide, now.show], [[["a"], ["b"], ["c"]], ["b", "c"], []]);
// Another one comes forward: the first goes to the side.
now = stage(now.groups, [win("a"), win("b"), win("c", "c", true)], "b", "a");
same([now.hide, now.show], [["a"], []]);
// Kept together, both come back.
const pair = together(now.groups, "c", "b");
same(pair, [["a"], ["b", "c"]]);
same(stage(pair, [win("a"), win("b"), win("c", "c", true)], "b", "a").show, ["c"]);
// One that was put away by hand stays away while its group stands.
same(stage(pair, [win("b"), win("c", "c", true)], "b", "b").show, []);
same(apart(pair, "c"), [["a"], ["b"], ["c"]]);
// A second window of the same program joins; a dialog in front changes nothing; closed ones go.
same(stage([["a"]], [win("a", "x"), win("d", "x")], "d", "a").groups, [["a", "d"]]);
same(stage([["a"], ["b"]], [win("a")], "dialog", "a"), { groups: [["a"]], now: null, hide: [], show: [] });

const file = (name, isDir = false) => ({ name, isDir });
same([kind("a.JPG"), kind("b.tar.gz"), kind("README"), kind("c.odt")], ["pictures", "packed", "others", "texts"]);
const files = [file("Work", true), file("x.desktop"), file("1.png"), file("2.jpg"), file("a.pdf")];
same(stacks(files, "").map(one => one.stack ?? one.name), ["Work", "x.desktop", "pictures", "a.pdf"]);
same(stacks(files, "pictures").map(one => one.stack ?? one.name), ["Work", "x.desktop", "pictures", "1.png", "2.jpg", "a.pdf"]);

// Full screen.
const signal = () => { const all = []; return { connect: one => all.push(one), fire: (...args) => all.forEach(one => one(...args)) }; };
let made = 1;
const first = { id: "d1" }, list = [];
const workspace = { desktops: [first], currentDesktop: first, windowAdded: signal(), windowList: () => list, most: 20,
    createDesktop(at, name) { if (this.desktops.length < this.most) this.desktops = [...this.desktops, { id: `d${++made}`, name }]; },
    removeDesktop(one) { this.desktops = this.desktops.filter(other => other.id !== one.id); } };
const open = (id, more = {}) => { const one = { internalId: id, caption: id, normalWindow: true, desktops: [workspace.currentDesktop], fullScreen: false, fullScreenChanged: signal(), closed: signal(), ...more }; list.push(one); workspace.windowAdded.fire(one); return one; };
const full = (one, on) => { one.fullScreen = on; one.fullScreenChanged.fire(); };
vm.runInNewContext(fs.readFileSync(process.argv[3], "utf8"), { workspace });
const film = open("film"), other = open("other");
full(film, true);
assert.equal(workspace.desktops.length, 2);
assert.equal(workspace.currentDesktop.id, film.desktops[0].id);
const late = open("late");
full(film, false);
same([workspace.desktops.map(one => one.id), workspace.currentDesktop.id, film.desktops[0].id, late.desktops[0].id], [["d1"], "d1", "d1", "d1"]);
// Closed while it fills the screen; on all desktops; no more desktops to have.
full(other, true); other.closed.fire(); assert.equal(workspace.desktops.length, 1);
full(open("all", { desktops: [] }), true); assert.equal(workspace.desktops.length, 1);
// A film that starts that way.
const started = open("started", { fullScreen: true }); assert.equal(workspace.desktops.length, 2); assert.equal(workspace.currentDesktop.id, started.desktops[0].id);
started.closed.fire(); same([workspace.desktops.length, workspace.currentDesktop.id], [1, "d1"]);
workspace.most = 1; full(film, true); same([workspace.desktops.length, film.desktops[0].id], [1, "d1"]); full(film, false);
console.log("ok");
