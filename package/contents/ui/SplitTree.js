.pragma library

// The layout of a tab's terminals as a tree. A leaf is {cell: id}; a split is
// {horizontal, ratio, a, b}, with `a` left of or above `b` and `ratio` the
// share of the space `a` gets. Splits are plain objects that are replaced,
// not edited, except for `ratio`, which a divider drag changes in place.

var minRatio = 0.1;

// Replace the leaf @p id by a split of that leaf and a new leaf @p newId.
function split(node, id, direction, newId) {
    if (node.cell !== undefined) {
        if (node.cell !== id) {
            return node;
        }
        return {
            horizontal: direction === "h",
            ratio: 0.5,
            a: node,
            b: {
                cell: newId
            }
        };
    }
    return {
        horizontal: node.horizontal,
        ratio: node.ratio,
        a: split(node.a, id, direction, newId),
        b: split(node.b, id, direction, newId)
    };
}

// The tree without leaf @p id; its sibling takes the place of their split.
function remove(node, id) {
    if (node.cell !== undefined) {
        return node.cell === id ? null : node;
    }
    const a = remove(node.a, id);
    const b = remove(node.b, id);
    if (a === null) {
        return b;
    }
    if (b === null) {
        return a;
    }
    return {
        horizontal: node.horizontal,
        ratio: node.ratio,
        a: a,
        b: b
    };
}

function firstCell(node) {
    return node.cell !== undefined ? node.cell : firstCell(node.a);
}

function setRatio(node, ratio) {
    node.ratio = Math.max(minRatio, Math.min(1 - minRatio, ratio));
}

// Where everything goes in a @p width by @p height area, with dividers
// @p thickness wide: {rects: {id: {x, y, w, h}}, dividers: [{x, y, w, h,
// horizontal, node, start, span}]}. `start` and `span` are where the split's
// area begins and how long it is along the divider's axis, for dragging.
function layout(tree, width, height, thickness) {
    const out = {
        rects: {},
        dividers: []
    };
    place(tree, 0, 0, width, height, thickness, out);
    return out;
}

function place(node, x, y, w, h, t, out) {
    if (node.cell !== undefined) {
        out.rects[node.cell] = {
            x: x,
            y: y,
            w: Math.max(0, w),
            h: Math.max(0, h)
        };
        return;
    }
    if (node.horizontal) {
        const aw = Math.round(Math.max(0, w - t) * node.ratio);
        place(node.a, x, y, aw, h, t, out);
        out.dividers.push({
            x: x + aw,
            y: y,
            w: t,
            h: h,
            horizontal: true,
            node: node,
            start: x,
            span: w
        });
        place(node.b, x + aw + t, y, w - aw - t, h, t, out);
    } else {
        const ah = Math.round(Math.max(0, h - t) * node.ratio);
        place(node.a, x, y, w, ah, t, out);
        out.dividers.push({
            x: x,
            y: y + ah,
            w: w,
            h: t,
            horizontal: false,
            node: node,
            start: y,
            span: h
        });
        place(node.b, x, y + ah + t, w, h - ah - t, t, out);
    }
}
