import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme

Item {
    id: full
    required property var hud

    Layout.minimumWidth: 420
    Layout.minimumHeight: 330
    Layout.preferredWidth: 640
    Layout.preferredHeight: 410

    property int activeTab: Math.max(0, Math.min(5, Number(Plasmoid.configuration.activeTab) || 0))
    readonly property var tabs: [
        { key: "COUNTDOWN", idx: 0 },
        { key: "CLOCK", idx: 1 },
        { key: "STOPWATCH", idx: 2 },
        { key: "FOCUS", idx: 3 },
        { key: "NOTES", idx: 4 },
        { key: "PROGRESS", idx: 5 }
    ]

    Rectangle {
        anchors.fill: parent
        radius: 16
        color: hud.palette.cardBg
        border.width: 1
        border.color: hud.palette.cardBorder
        clip: true

        // Top subtle specular line
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: 1
            color: Theme.rgba(hud.palette.accent, 0.35)
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            // Header bar
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    width: 8
                    height: 8
                    radius: 4
                    color: hud.wbActive === "work" ? hud.palette.accent
                         : hud.wbActive === "break" ? "#F5A623"
                         : Theme.rgba(hud.palette.accent, 0.55)
                }

                Text {
                    text: (Plasmoid.configuration.customTitle || "ODAK").toUpperCase()
                    color: hud.palette.textPrimary
                    font.pixelSize: 12
                    font.bold: true
                    font.letterSpacing: 1.6
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Text {
                    text: hud.clockHours + ":" + hud.clockMinutes
                    color: hud.palette.textMuted
                    font.pixelSize: 11
                    font.family: "monospace"
                    visible: full.activeTab !== 1
                }

                Rectangle {
                    width: 26
                    height: 26
                    radius: 7
                    color: settingsMouse.containsMouse ? hud.palette.buttonHover : hud.palette.buttonBg
                    border.width: 1
                    border.color: hud.palette.cardBorder

                    Text {
                        anchors.centerIn: parent
                        text: "⚙"
                        color: hud.palette.textSecondary
                        font.pixelSize: 13
                    }

                    MouseArea {
                        id: settingsMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Plasmoid.internalAction("configure").trigger()
                    }
                }
            }

            // Tab switcher
            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                Repeater {
                    model: full.tabs
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool selected: full.activeTab === modelData.idx

                        Layout.fillWidth: true
                        height: 28
                        radius: 7
                        color: selected ? Theme.rgba(hud.palette.accent, 0.16)
                             : tabMouse.containsMouse ? hud.palette.buttonHover : "transparent"
                        border.width: 1
                        border.color: selected ? Theme.rgba(hud.palette.accent, 0.45) : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: hud.tr(modelData.key)
                            color: selected ? hud.palette.accent : hud.palette.textSecondary
                            font.pixelSize: 9.5
                            font.bold: true
                            font.letterSpacing: 0.7
                            elide: Text.ElideRight
                        }

                        MouseArea {
                            id: tabMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                full.activeTab = modelData.idx;
                                Plasmoid.configuration.activeTab = modelData.idx;
                            }
                        }
                    }
                }
            }

            // Main active view
            StackLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                currentIndex: full.activeTab

                CountdownTab { hud: full.hud }
                ClockTab { hud: full.hud }
                StopwatchTab { hud: full.hud }
                FocusTab { hud: full.hud }
                NotesTab { hud: full.hud }
                ProgressTab { hud: full.hud }
            }

            // Quote footer bar
            Rectangle {
                visible: Boolean(Plasmoid.configuration.showQuoteBar)
                Layout.fillWidth: true
                height: 28
                radius: 8
                color: hud.palette.subCardBg
                border.width: 1
                border.color: hud.palette.cardBorder

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    Text {
                        text: "\"" + hud.currentQuote.text + "\""
                        color: hud.palette.textSecondary
                        font.pixelSize: 10.5
                        font.italic: true
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Text {
                        text: "— " + hud.currentQuote.author
                        color: hud.palette.textMuted
                        font.pixelSize: 10
                        font.bold: true
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: hud.nextQuote()
                }
            }
        }
    }
}
