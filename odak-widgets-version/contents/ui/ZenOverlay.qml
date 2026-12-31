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
    Keys.onPressed: function(event) {
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return;
        if (event.key === Qt.Key_M) {
            zen.sendMedia("playpause");
            event.accepted = true;
        } else if (event.key === Qt.Key_R) {
            hud.resetFocus();
            event.accepted = true;
        }
    }

    function sendMedia(action) {
        if (!zenMediaExec.available) return;
        var args = ["media-cmd", action];
        if (hud.zenMediaState && hud.zenMediaState.id) args.push(String(hud.zenMediaState.id));
        zenMediaExec.run(args);
    }

    SystemExec {
        id: zenMediaExec
        onFinished: function(cmd, stdout) {
            if (!stdout) return;
            var d = Format.safeJsonParse(stdout, null);
            if (!d || !d.ok) return;
            var tracks = Array.isArray(d.players) ? d.players : [];
            var firstTrack = tracks.length > 0 ? tracks[0] : null;
            var mTitle = String(d.title || (firstTrack && firstTrack.title) || "");
            var mArtist = String(d.artist || "");
            var mStatus = String(d.status || (firstTrack && firstTrack.status) || "Stopped");
            var mId = String(d.selectedId || (firstTrack && firstTrack.id) || "");
            hud.zenMediaState = { id: mId, title: mTitle, artist: mArtist, status: mStatus, canControl: (mId !== "" || mTitle !== "") };
        }
    }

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

    // Ambient Circular Focus Ring behind timer stage
    Canvas {
        id: zenRingCanvas
        anchors.centerIn: parent
        width: Math.min(parent.width, parent.height) * 0.72
        height: width
        opacity: 0.42

        Connections {
            target: zen.hud
            function onWbPhaseProgressChanged() { zenRingCanvas.requestPaint(); }
            function onWbActiveChanged() { zenRingCanvas.requestPaint(); }
        }
        onVisibleChanged: if (visible) requestPaint()

        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();
            var cx = width / 2;
            var cy = height / 2;
            var r = Math.max(20, Math.min(cx, cy) - 8);

            ctx.strokeStyle = String(Theme.rgba(hud.palette.accent, 0.16));
            ctx.lineWidth = 4;
            ctx.beginPath();
            ctx.arc(cx, cy, r, 0, Math.PI * 2);
            ctx.stroke();

            var prog = zen.isPomo ? hud.wbPhaseProgress : (zen.isIdle ? 0 : 1);
            if (prog > 0) {
                ctx.strokeStyle = String(hud.wbActive === "break" ? "#F5A623" : hud.palette.accent);
                ctx.lineWidth = 5;
                ctx.lineCap = "round";
                ctx.beginPath();
                ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.max(0.01, prog));
                ctx.stroke();
            }
        }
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

        // Mini Media Control Bar
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Math.min(440, zen.width - 48)
            height: 36
            radius: 10
            color: hud.palette.subCardBg
            border.width: 1
            border.color: hud.palette.cardBorder
            opacity: hud.zenMediaState && hud.zenMediaState.canControl ? 0.92 : 0.55

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: (hud.zenMediaState && hud.zenMediaState.title)
                        ? ("♪ " + hud.zenMediaState.title + (hud.zenMediaState.artist ? (" — " + hud.zenMediaState.artist) : ""))
                        : (hud.uiLang === "en" ? "♪ No active media player" : "♪ Etkin medya oynatıcı yok")
                    color: hud.palette.textSecondary
                    font.pixelSize: hud.fs(11)
                    elide: Text.ElideRight
                }

                Rectangle {
                    width: 26; height: 24; radius: 6; color: hud.palette.buttonBg
                    Text { anchors.centerIn: parent; text: "⏮"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11) }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: zen.sendMedia("prev") }
                }
                Rectangle {
                    width: 28; height: 24; radius: 6; color: Theme.rgba(hud.palette.accent, 0.20)
                    border.width: 1; border.color: hud.palette.accent
                    Text {
                        anchors.centerIn: parent
                        text: (hud.zenMediaState && hud.zenMediaState.status === "Playing") ? "⏸" : "▶"
                        color: hud.palette.accent
                        font.pixelSize: hud.fs(11)
                        font.bold: true
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: zen.sendMedia("playpause") }
                }
                Rectangle {
                    width: 26; height: 24; radius: 6; color: hud.palette.buttonBg
                    Text { anchors.centerIn: parent; text: "⏭"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11) }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: zen.sendMedia("next") }
                }
            }
        }
    }
}
