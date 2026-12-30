// node tests/rename.test.cjs
const assert = require("assert");
const src = require("fs").readFileSync(
  `${__dirname}/../src/qml/utils/Rename.js`,
  "utf8",
);
const R = new Function(`${src}; return { defaults, names, visible, plan }`)();

const root = "file:///home/u/Trip";
const file = (name) => ({
  url: `${root}/${encodeURIComponent(name)}`,
  name,
  ext: name.split(".").pop().toLowerCase(),
  size: 5,
  mtime: new Date(2021, 1, 16).getTime(),
});
const files = ["my photo.JPG", "b.png", ".hidden"].map(file);
function rules(changes) {
  const all = R.defaults();
  for (const key in changes)
    Object.assign(all[key], { enabled: true }, changes[key]);
  return all;
}
const one = (changes, name = "my photo.JPG") =>
  R.names([file(name)], rules(changes), 0)[0];

assert.strictEqual(one({}), "my photo.JPG");
assert.strictEqual(
  one({ regex: { match: "(\\w+) (\\w+)", replace: "\\2 $1" } }),
  "photo my.JPG",
);
assert.strictEqual(
  one({ regex: { match: "my *", replace: "\\1", simple: true } }),
  "photo.JPG",
);
assert.strictEqual(
  one({ case: { mode: "Title", except: "NASA" } }, "nasa trip.a"),
  "NASA Trip.a",
);
assert.strictEqual(one({ remove: { from: 1, to: 3 } }), "photo.JPG");
assert.strictEqual(
  one({
    moveParts: { source: "Move", target: "To End", from: 1, to: 2, sep: "_" },
  }),
  " photo_my.JPG",
);
assert.strictEqual(
  one({
    add: { prefix: "a-", insert: "+", at: 2 },
    extension: { mode: "Lower" },
  }),
  "a-my+ photo.jpg",
);
assert.strictEqual(
  one(
    {
      autoDate: {
        mode: "Prefix",
        type: "Modified",
        fmt: "YMD",
        sep: "-",
        seg: "_",
        cent: true,
      },
    },
    "a.x",
  ),
  "2021-02-16_a.x",
);
assert.strictEqual(
  one({ appendFolder: { mode: "Suffix", sep: " " } }, "a.x"),
  "a Trip.x",
);
assert.deepStrictEqual(
  R.names(
    files.slice(0, 2),
    rules({
      numbering: { mode: "Suffix", pad: 3, sep: "-", start: 4, type: "Roman" },
    }),
    0,
  ),
  ["my photo-0IV.JPG", "b-00V.png"],
);
assert.strictEqual(
  one(
    {
      special: {
        order: "7,4",
        translate: "_=-",
        javascript: "name + '.' + ext",
      },
      add: { prefix: "x_" },
      case: { mode: "Upper" },
    },
    "a.b",
  ),
  "X-A.b",
);

assert.strictEqual(R.visible(files, rules({}).filters, root).length, 2);
assert.strictEqual(
  R.visible(files, rules({ filters: { mask: "*.png" } }).filters, root)[0].name,
  "b.png",
);

const selected = new Set(files.map((f) => f.url));
const same = R.plan(
  files.slice(0, 2),
  selected,
  files,
  rules({
    name: { mode: "Fixed", fixed: "z" },
    extension: { mode: "Fixed", fixed: "x" },
  }),
  root,
  0,
);
assert.deepStrictEqual([same.count, same.conflicts], [2, 2]);
const taken = R.plan(
  [files[0]],
  selected,
  files,
  rules({
    regex: { match: "*", replace: "b.png", incExt: true, simple: true },
  }),
  root,
  0,
);
assert.strictEqual(taken.conflicts, 1);
const swap = R.plan(
  files.slice(0, 2),
  selected,
  files,
  rules({ special: { javascript: "name === 'b' ? 'my photo.JPG' : 'b.png'" } }),
  root,
  0,
);
assert.deepStrictEqual([swap.count, swap.conflicts], [2, 0]);
// Copying without a destination must not fall back to renaming originals.
assert.throws(() =>
  R.plan(
    files,
    selected,
    files,
    rules({ copyMove: {}, add: { prefix: "x" } }),
    root,
    0,
  ),
);
// Windows marks hidden files by attribute, not by name.
const ntuser = [{ ...file("NTUSER.DAT"), hidden: true }];
assert.strictEqual(R.visible(ntuser, rules({}).filters, root).length, 0);
assert.strictEqual(
  R.visible(ntuser, rules({ filters: { hidden: true } }).filters, root).length,
  1,
);
// A Windows drive must never become a destination folder.
const drive = { ...file("a.x"), url: "file:///C:/Trip/a.x" };
assert.deepStrictEqual(
  R.plan(
    [drive],
    new Set([drive.url]),
    [drive],
    rules({ copyMove: { path: "file:///C:/out", segmentFrom: 1 } }),
    "file:///C:/Trip",
    0,
  ).changes[drive.url].dirs,
  ["Trip"],
);
console.log("rename rules ok");
