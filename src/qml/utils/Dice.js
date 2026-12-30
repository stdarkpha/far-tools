function eligible(files, extensions, excluded, search) {
    const query = search.trim().toLowerCase();
    const skip = new Set(excluded.map(name => name.toLowerCase()));
    return files.filter(file => {
        if (extensions.length && !extensions.includes(file.ext)) return false;
        if (query && !file.name.toLowerCase().includes(query) && !file.folder.toLowerCase().includes(query)) return false;
        return !file.directory.toLowerCase().split('/').some(part => skip.has(part));
    });
}

// Draw without replacement. Prefer fresh files, then fill any remaining slots.
function draw(pool, count, mode, avoid, random = Math.random) {
    const picks = [];
    function take(items) {
        if (!items.length || picks.length >= count) return;
        if (mode === 2) items.sort((a, b) => b.mtime - a.mtime);
        const folders = new Map();
        if (mode === 1) {
            for (const file of items) {
                if (!folders.has(file.directory)) folders.set(file.directory, []);
                folders.get(file.directory).push(file);
            }
        }
        const groups = mode === 1 ? Array.from(folders.values()) : [items];
        while (groups.length && picks.length < count) {
            const g = groups.length === 1 ? 0 : Math.floor(random() * groups.length);
            const group = groups[g];
            // The earlier of two uniform indices favours newer files without excluding old ones.
            const fraction = mode === 2 ? Math.min(random(), random()) : random();
            picks.push(group.splice(Math.floor(fraction * group.length), 1)[0]);
            if (!group.length) groups.splice(g, 1);
        }
    }
    take(pool.filter(file => !avoid.has(file.url)));
    if (picks.length < count) take(pool.filter(file => avoid.has(file.url)));
    return picks;
}
