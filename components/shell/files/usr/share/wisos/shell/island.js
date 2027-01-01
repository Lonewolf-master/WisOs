.pragma library
// The shapes of the Island, drawn from the top edge of its window down. For every design.
const all = ["wave", "pebble", "notch", "pearls", "dial", "sunrise", "leaf", "facet", "ribbon", "thread"];
// How far each stands below the edge. Those with 0 grow out of it.
const gaps = {wave: 0, pebble: 10, notch: 0, pearls: 10, dial: 8, sunrise: 0, leaf: 10, facet: 10, ribbon: 8, thread: 8};
// What the outline needs on both sides besides the words.
const sides = {wave: 20, pebble: 20, notch: 20, pearls: 18, dial: 0, sunrise: 30, leaf: 20, facet: 18, ribbon: 16, thread: 14};
// How high it is when closed.
const highs = {wave: 40, pebble: 38, notch: 38, pearls: 38, dial: 58, sunrise: 48, leaf: 38, facet: 38, ribbon: 38, thread: 38};

function known(name) {
    return all.indexOf(name) >= 0;
}

function box(x, y, w, h, a, b, c, d) {
    const most = Math.max(0, Math.min(w, h) / 2);
    [a, b, c, d] = [a, b ?? a, c ?? a, d ?? a].map(one => Math.min(one, most));
    return `M${x + a} ${y}L${x + w - b} ${y}Q${x + w} ${y} ${x + w} ${y + b}L${x + w} ${y + h - c}Q${x + w} ${y + h} ${x + w - c} ${y + h}L${x + d} ${y + h}Q${x} ${y + h} ${x} ${y + h - d}L${x} ${y + a}Q${x} ${y} ${x + a} ${y}Z`;
}

// A box whose corners are parts of a circle, up to a pill.
function pill(x, y, w, h, r) {
    r = Math.max(0, Math.min(r, w / 2, h / 2));
    return `M${x + r} ${y}L${x + w - r} ${y}A${r} ${r} 0 0 1 ${x + w} ${y + r}L${x + w} ${y + h - r}A${r} ${r} 0 0 1 ${x + w - r} ${y + h}L${x + r} ${y + h}A${r} ${r} 0 0 1 ${x} ${y + h - r}L${x} ${y + r}A${r} ${r} 0 0 1 ${x + r} ${y}Z`;
}

// "room" is the width of the window, w and h are those of the Island; "circle" is the round
// clock of the dial. "up" goes from 0 (closed) to 1 (open), so that one shape runs into the other.
function outline(name, room, w, h, up, circle) {
    w = Math.max(8, w);
    h = Math.max(4, h);
    up = Math.max(0, Math.min(1, up));
    const l = (room - w) / 2, r = l + w, y = gaps[name] ?? 10, m = room / 2;
    switch (name) {
    case "wave": {
        const f = 32, k = Math.min(22, w / 2);
        return `M${l - f} 0C${l - 4} 0 ${l - 6} ${h} ${l + k} ${h}L${r - k} ${h}C${r + 6} ${h} ${r + 4} 0 ${r + f} 0Z`;
    }
    case "notch": {
        const k = 13, q = Math.min(20, h / 2);
        return `M${l - k} 0Q${l} 0 ${l} ${Math.min(k, h - q)}L${l} ${h - q}Q${l} ${h} ${l + q} ${h}L${r - q} ${h}Q${r} ${h} ${r} ${h - q}L${r} ${Math.min(k, h - q)}Q${r} 0 ${r + k} 0Z`;
    }
    case "dial": {
        // The words stand in a band behind the clock; opened, both become one panel.
        const c = circle || 58, band = (c - 18) * (1 - up) + h * up, top = y + (h - band) / 2;
        if (up > 0.35 || w < c + 12)
            return pill(l, y, w, h, 29);
        // One line around both: where they overlap there must be neither a hole nor an edge.
        const half = h / 2, b = Math.min(band, h) / 2, mid = top + band / 2, k = Math.min(20, b), from = l + half + Math.sqrt(Math.max(0, half * half - b * b));
        return `M${from} ${mid - b}L${r - k} ${mid - b}A${k} ${k} 0 0 1 ${r} ${mid - b + k}L${r} ${mid + b - k}A${k} ${k} 0 0 1 ${r - k} ${mid + b}L${from} ${mid + b}A${half} ${half} 0 1 1 ${from} ${mid - b}Z`;
    }
    case "sunrise": {
        // Closed half a sun; the more it opens, the straighter its sides, so that the corners
        // of what stands in it stay inside.
        const a = w / 2 + 14 * (1 - up), s = up * Math.max(0, h - 50), e = up * Math.max(0, a - 50);
        const down = s + (h - s) * 0.72, in_ = e + (a - e) * 0.55;
        return `M${m - a} 0L${m - a} ${s}C${m - a} ${down} ${m - in_} ${h} ${m - e} ${h}L${m + e} ${h}C${m + in_} ${h} ${m + a} ${down} ${m + a} ${s}L${m + a} 0Z`;
    }
    case "leaf":
        return box(l, y, w, h, 4, 26, 4, 26);
    case "facet": {
        const k = Math.min(20, h / 2), e = 6;
        return `M${l - e + k} ${y}L${r + e - k} ${y}L${r + e} ${y + k}L${r + e} ${y + h - k}L${r + e - k} ${y + h}L${l - e + k} ${y + h}L${l - e} ${y + h - k}L${l - e} ${y + k}Z`;
    }
    case "ribbon": {
        const e = 18, k = 13;
        return `M${l - e} ${y}L${r + e} ${y}L${r + e - k} ${y + h / 2}L${r + e} ${y + h}L${l - e} ${y + h}L${l - e + k} ${y + h / 2}Z`;
    }
    case "thread": {
        // Closed there is only a fine line below the words.
        const t = 4 + (h - 4) * up;
        return pill(l, y + (h - t), w, t, 2 + 22 * up);
    }
    default:
        return pill(l, y, w, h, 19 + 11 * up);
    }
}
