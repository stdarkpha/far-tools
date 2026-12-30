// Space's treemap layout. Pure functions, tested by native/tests/space.test.cjs.

// Largest first. Everything past `limit` becomes one tile, so areas stay honest.
function tiles(items, limit) {
  const sorted = items.filter((i) => i.size > 0).sort((a, b) => b.size - a.size);
  if (sorted.length <= limit) return sorted;
  const rest = sorted.splice(limit - 1);
  const size = rest.reduce((sum, i) => sum + i.size, 0);
  sorted.push({ url: "", rest: rest.length, name: "", size, rank: limit });
  return sorted.sort((a, b) => b.size - a.size);
}

// Squarified: fill the shorter side with tiles while their shape keeps improving.
// One rect per tile, in the order `tiles` returned them (largest first).
function layout(tiles, width, height) {
  if (!tiles.length || width <= 0 || height <= 0) return [];
  const sizes = tiles.map((t) => t.size);
  const rects = [];
  let [x, y, w, h] = [0, 0, width, height];
  let left = sizes.reduce((sum, s) => sum + s, 0);
  for (let start = 0; start < sizes.length; ) {
    const side = Math.min(w, h);
    const scale = (w * h) / left;
    // Only the largest and smallest tile of a strip can have the worst aspect.
    const worst = (end, total) => {
      const depth = (total * scale) / side;
      const aspect = (size) => (size * scale) / depth / depth;
      return Math.max(aspect(sizes[start]), 1 / aspect(sizes[end]));
    };
    let end = start;
    let total = sizes[start];
    while (
      end + 1 < sizes.length &&
      worst(end + 1, total + sizes[end + 1]) <= worst(end, total)
    )
      total += sizes[++end];
    const depth = (total * scale) / side;
    const across = w >= h;
    let offset = 0;
    for (; start <= end; start++) {
      const length = (sizes[start] / total) * side;
      rects.push(
        across
          ? { x, y: y + offset, w: depth, h: length }
          : { x: x + offset, y, w: length, h: depth },
      );
      offset += length;
    }
    left -= total;
    // Rounding must not leave a zero or negative side for tiny tiles.
    if (across) [x, w] = [x + depth, Math.max(w - depth, 1e-9)];
    else [y, h] = [y + depth, Math.max(h - depth, 1e-9)];
  }
  return rects;
}

const HUB = 1;

// Bubbles around a hub at 0,0: area follows size, all smaller than the hub.
// `w` and `h` are the half extents, so the caller can scale the lot to fit.
// ponytail: tries every spot outwards, fine for tens of bubbles; use a front chain for hundreds.
function pack(tiles, aspect) {
  const hub = { x: 0, y: 0, r: HUB };
  const nodes = [];
  const [sx, sy] = [Math.max(1, aspect), Math.max(1, 1 / aspect)];
  const free = (x, y, r) =>
    [hub, ...nodes].every((n) => Math.hypot(n.x - x, n.y - y) >= n.r + r + (n === hub ? 0.7 : 0.28));
  tiles.forEach((tile, i) => {
    // The floor keeps tiny items clickable.
    const r = Math.max(0.2, 0.85 * Math.sqrt(tile.size / tiles[0].size));
    for (let d = HUB + r; ; d += 0.12)
      for (let step = 0; step < 48; step++) {
        const angle = i * 2.4 + (step * Math.PI) / 24;
        const [x, y] = [Math.cos(angle) * d * sx, Math.sin(angle) * d * sy];
        if (free(x, y, r)) return nodes.push({ x, y, r });
      }
  });
  const reach = (axis) => Math.max(HUB, ...nodes.map((n) => Math.abs(n[axis]) + n.r));
  return { nodes, w: reach("x"), h: reach("y") };
}
