import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme
import "../code/Format.js" as Format

Item {
    id: view
    required property var hud
    property bool resetArmed: false

    readonly property bool isIdle: hud.wbActive === "idle"
    readonly property bool isWorking: hud.wbActive === "work"
    readonly property bool isPomodoro: Boolean(Plasmoid.configuration.pomodoroEnabled)
    readonly property int perSet: Math.max(2, Number(Plasmoid.configuration.pomodoroSessionsPerSet) || 4)
    readonly property int sessionsDone: {
        var d = hud.pomoCompleted % perSet;
        if (d === 0 && hud.pomoCompleted > 0 && hud.pomoBreakIsLong && hud.wbPhase === "break") return perSet;
        return d;
    }

    Timer {
        id: resetTimer
        interval: 3000
        repeat: false
        onTriggered: view.resetArmed = false
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        // Mode switch (Serbest / Pomodoro)
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: [
                    { key: "FREE", pomo: false },
                    { key: "POMODORO", pomo: true }
                ]
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool sel: view.isPomodoro === modelData.pomo

                    Layout.fillWidth: true
                    height: 28
                    radius: 7
                    color: sel ? Theme.rgba(hud.palette.accent, 0.16) : hud.palette.buttonBg
                    border.width: 1
                    border.color: sel ? hud.palette.accent : hud.palette.cardBorder

                    Text {
                        anchors.centerIn: parent
                        text: hud.tr(modelData.key)
                        color: sel ? hud.palette.accent : hud.palette.textSecondary
                        font.pixelSize: 10
                        font.bold: true
                        font.letterSpacing: 1
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hud.setPomodoroMode(modelData.pomo)
                    }
                }
            }
        }

        // Subject selector strip
        Flow {
            Layout.fillWidth: true
            spacing: 4

            Repeater {
                model: hud.subjectsList
                delegate: Rectangle {
                    required property string modelData
                    readonly property bool active: Plasmoid.configuration.activeSubject === modelData

                    height: 22
                    width: subjLabel.implicitWidth + 16
                    radius: 11
                    color: active ? Theme.rgba(hud.palette.accent, 0.16) : hud.palette.buttonBg
                    border.width: 1
                    border.color: active ? hud.palette.accent : hud.palette.cardBorder

                    Text {
                        id: subjLabel
                        anchors.centerIn: parent
                        text: modelData
                        color: active ? hud.palette.accent : hud.palette.textSecondary
                        font.pixelSize: 10
                        font.bold: active
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Plasmoid.configuration.activeSubject = modelData
                    }
                }
            }
        }

        // Main Timer Cards
        Rectangle {
            visible: view.isPomodoro
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 10
            color: hud.palette.subCardBg
            border.width: 1
            border.color: !view.isIdle ? hud.palette.accent : hud.palette.cardBorder

            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width - 32
                spacing: 8

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: (hud.wbPhase === "work" ? hud.tr("WORK")
                        : hud.pomoBreakIsLong ? hud.tr("LONG BREAK") : hud.tr("SHORT BREAK"))
                        + " · " + (view.isIdle ? (hud.pomoPhaseMs > 0 ? hud.tr("PAUSED") : hud.tr("READY")) : hud.tr("RUNNING"))
                    color: hud.palette.accent
                    font.pixelSize: 10
                    font.bold: true
                    font.letterSpacing: 1.2
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: hud.wbPhaseRemaining
                    color: !view.isIdle ? hud.palette.accent : hud.palette.textPrimary
                    font.pixelSize: 48
                    font.bold: true
                    font.family: "monospace"
                }

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 6
                    Repeater {
                        model: view.perSet
                        delegate: Rectangle {
                            required property int index
                            width: 8
                            height: 8
                            radius: 4
                            color: index < view.sessionsDone ? hud.palette.accent : hud.palette.rowAlt
                            border.width: 1
                            border.color: index < view.sessionsDone ? hud.palette.accent : hud.palette.cardBorder
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 5
                    radius: 3
                    color: hud.palette.rowAlt
                    clip: true
                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: parent.width * hud.wbPhaseProgress
                        radius: 3
                        color: hud.palette.accent
                    }
                }
            }
        }

        RowLayout {
            visible: !view.isPomodoro
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8

            Repeater {
                model: [
                    { key: "WORK", ms: hud.wbWorkMs, act: view.isWorking },
                    { key: "BREAK", ms: hud.wbBreakMs, act: hud.wbActive === "break" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 10
                    color: hud.palette.subCardBg
                    border.width: 1
                    border.color: modelData.act ? hud.palette.accent : hud.palette.cardBorder

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 6
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: hud.tr(modelData.key)
                            color: modelData.act ? hud.palette.accent : hud.palette.textMuted
                            font.pixelSize: 10
                            font.bold: true
                            font.letterSpacing: 1.4
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: Format.formatHms(modelData.ms)
                            color: modelData.act ? hud.palette.accent : hud.palette.textPrimary
                            font.pixelSize: 32
                            font.bold: true
                            font.family: "monospace"
                        }
                    }
                }
            }
        }

        // Control buttons
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                radius: 7
                color: view.isWorking ? hud.palette.dangerBg : hud.palette.accent

                Text {
                    anchors.centerIn: parent
                    text: view.isIdle
                        ? (view.isPomodoro && hud.pomoPhaseMs > 0 ? hud.tr("RESUME") : hud.tr("START WORK"))
                        : (view.isWorking ? hud.tr("TAKE BREAK") : hud.tr("BACK TO WORK"))
                    color: view.isWorking ? hud.palette.onDanger : hud.palette.onAccent
                    font.pixelSize: 10.5
                    font.bold: true
                    font.letterSpacing: 0.8
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: hud.toggleFocus()
                }
            }

            Rectangle {
                Layout.preferredWidth: 96
                Layout.preferredHeight: 34
                radius: 7
                color: hud.palette.buttonBg
                border.width: 1
                border.color: hud.palette.cardBorder
                opacity: view.isIdle ? 0.45 : 1.0

                Text {
                    anchors.centerIn: parent
                    text: hud.tr("PAUSE")
                    color: hud.palette.textPrimary
                    font.pixelSize: 10
                    font.bold: true
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: !view.isIdle
                    cursorShape: !view.isIdle ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: hud.pauseFocus()
                }
            }

            Rectangle {
                Layout.preferredWidth: 96
                Layout.preferredHeight: 34
                radius: 7
                color: view.resetArmed ? hud.palette.dangerBg : hud.palette.buttonBg
                border.width: 1
                border.color: view.resetArmed ? "transparent" : hud.palette.cardBorder

                Text {
                    anchors.centerIn: parent
                    text: view.resetArmed ? hud.tr("CONFIRM") : hud.tr("RESET")
                    color: view.resetArmed ? hud.palette.onDanger : hud.palette.textSecondary
                    font.pixelSize: 10
                    font.bold: true
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (view.resetArmed) {
                            resetTimer.stop();
                            view.resetArmed = false;
                            hud.resetFocus();
                        } else {
                            view.resetArmed = true;
                            resetTimer.restart();
                        }
                    }
                }
            }
        }

        // Totals footer
        Rectangle {
            Layout.fillWidth: true
            height: 26
            radius: 7
            color: hud.palette.subCardBg
            border.width: 1
            border.color: hud.palette.cardBorder

            Text {
                anchors.centerIn: parent
                text: view.isPomodoro
                    ? (hud.tr("WORK") + " " + Format.formatHms(hud.wbWorkMs) + "   " + hud.tr("BREAK") + " " + Format.formatHms(hud.wbBreakMs))
                    : (hud.tr("TOTAL") + " " + Format.formatHms(hud.wbWorkMs + hud.wbBreakMs))
                color: hud.palette.textSecondary
                font.pixelSize: 10.5
                font.bold: true
                font.family: "monospace"
            }
        }
    }
}
