.pragma library

// Each layout is a list of places: left, top, width, height, in twelfths of
// the screen, so halves, thirds and quarters are all whole numbers.
const all = [
    [[0, 0, 6, 12], [6, 0, 6, 12]],
    [[0, 0, 8, 12], [8, 0, 4, 12]],
    [[0, 0, 4, 12], [4, 0, 4, 12], [8, 0, 4, 12]],
    [[0, 0, 6, 12], [6, 0, 6, 6], [6, 6, 6, 6]],
    [[0, 0, 6, 6], [6, 0, 6, 6], [0, 6, 6, 6], [6, 6, 6, 6]],
    [[0, 0, 3, 12], [3, 0, 6, 12], [9, 0, 3, 12]]
];

// Rounds the edges, not the sizes, so neighbours never overlap or leave a gap.
function place(zone, area) {
    const left = Math.round(area.x + area.width * zone[0] / 12);
    const top = Math.round(area.y + area.height * zone[1] / 12);
    const right = Math.round(area.x + area.width * (zone[0] + zone[2]) / 12);
    const bottom = Math.round(area.y + area.height * (zone[1] + zone[3]) / 12);
    return { x: left, y: top, width: right - left, height: bottom - top };
}
