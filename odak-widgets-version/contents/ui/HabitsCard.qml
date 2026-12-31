import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import "../code/Theme.js" as Theme
import "../code/Format.js" as Format

Item {
    id: habRoot
    required property var hud

    readonly property string todayK: Format.dayKey(new Date())
    readonly property var habits: (hud.habitsList && typeof hud.habitsList.length === "number") ? hud.habitsList : []

    readonly property int doneTodayCount: {
        var c = 0;
        for (var i = 0; i < habits.length; i++) {
            var d = habits[i] && habits[i].days;
            if (d && d[todayK]) c++;
        }
        return c;
    }

    readonly property var chainDays: {
        var out = [];
        for (var i = 9; i >= 0; i--) {
            out.push(Format.addDaysToKey(todayK, -i));
        }
        return out;
    }

    function habitStreak(daysMap) {
        if (!daysMap) return 0;
        var streak = 0;
        var startOffset = daysMap[todayK] ? 0 : 1;
        for (var i = startOffset; i < 365; i++) {
            var k = Format.addDaysToKey(todayK, -i);
            if (daysMap[k]) streak++;
            else break;
        }
        return streak;
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Text {
                text: hud.tr("HABITS")
                color: hud.palette.textMuted
                font.pixelSize: hud.fs(12)
                font.bold: true
                font.letterSpacing: 1
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
            Rectangle {
                visible: habRoot.habits.length > 0
                height: 22
                width: doneChipTxt.implicitWidth + 12
                radius: 6
                color: habRoot.doneTodayCount === habRoot.habits.length
                    ? Theme.rgba("#22C55E", 0.22)
                    : Theme.rgba(hud.palette.accent, 0.14)
                Text {
                    id: doneChipTxt
                    anchors.centerIn: parent
                    text: habRoot.doneTodayCount + "/" + habRoot.habits.length + (hud.uiLang === "en" ? " today" : " bugün")
                    color: habRoot.doneTodayCount === habRoot.habits.length ? "#22C55E" : hud.palette.accent
                    font.pixelSize: hud.fs(10)
                    font.bold: true
                }
            }
        }

        // Add habit form
        RowLayout {
            Layout.fillWidth: true
            spacing: 5
            QQC2.TextField {
                id: newHabitInput
                Layout.fillWidth: true
                implicitHeight: 30
                placeholderText: hud.uiLang === "en" ? "New daily habit (e.g. 20 pages)..." : "Yeni rutin (örn. 20 Paragraf)..."
                color: hud.palette.textPrimary
                font.pixelSize: hud.fs(12)
                background: Rectangle {
                    radius: 7
                    color: hud.palette.rowAlt
                    border.width: 1
                    border.color: newHabitInput.activeFocus ? hud.palette.accent : hud.palette.cardBorder
                }
                onAccepted: {
                    if (hud.addHabit(text)) text = "";
                }
            }
            Rectangle {
                height: 30
                width: addHabTxt.implicitWidth + 14
                radius: 7
                color: hud.palette.accent
                Text {
                    id: addHabTxt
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
                        if (hud.addHabit(newHabitInput.text)) newHabitInput.text = "";
                    }
                }
            }
        }

        Item {
            visible: habRoot.habits.length === 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            Text {
                anchors.centerIn: parent
                width: parent.width - 16
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: hud.uiLang === "en"
                    ? "Don't break the chain! Add your first daily habit above."
                    : "Zinciri kırma! Yukarıdan ilk günlük alışkanlığını ekle."
                color: hud.palette.textMuted
                font.pixelSize: hud.fs(12)
            }
        }

        QQC2.ScrollView {
            visible: habRoot.habits.length > 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: availableWidth
            QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

            ColumnLayout {
                width: parent.width
                spacing: 6

                Repeater {
                    model: habRoot.habits
                    delegate: Rectangle {
                        id: habitRowCard
                        required property var modelData
                        readonly property string habitId: String(modelData.id || "")
                        readonly property var daysObj: modelData.days || ({})
                        readonly property bool isDoneToday: Boolean(daysObj[habRoot.todayK])
                        readonly property int streak: habRoot.habitStreak(daysObj)

                        Layout.fillWidth: true
                        implicitHeight: Math.max(46, habRow.implicitHeight + 12)
                        radius: 8
                        color: isDoneToday ? Theme.rgba("#22C55E", 0.10) : hud.palette.rowAlt
                        border.width: 1
                        border.color: isDoneToday ? Theme.rgba("#22C55E", 0.45) : hud.palette.cardBorder

                        RowLayout {
                            id: habRow
                            anchors.fill: parent
                            anchors.margins: 7
                            spacing: 8

                            Rectangle {
                                width: 24
                                height: 24
                                radius: 12
                                color: isDoneToday ? "#22C55E" : "transparent"
                                border.width: 1.5
                                border.color: isDoneToday ? "#22C55E" : hud.palette.textMuted
                                Text {
                                    visible: isDoneToday
                                    anchors.centerIn: parent
                                    text: "✓"
                                    color: "#FFFFFF"
                                    font.pixelSize: hud.fs(12)
                                    font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: hud.toggleHabitDay(habitRowCard.habitId, habRoot.todayK)
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6
                                    Text {
                                        text: String(habitRowCard.modelData.name || "")
                                        color: hud.palette.textPrimary
                                        font.pixelSize: hud.fs(12)
                                        font.bold: true
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        visible: streak > 0
                                        text: "🔥 " + streak
                                        color: "#F59E0B"
                                        font.pixelSize: hud.fs(11)
                                        font.bold: true
                                    }
                                }
                                // 10-day chain dots
                                Row {
                                    spacing: 3
                                    Repeater {
                                        model: habRoot.chainDays
                                        delegate: Rectangle {
                                            required property string modelData
                                            readonly property bool checked: Boolean(habitRowCard.daysObj[modelData])
                                            width: 11
                                            height: 11
                                            radius: 3
                                            color: checked ? "#22C55E" : hud.palette.buttonBg
                                            border.width: modelData === habRoot.todayK ? 1 : 0
                                            border.color: hud.palette.accent
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: hud.toggleHabitDay(habitRowCard.habitId, modelData)
                                            }
                                        }
                                    }
                                }
                            }

                            Text {
                                text: "×"
                                color: "#F87171"
                                font.pixelSize: hud.fs(15)
                                font.bold: true
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: hud.deleteHabit(habitRowCard.habitId)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
