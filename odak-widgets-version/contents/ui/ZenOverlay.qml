import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme
import "../code/Format.js" as Format

Rectangle {
    id: zen
    required property var hud

    anchors.fill: parent
    radius: 16
    color: hud.palette.zenBg || Qt.rgba(0.02, 0.02, 0.028, 0.98)
    border.width: 1
    border.color: Theme.rgba(hud.palette.accent, 0.30)
    z: 99
    focus: visible

    readonly property bool useFlip: Plasmoid.configuration.digitStyle !== "plain"
    readonly property bool isIdle: hud.wbActive === "idle"
    readonly property bool isWorking: hud.wbActive === "work"
    readonly property bool isPomo: Boolean(Plasmoid.configuration.pomodoroEnabled)
    readonly property string mainTimeText: isPomo
        ? hud.wbPhaseRemaining
        : (hud.wbActive === "break" ? Format.formatHms(hud.wbBreakMs) : Format.formatHms(hud.wbWorkMs))
    readonly property string todayFocusText: {
        var obj = hud.intentionsObj;
        if (obj && obj.date === Format.dayKey(new Date()) && obj.focus) return obj.focus;
        return hud.currentQuote.text;
    }

    Keys.onEscapePressed: hud.zenOpen = false

    // Absorb clicks behind overlay
    MouseArea {
        anchors.fill: parent
    }

    // Subtle top accent bar
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 2
        color: hud.palette.accent
        opacity: 0.65
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 22
        spacing: 14

        // Top close row
        RowLayout {
            Layout.fillWidth: true

            Text {
                text: "ZEN · " + (Plasmoid.configuration.activeSubject || "ODAK").toUpperCase()
                color: hud.palette.accent
                font.pixelSize: hud.fs(12)
                font.bold: true
                font.letterSpacing: 2
                Layout.fillWidth: true
            }

            Rectangle {
                height: 28
                width: closeTxt.implicitWidth + 20
                radius: 7
                color: closeMouse.containsMouse ? hud.palette.buttonHover : hud.palette.buttonBg
                border.width: 1
                border.color: hud.palette.cardBorder

                Text {
                    id: closeTxt
                    anchors.centerIn: parent
                    text: hud.tr("CLOSE") + " (ESC)"
                    color: hud.palette.textSecondary
                    font.pixelSize: hud.fs(12)
                    font.bold: true
                }

                MouseArea {
                    id: closeMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: hud.zenOpen = false
                }
            }
        }

        Item { Layout.fillHeight: true }

        // Phase pill
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: (zen.isIdle ? hud.tr("READY") : (zen.isWorking ? hud.tr("WORK") : hud.tr("BREAK")))
                + (zen.isPomo ? " · POMODORO" : " · " + hud.tr("FREE"))
            color: zen.isWorking ? hud.palette.accent : hud.palette.textMuted
            font.pixelSize: hud.fs(12)
            font.bold: true
            font.letterSpacing: 2
        }

        // Giant timer (Flip or Plain)
        FlipTimeRow {
            visible: zen.useFlip
            Layout.alignment: Qt.AlignHCenter
            hud: zen.hud
            parts: String(zen.mainTimeText || "00:00").split(":")
            highlightIndex: String(zen.mainTimeText || "00:00").split(":").length - 1
            accentAll: zen.isWorking
            useFlip: true
            targetCardSize: Math.max(60, Math.min(110, Math.round(zen.width / 8.5)))
            availableWidth: Math.max(240, zen.width - 72)
            showColons: true
        }

        Text {
            visible: !zen.useFlip
            Layout.alignment: Qt.AlignHCenter
            text: zen.mainTimeText
            color: zen.isWorking ? hud.palette.accent : hud.palette.textPrimary
            font.pixelSize: 78
            font.bold: true
            font.family: "monospace"
        }

        // Intention / motto
        Text {
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: parent.width - 60
            text: zen.todayFocusText
            color: hud.palette.textSecondary
            font.pixelSize: hud.fs(14)
            font.italic: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
        }

        // Zen progress bar (Pomodoro)
        Rectangle {
            visible: zen.isPomo
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 320
            height: 4
            radius: 2
            color: hud.palette.rowAlt
            Rectangle {
                height: parent.height
                width: parent.width * hud.wbPhaseProgress
                radius: 2
                color: hud.palette.accent
            }
        }

        // Controls
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 10

            Rectangle {
                Layout.preferredWidth: 168
                Layout.preferredHeight: 38
                radius: 9
                color: zen.isWorking ? hud.palette.dangerBg : hud.palette.accent

                Text {
                    anchors.centerIn: parent
                    text: zen.isIdle
                        ? (zen.isPomo && hud.pomoPhaseMs > 0 ? hud.tr("RESUME") : hud.tr("START WORK"))
                        : (zen.isWorking ? hud.tr("TAKE BREAK") : hud.tr("BACK TO WORK"))
                    color: zen.isWorking ? hud.palette.onDanger : hud.palette.onAccent
                    font.pixelSize: hud.fs(12)
                    font.bold: true
                    font.letterSpacing: 1
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: hud.toggleFocus()
                }
            }

            Rectangle {
                Layout.preferredWidth: 112
                Layout.preferredHeight: 38
                radius: 9
                color: hud.palette.buttonBg
                border.width: 1
                border.color: hud.palette.cardBorder
                opacity: zen.isIdle ? 0.45 : 1.0

                Text {
                    anchors.centerIn: parent
                    text: hud.tr("PAUSE")
                    color: hud.palette.textPrimary
                    font.pixelSize: hud.fs(12)
                    font.bold: true
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: !zen.isIdle
                    cursorShape: !zen.isIdle ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: hud.pauseFocus()
                }
            }
        }

        Item { Layout.fillHeight: true }
    }
}
