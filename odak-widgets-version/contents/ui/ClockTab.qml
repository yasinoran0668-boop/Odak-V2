import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme

Item {
    id: view
    required property var hud
    readonly property bool useFlip: Plasmoid.configuration.digitStyle !== "plain"
    readonly property int flipSize: Math.max(76, Math.min(164, Math.round(Math.min(width / 8.5, height / 2.5))))
    readonly property int plainSize: Math.max(60, Math.min(140, Math.round(Math.min(width / 9.5, height / 2.8))))

    ColumnLayout {
        anchors.fill: parent
        spacing: 16

        Item { Layout.fillHeight: true }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: Math.max(8, Math.round(view.flipSize * 0.10))

            // Hours
            RowLayout {
                visible: view.useFlip
                spacing: Math.max(4, Math.round(view.flipSize * 0.06))
                FlipDigit { digit: hud.clockHours[0]; cardSize: view.flipSize; cardBg: hud.palette.flipBg; textColor: hud.palette.flipText }
                FlipDigit { digit: hud.clockHours[1]; cardSize: view.flipSize; cardBg: hud.palette.flipBg; textColor: hud.palette.flipText }
            }
            Text {
                visible: view.useFlip
                text: ":"
                color: hud.palette.textMuted
                font.pixelSize: Math.max(40, Math.round(view.flipSize * 0.62))
                font.bold: true
            }
            // Minutes
            RowLayout {
                visible: view.useFlip
                spacing: Math.max(4, Math.round(view.flipSize * 0.06))
                FlipDigit { digit: hud.clockMinutes[0]; cardSize: view.flipSize; cardBg: hud.palette.flipBg; textColor: hud.palette.flipText }
                FlipDigit { digit: hud.clockMinutes[1]; cardSize: view.flipSize; cardBg: hud.palette.flipBg; textColor: hud.palette.flipText }
            }
            Text {
                visible: view.useFlip
                text: ":"
                color: hud.palette.textMuted
                font.pixelSize: Math.max(40, Math.round(view.flipSize * 0.62))
                font.bold: true
            }
            // Seconds
            RowLayout {
                visible: view.useFlip
                spacing: Math.max(4, Math.round(view.flipSize * 0.06))
                FlipDigit {
                    digit: hud.clockSeconds[0]
                    cardSize: view.flipSize
                    cardBg: hud.palette.flipBg
                    textColor: hud.palette.accent
                    accentBorder: Theme.rgba(hud.palette.accent, 0.45)
                }
                FlipDigit {
                    digit: hud.clockSeconds[1]
                    cardSize: view.flipSize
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
                font.pixelSize: view.plainSize
                font.bold: true
                font.family: "monospace"
            }
        }

        // Date & metadata row
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 12

            Text {
                text: hud.clockWeekday + " · " + hud.clockDateStr
                color: hud.palette.textPrimary
                font.pixelSize: view.flipSize >= 110 ? hud.fs(19) : hud.fs(15)
                font.bold: true
            }

            Text {
                text: hud.clockNumericDate
                color: hud.palette.textSecondary
                font.pixelSize: view.flipSize >= 110 ? hud.fs(16) : hud.fs(13)
                font.family: "monospace"
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 14

            Rectangle {
                height: 24
                width: altHourTxt.implicitWidth + 16
                radius: 6
                color: hud.palette.subCardBg
                border.width: 1
                border.color: hud.palette.cardBorder
                Text {
                    id: altHourTxt
                    anchors.centerIn: parent
                    text: (Plasmoid.configuration.hourFormat24 !== false ? "12H " : "24H ") + hud.clockSmallHours + ":" + hud.clockMinutes
                    color: hud.palette.textSecondary
                    font.pixelSize: hud.fs(12)
                    font.bold: true
                    font.family: "monospace"
                }
            }

            Text {
                text: hud.tr("DAY") + " " + hud.clockDayOfYear
                color: hud.palette.textMuted
                font.pixelSize: hud.fs(12)
                font.bold: true
            }
            Text {
                text: hud.tr("WEEK_NUM") + " " + hud.clockWeekOfYear
                color: hud.palette.textMuted
                font.pixelSize: hud.fs(12)
                font.bold: true
            }
            Text {
                text: hud.clockTimeZone
                color: hud.palette.accent
                font.pixelSize: hud.fs(12)
                font.bold: true
                font.family: "monospace"
            }
        }

        Item { Layout.fillHeight: true }
    }
}
