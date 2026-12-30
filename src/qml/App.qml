import QtQuick
import "layouts"
import "composables"
import "pages/sync" as Sync

AppLayout {
    id: shell
    readonly property QtObject theme: Theme
    // The graph popup lives in the window overlay, outside the shell.
    opacity: 1 - (transientLoader.item?.detailProgress ?? 0)
    Component.onCompleted: Navigation.current = Navigation.defaultPage
    function launch(intent) {
        Navigation.intent = intent.kind === "empty" ? null : intent;
        Navigation.current = intent.feature;
    }

    Item {
        id: pageLoader
        anchors.fill: parent
        opacity: 1
        transform: Translate {
            id: pageSlide
            y: 0
        }

        property string activePage: Navigation.destinations.find(d => d.id === Navigation.defaultPage).page
        readonly property string syncPage: Navigation.destinations.find(d => d.id === "sync").page
        readonly property bool showingSync: activePage === syncPage

        // Sync restores from its cache; keep it alive only while it changes files.
        // ponytail: it then stays loaded until the next visit, even once finished.
        Loader {
            id: syncLoader
            anchors.fill: parent
            source: "pages/" + pageLoader.syncPage
            visible: pageLoader.showingSync
            enabled: visible
            active: pageLoader.showingSync || retain
            property bool retain: false
        }
        Loader {
            id: transientLoader
            anchors.fill: parent
            source: pageLoader.showingSync ? "" : "pages/" + pageLoader.activePage
        }
        function switchPage() {
            if (showingSync)
                syncLoader.retain = !!(syncLoader.item as Sync.IndexPage)?.writing;
            activePage = Navigation.currentPage;
        }

        SequentialAnimation {
            id: pageSwap
            ParallelAnimation {
                NumberAnimation {
                    target: pageLoader
                    property: "opacity"
                    to: 0
                    duration: 200
                    easing.type: Easing.InCubic
                }
                NumberAnimation {
                    target: pageSlide
                    property: "y"
                    to: 8
                    duration: 200
                    easing.type: Easing.InCubic
                }
            }
            ScriptAction {
                script: pageLoader.switchPage()
            }
            ParallelAnimation {
                NumberAnimation {
                    target: pageLoader
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: 200
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: pageSlide
                    property: "y"
                    from: -8
                    to: 0
                    duration: 200
                    easing.type: Easing.OutCubic
                }
            }
        }

        Binding {
            target: syncLoader.item
            property: "expanded"
            value: shell.expanded
            when: !!syncLoader.item
        }
        Binding {
            target: transientLoader.item
            property: "expanded"
            value: shell.expanded
            when: !!transientLoader.item && "expanded" in transientLoader.item
        }
    }

    Connections {
        target: Navigation
        function onCurrentPageChanged() {
            if (pageLoader.activePage !== Navigation.currentPage)
                pageSwap.restart();
        }
    }
}
