import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import "../code/Theme.js" as Theme
import "../code/Format.js" as Format

Item {
    id: examRoot
    required property var hud

    property bool editingStages: false

    readonly property var stages: (hud.examStages && typeof hud.examStages.length === "number") ? hud.examStages : []
    readonly property int curIdx: Math.max(0, Math.min(stages.length - 1, Number(hud.examStageIndex) || 0))
    readonly property var curStage: stages.length > 0 ? stages[curIdx] : null
    readonly property double stageTargetMs: curStage ? Math.max(60000, (Number(curStage.minutes) || 20) * 60000) : 60000
    readonly property double stageRemMs: Math.max(0, stageTargetMs - (Number(hud.examStageElapsedMs) || 0))
    readonly property double stageProgress: Math.max(0, Math.min(1, (Number(hud.examStageElapsedMs) || 0) / stageTargetMs))
    readonly property double totalRemMs: {
        var tot = stageRemMs;
        for (var i = curIdx + 1; i < stages.length; i++) {
            tot += Math.max(1, Number(stages[i].minutes) || 20) * 60000;
        }
        return tot;
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: hud.tr("EXAMTIMER")
                color: hud.palette.textMuted
                font.pixelSize: hud.fs(12)
                font.bold: true
                font.letterSpacing: 1
                Layout.fillWidth: true
                elide: Text.ElideRight
            }

            Text {
                text: (hud.uiLang === "en" ? "Total: " : "Toplam: ") + Format.formatCountdownMs(examRoot.totalRemMs)
                color: hud.palette.textSecondary
                font.pixelSize: hud.fs(11)
                font.family: "monospace"
            }

            Rectangle {
                height: 24
                width: editStgTxt.implicitWidth + 12
                radius: 6
                color: examRoot.editingStages ? hud.palette.accent : hud.palette.buttonBg
                border.width: 1
                border.color: examRoot.editingStages ? hud.palette.accent : hud.palette.cardBorder
                Text {
                    id: editStgTxt
                    anchors.centerIn: parent
                    text: examRoot.editingStages
                        ? (hud.uiLang === "en" ? "Done" : "Bitti")
                        : (hud.uiLang === "en" ? "⚙ Edit" : "⚙ Aşamalar")
                    color: examRoot.editingStages ? hud.palette.onAccent : hud.palette.textPrimary
                    font.pixelSize: hud.fs(10)
                    font.bold: true
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: examRoot.editingStages = !examRoot.editingStages
                }
            }
        }

        // Active Stage Display
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: stgBox.implicitHeight + 16
            radius: 10
            color: hud.examRunning ? Theme.rgba(hud.palette.accent, 0.14) : hud.palette.rowAlt
            border.width: 1
            border.color: hud.examRunning ? hud.palette.accent : hud.palette.cardBorder

            ColumnLayout {
                id: stgBox
                anchors.fill: parent
                anchors.margins: 10
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: examRoot.curStage
                            ? ((examRoot.curIdx + 1) + "/" + examRoot.stages.length + " · " + String(examRoot.curStage.name || ""))
                            : "-"
                        color: hud.palette.accent
                        font.pixelSize: hud.fs(13)
                        font.bold: true
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }
                    Text {
                        text: Format.formatCountdownMs(examRoot.stageRemMs)
                        color: hud.palette.textPrimary
                        font.pixelSize: hud.fs(24)
                        font.bold: true
                        font.family: "monospace"
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 6
                    radius: 3
                    color: hud.palette.buttonBg
                    Rectangle {
                        height: parent.height
                        radius: 3
                        width: Math.max(0, Math.min(parent.width, parent.width * examRoot.stageProgress))
                        color: hud.palette.accent
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Rectangle {
                        Layout.fillWidth: true
                        height: 28
                        radius: 6
                        color: hud.examRunning ? hud.palette.buttonBg : hud.palette.accent
                        border.width: 1
                        border.color: hud.examRunning ? hud.palette.cardBorder : hud.palette.accent
                        Text {
                            anchors.centerIn: parent
                            text: hud.examRunning ? hud.tr("PAUSE") : hud.tr("START")
                            color: hud.examRunning ? hud.palette.textPrimary : hud.palette.onAccent
                            font.pixelSize: hud.fs(11)
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: hud.examRunning ? hud.pauseExamTimer() : hud.startExamTimer()
                        }
                    }
                    Rectangle {
                        height: 28
                        width: nextStgTxt.implicitWidth + 14
                        radius: 6
                        color: hud.palette.buttonBg
                        border.width: 1
                        border.color: hud.palette.cardBorder
                        Text {
                            id: nextStgTxt
                            anchors.centerIn: parent
                            text: hud.uiLang === "en" ? "Next ⏭" : "Sonraki ⏭"
                            color: hud.palette.textPrimary
                            font.pixelSize: hud.fs(11)
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: hud.nextExamStage()
                        }
                    }
                    Rectangle {
                        height: 28
                        width: resetStgTxt.implicitWidth + 12
                        radius: 6
                        color: hud.palette.buttonBg
                        border.width: 1
                        border.color: hud.palette.cardBorder
                        Text {
                            id: resetStgTxt
                            anchors.centerIn: parent
                            text: "↺"
                            color: hud.palette.textSecondary
                            font.pixelSize: hud.fs(13)
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: hud.resetExamTimer()
                        }
                    }
                }
            }
        }

        // Stage Pill Stepper
        Flow {
            Layout.fillWidth: true
            spacing: 5
            Repeater {
                model: examRoot.stages
                delegate: Rectangle {
                    required property int index
                    required property var modelData
                    readonly property bool isCurrent: index === examRoot.curIdx
                    readonly property bool isDone: index < examRoot.curIdx
                    height: 26
                    width: pillRow.implicitWidth + 12
                    radius: 6
                    color: isCurrent
                        ? Theme.rgba(hud.palette.accent, 0.20)
                        : (isDone ? Theme.rgba("#22C55E", 0.14) : hud.palette.rowAlt)
                    border.width: 1
                    border.color: isCurrent ? hud.palette.accent : (isDone ? "#22C55E" : hud.palette.cardBorder)

                    RowLayout {
                        id: pillRow
                        anchors.centerIn: parent
                        spacing: 4
                        Text {
                            text: (isDone ? "✓ " : "") + String(modelData.name || "") + " (" + modelData.minutes + "dk)"
                            color: isCurrent ? hud.palette.accent : (isDone ? "#22C55E" : hud.palette.textSecondary)
                            font.pixelSize: hud.fs(11)
                            font.bold: isCurrent
                        }
                        Text {
                            visible: examRoot.editingStages && examRoot.stages.length > 1
                            text: "×"
                            color: "#F87171"
                            font.pixelSize: hud.fs(13)
                            font.bold: true
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: function(m) {
                                    m.accepted = true;
                                    hud.deleteExamStage(modelData.id);
                                }
                            }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        z: -1
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            hud.examStageIndex = index;
                            hud.examStageElapsedMs = 0;
                        }
                    }
                }
            }
        }

        // Add Stage Form (visible when editing)
        RowLayout {
            visible: examRoot.editingStages
            Layout.fillWidth: true
            spacing: 5
            QQC2.TextField {
                id: newStageName
                Layout.fillWidth: true
                implicitHeight: 28
                placeholderText: hud.uiLang === "en" ? "Subject (e.g. Math)" : "Ders adı (örn. Matematik)"
                color: hud.palette.textPrimary
                font.pixelSize: hud.fs(11)
                background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
            }
            QQC2.TextField {
                id: newStageMins
                Layout.preferredWidth: 58
                implicitHeight: 28
                placeholderText: "dk"
                text: "30"
                color: hud.palette.textPrimary
                font.pixelSize: hud.fs(11)
                font.family: "monospace"
                background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
            }
            Rectangle {
                height: 28
                width: addStgLbl.implicitWidth + 14
                radius: 6
                color: hud.palette.accent
                Text {
                    id: addStgLbl
                    anchors.centerIn: parent
                    text: "+ " + hud.tr("ADD")
                    color: hud.palette.onAccent
                    font.pixelSize: hud.fs(11)
                    font.bold: true
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (hud.addExamStage(newStageName.text, newStageMins.text)) {
                            newStageName.text = "";
                        }
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }
    }
}
