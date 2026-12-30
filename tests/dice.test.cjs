const assert = require('node:assert/strict');
const source = require('fs').readFileSync(__dirname + '/../src/qml/utils/Dice.js', 'utf8');
const { eligible, draw } = new Function(source + '; return { eligible, draw }')();
const files = ['Art', 'Art', 'Art', 'Backup'].map((folder, i) => ({
  folder, directory: '/Design/' + folder, url: String(i), name: 'Art' + i, ext: i ? 'png' : 'pdf', mtime: i
}));
assert.deepEqual(eligible(files, ['png'], ['backup'], 'ART'), files.slice(1, 3));
assert.deepEqual(eligible(files, [], [], 'back'), [files[3]]);
for (const mode of [0, 1, 2]) {
  const avoid = new Set(['0', '1', '2']);
  const picks = draw(files, 12, mode, avoid);
  assert.equal(picks[0], files[3]);
  assert.equal(new Set(picks).size, 4);
  assert.deepEqual(draw([], 1, mode, avoid), []);
}
assert.equal(draw(files, 1, 1, new Set(), () => 0.6)[0], files[3]);
assert.equal(draw(files, 1, 2, new Set(), () => 0)[0], files[3]);
assert.equal(draw(files, 1, 0, new Set(), () => 0)[0], files[0]);
