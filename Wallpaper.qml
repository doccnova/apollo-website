import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root

    // ── Matugen colours (same path as lockscreen + runner) ──
    property var colors: ({
        background: "#1e1e2e",
        surface: "#313244",
        primary: "#cba6f7",
        on_primary: "#11111b",
        on_surface: "#cdd6f4",
        outline: "#585b70",
        primary_container: "#2a4678"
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
                    primary_container: c.primary_container ?? "#2a4678"
                };
            } catch (e) {
                console.warn("Failed to parse Matugen colors:", e);
            }
        }
    }

    // ── Wallpaper directory ──
    readonly property string wallDir: Quickshell.env("HOME") + "/.wallpapers"

    property bool pickerOpen: false
    property int selectedIndex: 0
    property string statusText: ""

    // ── IPC ──
    IpcHandler {
        target: "wallpaper"
        function toggle(): void {
            root.pickerOpen = !root.pickerOpen;
            if (root.pickerOpen) {
                root.selectedIndex = 0;
                searchInput.text = "";
                searchInput.forceActiveFocus();
            }
        }
        function open(): void {
            root.pickerOpen = true;
            root.selectedIndex = 0;
            searchInput.text = "";
            searchInput.forceActiveFocus();
        }
        function close(): void {
            root.pickerOpen = false;
        }
    }

    function applyWallpaper(path) {
        if (!path) return;
        root.statusText = "Applying…";
        console.log("=== applyWallpaper called with:", path, "===");

        applyProc.command = [
            "sh", "-c",
            'FULL="$1"
             echo "1. Starting awww..."
             awww img --resize=crop "$FULL" || { echo "awww failed with $?"; exit 1; }
             echo "2. awww done, starting matugen..."
             matugen image -m dark "$FULL" || { echo "matugen failed with $?"; exit 1; }
             echo "3. matugen done, starting wallust..."
             wallust run "$FULL" || { echo "wallust failed with $?"; exit 1; }
             echo "4. wallust done, sending notification..."
             notify-send "Wallpaper Changed" "Applied: $(basename "$FULL")" -i "$FULL" || true
             echo "5. All finished successfully"
             exit 0',
            "--",
            path
        ];
        applyProc.running = true;
    }

    Process {
        id: applyProc

        stdout: StdioCollector {
            onStreamFinished: console.log("STDOUT >>>\n" + text)
        }
        stderr: StdioCollector {
            onStreamFinished: console.log("STDERR >>>\n" + text)
        }

        onStarted: console.log("Process started")
        onExited: (code, status) => {
            console.log("Process exited | code:", code, "status:", status);
            root.statusText = code === 0 ? "Done" : "Failed (" + code + ")";
            closeTimer.start();
        }
        onRunningChanged: {
            if (!running)
                console.log("Process running became false");
        }
    }
    Timer {
        id: closeTimer
        interval: 450
        onTriggered: root.pickerOpen = false
    }

    onPickerOpenChanged: {
        if (!pickerOpen && !slideAnim.running)
            Qt.quit();
    }

    PanelWindow {
        id: win
        anchors.bottom: true
        implicitWidth: 720
        implicitHeight: 480
        color: "transparent"

        visible: root.pickerOpen || slideAnim.running
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.pickerOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore

        Connections {
            target: slideAnim
            function onRunningChanged() {
                if (!slideAnim.running && !root.pickerOpen)
                    Qt.quit();
            }
        }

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

          anchors.bottom: parent.bottom
          anchors.bottomMargin: root.pickerOpen ? 0 : -height

          Behavior on anchors.bottomMargin {
            NumberAnimation {
              id: slideAnim
              duration: 260
              easing.type: Easing.OutExpo
            }
          }
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 14

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    TextField {
                        id: searchInput
                        Layout.fillWidth: true
                        placeholderText: "Filter wallpapers…"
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
                            border.color: searchInput.activeFocus
                                          ? root.colors.primary
                                          : "transparent"
                            border.width: 1
                        }

                        onTextChanged: {
                            root.selectedIndex = 0;
                            rebuildFilter();
                        }

                        Keys.onPressed: (event) => {
                            if (event.key === Qt.Key_Escape) {
                                root.pickerOpen = false;
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Down) {
                                grid.forceActiveFocus();
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                if (filteredModel.count > 0)
                                    root.applyWallpaper(filteredModel.get(0).path);
                                event.accepted = true;
                            }
                        }
                    }

                    Label {
                        text: root.statusText
                        color: root.colors.on_surface
                        opacity: 0.7
                        font.pixelSize: 13
                        visible: text.length > 0
                    }
                }

                GridView {
                    id: grid
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    cellWidth: 160
                    cellHeight: 110
                    currentIndex: root.selectedIndex
                    focus: true
                    model: filteredModel

                    Keys.onPressed: (event) => {
                        const cols = Math.max(1, Math.floor(width / cellWidth));
                        if (event.key === Qt.Key_Escape) {
                            root.pickerOpen = false;
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            if (currentIndex >= 0 && currentIndex < filteredModel.count)
                                root.applyWallpaper(filteredModel.get(currentIndex).path);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Left) {
                            currentIndex = Math.max(0, currentIndex - 1);
                            root.selectedIndex = currentIndex;
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Right) {
                            currentIndex = Math.min(count - 1, currentIndex + 1);
                            root.selectedIndex = currentIndex;
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Up) {
                            currentIndex = Math.max(0, currentIndex - cols);
                            root.selectedIndex = currentIndex;
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Down) {
                            currentIndex = Math.min(count - 1, currentIndex + cols);
                            root.selectedIndex = currentIndex;
                            event.accepted = true;
                        }
                    }

                    onCurrentIndexChanged: root.selectedIndex = currentIndex

                    delegate: Item {
                        width: grid.cellWidth
                        height: grid.cellHeight

                        required property int index
                        required property string path
                        required property string name

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 4
                            radius: 12
                            color: grid.currentIndex === index
                                   ? root.colors.primary_container
                                   : root.colors.surface
                            border.color: grid.currentIndex === index
                                          ? root.colors.primary
                                          : "transparent"
                            border.width: 2

                            Behavior on color { ColorAnimation { duration: 100 } }

                            Image {
                                anchors.fill: parent
                                anchors.margins: 4
                                source: "file://" + path
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                            }

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: 4
                                height: 22
                                radius: 6
                                color: Qt.rgba(0, 0, 0, 0.55)

                                Label {
                                    anchors.centerIn: parent
                                    width: parent.width - 8
                                    text: name
                                    elide: Text.ElideMiddle
                                    horizontalAlignment: Text.AlignHCenter
                                    font.pixelSize: 11
                                    color: "white"
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                onEntered: {
                                    grid.currentIndex = index;
                                    root.selectedIndex = index;
                                }
                                onClicked: root.applyWallpaper(path)
                            }
                        }
                    }
                }
            }
        }
    }

    ListModel { id: filteredModel }

    FolderListModel {
        id: folderModel
        folder: "file://" + root.wallDir
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.gif"]
        showDirs: false
        sortField: FolderListModel.Name

        onStatusChanged: if (status === FolderListModel.Ready) rebuildFilter()
        onCountChanged: rebuildFilter()
    }

    function rebuildFilter() {
        filteredModel.clear();
        const q = searchInput.text.toLowerCase().trim();
        for (let i = 0; i < folderModel.count; i++) {
            const name = folderModel.get(i, "fileName");
            if (!q || name.toLowerCase().includes(q)) {
                filteredModel.append({
                    name: name,
                    path: folderModel.get(i, "filePath")
                });
            }
        }
        if (root.selectedIndex >= filteredModel.count)
            root.selectedIndex = Math.max(0, filteredModel.count - 1);
    }

    Component.onCompleted: {
        root.pickerOpen = true;
        searchInput.forceActiveFocus();
    }
}
