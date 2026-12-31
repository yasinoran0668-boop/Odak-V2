import QtQuick
import QtQuick.Layouts
import "../code/Theme.js" as Theme

Item {
    id: view
    required property var hud
    property bool resetArmed: false

    Timer {
        id: resetTimer
        interval: 3000
        repeat: false
        onTriggered: view.resetArmed = false
    }

    readonly property int displayPx: Math.max(46, Math.min(96, Math.round(Math.min(width / 10, height / 3.8))))
    readonly property int maxBlockW: Math.max(480, Math.min(820, Math.round(width * 0.72)))

    ColumnLayout {
        anchors.fill: parent
        spacing: 12

        // Big stopwatch display
        Rectangle {
            Layout.fillWidth: true
            Layout.maximumWidth: view.maxBlockW
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredHeight: Math.max(108, Math.round(view.displayPx * 1.9))
            radius: 12
            color: hud.palette.subCardBg
            border.width: 1
            border.color: hud.swRunning ? hud.palette.accent : hud.palette.cardBorder

            Text {
                anchors.centerIn: parent
                text: hud.swDisplay
                color: hud.swRunning ? hud.palette.accent : hud.palette.textPrimary
                font.pixelSize: view.displayPx
                font.bold: true
                font.family: "monospace"
            }
        }

        // Buttons
        RowLayout {
            Layout.fillWidth: true
            Layout.maximumWidth: view.maxBlockW
            Layout.alignment: Qt.AlignHCenter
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
                    font.pixelSize: hud.fs(12)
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
                Layout.preferredWidth: 115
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
                    font.pixelSize: hud.fs(12)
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
                Layout.preferredWidth: 115
                Layout.preferredHeight: 34
                radius: 8
                color: view.resetArmed ? hud.palette.dangerBg : hud.palette.buttonBg
                border.width: 1
                border.color: view.resetArmed ? "transparent" : hud.palette.cardBorder

                Text {
                    anchors.centerIn: parent
                    text: view.resetArmed ? hud.tr("CONFIRM") : hud.tr("RESET")
                    color: view.resetArmed ? hud.palette.onDanger : hud.palette.textSecondary
                    font.pixelSize: hud.fs(12)
                    font.bold: true
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (view.resetArmed) {
                            resetTimer.stop();
                            view.resetArmed = false;
                            hud.resetStopwatch();
                        } else {
                            view.resetArmed = true;
                            resetTimer.restart();
                        }
                    }
                }
            }
        }

        // Lap list
        ListView {
            Layout.fillWidth: true
            Layout.maximumWidth: view.maxBlockW
            Layout.alignment: Qt.AlignHCenter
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
                        font.pixelSize: hud.fs(12)
                        font.bold: true
                        Layout.preferredWidth: 36
                    }
                    Text {
                        text: "+" + modelData.split
                        color: hud.palette.accent
                        font.pixelSize: hud.fs(12)
                        font.family: "monospace"
                        Layout.fillWidth: true
                    }
                    Text {
                        text: modelData.total
                        color: hud.palette.textPrimary
                        font.pixelSize: hud.fs(12)
                        font.bold: true
                        font.family: "monospace"
                    }
                }
            }
        }
    }
}
