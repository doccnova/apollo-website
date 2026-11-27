import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam

ShellRoot {
    id: root
    
    readonly property string targetScreenName: {
        const names = Quickshell.screens.map(s => s.name);
        if (names.includes("eDP-1")) return "eDP-1";
        if (names.includes("HDMI-A-1")) return "HDMI-A-1";
        return names.length > 0 ? names[0] : "";
    }

    IpcHandler {
      target: "lock"
        function lock(): void {
        root.unlocking = false;
        root.statusMessage = "";
        sessionLock.locked = true;
      }
    }

  
    property string sharedPassword: ""
    property string statusMessage: ""
    property bool isAuthenticating: false
    property bool unlocking: false
    property int shakeTrigger: 0


    property color colBg: "#0f0f17"
    property color colSurface: "#171724"
    property color colPrimary: "#a6bfff"
    property color colText: "#f4f4f8"
    property color colSubtext: "#b4b4c6"
    property color colError: "#ff6b8b"


    FileView {
        id: colorFile
        path: Quickshell.env("HOME") + "/.local/state/quickshell/user/generated/colors.json"
        watchChanges: true

        onFileChanged: reload()

        onLoaded: {
            try {
                const raw = JSON.parse(text());
                const c = (raw.colors && raw.colors.dark) ? raw.colors.dark
                        : raw.dark ? raw.dark
                        : raw.colors ? raw.colors
                        : raw;

                if (c.background) root.colBg = c.background;
                if (c.surface_container || c.surface) root.colSurface = c.surface_container || c.surface;
                if (c.primary) root.colPrimary = c.primary;
                if (c.on_surface || c.on_background) root.colText = c.on_surface || c.on_background;
                if (c.on_surface_variant) root.colSubtext = c.on_surface_variant;
                if (c.error) root.colError = c.error;
            } catch (e) {
                console.warn("Failed to parse Matugen colors.json:", e);
            }
        }
    }


    Timer {
        id: unlockTimer
        interval: 280
        repeat: false

        onTriggered: {
            sessionLock.locked = false;
            root.unlocking = false;
        }
    }


    PamContext {
        id: pam
        config: "login"

        onPamMessage: {
            if (responseRequired) {
                pam.respond(root.sharedPassword);
            }
        }

        onCompleted: result => {
            root.isAuthenticating = false;

            if (result === PamResult.Success) {
                root.sharedPassword = "";
                root.statusMessage = "";
                root.unlocking = true;
                unlockTimer.start();
            } else {
                root.sharedPassword = "";
                root.statusMessage = pam.message || "Wrong password!";
                root.shakeTrigger++;
            }
        }
    }


    WlSessionLock {
        id: sessionLock
        locked: false

        WlSessionLockSurface {
            id: surface

            Rectangle {
                anchors.fill: parent
                color: root.colBg


                Image {
                    id: wallpaper
                    anchors.fill: parent
                    source: Qt.resolvedUrl("bg")
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    visible: false
                }


                MultiEffect {
                    anchors.fill: wallpaper
                    source: wallpaper
                    visible: wallpaper.status === Image.Ready

                    blurEnabled: true
                    blurMax: 64
                    blur: root.unlocking ? 0.0 : blurProgress
                    brightness: root.unlocking ? 0.0 : -0.15

                    Behavior on blur {
                        enabled: root.unlocking

                        NumberAnimation {
                            duration: 260
                            easing.type: Easing.InOutCubic
                        }
                    }

                    Behavior on brightness {
                        enabled: root.unlocking

                        NumberAnimation {
                            duration: 260
                            easing.type: Easing.InOutCubic
                        }
                    }

                    property real blurProgress: 0.0

                    NumberAnimation on blurProgress {
                        from: 0.0
                        to: 1.0
                        duration: 450
                        easing.type: Easing.OutCubic
                    }
                }


                Rectangle {
                    id: clockFrame
                    anchors.centerIn: parent
                    width: 340
                    height: 250
                    radius: 24

                    color: Qt.rgba(
                        root.colSurface.r,
                        root.colSurface.g,
                        root.colSurface.b,
                        0.72
                    )

                    border.color: Qt.rgba(
                        root.colPrimary.r,
                        root.colPrimary.g,
                        root.colPrimary.b,
                        0.35
                    )
                    border.width: 1.5


                    opacity: root.unlocking ? 0.0 : cardOpacity
                    scale: root.unlocking ? 0.94 : cardScale

                    Behavior on opacity {
                        enabled: root.unlocking

                        NumberAnimation {
                            duration: 240
                            easing.type: Easing.InCubic
                        }
                    }

                    Behavior on scale {
                        enabled: root.unlocking

                        NumberAnimation {
                            duration: 240
                            easing.type: Easing.InCubic
                        }
                    }

                    property real cardOpacity: 0.0
                    property real cardScale: 0.92

                    Component.onCompleted: entryAnim.start()

                    ParallelAnimation {
                        id: entryAnim

                        NumberAnimation {
                            target: clockFrame
                            property: "cardOpacity"
                            to: 1.0
                            duration: 380
                            easing.type: Easing.OutCubic
                        }

                        NumberAnimation {
                            target: clockFrame
                            property: "cardScale"
                            to: 1.0
                            duration: 420
                            easing.type: Easing.OutBack
                        }
                    }


                    transform: Translate {
                        id: shakeOffset
                        x: 0
                    }

                    Connections {
                        target: root

                        function onShakeTriggerChanged() {
                            shakeAnim.restart();
                        }
                    }

                    SequentialAnimation {
                        id: shakeAnim

                        NumberAnimation {
                            target: shakeOffset
                            property: "x"
                            to: -12
                            duration: 50
                        }

                        NumberAnimation {
                            target: shakeOffset
                            property: "x"
                            to: 12
                            duration: 50
                        }

                        NumberAnimation {
                            target: shakeOffset
                            property: "x"
                            to: -8
                            duration: 50
                        }

                        NumberAnimation {
                            target: shakeOffset
                            property: "x"
                            to: 8
                            duration: 50
                        }

                        NumberAnimation {
                            target: shakeOffset
                            property: "x"
                            to: 0
                            duration: 50
                        }
                    }


                    Timer {
                        interval: 1000
                        running: true
                        repeat: true
                        triggeredOnStart: true

                        onTriggered: {
                            const now = new Date();
                            timeText.text = Qt.formatTime(now, "HH:mm");
                            dateText.text = Qt.formatDate(now, "dddd, MMM d");
                        }
                    }

                                        // Overlapping Circular Avatar (~/.face)
                    Item {
                        id: avatarBadge
                        width: 94
                        height: 94
                        anchors.horizontalCenter: parent.horizontalCenter
                        // Centers the circle right on the top border of clockFrame
                        anchors.verticalCenter: parent.top
                        visible: avatarImg.status === Image.Ready

                        // Backing ring matching the card & Matugen primary accent
                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: root.colSurface
                            border.color: Qt.rgba(root.colPrimary.r, root.colPrimary.g, root.colPrimary.b, 0.65)
                            border.width: 2
                        }

                        // Circular mask + ~/.face image (Qt 6.5+ MultiEffect)
                        Image {
                            id: avatarImg
                            anchors.fill: parent
                            anchors.margins: 4
                            source: "file://" + Quickshell.env("HOME") + "/.face"
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: false
                            visible: false
                        }

                        Rectangle {
                            id: avatarMask
                            anchors.fill: avatarImg
                            radius: width / 2
                            visible: false
                            layer.enabled: true
                        }

                        MultiEffect {
                            anchors.fill: avatarImg
                            source: avatarImg
                            maskEnabled: true
                            maskSource: avatarMask
                        }
                    }


                    Column {
                        anchors.centerIn: parent
                        spacing: 10

                        Text {
                            id: timeText
                            anchors.horizontalCenter: parent.horizontalCenter
                            color: root.colText
                            font.pixelSize: 64
                            font.weight: Font.Bold
                        }

                        Text {
                            id: dateText
                            anchors.horizontalCenter: parent.horizontalCenter
                            color: root.colSubtext
                            font.pixelSize: 15
                            font.letterSpacing: 0.5
                        }

                        Item {
                            width: 1
                            height: 8
                        }

                        TextField {
                            id: passwordField
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 240
                            height: 40

                            echoMode: TextInput.Password
                            placeholderText: "Enter password..."
                            placeholderTextColor: Qt.rgba(
                                root.colSubtext.r,
                                root.colSubtext.g,
                                root.colSubtext.b,
                                0.55
                            )

                            color: root.colText
                            horizontalAlignment: TextInput.AlignHCenter
                            focus: true
                            enabled: !root.isAuthenticating && !root.unlocking

                            text: root.sharedPassword

                            onTextEdited: {
                                root.sharedPassword = text;
                                root.statusMessage = "";
                            }

                            background: Rectangle {
                                radius: 12

                                color: Qt.rgba(
                                    root.colBg.r,
                                    root.colBg.g,
                                    root.colBg.b,
                                    0.45
                                )

                                border.color: passwordField.activeFocus
                                    ? Qt.rgba(
                                        root.colPrimary.r,
                                        root.colPrimary.g,
                                        root.colPrimary.b,
                                        0.85
                                    )
                                    : Qt.rgba(
                                        root.colPrimary.r,
                                        root.colPrimary.g,
                                        root.colPrimary.b,
                                        0.2
                                    )

                                border.width: 1.5
                            }

                            onAccepted: {
                                if (root.sharedPassword.length === 0
                                    || root.isAuthenticating
                                    || root.unlocking) {
                                    return;
                                }

                                root.isAuthenticating = true;
                                root.statusMessage = "Verifying...";
                                pam.start();
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.statusMessage
                            color: root.colError
                            font.pixelSize: 12
                            height: 16
                        }
                    }
                }
            }
        }
    }
}
