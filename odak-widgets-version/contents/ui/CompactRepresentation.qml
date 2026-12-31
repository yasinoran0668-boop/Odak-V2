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

        clip: true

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

            Text {
                visible: String(hud.compactExtraText || "") !== ""
                text: "· " + String(hud.compactExtraText || "")
                color: hud.palette.textSecondary
                font.pixelSize: 11
                font.family: "monospace"
                elide: Text.ElideRight
                Layout.maximumWidth: 150
            }
        }

        // Thin Pomodoro / Focus progress line at bottom edge of panel capsule
        Rectangle {
            visible: Boolean(Plasmoid.configuration.compactShowProgress) && Boolean(Plasmoid.configuration.pomodoroEnabled) && hud.wbActive !== "idle"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 2
            color: Theme.rgba(hud.palette.cardBorder, 0.4)
            Rectangle {
                height: parent.height
                width: Math.max(2, Math.min(parent.width, parent.width * hud.wbPhaseProgress))
                color: hud.wbActive === "break" ? "#F5A623" : hud.palette.accent
            }
        }

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: function(event) {
                if (event.angleDelta.y !== 0) {
                    hud.compactWheelStep(event.angleDelta.y);
                    event.accepted = true;
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            cursorShape: Qt.PointingHandCursor
            onClicked: function(mouse) {
                if (mouse.button === Qt.MiddleButton) {
                    hud.toggleFocus();
                } else {
                    hud.expanded = !hud.expanded;
                }
            }
        }
    }
}
