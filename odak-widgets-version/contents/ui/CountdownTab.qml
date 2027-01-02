import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme
import "../code/Format.js" as Format

Item {
    id: view
    required property var hud
    readonly property bool useFlip: Plasmoid.configuration.digitStyle !== "plain"
    readonly property bool showMs: Boolean(Plasmoid.configuration.showMilliseconds)
    property bool showAddGoal: false
    readonly property int flipSize: Math.max(48, Math.min(132, Math.round(Math.min(width / (showMs ? 13.0 : 10.5), height / 3.0))))
    readonly property int plainSize: Math.max(38, Math.min(108, Math.round(Math.min(width / (showMs ? 13.5 : 11.0), height / 3.2))))
    readonly property int barMaxW: Math.max(480, Math.min(920, Math.round(width * 0.72)))

    readonly property var countdownColumns: {
        var cols = [
            { label: hud.tr("DAYS"), val: hud.countdown.days, hi: false },
            { label: hud.tr("HOURS"), val: hud.countdown.hours, hi: false },
            { label: hud.tr("MINUTES"), val: hud.countdown.minutes, hi: false },
            { label: hud.tr("SECONDS"), val: hud.countdown.seconds, hi: !showMs }
        ];
        if (showMs) {
            cols.push({ label: hud.uiLang === "en" ? "MS" : "SALİSE", val: hud.countdown.centis, hi: true });
        }
        return cols;
    }

    // Subtle ambient horizon glow behind primary countdown
    Canvas {
        id: countdownAmbientCanvas
        anchors.fill: parent
        readonly property string glowHex: String(hud.palette.accent || "#00E599")
        readonly property real glowAlpha: hud.palette.isLight ? 0.08 : 0.14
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
            var r = Math.max(200, Math.min(width, height) * 0.62);
            var g = ctx.createRadialGradient(width * 0.5, height * 0.46, 8, width * 0.5, height * 0.46, r);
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

        Item { Layout.fillHeight: true }

        // Main Flip / Plain countdown
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: Math.max(10, Math.round(view.flipSize * 0.22))

            Repeater {
                model: view.countdownColumns
                delegate: ColumnLayout {
                    required property var modelData
                    spacing: 8
                    Layout.alignment: Qt.AlignHCenter

                    RowLayout {
                        visible: view.useFlip
                        spacing: Math.max(4, Math.round(view.flipSize * 0.08))
                        Layout.alignment: Qt.AlignHCenter

                        Repeater {
                            model: String(modelData.val).length
                            delegate: FlipDigit {
                                required property int index
                                digit: String(modelData.val)[index]
                                cardSize: view.flipSize
                                cardBg: hud.palette.flipBg
                                textColor: modelData.hi ? hud.palette.accent : hud.palette.flipText
                                accentBorder: modelData.hi ? Theme.rgba(hud.palette.accent, 0.45) : "transparent"
                                fastMode: modelData.label === "MS" || modelData.label === "SALİSE"
                            }
                        }
                    }

                    Text {
                        visible: !view.useFlip
                        text: modelData.val
                        color: modelData.hi ? hud.palette.accent : hud.palette.textPrimary
                        font.pixelSize: view.plainSize
                        font.bold: true
                        font.family: "monospace"
                        Layout.alignment: Qt.AlignHCenter
                    }

                    Text {
                        text: modelData.label
                        color: modelData.hi ? hud.palette.accent : hud.palette.textMuted
                        font.pixelSize: view.flipSize >= 96 ? hud.fs(14) : hud.fs(12)
                        font.bold: true
                        font.letterSpacing: 1.5
                        Layout.alignment: Qt.AlignHCenter
                    }
                }
            }
        }

        // Progress bar
        ColumnLayout {
            visible: Boolean(Plasmoid.configuration.showProgress)
            Layout.fillWidth: true
            Layout.maximumWidth: view.barMaxW
            Layout.alignment: Qt.AlignHCenter
            spacing: 5

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: hud.countdown.expired
                        ? hud.tr("TARGET_REACHED")
                        : (Plasmoid.configuration.startTimestamp + " → " + Plasmoid.configuration.targetTimestamp)
                    color: hud.palette.textMuted
                    font.pixelSize: hud.fs(12)
                    Layout.fillWidth: true
                }
                Text {
                    text: hud.countdown.percent
                    color: hud.palette.accent
                    font.pixelSize: hud.fs(13)
                    font.bold: true
                    font.family: "monospace"
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 7
                radius: 4
                color: hud.palette.rowAlt
                clip: true

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: Math.max(4, parent.width * hud.countdown.ratio)
                    radius: 4
                    color: hud.palette.accent
                }
            }
        }

        // Multi-goal countdown strip
        Rectangle {
            Layout.fillWidth: true
            Layout.maximumWidth: view.barMaxW
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredHeight: view.showAddGoal ? 118 : (hud.goalsList.length > 0 ? 78 : 38)
            radius: 10
            color: hud.palette.subCardBg
            border.width: 1
            border.color: hud.palette.cardBorder

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: hud.tr("MULTI_GOALS") + " (" + hud.goalsList.length + ")"
                        color: hud.palette.textMuted
                        font.pixelSize: hud.fs(12)
                        font.bold: true
                        font.letterSpacing: 1
                        Layout.fillWidth: true
                    }
                    Rectangle {
                        height: 20
                        width: addGoalBtnTxt.implicitWidth + 14
                        radius: 5
                        color: Theme.rgba(hud.palette.accent, 0.16)
                        border.width: 1
                        border.color: Theme.rgba(hud.palette.accent, 0.45)

                        Text {
                            id: addGoalBtnTxt
                            anchors.centerIn: parent
                            text: view.showAddGoal ? hud.tr("CLOSE") : ("+ " + hud.tr("ADD_GOAL"))
                            color: hud.palette.accent
                            font.pixelSize: hud.fs(12)
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: view.showAddGoal = !view.showAddGoal
                        }
                    }
                }

                // Inline add goal form
                RowLayout {
                    visible: view.showAddGoal
                    Layout.fillWidth: true
                    spacing: 6

                    QQC2.TextField {
                        id: goalNameInput
                        Layout.fillWidth: true
                        placeholderText: hud.tr("GOAL_NAME")
                        color: hud.palette.textPrimary
                        font.pixelSize: hud.fs(12)
                        background: Rectangle {
                            radius: 6
                            color: hud.palette.rowAlt
                            border.width: 1
                            border.color: hud.palette.cardBorder
                        }
                    }
                    QQC2.TextField {
                        id: goalDateInput
                        Layout.preferredWidth: 115
                        placeholderText: "2027-06-20"
                        text: "2027-06-20"
                        color: hud.palette.textPrimary
                        font.pixelSize: hud.fs(12)
                        font.family: "monospace"
                        background: Rectangle {
                            radius: 6
                            color: hud.palette.rowAlt
                            border.width: 1
                            border.color: hud.palette.cardBorder
                        }
                    }
                    Rectangle {
                        Layout.preferredWidth: 64
                        height: 26
                        radius: 6
                        color: hud.palette.accent
                        Text {
                            anchors.centerIn: parent
                            text: hud.tr("ADD")
                            color: hud.palette.onAccent
                            font.pixelSize: hud.fs(12)
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (hud.addGoal(goalNameInput.text, goalDateInput.text)) {
                                    goalNameInput.text = "";
                                    view.showAddGoal = false;
                                }
                            }
                        }
                    }
                }

                // Horizontal scrollable goal cards
                ListView {
                    visible: hud.goalsList.length > 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    orientation: ListView.Horizontal
                    clip: true
                    spacing: 6
                    model: hud.goalsList

                    delegate: Rectangle {
                        required property var modelData
                        readonly property int daysLeft: Format.daysUntilDate(modelData.date)
                        width: 158
                        height: 34
                        radius: 7
                        color: hud.palette.rowAlt
                        border.width: 1
                        border.color: hud.palette.cardBorder

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 6
                            spacing: 4

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                Text {
                                    text: modelData.title
                                    color: hud.palette.textPrimary
                                    font.pixelSize: hud.fs(12)
                                    font.bold: true
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Text {
                                    text: modelData.date
                                    color: hud.palette.textMuted
                                    font.pixelSize: hud.fs(11)
                                    font.family: "monospace"
                                }
                            }

                            Text {
                                text: daysLeft >= 0 ? (daysLeft + "g") : "✓"
                                color: hud.palette.accent
                                font.pixelSize: hud.fs(13)
                                font.bold: true
                                font.family: "monospace"
                            }

                            Text {
                                text: "×"
                                color: hud.palette.textMuted
                                font.pixelSize: hud.fs(14)
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: hud.deleteGoal(modelData.id)
                                }
                            }
                        }
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }
    }
}
