pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../composables"
import "../global" as Global

ColumnLayout {
    id: results
    required property var report
    required property var options
    signal add
    signal configure
    signal openFailed(string message)
    signal rescan
    signal clear
    signal remove(int index)
    signal process(string action, var urls)
    spacing: 8
    property var settings: options
    // View state from the page cache.
    property var saved: null
    signal replaceFolder(int index)
    property bool expandAll: saved?.expandAll ?? options.visual
    property var expanded: new Set(saved?.expanded ?? [])
    property var selected: new Set(saved?.selected ?? [])
    property var view: () => ({}) // extra state of the concrete view
    function capture() {
        return Object.assign({
            settings,
            expandAll,
            expanded: Array.from(expanded),
            selected: Array.from(selected)
        }, view());
    }
    readonly property var categories: [qsTr("All categories"), qsTr("Images"), qsTr("Videos"), qsTr("Documents"), qsTr("Archives"), qsTr("Audio"), qsTr("Other")]
    readonly property var keepOptions: [qsTr("Keep newest"), qsTr("Keep oldest"), qsTr("Keep largest"), qsTr("Keep smallest")]
    readonly property int copies: report.groups.reduce((sum, g) => sum + g.files.length - 1, 0)
    readonly property real bytes: report.groups.reduce((sum, g) => sum + g.bytes, 0)
    function toggle(file) {
        const next = new Set(selected);
        if (!next.delete(file.url))
            next.add(file.url);
        selected = next;
    }
    function keep(groups, order) {
        const next = new Set(selected);
        const field = order < 2 ? 'mtime' : 'size';
        for (const group of groups) {
            const retained = group.files.reduce((a, b) => (order % 2 ? b[field] < a[field] : b[field] > a[field]) ? b : a);
            for (const file of group.files) {
                if (file.url === retained.url)
                    next.delete(file.url);
                else
                    next.add(file.url);
            }
        }
        selected = next;
    }
    function toggleGroup(key) {
        const next = new Set(expanded);
        if (!next.delete(key))
            next.add(key);
        expanded = next;
    }
    function filterGroups(query, order, category = 0) {
        const q = query.trim().toLowerCase();
        return report.groups.filter(g => (!category || g.files.some(f => classify(f.ext) === category)) && (!q || g.files.some(f => Neat.displayPath(f.url).toLowerCase().includes(q)))).sort((a, b) => {
            if (order === 0)
                return b.bytes - a.bytes;
            if (order === 1)
                return b.files.length - a.files.length;
            return a.files[0].name.localeCompare(b.files[0].name);
        });
    }
    function classify(ext) {
        if (/^(png|jpe?g|jfif|bmp|webp|gif|tiff?|svg|avif|heic)$/.test(ext))
            return 1;
        if (/^(mp4|mkv|avi|mov|wmv|flv|webm)$/.test(ext))
            return 2;
        if (/^(docx?|xlsx?|pptx?|pdf|txt|md|csv|odt|rtf)$/.test(ext))
            return 3;
        if (/^(zip|rar|7z|tar|gz|bz2|xz)$/.test(ext))
            return 4;
        if (/^(mp3|wav|aac|flac|ogg|m4a)$/.test(ext))
            return 5;
        return 6;
    }
}
