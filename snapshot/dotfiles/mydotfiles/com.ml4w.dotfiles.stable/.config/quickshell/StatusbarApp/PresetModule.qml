import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import qs.CustomTheme

// One-click combined presets: sets both the asusctl fan profile AND the
// supergfxctl GPU mode together, instead of switching them separately.
//   Battery Saver -> asusctl profile Quiet       + supergfxctl Integrated
//   Gaming        -> asusctl profile Performance + supergfxctl Hybrid
// Independent from PowerProfileModule / GfxModeModule — this is a shortcut
// on top of them, not a replacement. Both underlying tools are shelled out to
// via Process since there's no native Quickshell service for either preset
// combo.
Rectangle {
    id: presetRoot

    readonly property var presets: [
        {
            "key": "battery",
            "label": "Battery Saver",
            "sub": "Quiet fans + Integrated GPU",
            "short": "🔋",
            "fanProfile": "Quiet",
            "gfxMode": "Integrated"
        },
        {
            "key": "gaming",
            "label": "Gaming",
            "sub": "Performance fans + Hybrid GPU",
            "short": "🎮",
            "fanProfile": "Performance",
            "gfxMode": "Hybrid"
        }
    ]

    // Which preset was last applied from here. Purely local UI state — we
    // don't try to reverse-derive this from the live fan/GPU state, since the
    // user may have changed either independently via the other widgets.
    property string activeKey: ""
    property bool menuOpen: false
    property bool focused: false
    property string statusText: ""
    property bool busy: false

    readonly property var activePreset: {
        for (let i = 0; i < presets.length; i++)
            if (presets[i].key === activeKey)
                return presets[i]
        return null
    }
    readonly property string shortLabel: activePreset ? activePreset.short : "⚡"

    function activate(): void {
        presetRoot.menuOpen = !presetRoot.menuOpen
    }

    function applyPreset(preset: var): void {
        if (presetRoot.busy)
            return
        presetRoot.busy = true
        presetRoot.statusText = "Applying " + preset.label + "..."
        fanProc.profile = preset.fanProfile
        fanProc.pendingKey = preset.key
        fanProc.pendingGfx = preset.gfxMode
        fanProc.running = true
    }

    // Step 1: set the fan profile.
    Process {
        id: fanProc
        property string profile: ""
        property string pendingKey: ""
        property string pendingGfx: ""
        command: ["asusctl", "profile", "set", profile]
        onExited: (exitCode) => {
            // Step 2: set the GPU mode regardless of step 1's exit code, so a
            // fan-profile hiccup doesn't leave the GPU mode stuck.
            gfxProc.mode = pendingKey === "" ? "" : fanProc.pendingGfx
            gfxProc.pendingKey = pendingKey
            gfxProc.running = true
        }
    }

    // Step 2: set the GPU mode via supergfxctl.
    Process {
        id: gfxProc
        property string mode: ""
        property string pendingKey: ""
        command: ["supergfxctl", "-m", mode]
        stdout: StdioCollector {
            onStreamFinished: {
                presetRoot.activeKey = gfxProc.pendingKey
                presetRoot.statusText = text.trim().length > 0
                    ? text.trim() : "Preset applied."
                presetRoot.busy = false
            }
        }
    }

    readonly property bool active: mouseArea.containsMouse || presetRoot.focused || presetRoot.menuOpen

    implicitWidth: 30
    implicitHeight: 30
    radius: 15

    color: active ? Theme.primary : "transparent"
    Behavior on color {
        ColorAnimation { duration: 500; easing.type: Easing.OutQuint }
    }

    Text {
        anchors.centerIn: parent
        text: presetRoot.shortLabel
        font.pixelSize: 15
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: presetRoot.activate()
    }

    // ==========================================
    // PRESET POPUP
    // ==========================================
    PopupWindow {
        id: popup
        anchor.item: presetRoot
        anchor.edges: Edges.Bottom
        anchor.gravity: Edges.Bottom
        anchor.margins.top: 10
        anchor.rect.x: presetRoot.width / 2 - popup.width / 2

        visible: presetRoot.menuOpen

        HyprlandFocusGrab {
            windows: [popup]
            active: presetRoot.menuOpen
            onCleared: presetRoot.menuOpen = false
        }

        implicitWidth: 260
        implicitHeight: menuColumn.implicitHeight + 16
        color: "transparent"

        FocusScope {
            id: keyScope
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: presetRoot.menuOpen = false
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
                model: presetRoot.presets
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool selected: modelData.key === presetRoot.activeKey
                    Layout.fillWidth: true
                    implicitHeight: 46
                    radius: 4
                    color: rowMouse.containsMouse || selected ? Theme.primary : "transparent"
                    Behavior on color {
                        ColorAnimation { duration: 200; easing.type: Easing.OutQuint }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Text {
                            Layout.alignment: Qt.AlignVCenter
                            text: modelData.short
                            font.pixelSize: 16
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Text {
                                text: modelData.label
                                color: (rowMouse.containsMouse || selected) ? Theme.background : Theme.primary
                                font.family: Theme.fontFamily
                                font.pixelSize: 14
                                font.bold: selected
                            }
                            Text {
                                text: modelData.sub
                                color: (rowMouse.containsMouse || selected) ? Theme.background : Theme.primary
                                opacity: 0.7
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                            }
                        }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: presetRoot.applyPreset(modelData)
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                Layout.topMargin: 4
                visible: presetRoot.statusText.length > 0
                text: presetRoot.statusText
                color: Theme.primary
                opacity: 0.7
                wrapMode: Text.WordWrap
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }
        }
    }
}
