// node tests/palettes.test.cjs
const assert = require("assert");
const src = require("fs").readFileSync(
  `${__dirname}/../src/qml/utils/Palettes.js`,
  "utf8",
);
const P = new Function(
  `${src}; return { presets, contrast, sections, accents, builtin, ratio, roles, shift, lightFill, parseTheme, formatColor, parseColor }`,
)();
const names = (list) => list.flatMap((s) => s.items.map((i) => i.name));

assert.strictEqual(P.presets.length, 9);
for (const { tokens } of P.presets) {
  const keys = Object.keys(tokens);
  for (const hex of Object.values(tokens)) assert(/^#[0-9a-f]{6}$/.test(hex));
  assert.deepStrictEqual(
    names(P.sections(tokens, "", true)).sort(),
    [...keys].sort(),
  );
  assert.deepStrictEqual(names(P.sections(tokens, "", false)), keys);
}
const extra = { primary: "#ABCDEF", accent_color: "#010203" };
assert.deepStrictEqual(
  P.sections(extra, "", true).map((s) => s.title),
  ["Primary & Accent", "Other / Extra Tokens"],
);
assert.deepStrictEqual(names(P.sections(extra, " abc ", true)), ["primary"]);
assert.deepStrictEqual(P.sections(extra, "zzz", false), []);
assert.deepStrictEqual(P.sections({}, "", true), []);
assert.strictEqual(P.contrast("#ffffff"), "#000000");
assert.strictEqual(P.contrast("#ff000000"), "#ffffff");

assert.strictEqual(P.shift("#ff0000", 120, 1), "#00ff00");
assert.strictEqual(P.shift("#00b4e5", 0, 1), "#00b4e5");
for (const [id, accent] of Object.entries(P.accents)) {
  const svg = require("fs").readFileSync(
    `${__dirname}/../src/qml/assets/logo/${id}.svg`,
    "utf8",
  );
  const custom = { neat: "#12a7ff", hunt: "#fe7701" }[id];
  if (custom) assert.strictEqual(accent, custom);
  else assert(svg.includes(accent), `${id} accent differs from its logo`);
  for (const dark of [false, true]) {
    const t = P.builtin(accent, dark);
    assert.deepStrictEqual(Object.keys(t).sort(), Object.keys(P.roles).sort());
    for (const hex of Object.values(t)) assert(/^#[0-9a-f]{6}$/.test(hex));
    for (const [fg, bg] of [
      ["primary", "surface_container"],
      ["secondary", "surface_container"],
      ["tertiary", "surface_container"],
      ["primary", "surface"],
      ["secondary", "surface"],
      ["tertiary", "surface"],
      ["error", "surface"],
      ["on_primary_container", "primary_container"],
      ["on_secondary_container", "secondary_container"],
      ["on_surface_variant", "surface_container_high"],
    ])
      assert(P.ratio(t[fg], t[bg]) >= 4.5, `${id} ${dark} ${fg}`);
    if (dark) assert(P.ratio(t.on_primary, t.primary) >= 4.5, `${id} dark fill`);
    else {
      assert.strictEqual(t.on_primary, "#ffffff");
      assert(P.ratio("#ffffff", P.lightFill(accent)) >= 3, `${id} light fill`);
    }
  }
}
assert(/^#[0-9a-f]{6}$/.test(P.shift(P.accents.alter, 0, 2)));
assert.deepStrictEqual(P.parseTheme('{"surface":"#0A0b0c"}'), {
  tokens: { surface: "#0A0b0c" },
});
for (const bad of [
  "",
  "nope",
  "null",
  "[]",
  "{}",
  '{"primary":"#000000"}',
  '{"surface":"#fff"}',
  '{"surface":"red"}',
  '{"surface":"#000000","x":1}',
  '{"surface":"#000000","<b>":"#000000"}',
])
  assert(P.parseTheme(bad).error, bad);
assert.strictEqual(P.formatColor("#858585", 1), "133, 133, 133");
assert.strictEqual(P.formatColor("#ff0000", 2), "0, 100%, 50%");
for (const hex of ["#000000", "#ffffff", "#ff0000", "#00ff00", "#0000ff"])
  for (const f of [0, 1, 2])
    assert.strictEqual(P.parseColor(P.formatColor(hex, f), f), hex);
assert.strictEqual(P.parseColor(" 12ABEF ", 0), "#12abef");
for (const [text, f] of [["#12a", 0], ["256, 0, 0", 1], ["1, 2", 1], ["1%, 2%, 3%", 1], ["361, 0%, 0%", 2], ["", 2]])
  assert.strictEqual(P.parseColor(text, f), "", text);
console.log("ok");
