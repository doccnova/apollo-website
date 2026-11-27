import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root
    property bool launcherOpen: false

    property var colors: ({
        background: "#1e1e2e",
        surface: "#313244",
        primary: "#cba6f7",
        on_primary: "#11111b",
        on_surface: "#cdd6f4",
        outline: "#585b70"
    })

    FileView {
        id: matugenFile
        path: Quickshell.env("HOME") + "/.local/state/quickshell/user/generated/colors.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                const c = parsed.colors?.dark ?? parsed.colors ?? parsed;
                root.colors = {
                    background: c.surface_container ?? c.background ?? "#1e1e2e",
                    surface: c.surface_container_high ?? c.surface ?? "#313244",
                    primary: c.primary ?? "#cba6f7",
                    on_primary: c.on_primary ?? c.background ?? "#11111b",
                    on_surface: c.on_surface ?? "#cdd6f4",
                    outline: c.outline_variant ?? c.primary ?? "#585b70",
                    primary_container: c.primary_container ?? "#2a4678",
                };
            } catch (e) {
                console.warn("Failed to parse Matugen colors:", e);
            }
        }
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void {
            root.launcherOpen = !root.launcherOpen;
            if (root.launcherOpen) {
                searchInput.text = "";
                appList.currentIndex = 0;
                searchInput.forceActiveFocus();
            }
        }
    }

    PanelWindow {
        id: win
        anchors.bottom: true
        implicitWidth: 560
        implicitHeight: 420
        color: "transparent"

        visible: root.launcherOpen || slideAnim.running
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.launcherOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore

        Rectangle {
            id: card
            width: parent.width
            height: parent.height + 2

            topLeftRadius: 20
            topRightRadius: 20
            bottomLeftRadius: 0
            bottomRightRadius: 0

            color: root.colors.background
            border.color: root.colors.outline
            border.width: 1

            y: root.launcherOpen ? 0 : parent.height
            Behavior on y {
                NumberAnimation {
                    id: slideAnim
                    duration: 260
                    easing.type: Easing.OutExpo
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.topMargin: 18
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                anchors.bottomMargin: 14
                spacing: 14

                TextField {
                    id: searchInput
                    Layout.fillWidth: true
                    placeholderText: "Search applications..."
                    placeholderTextColor: Qt.alpha(root.colors.on_surface, 0.5)
                    color: root.colors.on_surface
                    font.pixelSize: 15
                    leftPadding: 16
                    rightPadding: 16
                    topPadding: 12
                    bottomPadding: 12

                    background: Rectangle {
                        radius: 14
                        color: root.colors.surface
                        border.color: searchInput.activeFocus ? root.colors.primary : "transparent"
                        border.width: 1
                    }

                    onTextChanged: appList.currentIndex = 0

                    Keys.onPressed: (event) => {
                        if (event.key === Qt.Key_Escape) {
                            root.launcherOpen = false;
                        } else if (event.key === Qt.Key_Down) {
                            appList.incrementCurrentIndex();
                        } else if (event.key === Qt.Key_Up) {
                            appList.decrementCurrentIndex();
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            if (appList.currentItem) {
                                appList.currentItem.launch();
                            }
                        }
                    }
                }

                ListView {
                    id: appList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 4
                    highlight: Item{}
                    highlightMoveDuration: 35

                    model: ScriptModel {
                        values: {
                            const q = searchInput.text.toLowerCase().trim();
                            const entries = [...DesktopEntries.applications.values]
                                .filter(app => !app.noDisplay)
                                .sort((a, b) => a.name.localeCompare(b.name));
                            if (!q) return entries;
                            return entries.filter(app =>
                                app.name.toLowerCase().includes(q) ||
                                (app.genericName && app.genericName.toLowerCase().includes(q)) ||
                                (app.comment && app.comment.toLowerCase().includes(q))
                            );
                        }
                    }

                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        width: appList.width
                        height: 46
                        radius: 12
                        color: ListView.isCurrentItem ? root.colors.primary_container : "transparent"

                        Behavior on color {
                            ColorAnimation { duration: 100 }
                        }

                        function launch() {
                            modelData.execute();
                            root.launcherOpen = false;
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 12

                            Image {
                                source: Quickshell.iconPath(modelData.icon, "application-x-executable")
                                sourceSize.width: 26
                                sourceSize.height: 26
                            }

                            Text {
                                text: modelData.name
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                font.pixelSize: 15
                                font.weight: ListView.isCurrentItem ? Font.DemiBold : Font.Normal
                                color: ListView.isCurrentItem ? root.colors.on_primary : root.colors.on_surface
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onEntered: appList.currentIndex = index
                            onClicked: parent.launch()
                        }
                    }
                }
            }
        }
    }
}

