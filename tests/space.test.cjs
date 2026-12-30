// node tests/space.test.cjs
const assert = require("assert");
const src = require("fs").readFileSync(
  `${__dirname}/../src/qml/utils/Space.js`,
  "utf8",
);
const S = new Function(`${src}; return { tiles, layout, pack }`)();
const items = (sizes) => sizes.map((size, i) => ({ url: `u${i}`, size, rank: i }));

const [W, H] = [800, 400];
for (const sizes of [
  [5],
  [1, 9, 0, 4],
  Array(30).fill(7),
  Array.from({ length: 500 }, (_, i) => 1e12 / (i + 1) ** 2),
]) {
  const tiles = S.tiles(items(sizes), 120);
  const rects = S.layout(tiles, W, H);
  assert(tiles.length <= 120);
  assert.strictEqual(rects.length, tiles.length);
  const sum = (list) => list.reduce((a, b) => a + b, 0);
  assert(Math.abs(sum(tiles.map((t) => t.size)) / sum(sizes) - 1) < 1e-9);
  assert(Math.abs(sum(rects.map((r) => r.w * r.h)) - W * H) < 0.01);
  for (const r of rects)
    assert(r.x >= 0 && r.y >= 0 && r.x + r.w <= W + 0.01 && r.y + r.h <= H + 0.01);
}
assert.deepStrictEqual(S.layout(S.tiles([], 120), W, H), []);
assert.deepStrictEqual(S.layout(S.tiles(items([0]), 120), W, H), []);
assert.strictEqual(S.tiles(items(Array(130).fill(1)), 120).find((t) => !t.url).rest, 11);
for (const r of S.layout(S.tiles(items([84, 54, 36, 26, 16, 14, 10]), 120), 920, 480))
  assert(Math.max(r.w / r.h, r.h / r.w) < 4);
for (const aspect of [0.5, 1, 2.5])
  for (const sizes of [[], [5], Array(40).fill(7), Array.from({ length: 300 }, (_, i) => 1e12 / (i + 1) ** 2)]) {
    const tiles = S.tiles(items(sizes), 40);
    const { nodes, w, h } = S.pack(tiles, aspect);
    assert.strictEqual(nodes.length, tiles.length);
    nodes.forEach((a, i) => {
      assert(a.r < 1 && Math.hypot(a.x, a.y) > a.r + 1);
      assert(Math.abs(a.x) + a.r <= w && Math.abs(a.y) + a.r <= h);
      assert(!i || a.r <= nodes[i - 1].r);
      for (const b of nodes.slice(0, i)) assert(Math.hypot(a.x - b.x, a.y - b.y) > a.r + b.r);
    });
  }
console.log("ok");
