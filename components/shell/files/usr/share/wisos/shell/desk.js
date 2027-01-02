.pragma library
// The rules behind the stage and the stacks of files, without anything of the desktop.

// Which windows stand on the stage. "groups" are lists of window names, "windows" what
// is open: {id, app, minimized}. The group of the window in front stays; the others go
// to the side. Only when another group comes are its windows opened again: one that the
// user put away by hand stays away.
function stage(groups, windows, front, before) {
    const open = new Map(windows.map(one => [one.id, one]));
    let all = groups.map(group => group.filter(id => open.has(id))).filter(group => group.length);
    for (const one of windows) {
        if (all.some(group => group.includes(one.id)))
            continue;
        // A second window of the same program joins the one it came from.
        const now = all.find(group => group.includes(before)) ?? [];
        if (now.some(id => open.get(id).app === one.app))
            now.push(one.id);
        else
            all.push([one.id]);
    }
    const now = all.find(group => group.includes(front));
    if (!now)
        return { groups: all, now: null, hide: [], show: [] };
    const other = !now.includes(before);
    return {
        groups: all,
        now,
        hide: windows.filter(one => !now.includes(one.id) && !one.minimized).map(one => one.id),
        show: other ? now.filter(id => id !== front && open.get(id).minimized) : []
    };
}

// The group with "id" joins the one with "to".
function together(groups, id, to) {
    const from = groups.find(group => group.includes(id));
    const into = groups.find(group => group.includes(to));
    if (!from || !into || from === into)
        return groups;
    return groups.filter(group => group !== from).map(group => group === into ? [...into, ...from] : group);
}

function apart(groups, id) {
    return [...groups.map(group => group.filter(one => one !== id)).filter(group => group.length), [id]];
}

const KINDS = [
    ["pictures", "folder-pictures", "jpg jpeg png gif webp svg heic avif bmp tif tiff raw"],
    ["films", "folder-videos", "mp4 mkv webm mov avi m4v mpg mpeg"],
    ["music", "folder-music", "mp3 flac ogg opus wav m4a aac"],
    ["texts", "folder-documents", "pdf doc docx odt rtf txt md epub xls xlsx ods csv ppt pptx odp"],
    ["packed", "package-x-generic", "zip tar gz xz bz2 zst 7z rar iso"]
];

function kind(name) {
    const end = name.includes(".") ? name.split(".").pop().toLowerCase() : "";
    return KINDS.find(one => one[2].split(" ").includes(end))?.[0] ?? "others";
}

// Files of one kind become a stack. Folders, programs and a kind with one file stay as
// they are. An open stack is followed by its files.
function stacks(files, open) {
    const loose = [], piles = {};
    for (const one of files) {
        if (one.isDir || one.name.endsWith(".desktop"))
            loose.push(one);
        else
            piles[kind(one.name)] = [...(piles[kind(one.name)] ?? []), one];
    }
    const found = [...loose];
    for (const [name, icon] of [...KINDS, ["others", "folder"]]) {
        const pile = piles[name] ?? [];
        if (pile.length < 2) {
            found.push(...pile);
            continue;
        }
        found.push({ stack: name, icon, count: pile.length, open: open === name });
        if (open === name)
            found.push(...pile);
    }
    return found;
}
