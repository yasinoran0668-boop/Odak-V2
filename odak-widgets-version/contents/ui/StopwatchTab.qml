import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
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

    readonly property bool useFlip: Plasmoid.configuration.digitStyle !== "plain"
    readonly property int displayPx: Math.max(46, Math.min(96, Math.round(Math.min(width / 10, height / 3.8))))
    readonly property int flipSz: Math.max(44, Math.min(104, Math.round(Math.min(width / 10.5, height / 3.2))))
    readonly property int maxBlockW: Math.max(480, Math.min(820, Math.round(width * 0.72)))
    readonly property var swMainParts: {
        var base = String(hud.swDisplay || "00:00.00").split(".")[0];
        return base.split(":");
    }
    readonly property string swCentis: {
        var arr = String(hud.swDisplay || "00:00.00").split(".");
        return arr.length > 1 ? arr[1] : "00";
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 12

        // Big stopwatch display (Flip or Plain based on digitStyle)
        Rectangle {
            Layout.fillWidth: true
            Layout.maximumWidth: view.maxBlockW
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredHeight: view.useFlip
                ? Math.max(120, Math.round(view.flipSz * 1.45))
                : Math.max(108, Math.round(view.displayPx * 1.9))
            radius: 12
            color: hud.palette.subCardBg
            border.width: 1
            border.color: hud.swRunning ? hud.palette.accent : hud.palette.cardBorder

            RowLayout {
                anchors.centerIn: parent
                visible: view.useFlip
                spacing: Math.max(8, Math.round(view.flipSz * 0.14))

                FlipTimeRow {
                    id: swFlipRow
                    hud: view.hud
                    parts: view.swMainParts
                    highlightIndex: view.swMainParts.length - 1
                    useFlip: true
                    targetCardSize: view.flipSz
                    availableWidth: Math.max(220, view.maxBlockW - 110)
                    showColons: true
                }

                RowLayout {
                    spacing: 3
                    Layout.alignment: Qt.AlignBottom
                    Layout.bottomMargin: 4
                    Text {
                        text: "."
                        color: hud.palette.accent
                        font.pixelSize: Math.max(20, Math.round(swFlipRow.effectiveSize * 0.5))
                        font.bold: true
                    }
                    FlipDigit {
                        digit: view.swCentis[0] || "0"
                        cardSize: Math.max(28, Math.round(swFlipRow.effectiveSize * 0.62))
                        cardBg: hud.palette.flipBg
                        textColor: hud.palette.accent
                        accentBorder: Theme.rgba(hud.palette.accent, 0.45)
                        fastMode: true
                    }
                    FlipDigit {
                        digit: view.swCentis[1] || "0"
                        cardSize: Math.max(28, Math.round(swFlipRow.effectiveSize * 0.62))
                        cardBg: hud.palette.flipBg
                        textColor: hud.palette.accent
                        accentBorder: Theme.rgba(hud.palette.accent, 0.45)
                        fastMode: true
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: !view.useFlip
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
