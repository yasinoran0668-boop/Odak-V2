import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme
import "../code/Format.js" as Format
import "../code/Holidays.js" as Holidays

Item {
    id: view
    required property var hud

    property int viewYear: (new Date()).getFullYear()
    property int viewMonth: (new Date()).getMonth() // 0..11
    property string selectedKey: Format.dayKey(new Date())
    property bool yearlyEvent: false

    readonly property bool showOff: Plasmoid.configuration.calendarShowOfficial !== false
    readonly property bool showSpec: Plasmoid.configuration.calendarShowSpecial !== false
    readonly property string todayK: Format.dayKey(new Date())

    function shiftMonth(delta) {
        var m = viewMonth + delta;
        var y = viewYear;
        while (m < 0) { m += 12; y -= 1; }
        while (m > 11) { m -= 12; y += 1; }
        viewYear = y;
        viewMonth = m;
    }

    function eventsForDate(keyStr) {
        var out = [];
        var list = hud.eventsList || [];
        var md = String(keyStr).slice(5);
        for (var i = 0; i < list.length; i++) {
            var ev = list[i];
            if (ev.date === keyStr || (ev.yearly && String(ev.date).slice(5) === md)) {
                out.push(ev);
            }
        }
        return out;
    }

    readonly property var gridCells: {
        var cells = [];
        var first = new Date(viewYear, viewMonth, 1);
        var startCol = (first.getDay() + 6) % 7; // Mon=0..Sun=6
        var daysInMonth = new Date(viewYear, viewMonth + 1, 0).getDate();
        var prevDays = new Date(viewYear, viewMonth, 0).getDate();
        var i, y, m, d, key, hol, evs;
        for (i = 0; i < 42; i++) {
            if (i < startCol) {
                d = prevDays - startCol + 1 + i;
                m = viewMonth === 0 ? 11 : viewMonth - 1;
                y = viewMonth === 0 ? viewYear - 1 : viewYear;
            } else if (i >= startCol + daysInMonth) {
                d = i - startCol - daysInMonth + 1;
                m = viewMonth === 11 ? 0 : viewMonth + 1;
                y = viewMonth === 11 ? viewYear + 1 : viewYear;
            } else {
                d = i - startCol + 1;
                m = viewMonth;
                y = viewYear;
            }
            key = y + "-" + Format.pad2(m + 1) + "-" + Format.pad2(d);
            hol = Holidays.forDate(y, m + 1, d, hud.uiLang, showOff, showSpec);
            evs = eventsForDate(key);
            cells.push({
                day: d,
                key: key,
                inMonth: (m === viewMonth && y === viewYear),
                isToday: key === todayK,
                isOfficial: hol.official.length > 0,
                isSpecial: hol.special.length > 0,
                hasEvent: evs.length > 0
            });
        }
        return cells;
    }

    readonly property var selectedInfo: {
        var dt = Format.parseDate(selectedKey) || new Date();
        var hol = Holidays.forDate(dt.getFullYear(), dt.getMonth() + 1, dt.getDate(), hud.uiLang, showOff, showSpec);
        return {
            label: dt.getDate() + " " + Format.monthFull(hud.uiLang, dt.getMonth()) + " " + dt.getFullYear(),
            weekday: Format.weekdayName(hud.uiLang, dt.getDay()),
            official: hol.official,
            special: hol.special,
            events: eventsForDate(selectedKey)
        };
    }

    RowLayout {
        anchors.fill: parent
        spacing: 10

        // Left: Monthly calendar grid
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 10
            color: hud.palette.subCardBg
            border.width: 1
            border.color: hud.palette.cardBorder

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 6

                // Month header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        width: 26
                        height: 24
                        radius: 6
                        color: hud.palette.buttonBg
                        border.width: 1
                        border.color: hud.palette.cardBorder
                        Text { anchors.centerIn: parent; text: "‹"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(15); font.bold: true }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: view.shiftMonth(-1) }
                    }

                    Text {
                        text: Format.monthFull(hud.uiLang, view.viewMonth).toUpperCase() + " " + view.viewYear
                        color: hud.palette.textPrimary
                        font.pixelSize: hud.fs(13)
                        font.bold: true
                        font.letterSpacing: 1
                        horizontalAlignment: Text.AlignHCenter
                        Layout.fillWidth: true
                    }

                    Rectangle {
                        height: 24
                        width: todayBtnTxt.implicitWidth + 12
                        radius: 6
                        color: Theme.rgba(hud.palette.accent, 0.14)
                        border.width: 1
                        border.color: Theme.rgba(hud.palette.accent, 0.40)
                        Text {
                            id: todayBtnTxt
                            anchors.centerIn: parent
                            text: hud.tr("TODAY")
                            color: hud.palette.accent
                            font.pixelSize: hud.fs(12)
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                var n = new Date();
                                view.viewYear = n.getFullYear();
                                view.viewMonth = n.getMonth();
                                view.selectedKey = Format.dayKey(n);
                            }
                        }
                    }

                    Rectangle {
                        width: 26
                        height: 24
                        radius: 6
                        color: hud.palette.buttonBg
                        border.width: 1
                        border.color: hud.palette.cardBorder
                        Text { anchors.centerIn: parent; text: "›"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(15); font.bold: true }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: view.shiftMonth(1) }
                    }
                }

                // Weekday headers (Mon..Sun)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 3
                    Repeater {
                        model: Format.weekdayShortMon(hud.uiLang)
                        delegate: Text {
                            required property string modelData
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData
                            color: hud.palette.textMuted
                            font.pixelSize: hud.fs(12)
                            font.bold: true
                        }
                    }
                }

                // 6x7 day grid
                GridLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    columns: 7
                    rowSpacing: 3
                    columnSpacing: 3

                    Repeater {
                        model: view.gridCells
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool sel: view.selectedKey === modelData.key
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 6
                            color: sel ? Theme.rgba(hud.palette.accent, 0.24)
                                 : modelData.isToday ? Theme.rgba(hud.palette.accent, 0.10)
                                 : hud.palette.rowAlt
                            border.width: (sel || modelData.isToday) ? 1 : 0
                            border.color: sel ? hud.palette.accent : Theme.rgba(hud.palette.accent, 0.45)
                            opacity: modelData.inMonth ? 1.0 : 0.36

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 2

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: modelData.day
                                    color: modelData.isOfficial ? "#F87171"
                                         : sel ? hud.palette.accent
                                         : hud.palette.textPrimary
                                    font.pixelSize: hud.fs(14)
                                    font.bold: modelData.isToday || sel || modelData.isOfficial
                                }

                                RowLayout {
                                    Layout.alignment: Qt.AlignHCenter
                                    spacing: 3
                                    visible: modelData.isOfficial || modelData.isSpecial || modelData.hasEvent
                                    Rectangle { visible: modelData.isOfficial; width: 5; height: 5; radius: 3; color: "#EF4444" }
                                    Rectangle { visible: modelData.isSpecial; width: 5; height: 5; radius: 3; color: "#F5A623" }
                                    Rectangle { visible: modelData.hasEvent; width: 5; height: 5; radius: 3; color: hud.palette.accent }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: view.selectedKey = modelData.key
                            }
                        }
                    }
                }
            }
        }

        // Right: Selected day details & custom event form
        Rectangle {
            Layout.fillWidth: false
            Layout.minimumWidth: 230
            Layout.preferredWidth: 270
            Layout.fillHeight: true
            radius: 10
            color: hud.palette.subCardBg
            border.width: 1
            border.color: hud.palette.cardBorder

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 6

                Text {
                    text: view.selectedInfo.label
                    color: hud.palette.accent
                    font.pixelSize: hud.fs(13)
                    font.bold: true
                }
                Text {
                    text: view.selectedInfo.weekday
                    color: hud.palette.textMuted
                    font.pixelSize: hud.fs(12)
                }

                // Official & special holiday tags
                Repeater {
                    model: view.selectedInfo.official
                    delegate: Rectangle {
                        required property string modelData
                        Layout.fillWidth: true
                        height: 22
                        radius: 5
                        color: Qt.rgba(0.94, 0.27, 0.27, 0.16)
                        border.width: 1
                        border.color: Qt.rgba(0.94, 0.27, 0.27, 0.45)
                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            verticalAlignment: Text.AlignVCenter
                            text: modelData
                            color: "#FCA5A5"
                            font.pixelSize: hud.fs(12)
                            elide: Text.ElideRight
                        }
                    }
                }

                Repeater {
                    model: view.selectedInfo.special
                    delegate: Rectangle {
                        required property string modelData
                        Layout.fillWidth: true
                        height: 22
                        radius: 5
                        color: Qt.rgba(0.96, 0.65, 0.14, 0.16)
                        border.width: 1
                        border.color: Qt.rgba(0.96, 0.65, 0.14, 0.45)
                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            verticalAlignment: Text.AlignVCenter
                            text: modelData
                            color: "#FCD34D"
                            font.pixelSize: hud.fs(12)
                            elide: Text.ElideRight
                        }
                    }
                }

                Text {
                    text: hud.tr("EVENTS")
                    color: hud.palette.textMuted
                    font.pixelSize: hud.fs(12)
                    font.bold: true
                    font.letterSpacing: 1
                    Layout.topMargin: 4
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 4
                    model: view.selectedInfo.events

                    delegate: Rectangle {
                        required property var modelData
                        width: ListView.view.width
                        height: 28
                        radius: 6
                        color: hud.palette.rowAlt

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 6
                            spacing: 4
                            Text {
                                text: (modelData.yearly ? "↻ " : "") + modelData.title
                                color: hud.palette.textPrimary
                                font.pixelSize: hud.fs(12)
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Text {
                                text: "×"
                                color: hud.palette.dangerBg
                                font.pixelSize: hud.fs(14)
                                font.bold: true
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: hud.deleteEvent(modelData.id)
                                }
                            }
                        }
                    }
                }

                // Add event input
                QQC2.TextField {
                    id: evInput
                    Layout.fillWidth: true
                    placeholderText: hud.tr("ADD_EVENT")
                    color: hud.palette.textPrimary
                    font.pixelSize: hud.fs(12)
                    background: Rectangle {
                        radius: 6
                        color: hud.palette.rowAlt
                        border.width: 1
                        border.color: hud.palette.cardBorder
                    }
                    onAccepted: {
                        if (hud.addEvent(view.selectedKey, text, view.yearlyEvent)) {
                            text = "";
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        height: 26
                        Layout.fillWidth: true
                        radius: 6
                        color: view.yearlyEvent ? Theme.rgba(hud.palette.accent, 0.18) : hud.palette.buttonBg
                        border.width: 1
                        border.color: view.yearlyEvent ? hud.palette.accent : hud.palette.cardBorder
                        Text {
                            anchors.centerIn: parent
                            text: (view.yearlyEvent ? "✓ " : "") + hud.tr("YEARLY")
                            color: view.yearlyEvent ? hud.palette.accent : hud.palette.textSecondary
                            font.pixelSize: hud.fs(12)
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: view.yearlyEvent = !view.yearlyEvent
                        }
                    }

                    Rectangle {
                        height: 26
                        Layout.preferredWidth: 70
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
                                if (hud.addEvent(view.selectedKey, evInput.text, view.yearlyEvent)) {
                                    evInput.text = "";
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
