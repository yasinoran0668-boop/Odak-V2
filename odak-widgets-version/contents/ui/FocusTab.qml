import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme
import "../code/Format.js" as Format

Item {
    id: view
    required property var hud
    property bool resetArmed: false
    property bool addingSubject: false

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

    readonly property bool useFlip: Plasmoid.configuration.digitStyle !== "plain"
    readonly property int blockMaxW: Math.max(480, Math.min(920, Math.round(width * 0.78)))
    readonly property int pomoPx: Math.max(52, Math.min(112, Math.round(Math.min(width / 10, height / 3.4))))
    readonly property int freePx: Math.max(36, Math.min(78, Math.round(Math.min(width / 14, height / 4.2))))
    readonly property int pomoFlipSz: Math.max(56, Math.min(118, Math.round(Math.min(width / 9.0, height / 3.1))))
    readonly property int freeFlipSz: Math.max(40, Math.min(82, Math.round(Math.min(width / 14.5, height / 3.8))))

    // Dynamic ambient radial glow behind primary focus timer
    Canvas {
        id: focusAmbientCanvas
        anchors.fill: parent
        readonly property string glowHex: hud.wbActive === "break"
            ? "#F59E0B"
            : (hud.wbActive === "work" ? String(hud.palette.accent || "#00E599") : "#6366F1")
        readonly property real glowAlpha: hud.palette.isLight
            ? (view.isIdle ? 0.06 : 0.11)
            : (view.isIdle ? 0.10 : 0.18)
        onGlowHexChanged: requestPaint()
        onGlowAlphaChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()
        onPaint: {
            var ctx = getContext("2d");
            if (!ctx || width <= 0 || height <= 0) return;
            ctx.clearRect(0, 0, width, height);
            var c = Theme.hexToRgb(glowHex);
            var r = Math.max(180, Math.min(width, height) * 0.56);
            var g = ctx.createRadialGradient(width * 0.5, height * 0.52, 8, width * 0.5, height * 0.52, r);
            g.addColorStop(0.0, "rgba(" + c.r + "," + c.g + "," + c.b + "," + glowAlpha + ")");
            g.addColorStop(0.6, "rgba(" + c.r + "," + c.g + "," + c.b + "," + (glowAlpha * 0.25) + ")");
            g.addColorStop(1.0, "rgba(" + c.r + "," + c.g + "," + c.b + ",0)");
            ctx.fillStyle = g;
            ctx.fillRect(0, 0, width, height);
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 16

        // Mode switch (Serbest / Pomodoro)
        RowLayout {
            Layout.fillWidth: true
            Layout.maximumWidth: view.blockMaxW
            Layout.alignment: Qt.AlignHCenter
            spacing: 8

            Repeater {
                model: [
                    { key: "FREE", pomo: false },
                    { key: "POMODORO", pomo: true }
                ]
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool sel: view.isPomodoro === modelData.pomo

                    Layout.fillWidth: true
                    height: 32
                    radius: 8
                    color: sel ? Theme.rgba(hud.palette.accent, 0.16) : (hud.palette.isLight ? hud.palette.buttonBg : Theme.rgba("#FFFFFF", 0.05))
                    border.width: 1
                    border.color: sel ? hud.palette.accent : (hud.palette.isLight ? hud.palette.cardBorder : Theme.rgba("#FFFFFF", 0.11))

                    Text {
                        anchors.centerIn: parent
                        text: hud.tr(modelData.key)
                        color: sel ? hud.palette.accent : hud.palette.textSecondary
                        font.pixelSize: hud.fs(12)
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

        // Subject selector strip + inline "+ Ders"
        Flow {
            Layout.fillWidth: true
            Layout.maximumWidth: view.blockMaxW
            Layout.alignment: Qt.AlignHCenter
            spacing: 8

            Repeater {
                model: hud.subjectsList
                delegate: Rectangle {
                    required property string modelData
                    readonly property bool active: Plasmoid.configuration.activeSubject === modelData

                    height: 24
                    width: subjLabel.implicitWidth + 16
                    radius: 12
                    color: active ? Theme.rgba(hud.palette.accent, 0.18) : (hud.palette.isLight ? hud.palette.buttonBg : Theme.rgba("#FFFFFF", 0.05))
                    border.width: 1
                    border.color: active ? hud.palette.accent : (hud.palette.isLight ? hud.palette.cardBorder : Theme.rgba("#FFFFFF", 0.10))

                    Text {
                        id: subjLabel
                        anchors.centerIn: parent
                        text: modelData
                        color: active ? hud.palette.accent : hud.palette.textSecondary
                        font.pixelSize: hud.fs(12)
                        font.bold: active
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Plasmoid.configuration.activeSubject = modelData
                    }
                }
            }

            Rectangle {
                height: 24
                width: plusSubjLbl.implicitWidth + 14
                radius: 12
                color: hud.palette.subCardBg
                border.width: 1
                border.color: hud.palette.cardBorder
                visible: !view.addingSubject

                Text {
                    id: plusSubjLbl
                    anchors.centerIn: parent
                    text: "+ " + hud.tr("ADD_SUBJECT")
                    color: hud.palette.textMuted
                    font.pixelSize: hud.fs(12)
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        view.addingSubject = true;
                        newSubjField.forceActiveFocus();
                    }
                }
            }

            QQC2.TextField {
                id: newSubjField
                visible: view.addingSubject
                width: 124
                height: 24
                placeholderText: hud.tr("SUBJECT")
                color: hud.palette.textPrimary
                font.pixelSize: hud.fs(12)
                background: Rectangle {
                    radius: 10
                    color: hud.palette.rowAlt
                    border.width: 1
                    border.color: hud.palette.accent
                }
                onAccepted: {
                    hud.addSubject(text);
                    text = "";
                    view.addingSubject = false;
                }
                onActiveFocusChanged: {
                    if (!activeFocus && text.trim() === "") view.addingSubject = false;
                }
            }
        }

        // Main Timer Cards
        Rectangle {
            visible: view.isPomodoro
            Layout.fillWidth: true
            Layout.maximumWidth: view.blockMaxW
            Layout.alignment: Qt.AlignHCenter
            Layout.fillHeight: true
            radius: 12
            color: hud.palette.subCardBg
            border.width: 1
            border.color: !view.isIdle ? hud.palette.accent : hud.palette.cardBorder

            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width - 40
                spacing: 10

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: (hud.wbPhase === "work" ? hud.tr("WORK")
                        : hud.pomoBreakIsLong ? hud.tr("LONG BREAK") : hud.tr("SHORT BREAK"))
                        + " · " + (view.isIdle ? (hud.pomoPhaseMs > 0 ? hud.tr("PAUSED") : hud.tr("READY")) : hud.tr("RUNNING"))
                    color: hud.palette.accent
                    font.pixelSize: hud.fs(13)
                    font.bold: true
                    font.letterSpacing: 1.4
                }

                FlipTimeRow {
                    visible: view.useFlip
                    Layout.alignment: Qt.AlignHCenter
                    hud: view.hud
                    parts: String(hud.wbPhaseRemaining || "25:00").split(":")
                    highlightIndex: view.isIdle ? 1 : -1
                    accentAll: !view.isIdle
                    useFlip: true
                    targetCardSize: view.pomoFlipSz
                    availableWidth: Math.max(220, view.blockMaxW - 60)
                    showColons: true
                }

                Text {
                    visible: !view.useFlip
                    Layout.alignment: Qt.AlignHCenter
                    text: hud.wbPhaseRemaining
                    color: !view.isIdle ? hud.palette.accent : hud.palette.textPrimary
                    font.pixelSize: view.pomoPx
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
                            width: 9
                            height: 9
                            radius: 5
                            color: index < view.sessionsDone ? hud.palette.accent : hud.palette.rowAlt
                            border.width: 1
                            border.color: index < view.sessionsDone ? hud.palette.accent : hud.palette.cardBorder
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 6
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
            Layout.maximumWidth: view.blockMaxW
            Layout.alignment: Qt.AlignHCenter
            Layout.fillHeight: true
            spacing: 10

            Repeater {
                model: [
                    { key: "WORK", ms: hud.wbWorkMs, act: view.isWorking },
                    { key: "BREAK", ms: hud.wbBreakMs, act: hud.wbActive === "break" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 12
                    color: hud.palette.subCardBg
                    border.width: 1
                    border.color: modelData.act ? hud.palette.accent : hud.palette.cardBorder

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 8
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: hud.tr(modelData.key)
                            color: modelData.act ? hud.palette.accent : hud.palette.textMuted
                            font.pixelSize: hud.fs(13)
                            font.bold: true
                            font.letterSpacing: 1.6
                        }
                        FlipTimeRow {
                            visible: view.useFlip
                            Layout.alignment: Qt.AlignHCenter
                            hud: view.hud
                            parts: Format.formatHms(modelData.ms).split(":")
                            highlightIndex: 2
                            accentAll: modelData.act
                            useFlip: true
                            targetCardSize: view.freeFlipSz
                            availableWidth: Math.max(160, Math.round(view.blockMaxW / 2) - 36)
                            showColons: true
                        }
                        Text {
                            visible: !view.useFlip
                            Layout.alignment: Qt.AlignHCenter
                            text: Format.formatHms(modelData.ms)
                            color: modelData.act ? hud.palette.accent : hud.palette.textPrimary
                            font.pixelSize: view.freePx
                            font.bold: true
                            font.family: "monospace"
                        }
                    }
                }
            }
        }

        // Control buttons (+ Zen button)
        RowLayout {
            Layout.fillWidth: true
            Layout.maximumWidth: view.blockMaxW
            Layout.alignment: Qt.AlignHCenter
            spacing: 8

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
                    font.pixelSize: hud.fs(12)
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
                Layout.preferredWidth: 90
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
                    font.pixelSize: hud.fs(12)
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
                Layout.preferredWidth: 90
                Layout.preferredHeight: 34
                radius: 7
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
                            hud.resetFocus();
                        } else {
                            view.resetArmed = true;
                            resetTimer.restart();
                        }
                    }
                }
            }

            Rectangle {
                Layout.preferredWidth: 64
                Layout.preferredHeight: 34
                radius: 7
                color: Theme.rgba(hud.palette.accent, 0.14)
                border.width: 1
                border.color: Theme.rgba(hud.palette.accent, 0.45)

                Text {
                    anchors.centerIn: parent
                    text: hud.tr("ZEN")
                    color: hud.palette.accent
                    font.pixelSize: hud.fs(12)
                    font.bold: true
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: hud.zenOpen = true
                }
            }
        }

        // Totals footer
        Rectangle {
            Layout.fillWidth: true
            Layout.maximumWidth: view.blockMaxW
            Layout.alignment: Qt.AlignHCenter
            height: 28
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
                font.pixelSize: hud.fs(12)
                font.bold: true
                font.family: "monospace"
            }
        }
    }
}
