// The verified common extension already normalizes JPEG to JPG.
function batch(intent, formats) {
    if (intent.kind !== "files" || !intent.ext || !intent.urls?.length || !intent.expect?.length)
        return null;
    const key = (intent.ext + ":" + intent.action).toLowerCase();
    const pair = [].concat(...Object.values(formats)).find(p => p.toLowerCase() === key);
    if (!pair)
        return null;
    const expected = new Map(intent.expect.map(item => [item.urls[0], item]));
    const files = [];
    for (const url of new Set(intent.urls)) {
        const expect = expected.get(url);
        if (!expect || expect.size === null || expect.urls.length !== 1)
            return null;
        files.push({ url, pair, expect });
    }
    return files;
}
