const assert = require("node:assert/strict");
const fs = require("node:fs");
const load = (name) =>
  fs.readFileSync(__dirname + "/../src/qml/utils/" + name + ".js", "utf8");
const { features, targets, wrap } = new Function(
  load("Wheel") + load("Formats") + "; return {features, targets, wrap}",
)();
const wheel = (kind, count, ext = "") =>
  features({ kind, count }, targets(ext));
assert.deepEqual(wheel("folders", 2), ["neat", "sync", "hunt", "dice"]);
assert.deepEqual(wheel("folders", 1), [
  "neat",
  "hunt",
  "alter",
  "space",
  "dice",
]);
assert.deepEqual(wheel("files", 2), ["neat", "hunt", "alter", "space", "dice"]);
assert.deepEqual(wheel("files", 2, "jpg"), [
  "neat",
  "hunt",
  "alter",
  "space",
  "dice",
  "swap",
]);
assert.deepEqual(wheel("files", 1, "jpg"), ["PNG", "WebP", "ICO", "PDF"]);
assert.deepEqual(wheel("files", 1, "mp4"), ["MP3", "GIF"]);
assert.deepEqual(wheel("files", 1, "csv"), ["JSON"]);
assert.deepEqual(wheel("files", 1, "unknown"), []);
assert.deepEqual(wheel("mixed", 2), ["neat", "hunt", "alter", "space", "dice"]);
assert.deepEqual(wheel("error", 0), []);
assert.equal(wrap(-1, 4), 3);
assert.equal(wrap(4, 4), 0);
assert.equal(wrap(2, 0), 0);
const { sectorAt, menuSide, fitSide, scroll } = new Function(
  load("Wheel") + "; return {sectorAt, menuSide, fitSide, scroll}",
)();
const hit = (x, y, rotation = 0, count = 4) =>
  sectorAt(x, y, rotation, count, 48, 192, 8);
assert.equal(hit(0, 0), -1);
assert.equal(hit(80, -80), -1);
assert.equal(hit(0, -100), 0);
assert.equal(hit(100, 0), 1);
assert.equal(hit(100, 0, -90), 2);
assert.equal(hit(0, 100, 0, 1), 0);
assert.equal(hit(-100, 0, 360), 3);
assert.equal(menuSide(0, 0, 7), "top");
assert.equal(menuSide(1, 0, 7), "right");
assert.equal(menuSide(3, 0, 7), "bottom");
assert.equal(menuSide(5, 0, 7), "left");
assert.equal(menuSide(0, -1, 4), "left");
assert.equal(menuSide(0, 1, 4), "right");
assert.equal(fitSide("top", 800, 540, 1920, 1080), "top");
assert.equal(fitSide("top", 208, 208, 1920, 1080), "right");
assert.equal(fitSide("right", 1712, 208, 1920, 1080), "bottom");
assert.equal(scroll(0, 0), null);
assert.equal(scroll(240, 0).steps, -2);
const partial = scroll(30, 0);
assert.equal(partial.steps, -1);
const continued = scroll(30, 0, partial);
assert.equal(continued.steps, 0);
assert.equal(scroll(-120, 0, continued).steps, 1);
assert.equal(scroll(90, 0, continued).steps, -1);
assert.equal(scroll(0, -8).steps, 1);
