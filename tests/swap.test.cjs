const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const load = path => readFileSync(`${__dirname}/../src/qml/${path}.js`, 'utf8');
const batch = new Function(load('utils/Formats') + '\n' + load('components/swap/Selection') + `
    return intent => batch(intent, pairs);
`)();
const urls = ['file:///tmp/a%20%23.JPEG', 'file:///other/b.jpg'];
const expect = urls.map(url => ({ urls: [url], size: 10, mtime: 20 }));
const request = { kind: 'files', urls, expect, ext: 'jpg', action: 'WebP' };
assert.deepEqual(batch(request), urls.map((url, i) => ({ url, pair: 'JPG:WebP', expect: expect[i] })));
assert.equal(batch({ ...request, urls: [urls[0], urls[0]] }).length, 1);
for (const invalid of [{ kind: 'mixed' }, { ext: '' }, { action: 'MP4' }, { expect: [] },
    { expect: expect.slice(1) }, { urls: [] }, { urls: ['file:///other/c.jpg'] }])
    assert.equal(batch({ ...request, ...invalid }), null);
