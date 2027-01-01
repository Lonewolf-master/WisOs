.pragma library
// Which pressed keys make a combination for the whole system. Numbers are those of Qt.
const SHIFT = 0x02000000, CTRL = 0x04000000, ALT = 0x08000000, META = 0x10000000;

// 0 while only Shift, Ctrl and the like are held, -1 for one that programs need themselves.
function combo(key, held) {
    // Shift, Ctrl, Meta, Alt and the locks; AltGr and its kind.
    if (!key || (key >= 0x01000020 && key <= 0x01000026) || key === 0x01001103 || key === 0x01000053 || key === 0x01000054)
        return 0;
    // Shift+Tab has a name of its own.
    if (key === 0x01000002)
        key = 0x01000001;
    const letter = key >= 0x41 && key <= 0x5a;
    // "Shift+1" arrives as "!" already.
    if (!letter && key < 0x01000000)
        held &= ~SHIFT;
    held &= SHIFT | CTRL | ALT | META;
    const f = key >= 0x01000030 && key <= 0x01000052;
    const special = key === 0x01000009 || (key >= 0x01000060 && key <= 0x0100010f);
    const good = held & META || special || ((held & CTRL) && (held & ALT)) || ((held & (ALT | CTRL)) && f) || ((held & ALT) && key === 0x01000001);
    return good ? key | held : -1;
}

// The key that is held to speak may also stand alone, if nobody types with it:
// F1 to F35, Insert, Pause and the menu key.
function speaker(key, held) {
    const alone = !(held & (SHIFT | CTRL | ALT | META));
    if (alone && ((key >= 0x01000030 && key <= 0x01000052) || [0x01000006, 0x01000008, 0x01000055].includes(key)))
        return key;
    return combo(key, held);
}
