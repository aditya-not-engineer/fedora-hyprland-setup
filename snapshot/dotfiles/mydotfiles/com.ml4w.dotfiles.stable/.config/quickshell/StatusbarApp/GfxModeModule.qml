import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import qs.CustomTheme

// Shows the active GPU mode (Hybrid / Integrated) and opens a popup to switch
// between them via `supergfxctl`. Unlike PowerProfileModule there's no native
// Quickshell service for this, so we shell out with Process to read (-g) and
// set (-m) the mode. Switching may require a logout, which supergfxctl
// reports on stdout; we surface that as a short status line in the popup.
Rectangle {
    id: gfxRoot

    property string current: "Hybrid"
    property bool menuOpen: false
    property bool focused: false
    property string statusText: ""

    readonly property var modes: ["Hybrid", "Integrated"]

    readonly property string shortLabel: current === "Integrated" ? "I" : "H"

    function refresh(): void { getProc.running = true }

    function setMode(mode: string): void {
        if (mode === gfxRoot.current)
            return
        setProc.mode = mode
        setProc.running = true
    }

    function activate(): void {
        gfxRoot.menuOpen = !gfxRoot.menuOpen
    }

    Process {
        id: getProc
        command: ["supergfxctl", "-g"]
        stdout: StdioCollector {
            onStreamFinished: {
                let t = text.trim()
                if (t.length > 0)
                    gfxRoot.current = t
            }
        }
    }

    Process {
        id: setProc
        property string mode: ""
        command: ["supergfxctl", "-m", mode]
        stdout: StdioCollector {
            onStreamFinished: {
                gfxRoot.statusText = text.trim()
                gfxRoot.refresh()
            }
        }
    }

    Component.onCompleted: refresh()

    readonly property bool active: mouseArea.containsMouse || gfxRoot.focused || gfxRoot.menuOpen

    implicitWidth: 30
    implicitHeight: 30
    radius: 15

    color: active ? Theme.primary : "transparent"
    Behavior on color {
        ColorAnimation { duration: 500; easing.type: Easing.OutQuint }
    }

    Text {
        anchors.centerIn: parent
        text: gfxRoot.shortLabel
        font.family: Theme.fontFamily
        font.pixelSize: 13
        font.bold: true
        color: gfxRoot.active ? Theme.background : Theme.primary
        Behavior on color {
            ColorAnimation { duration: 500; easing.type: Easing.OutQuint }
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: gfxRoot.activate()
    }

    // ==========================================
    // SWITCH POPUP
    // ==========================================
    PopupWindow {
        id: popup
        anchor.item: gfxRoot
        anchor.edges: Edges.Bottom
        anchor.gravity: Edges.Bottom
        anchor.margins.top: 10
        anchor.rect.x: gfxRoot.width / 2 - popup.width / 2

        visible: gfxRoot.menuOpen

        HyprlandFocusGrab {
            windows: [popup]
            active: gfxRoot.menuOpen
            onCleared: gfxRoot.menuOpen = false
        }

        implicitWidth: 240
        implicitHeight: menuColumn.implicitHeight + 16
        color: "transparent"

        FocusScope {
            id: keyScope
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: gfxRoot.menuOpen = false
        }

        onVisibleChanged: {
            if (visible)
                keyScope.forceActiveFocus()
        }

        Rectangle {
            anchors.fill: parent
            radius: 8
            color: Theme.background
            border.color: Theme.primary
            border.width: 1
        }

        ColumnLayout {
            id: menuColumn
            anchors.fill: parent
            anchors.margins: 8
            spacing: 2

            Repeater {
                model: gfxRoot.modes
                delegate: Rectangle {
                    required property string modelData
                    readonly property bool selected: modelData === gfxRoot.current
                    Layout.fillWidth: true
                    implicitHeight: 36
                    radius: 4
                    color: rowMouse.containsMouse || selected ? Theme.primary : "transparent"
                    Behavior on color {
                        ColorAnimation { duration: 200; easing.type: Easing.OutQuint }
                    }

                    Text {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: Text.AlignVCenter
                        text: modelData + (modelData === "Integrated" ? "  (Eco)" : "  (Standard)")
                        color: (rowMouse.containsMouse || selected) ? Theme.background : Theme.primary
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        font.bold: selected
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: gfxRoot.setMode(modelData)
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                Layout.topMargin: 4
                visible: gfxRoot.statusText.length > 0
                text: gfxRoot.statusText
                color: Theme.primary
                opacity: 0.7
                wrapMode: Text.WordWrap
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }
        }
    }
}
