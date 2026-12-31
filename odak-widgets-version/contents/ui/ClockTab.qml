import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme

Item {
    id: view
    required property var hud
    readonly property bool useFlip: Plasmoid.configuration.digitStyle !== "plain"

    ColumnLayout {
        anchors.fill: parent
        spacing: 12

        Item { Layout.fillHeight: true }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 8

            // Hours
            RowLayout {
                visible: view.useFlip
                spacing: 4
                FlipDigit { digit: hud.clockHours[0]; cardSize: 78; cardBg: hud.palette.flipBg; textColor: hud.palette.flipText }
                FlipDigit { digit: hud.clockHours[1]; cardSize: 78; cardBg: hud.palette.flipBg; textColor: hud.palette.flipText }
            }
            Text {
                visible: view.useFlip
                text: ":"
                color: hud.palette.textMuted
                font.pixelSize: 46
                font.bold: true
            }
            // Minutes
            RowLayout {
                visible: view.useFlip
                spacing: 4
                FlipDigit { digit: hud.clockMinutes[0]; cardSize: 78; cardBg: hud.palette.flipBg; textColor: hud.palette.flipText }
                FlipDigit { digit: hud.clockMinutes[1]; cardSize: 78; cardBg: hud.palette.flipBg; textColor: hud.palette.flipText }
            }
            Text {
                visible: view.useFlip
                text: ":"
                color: hud.palette.textMuted
                font.pixelSize: 46
                font.bold: true
            }
            // Seconds
            RowLayout {
                visible: view.useFlip
                spacing: 4
                FlipDigit {
                    digit: hud.clockSeconds[0]
                    cardSize: 78
                    cardBg: hud.palette.flipBg
                    textColor: hud.palette.accent
                    accentBorder: Theme.rgba(hud.palette.accent, 0.45)
                }
                FlipDigit {
                    digit: hud.clockSeconds[1]
                    cardSize: 78
                    cardBg: hud.palette.flipBg
                    textColor: hud.palette.accent
                    accentBorder: Theme.rgba(hud.palette.accent, 0.45)
                }
            }

            // Plain clock fallback
            Text {
                visible: !view.useFlip
                text: hud.clockHours + ":" + hud.clockMinutes + ":" + hud.clockSeconds
                color: hud.palette.textPrimary
                font.pixelSize: 66
                font.bold: true
                font.family: "monospace"
            }
        }

        // Date & metadata row
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 10

            Text {
                text: hud.clockWeekday + " · " + hud.clockDateStr
                color: hud.palette.textPrimary
                font.pixelSize: 13
                font.bold: true
            }

            Text {
                text: hud.clockNumericDate
                color: hud.palette.textSecondary
                font.pixelSize: 12
                font.family: "monospace"
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 12

            Rectangle {
                height: 22
                width: altHourTxt.implicitWidth + 14
                radius: 6
                color: hud.palette.subCardBg
                border.width: 1
                border.color: hud.palette.cardBorder
                Text {
                    id: altHourTxt
                    anchors.centerIn: parent
                    text: (Plasmoid.configuration.hourFormat24 !== false ? "12H " : "24H ") + hud.clockSmallHours + ":" + hud.clockMinutes
                    color: hud.palette.textSecondary
                    font.pixelSize: 10
                    font.bold: true
                    font.family: "monospace"
                }
            }

            Text {
                text: hud.tr("DAY") + " " + hud.clockDayOfYear
                color: hud.palette.textMuted
                font.pixelSize: 10
                font.bold: true
            }
            Text {
                text: hud.tr("WEEK_NUM") + " " + hud.clockWeekOfYear
                color: hud.palette.textMuted
                font.pixelSize: 10
                font.bold: true
            }
            Text {
                text: hud.clockTimeZone
                color: hud.palette.accent
                font.pixelSize: 10
                font.bold: true
                font.family: "monospace"
            }
        }

        Item { Layout.fillHeight: true }
    }
}
