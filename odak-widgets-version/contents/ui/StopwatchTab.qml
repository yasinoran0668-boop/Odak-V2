import QtQuick
import QtQuick.Layouts
import "../code/Theme.js" as Theme

Item {
    id: view
    required property var hud

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // Big stopwatch display
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 96
            radius: 10
            color: hud.palette.subCardBg
            border.width: 1
            border.color: hud.swRunning ? hud.palette.accent : hud.palette.cardBorder

            Text {
                anchors.centerIn: parent
                text: hud.swDisplay
                color: hud.swRunning ? hud.palette.accent : hud.palette.textPrimary
                font.pixelSize: 44
                font.bold: true
                font.family: "monospace"
            }
        }

        // Buttons
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                radius: 8
                color: hud.swRunning ? hud.palette.dangerBg : hud.palette.accent

                Text {
                    anchors.centerIn: parent
                    text: hud.swRunning ? hud.tr("PAUSE") : hud.tr("START")
                    color: hud.swRunning ? hud.palette.onDanger : hud.palette.onAccent
                    font.pixelSize: 10.5
                    font.bold: true
                    font.letterSpacing: 1
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: hud.swRunning ? hud.pauseStopwatch() : hud.startStopwatch()
                }
            }

            Rectangle {
                Layout.preferredWidth: 110
                Layout.preferredHeight: 34
                radius: 8
                color: hud.palette.buttonBg
                border.width: 1
                border.color: hud.palette.cardBorder
                opacity: hud.swRunning ? 1.0 : 0.45

                Text {
                    anchors.centerIn: parent
                    text: hud.tr("LAP")
                    color: hud.palette.textPrimary
                    font.pixelSize: 10.5
                    font.bold: true
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: hud.swRunning
                    cursorShape: hud.swRunning ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: hud.lapStopwatch()
                }
            }

            Rectangle {
                Layout.preferredWidth: 110
                Layout.preferredHeight: 34
                radius: 8
                color: hud.palette.buttonBg
                border.width: 1
                border.color: hud.palette.cardBorder

                Text {
                    anchors.centerIn: parent
                    text: hud.tr("RESET")
                    color: hud.palette.textSecondary
                    font.pixelSize: 10.5
                    font.bold: true
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: hud.resetStopwatch()
                }
            }
        }

        // Lap list
        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: hud.swLaps
            spacing: 4

            delegate: Rectangle {
                required property var modelData
                width: ListView.view.width
                height: 28
                radius: 6
                color: hud.palette.rowAlt

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10

                    Text {
                        text: "#" + modelData.lap
                        color: hud.palette.textMuted
                        font.pixelSize: 10.5
                        font.bold: true
                        Layout.preferredWidth: 36
                    }
                    Text {
                        text: "+" + modelData.split
                        color: hud.palette.accent
                        font.pixelSize: 11
                        font.family: "monospace"
                        Layout.fillWidth: true
                    }
                    Text {
                        text: modelData.total
                        color: hud.palette.textPrimary
                        font.pixelSize: 11
                        font.bold: true
                        font.family: "monospace"
                    }
                }
            }
        }
    }
}
