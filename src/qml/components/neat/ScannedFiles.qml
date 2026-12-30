pragma ComponentBehavior: Bound
import QtQuick
import "../../composables"

// Selection uses URLs so identical filenames in different folders stay independent.
QtObject {
    id: preview
    property string query
    property int categoryIndex: -1
    onCategoriesChanged: {
        if (categoryIndex >= 0 && !categories[categoryIndex]?.entries.length) categoryIndex = -1
    }
    property int sortIndex: 0
    property var selected: []
    property var excluded: []
    readonly property var source: Neat.scannedFiles
    onSourceChanged: reset()
    readonly property var selectedSet: new Set(selected)
    readonly property var excludedSet: new Set(excluded)
    readonly property var presets: {
        const items = []
        for (let i = 0; i < Neat.presets.count; ++i) {
            const p = Neat.presets.get(i)
            items.push({ name: p.name, symbol: p.symbol, extensions: p.extensions,
                         tint: p.tint || Theme.primary })
        }
        items.push({ name: qsTr("Others"), symbol: "file", tint: Theme.outline, extensions: "" })
        return items
    }
    readonly property var byExtension: {
        const lookup = new Map()
        for (const preset of presets) {
            for (const ext of preset.extensions.toLowerCase().split(/,\s*/)) {
                if (ext && !lookup.has(ext)) lookup.set(ext, preset)
            }
        }
        return lookup
    }
    readonly property var files: source.filter(file => !excludedSet.has(file.url)).map(file => {
        const preset = byExtension.get(file.ext) ?? presets[presets.length - 1]
        return Object.assign({}, file, { preset })
    })
    readonly property var categories: presets.map(p => group(p.name, p, files.filter(f => f.preset === p)))
    readonly property var extensions: {
        const groups = new Map()
        for (const file of files) {
            if (!groups.has(file.ext)) groups.set(file.ext, [])
            groups.get(file.ext).push(file)
        }
        return Array.from(groups, ([ext, entries]) => ({ ext, entries }))
            .sort((a, b) => b.entries.length - a.entries.length || a.ext.localeCompare(b.ext))
    }
    readonly property var filtered: {
        const term = query.trim().toLowerCase()
        const key = ["name", "ext", "size", "mtime"][Math.floor(sortIndex / 2)]
        const direction = (sortIndex % 2 ? -1 : 1) * (key === "size" || key === "mtime" ? -1 : 1)
        const matches = categories[categoryIndex]?.entries ?? files
        return matches.filter(f => f.name.toLowerCase().includes(term)).sort((a, b) => {
            const diff = typeof a[key] === "string" ? a[key].localeCompare(b[key]) : a[key] - b[key]
            return direction * diff
        })
    }

    function group(title, preset, entries) {
        return { title, preset, entries, size: entries.reduce((sum, f) => sum + f.size, 0) }
    }
    function sizeLabel(bytes) {
        const units = ["B", "KB", "MB", "GB", "TB"]
        let i = 0
        while (bytes >= 1024 && i < units.length - 1) { bytes /= 1024; ++i }
        return bytes.toFixed(i ? 2 : 0) + " " + units[i]
    }
    function count(entries) { return entries.filter(f => selectedSet.has(f.url)).length }
    function toggle(entries) {
        const next = new Set(selected)
        const remove = count(entries) === entries.length
        for (const file of entries) {
            if (remove) next.delete(file.url)
            else next.add(file.url)
        }
        selected = Array.from(next)
    }
    function exclude(url) {
        selected = selected.filter(item => item !== url)
        excluded = excluded.concat(url)
    }
    function reset() {
        categoryIndex = -1
        selected = []
        excluded = []
    }
}
