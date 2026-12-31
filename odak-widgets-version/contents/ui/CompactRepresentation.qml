import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme
import "../code/Format.js" as Format

Item {
    id: compact
    required property var hud

    Layout.minimumWidth: row.implicitWidth + 18
    Layout.preferredWidth: row.implicitWidth + 22
    Layout.minimumHeight: 28

    Rectangle {
        anchors.fill: parent
        anchors.margins: 2
        radius: 8
        color: hud.palette.cardBg
        border.width: 1
        border.color: hud.wbActive !== "idle" ? hud.palette.accent : hud.palette.cardBorder

        RowLayout {
            id: row
            anchors.centerIn: parent
            spacing: 6

            Rectangle {
                width: 7
                height: 7
                radius: 4
                color: hud.wbActive === "work" ? hud.palette.accent
                     : hud.wbActive === "break" ? "#F5A623"
                     : hud.palette.textMuted
            }

            Text {
                text: hud.wbActive !== "idle"
                    ? (Plasmoid.configuration.pomodoroEnabled
                        ? hud.wbPhaseRemaining
                        : Format.formatHms(hud.wbActive === "work" ? hud.wbWorkMs : hud.wbBreakMs))
                    : (hud.countdown.days + "g · " + hud.clockHours + ":" + hud.clockMinutes)
                color: hud.palette.textPrimary
                font.pixelSize: 12
                font.bold: true
                font.family: "monospace"
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: hud.expanded = !hud.expanded
        }
    }
}
