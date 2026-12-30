pragma Singleton
import QtQuick

// App-wide navigation state. Add `page: "XPage.qml"` (file in pages/) when a feature is ported.
QtObject {
    readonly property var destinations: [
        {
            section: "Overview"
        },
        {
            id: "dashboard",
            icon: "dashboard",
            label: "Dashboard",
            desc: "Live Monitoring & Usage",
            page: "DashboardPage.qml"
        },
        {
            section: "Features"
        },
        {
            id: "neat",
            logo: true,
            icon: "vector-arrange-above",
            label: "Neat - File Organizer",
            desc: "Organize your files by category, extension, or both.",
            page: "NeatPage.qml"
        },
        {
            id: "sync",
            logo: true,
            icon: "sync-rounded",
            label: "Sync - File Synchronizer",
            desc: "Link folders and volumes in one virtual binding.",
            page: "sync/IndexPage.qml"
        },
        {
            id: "hunt",
            logo: true,
            icon: "document-duplicate",
            label: "Hunt - Duplicate Finder",
            desc: "Find exact duplicates and visually similar photos.",
            page: "HuntPage.qml"
        },
        {
            id: "alter",
            logo: true,
            icon: "rename-16",
            label: "Alter - Bulk Rename",
            desc: "Rename many files at once with combined rules.",
            page: "AlterPage.qml"
        },
        {
            id: "space",
            logo: true,
            icon: "items-grid-small-16",
            label: "Space - Disk Analyzer",
            desc: "See which files and folders use your storage.",
            page: "SpacePage.qml"
        },
        {
            id: "dice",
            logo: true,
            icon: "shuffle-variant",
            label: "Dice - Random Picker",
            desc: "Pick random files from one or more folders.",
            page: "DicePage.qml"
        },
        {
            id: "swap",
            logo: true,
            icon: "swap",
            label: "Swap - File Converter",
            desc: "Convert files locally without replacing the originals.",
            page: "SwapPage.qml"
        },
        {
            section: "App"
        },
        {
            id: "history",
            icon: "history-line-duotone",
            label: "History",
            desc: "Past operations"
        },
        {
            id: "agent",
            icon: "bot",
            label: "AI Agent",
            desc: "Assistant"
        },
        {
            id: "settings",
            icon: "settings",
            label: "Settings",
            desc: "Preferences",
            page: "SettingsPage.qml"
        }
    ]

    readonly property string defaultPage: "dashboard"
    property string current: defaultPage
    // Quick wheel request { feature, action, kind, urls, folder }, taken by that page's PageState.
    property var intent: null

    readonly property var currentItem: destinations.find(d => d.id === current)
    readonly property string currentPage: currentItem.page ?? "PlaceholderPage.qml"
}
