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

    property bool editing: false
    property bool savingProfile: false
    property string editingProfileId: ""
    readonly property var editingProfileObj: {
        var list = hud.dashboardProfiles || [];
        for (var i = 0; i < list.length; i++) {
            if (String(list[i].id) === editingProfileId) return list[i];
        }
        return null;
    }

    // Drag-to-reorder & corner/edge drag-to-resize state
    property string draggingId: ""
    property string dragOverId: ""
    property string resizingId: ""
    property string resizeMode: "se"
    property real resizePct: 50
    property int resizePx: 270
    property real resizeStartX: 0
    property real resizeStartY: 0
    property real resizeStartW: 300
    property real resizeStartH: 270

    onEditingChanged: if (!editing) { editingProfileId = ""; cancelInteractions(); }
    onVisibleChanged: if (!visible) cancelInteractions()

    function cancelInteractions() {
        draggingId = "";
        dragOverId = "";
        resizingId = "";
    }

    function finishResize() {
        if (!resizingId) return;
        var id = resizingId;
        var pct = resizePct;
        var px = resizePx;
        resizingId = "";
        Qt.callLater(function() {
            hud.setDashboardWidgetSize(id, pct, px);
        });
    }

    function finishDrag() {
        if (!draggingId) return;
        var fromId = draggingId;
        var toId = dragOverId;
        draggingId = "";
        dragOverId = "";
        if (toId && toId !== fromId) {
            Qt.callLater(function() {
                hud.moveDashboardWidgetTo(fromId, toId);
            });
        }
    }

    function startResize(id, mode, viewX, viewY, startW, startH, curPct, curPx) {
        draggingId = "";
        dragOverId = "";
        resizingId = String(id);
        resizeMode = mode || "se";
        resizeStartX = viewX;
        resizeStartY = viewY;
        resizeStartW = startW;
        resizeStartH = startH;
        resizePct = Number(curPct) || 50;
        resizePx = Number(curPx) || 270;
    }

    function updateResize(viewX, viewY) {
        if (!resizingId) return;
        var dx = viewX - resizeStartX;
        var dy = viewY - resizeStartY;
        if (resizeMode === "e" || resizeMode === "se") {
            var rawPct = ((resizeStartW + dx) / Math.max(200, cardsFlow.width)) * 100;
            var snaps = [25, 33.33, 50, 66.67, 75, 100];
            var snapped = Math.max(20, Math.min(100, Math.round(rawPct)));
            for (var s = 0; s < snaps.length; s++) {
                if (Math.abs(rawPct - snaps[s]) < 2.2) {
                    snapped = snaps[s];
                    break;
                }
            }
            resizePct = snapped;
        }
        if (resizeMode === "s" || resizeMode === "se") {
            resizePx = Math.max(130, Math.min(820, Math.round(resizeStartH + dy)));
        }
    }

    readonly property var dailyMap: Format.safeJsonParse(hud.dailyLogsJsonLive, {})

    readonly property var activeNotes: {
        var src = hud.notesList || [];
        var pinned = [];
        var rest = [];
        for (var i = 0; i < src.length; i++) {
            var n = src[i];
            if (!n || n.archived) continue;
            if (n.pinned) pinned.push(n);
            else rest.push(n);
        }
        return pinned.concat(rest);
    }

    readonly property var weekBars: {
        var arr = [];
        var today = new Date();
        var maxSec = 1800;
        var total = 0;
        for (var i = 6; i >= 0; i--) {
            var d = new Date(today.getFullYear(), today.getMonth(), today.getDate() - i);
            var k = Format.dayKey(d);
            var sec = (dailyMap[k] && Number(dailyMap[k].workSeconds)) || 0;
            total += sec;
            if (sec > maxSec) maxSec = sec;
            arr.push({ label: Format.weekdayShort(hud.uiLang, d.getDay()), sec: sec, isToday: i === 0 });
        }
        return { items: arr, maxSec: maxSec, total: total };
    }

    readonly property var visibleWidgets: {
        var out = [];
        var list = hud.dashboardLayout || [];
        for (var i = 0; i < list.length; i++) if (list[i].visible) out.push(list[i]);
        return out;
    }

    readonly property var hiddenWidgets: {
        var out = [];
        var list = hud.dashboardLayout || [];
        for (var i = 0; i < list.length; i++) if (!list[i].visible) out.push(list[i]);
        return out;
    }

    readonly property var allProfiles: hud.dashboardProfiles || []

    function openProfileEditor(prof) {
        if (!prof) return;
        editingProfileId = String(prof.id || "");
        editProfNameInput.text = String(prof.name || "");
        Qt.callLater(function() { editProfNameInput.forceActiveFocus(); });
    }

    function widgetTitle(id) {
        if (id === "clock") return hud.tr("CLOCK");
        if (id === "countdown") return hud.tr("COUNTDOWN");
        if (id === "today") return hud.tr("TODAY");
        if (id === "focus") return hud.tr("FOCUS");
        if (id === "calendar") return hud.tr("CALENDAR");
        if (id === "tasks") return hud.tr("NOTES");
        if (id === "stopwatch") return hud.tr("STOPWATCH");
        if (id === "progress") return hud.tr("PROGRESS");
        if (id === "weather") return hud.tr("WEATHER");
        if (id === "prayer") return hud.tr("PRAYER");
        if (id === "calculator") return hud.tr("CALC");
        if (id === "goals") return hud.tr("MULTI_GOALS");
        if (id === "intentions") return hud.tr("DAILY_INTENTION");
        if (id === "topics") return hud.tr("TOPICS");
        if (id === "questions") return hud.tr("QUESTIONS");
        if (id === "ambient") return hud.uiLang === "en" ? "AMBIENT & MEDIA" : "ORTAM & MEDYA";
        if (id === "sysmon") return hud.uiLang === "en" ? "SYSTEM MONITOR" : "SİSTEM MONİTÖRÜ";
        if (id === "media") return hud.uiLang === "en" ? "MEDIA" : "ORTAM DENETLEYİCİSİ";
        if (id === "audio") return hud.uiLang === "en" ? "AUDIO VOLUME" : "SES DÜZEYİ";
        if (id === "brightness") return hud.uiLang === "en" ? "BRIGHTNESS & COLOR" : "PARLAKLIK & RENK";
        if (id === "kdeconnect") return "KDE CONNECT";
        if (id === "mindmap") return hud.tr("MINDMAP");
        if (id === "clipboard") return hud.tr("CLIPBOARD");
        if (id === "powernet") return hud.tr("POWERNET");
        if (id === "mixer") return hud.tr("MIXER");
        if (id === "examtimer") return hud.tr("EXAMTIMER");
        if (id === "habits") return hud.tr("HABITS");
        if (id === "streamdeck") return hud.tr("STREAMDECK");
        if (id === "book") return hud.tr("BOOK");
        return id;
    }

    function cardWidthFor(wPct, containerW, gap) {
        var fw = Math.max(200, Number(containerW) || 600);
        var pct = Math.max(20, Math.min(100, Number(wPct) || 50));
        if (fw < 460 || pct >= 99) return fw;
        // Snap common preset percentages to exact rational fractions so rows pack 100% edge-to-edge
        var frac = pct / 100;
        if (Math.abs(pct - 25) < 0.8) frac = 1 / 4;
        else if (Math.abs(pct - 33.33) < 0.8) frac = 1 / 3;
        else if (Math.abs(pct - 50) < 0.8) frac = 1 / 2;
        else if (Math.abs(pct - 66.67) < 0.8) frac = 2 / 3;
        else if (Math.abs(pct - 75) < 0.8) frac = 3 / 4;
        var w = Math.floor((fw + gap) * frac - gap);
        return Math.max(150, Math.min(fw, w));
    }

    function nearPct(a, b) {
        return Math.abs(Number(a) - Number(b)) < 1.2;
    }

    function findDropTarget(viewX, viewY) {
        for (var i = 0; i < cardsRepeater.count; i++) {
            var it = cardsRepeater.itemAt(i);
            if (!it) continue;
            var local = it.mapFromItem(view, viewX, viewY);
            if (local.x >= 0 && local.x <= it.width && local.y >= 0 && local.y <= it.height) {
                return String(it.widgetId || "");
            }
        }
        return "";
    }

    function moveVertical(id, dir) {
        // Find real visual card above (dir < 0) or below (dir > 0) based on Flow coordinates
        var cur = null;
        for (var i = 0; i < cardsRepeater.count; i++) {
            var it = cardsRepeater.itemAt(i);
            if (it && String(it.widgetId) === String(id)) { cur = it; break; }
        }
        if (!cur) {
            hud.moveDashboardWidget(id, dir < 0 ? -2 : 2);
            return;
        }
        var cx = cur.x + cur.width / 2;
        var bestId = "";
        var bestScore = 1e9;
        for (var j = 0; j < cardsRepeater.count; j++) {
            var other = cardsRepeater.itemAt(j);
            if (!other || String(other.widgetId) === String(id)) continue;
            var dy = other.y - cur.y;
            if (dir < 0 && dy >= -10) continue;
            if (dir > 0 && dy <= 10) continue;
            var ox = other.x + other.width / 2;
            var score = Math.abs(dy) * 1.6 + Math.abs(ox - cx);
            if (score < bestScore) {
                bestScore = score;
                bestId = String(other.widgetId);
            }
        }
        if (bestId) hud.moveDashboardWidgetTo(id, bestId);
    }

    function componentForId(id) {
        if (id === "clock") return compClock;
        if (id === "countdown") return compCountdown;
        if (id === "focus") return compFocus;
        if (id === "calendar") return compCalendar;
        if (id === "tasks") return compNotes;
        if (id === "stopwatch") return compStopwatch;
        if (id === "progress") return compProgress;
        return null;
    }



    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        // Top presets & customization bar
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Flickable {
                id: profFlick
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                height: 32
                clip: true
                contentWidth: profBarRow.implicitWidth
                contentHeight: 32
                flickableDirection: Flickable.HorizontalFlick
                boundsBehavior: Flickable.StopAtBounds

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: function(ev) {
                        var dx = Math.abs(ev.angleDelta.x) > Math.abs(ev.angleDelta.y) ? ev.angleDelta.x : ev.angleDelta.y;
                        var maxX = Math.max(0, profFlick.contentWidth - profFlick.width);
                        profFlick.contentX = Math.max(0, Math.min(maxX, profFlick.contentX - dx * 0.65));
                        ev.accepted = true;
                    }
                }

                Row {
                    id: profBarRow
                    height: 32
                    spacing: 5
                    anchors.verticalCenter: parent.verticalCenter

                    Repeater {
                        model: view.allProfiles
                        delegate: Rectangle {
                            id: profChip
                            required property var modelData
                            readonly property bool isActive: String(hud.activeDashboardProfileId || "") === String(modelData.id || "")
                            readonly property bool isBeingEdited: view.editing && view.editingProfileId === String(modelData.id || "")
                            height: 28
                            width: profRow.implicitWidth + 16
                            anchors.verticalCenter: parent.verticalCenter
                            radius: 7
                            color: isBeingEdited
                                ? Theme.rgba(hud.palette.accent, 0.30)
                                : isActive
                                ? Theme.rgba(hud.palette.accent, 0.22)
                                : (profMouse.containsMouse ? Theme.rgba(hud.palette.accent, 0.14) : hud.palette.buttonBg)
                            border.width: 1
                            border.color: isBeingEdited || isActive || profMouse.containsMouse ? hud.palette.accent : hud.palette.cardBorder

                            MouseArea {
                                id: profMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    view.cancelInteractions();
                                    hud.applyDashboardProfileById(modelData.id);
                                }
                            }

                            Row {
                                id: profRow
                                anchors.centerIn: parent
                                spacing: 5
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: String(modelData.name || "") + (profChip.isActive && hud.dashboardProfileDirty ? " *" : "")
                                    color: profChip.isActive || profChip.isBeingEdited ? hud.palette.accent : hud.palette.textSecondary
                                    font.pixelSize: hud.fs(12)
                                    font.bold: true
                                }
                                Rectangle {
                                    visible: view.editing
                                    width: 17
                                    height: 17
                                    radius: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: editProfMouse.containsMouse ? Theme.rgba(hud.palette.accent, 0.25) : "transparent"
                                    Text {
                                        anchors.centerIn: parent
                                        text: "✎"
                                        color: hud.palette.accent
                                        font.pixelSize: hud.fs(11)
                                        font.bold: true
                                    }
                                    MouseArea {
                                        id: editProfMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: function(mouse) {
                                            mouse.accepted = true;
                                            if (view.editingProfileId === String(modelData.id || "")) {
                                                view.editingProfileId = "";
                                            } else {
                                                view.openProfileEditor(modelData);
                                            }
                                        }
                                    }
                                }
                                Rectangle {
                                    visible: view.editing
                                    width: 17
                                    height: 17
                                    radius: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: delProfMouse.containsMouse ? Qt.rgba(0.95, 0.3, 0.3, 0.25) : "transparent"
                                    Text {
                                        anchors.centerIn: parent
                                        text: "×"
                                        color: "#F87171"
                                        font.pixelSize: hud.fs(13)
                                        font.bold: true
                                    }
                                    MouseArea {
                                        id: delProfMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: function(mouse) {
                                            mouse.accepted = true;
                                            if (view.editingProfileId === String(modelData.id || "")) {
                                                view.editingProfileId = "";
                                            }
                                            hud.deleteDashboardProfile(modelData.id);
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Save profile trigger / form
                    Rectangle {
                        visible: !view.savingProfile
                        height: 28
                        width: saveProfTxt.implicitWidth + 16
                        anchors.verticalCenter: parent.verticalCenter
                        radius: 7
                        color: "transparent"
                        border.width: 1
                        border.color: hud.palette.cardBorder
                        Text {
                            id: saveProfTxt
                            anchors.centerIn: parent
                            text: hud.uiLang === "en" ? "+ Save profile" : "+ Profil kaydet"
                            color: hud.palette.textMuted
                            font.pixelSize: hud.fs(12)
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                view.savingProfile = true;
                                Qt.callLater(function() {
                                    profFlick.contentX = Math.max(0, profFlick.contentWidth - profFlick.width);
                                    profNameInput.forceActiveFocus();
                                });
                            }
                        }
                    }

                    QQC2.TextField {
                        id: profNameInput
                        visible: view.savingProfile
                        width: 140
                        height: 28
                        anchors.verticalCenter: parent.verticalCenter
                        placeholderText: hud.uiLang === "en" ? "Profile name" : "Profil adı"
                        color: hud.palette.textPrimary
                        font.pixelSize: hud.fs(12)
                        background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.accent }
                        onAccepted: {
                            if (hud.saveDashboardProfile(text)) {
                                text = "";
                                view.savingProfile = false;
                            }
                        }
                    }
                    Rectangle {
                        visible: view.savingProfile
                        height: 28; width: 58; radius: 6; color: hud.palette.accent
                        anchors.verticalCenter: parent.verticalCenter
                        Text { anchors.centerIn: parent; text: hud.uiLang === "en" ? "Save" : "Kaydet"; color: hud.palette.onAccent; font.pixelSize: hud.fs(11); font.bold: true }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (hud.saveDashboardProfile(profNameInput.text)) {
                                    profNameInput.text = "";
                                    view.savingProfile = false;
                                }
                            }
                        }
                    }
                    Rectangle {
                        visible: view.savingProfile
                        height: 28; width: 26; radius: 6; color: hud.palette.buttonBg
                        anchors.verticalCenter: parent.verticalCenter
                        Text { anchors.centerIn: parent; text: "×"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(13) }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: view.savingProfile = false }
                    }
                }
            }

            // Quick overwrite active profile when modified
            Rectangle {
                visible: hud.dashboardProfileDirty && hud.activeDashboardProfileId !== ""
                height: 28
                width: updateActiveTxt.implicitWidth + 16
                radius: 7
                color: Theme.rgba(hud.palette.accent, 0.20)
                border.width: 1
                border.color: hud.palette.accent
                Text {
                    id: updateActiveTxt
                    anchors.centerIn: parent
                    text: hud.uiLang === "en" ? "Update profile" : "Profili Kaydet"
                    color: hud.palette.accent
                    font.pixelSize: hud.fs(11)
                    font.bold: true
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: hud.updateDashboardProfile(hud.activeDashboardProfileId, "", true)
                }
            }

            Rectangle {
                visible: view.editing
                height: 28
                width: restoreProfTxt.implicitWidth + 16
                radius: 7
                color: hud.palette.buttonBg
                border.width: 1
                border.color: hud.palette.cardBorder
                Text { id: restoreProfTxt; anchors.centerIn: parent; text: hud.uiLang === "en" ? "Default Profiles" : "Varsayılan Profiller"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(11); font.bold: true }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.restoreDefaultDashboardProfiles() }
            }

            Rectangle {
                visible: view.editing
                height: 28
                width: resetTxt.implicitWidth + 16
                radius: 7
                color: hud.palette.buttonBg
                border.width: 1
                border.color: hud.palette.cardBorder
                Text { id: resetTxt; anchors.centerIn: parent; text: hud.uiLang === "en" ? "Reset" : "Sıfırla"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(12); font.bold: true }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.resetDashboardLayout() }
            }

            Rectangle {
                height: 28
                width: editTxt.implicitWidth + 20
                radius: 7
                color: view.editing ? hud.palette.accent : hud.palette.buttonBg
                border.width: 1
                border.color: view.editing ? hud.palette.accent : hud.palette.cardBorder
                Text {
                    id: editTxt
                    anchors.centerIn: parent
                    text: view.editing
                        ? (hud.uiLang === "en" ? "Done" : "Bitti")
                        : (hud.uiLang === "en"
                            ? "Customize (" + view.visibleWidgets.length + "/" + hud.dashboardLayout.length + ")"
                            : "Özelleştir (" + view.visibleWidgets.length + "/" + hud.dashboardLayout.length + ")")
                    color: view.editing ? hud.palette.onAccent : hud.palette.textPrimary
                    font.pixelSize: hud.fs(12)
                    font.bold: true
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: view.editing = !view.editing }
            }
        }

        // Inline Profile Editor Bar (when clicking ✎ on any profile in Customize mode)
        Rectangle {
            visible: view.editing && view.editingProfileObj !== null
            Layout.fillWidth: true
            Layout.preferredHeight: editProfFlow.implicitHeight + 14
            radius: 9
            color: hud.palette.subCardBg
            border.width: 1
            border.color: hud.palette.accent

            Flow {
                id: editProfFlow
                anchors.fill: parent
                anchors.margins: 7
                spacing: 6

                Text {
                    height: 26
                    verticalAlignment: Text.AlignVCenter
                    text: hud.uiLang === "en" ? "EDIT PROFILE:" : "PROFİL DÜZENLE:"
                    color: hud.palette.accent
                    font.pixelSize: hud.fs(11)
                    font.bold: true
                }

                QQC2.TextField {
                    id: editProfNameInput
                    width: 160
                    height: 26
                    placeholderText: hud.uiLang === "en" ? "Profile name" : "Profil adı"
                    color: hud.palette.textPrimary
                    font.pixelSize: hud.fs(12)
                    background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                    onAccepted: {
                        if (hud.updateDashboardProfile(view.editingProfileId, text, false)) {
                            view.editingProfileId = "";
                        }
                    }
                }

                Rectangle {
                    height: 26; width: saveNameLbl.implicitWidth + 14; radius: 6
                    color: hud.palette.buttonBg
                    border.width: 1; border.color: hud.palette.cardBorder
                    Text { id: saveNameLbl; anchors.centerIn: parent; text: hud.uiLang === "en" ? "Save Name" : "Adı Kaydet"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: true }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: hud.updateDashboardProfile(view.editingProfileId, editProfNameInput.text, false)
                    }
                }

                Rectangle {
                    height: 26; width: saveLayLbl.implicitWidth + 16; radius: 6
                    color: hud.palette.accent
                    Text { id: saveLayLbl; anchors.centerIn: parent; text: hud.uiLang === "en" ? "Save Current Layout Here" : "Mevcut Düzeni Kaydet"; color: hud.palette.onAccent; font.pixelSize: hud.fs(11); font.bold: true }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            hud.updateDashboardProfile(view.editingProfileId, editProfNameInput.text, true);
                        }
                    }
                }

                Rectangle {
                    height: 26; width: 26; radius: 6; color: hud.palette.buttonBg
                    border.width: 1; border.color: hud.palette.cardBorder
                    Text { anchors.centerIn: parent; text: "←"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(12); font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.moveDashboardProfile(view.editingProfileId, -1) }
                }

                Rectangle {
                    height: 26; width: 26; radius: 6; color: hud.palette.buttonBg
                    border.width: 1; border.color: hud.palette.cardBorder
                    Text { anchors.centerIn: parent; text: "→"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(12); font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.moveDashboardProfile(view.editingProfileId, 1) }
                }

                Rectangle {
                    height: 26; width: delBtnLbl.implicitWidth + 14; radius: 6
                    color: Qt.rgba(0.95, 0.3, 0.3, 0.20)
                    Text { id: delBtnLbl; anchors.centerIn: parent; text: hud.uiLang === "en" ? "Delete" : "Sil"; color: "#F87171"; font.pixelSize: hud.fs(11); font.bold: true }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            var target = view.editingProfileId;
                            view.editingProfileId = "";
                            hud.deleteDashboardProfile(target);
                        }
                    }
                }

                Rectangle {
                    height: 26; width: 26; radius: 6; color: hud.palette.buttonBg
                    Text { anchors.centerIn: parent; text: "×"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(13) }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: view.editingProfileId = "" }
                }
            }
        }

        // Add Widget Tray (Customize mode)
        Rectangle {
            visible: view.editing
            Layout.fillWidth: true
            Layout.preferredHeight: hiddenFlow.implicitHeight + 16
            radius: 12
            color: Theme.rgba(hud.palette.accent, 0.08)
            border.width: 1
            border.color: Theme.rgba(hud.palette.accent, 0.32)

            Flow {
                id: hiddenFlow
                anchors.fill: parent
                anchors.margins: 8
                spacing: 8

                Text {
                    visible: view.hiddenWidgets.length === 0
                    text: hud.uiLang === "en"
                        ? "All " + hud.dashboardLayout.length + " widgets are visible. Drag ⋮⋮ to reorder or the bottom-right corner to resize."
                        : "Tüm " + hud.dashboardLayout.length + " widget görünür. Sıralamak için ⋮⋮ tutamacını sürükleyin, boyutlandırmak için sağ alt köşeden çekin."
                    color: hud.palette.textMuted
                    font.pixelSize: hud.fs(12)
                }

                Repeater {
                    model: view.hiddenWidgets
                    delegate: Rectangle {
                        required property var modelData
                        height: 32
                        width: addLbl.implicitWidth + 16
                        radius: 8
                        color: hud.palette.isLight ? hud.palette.subCardBg : Theme.rgba("#FFFFFF", 0.06)
                        border.width: 1
                        border.color: hud.palette.isLight ? hud.palette.cardBorder : Theme.rgba("#FFFFFF", 0.12)

                        Text {
                            id: addLbl
                            anchors.centerIn: parent
                            text: "+ " + view.widgetTitle(modelData.id)
                            color: hud.palette.accent
                            font.pixelSize: hud.fs(12)
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: hud.setDashboardWidgetVisible(modelData.id, true)
                        }
                    }
                }
            }
        }

        // Empty state
        Rectangle {
            visible: view.visibleWidgets.length === 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 12
            color: hud.palette.isLight ? hud.palette.subCardBg : Theme.rgba("#FFFFFF", 0.05)
            border.width: 1
            border.color: hud.palette.isLight ? hud.palette.cardBorder : Theme.rgba("#FFFFFF", 0.11)

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 16
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: hud.uiLang === "en" ? "All dashboard widgets are hidden" : "Tüm pano kartları gizli"
                    color: hud.palette.textPrimary
                    font.pixelSize: hud.fs(16)
                    font.bold: true
                }
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    height: 32; width: restoreTxt.implicitWidth + 24; radius: 8; color: hud.palette.accent
                    Text { id: restoreTxt; anchors.centerIn: parent; text: hud.uiLang === "en" ? "Restore defaults" : "Varsayılana dön"; color: hud.palette.onAccent; font.pixelSize: hud.fs(12); font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.resetDashboardLayout() }
                }
            }
        }

        // Scrollable flexible Flow grid matching Odak Web sizing (1/4, 1/3, 1/2, 2/3, 3/4, Tam, ↕, drag & drop, corner resize)
        QQC2.ScrollView {
            id: dashScroll
            visible: view.visibleWidgets.length > 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: availableWidth
            QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

            Flow {
                id: cardsFlow
                width: Math.max(200, dashScroll.availableWidth)
                spacing: Math.max(8, Math.min(24, Number(Plasmoid.configuration.dashGapPx) || 8))

                Repeater {
                    id: cardsRepeater
                    model: view.visibleWidgets
                    delegate: Item {
                        id: cardWrap
                        required property int index
                        required property var modelData
                        readonly property string widgetId: String(modelData.id)
                        readonly property bool isResizing: view.editing && view.resizingId === widgetId
                        readonly property real activeWPct: isResizing ? view.resizePct : Number(modelData.wPct || 50)
                        readonly property int activeHPx: isResizing ? view.resizePx : Number(modelData.hPx || 270)
                        readonly property bool isDragSource: view.editing && view.draggingId === widgetId
                        readonly property bool isDropTarget: view.editing && view.draggingId !== "" && view.draggingId !== widgetId && view.dragOverId === widgetId

                        width: view.cardWidthFor(activeWPct, cardsFlow.width, cardsFlow.spacing)
                        height: (view.editing ? editBar.height + 4 : 0) + activeHPx
                        opacity: isDragSource ? 0.55 : 1.0
                        z: isDragSource || isResizing ? 20 : 1

                        ColumnLayout {
                            anchors.fill: parent
                            spacing: 4

                            // Web-parity edit bar (drag handle, title, %·px badge, ← → ↑ ↓, 1/4 1/3 1/2 2/3 3/4 1/1 − +, height 1x/2x/3x ↕−/↕+, ×)
                            Rectangle {
                                id: editBar
                                visible: view.editing
                                Layout.fillWidth: true
                                implicitHeight: editBarFlow.implicitHeight + 10
                                height: implicitHeight
                                radius: 7
                                color: Theme.rgba(hud.palette.accent, 0.14)
                                border.width: 1
                                border.color: Theme.rgba(hud.palette.accent, 0.42)

                                Flow {
                                    id: editBarFlow
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: 5
                                    spacing: 4

                                    // Drag handle (press & drag onto another card to reorder)
                                    Rectangle {
                                        height: 22
                                        width: dragGripRow.implicitWidth + 10
                                        radius: 5
                                        color: dragHandleArea.pressed ? hud.palette.accent : hud.palette.buttonBg
                                        border.width: 1
                                        border.color: Theme.rgba(hud.palette.accent, 0.45)

                                        RowLayout {
                                            id: dragGripRow
                                            anchors.centerIn: parent
                                            spacing: 4
                                            Text {
                                                text: "⋮⋮"
                                                color: dragHandleArea.pressed ? hud.palette.onAccent : hud.palette.accent
                                                font.pixelSize: hud.fs(12)
                                                font.bold: true
                                            }
                                            Text {
                                                text: view.widgetTitle(cardWrap.widgetId)
                                                color: dragHandleArea.pressed ? hud.palette.onAccent : hud.palette.textPrimary
                                                font.pixelSize: hud.fs(11)
                                                font.bold: true
                                            }
                                        }

                                        MouseArea {
                                            id: dragHandleArea
                                            anchors.fill: parent
                                            preventStealing: true
                                            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                            onPressed: {
                                                view.resizingId = "";
                                                view.draggingId = cardWrap.widgetId;
                                                view.dragOverId = cardWrap.widgetId;
                                            }
                                            onPositionChanged: function(mouse) {
                                                if (view.draggingId !== cardWrap.widgetId) return;
                                                if (!(mouse.buttons & Qt.LeftButton)) {
                                                    view.finishDrag();
                                                    return;
                                                }
                                                var pt = dragHandleArea.mapToItem(view, mouse.x, mouse.y);
                                                var target = view.findDropTarget(pt.x, pt.y);
                                                if (target) view.dragOverId = target;
                                            }
                                            onReleased: view.finishDrag()
                                            onCanceled: view.cancelInteractions()
                                        }
                                    }

                                    // Live dimension badge
                                    Rectangle {
                                        height: 22
                                        width: dimLbl.implicitWidth + 10
                                        radius: 5
                                        color: Theme.rgba(hud.palette.accent, 0.12)
                                        Text {
                                            id: dimLbl
                                            anchors.centerIn: parent
                                            text: Math.round(cardWrap.activeWPct) + "% · " + cardWrap.activeHPx + "px"
                                            color: hud.palette.accent
                                            font.pixelSize: hud.fs(11)
                                            font.bold: true
                                            font.family: "monospace"
                                        }
                                    }

                                    // Width presets (1/4, 1/3, 1/2, 2/3, 3/4, Tam)
                                    Repeater {
                                        model: [
                                            { label: "1/4", pct: 25 },
                                            { label: "1/3", pct: 33.33 },
                                            { label: "1/2", pct: 50 },
                                            { label: "2/3", pct: 66.67 },
                                            { label: "3/4", pct: 75 },
                                            { label: hud.uiLang === "en" ? "Full" : "Tam", pct: 100 }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool active: view.nearPct(cardWrap.activeWPct, modelData.pct)
                                            height: 22
                                            width: wBtnLbl.implicitWidth + 10
                                            radius: 4
                                            color: active ? hud.palette.accent : hud.palette.buttonBg
                                            Text {
                                                id: wBtnLbl
                                                anchors.centerIn: parent
                                                text: modelData.label
                                                color: active ? hud.palette.onAccent : hud.palette.textSecondary
                                                font.pixelSize: hud.fs(11)
                                                font.bold: true
                                            }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { view.cancelInteractions(); hud.setDashboardWidgetWidth(cardWrap.widgetId, modelData.pct); } }
                                        }
                                    }

                                    // Fine width − / +
                                    Rectangle {
                                        height: 22; width: 22; radius: 4; color: hud.palette.buttonBg
                                        Text { anchors.centerIn: parent; text: "−"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(12); font.bold: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { view.cancelInteractions(); hud.adjustDashboardWidgetWidth(cardWrap.widgetId, -5); } }
                                    }
                                    Rectangle {
                                        height: 22; width: 22; radius: 4; color: hud.palette.buttonBg
                                        Text { anchors.centerIn: parent; text: "+"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(12); font.bold: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { view.cancelInteractions(); hud.adjustDashboardWidgetWidth(cardWrap.widgetId, 5); } }
                                    }

                                    // Height presets: 1x (K=180), 2x (O=280), 3x (U=390) + fine ↕− / ↕+
                                    Repeater {
                                        model: [
                                            { label: "1x", px: 180, match: cardWrap.activeHPx <= 220 },
                                            { label: "2x", px: 280, match: cardWrap.activeHPx > 220 && cardWrap.activeHPx <= 330 },
                                            { label: "3x", px: 390, match: cardWrap.activeHPx > 330 }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            height: 22
                                            width: hBtnLbl.implicitWidth + 10
                                            radius: 4
                                            color: modelData.match ? hud.palette.accent : hud.palette.buttonBg
                                            Text {
                                                id: hBtnLbl
                                                anchors.centerIn: parent
                                                text: modelData.label
                                                color: modelData.match ? hud.palette.onAccent : hud.palette.textSecondary
                                                font.pixelSize: hud.fs(11)
                                                font.bold: true
                                            }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { view.cancelInteractions(); hud.setDashboardWidgetHeightPx(cardWrap.widgetId, modelData.px); } }
                                        }
                                    }
                                    Rectangle {
                                        height: 22; width: 28; radius: 4; color: hud.palette.buttonBg
                                        Text { anchors.centerIn: parent; text: "↕−"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { view.cancelInteractions(); hud.adjustDashboardWidgetHeight(cardWrap.widgetId, -25); } }
                                    }
                                    Rectangle {
                                        height: 22; width: 28; radius: 4; color: hud.palette.buttonBg
                                        Text { anchors.centerIn: parent; text: "↕+"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { view.cancelInteractions(); hud.adjustDashboardWidgetHeight(cardWrap.widgetId, 25); } }
                                    }

                                    // Reorder ← / → / ↑ / ↓
                                    Rectangle {
                                        height: 22; width: 22; radius: 4; color: hud.palette.buttonBg
                                        opacity: cardWrap.index > 0 ? 1.0 : 0.35
                                        Text { anchors.centerIn: parent; text: "←"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(12) }
                                        MouseArea { anchors.fill: parent; enabled: cardWrap.index > 0; cursorShape: Qt.PointingHandCursor; onClicked: { view.cancelInteractions(); hud.moveDashboardWidget(cardWrap.widgetId, -1); } }
                                    }
                                    Rectangle {
                                        height: 22; width: 22; radius: 4; color: hud.palette.buttonBg
                                        opacity: cardWrap.index < view.visibleWidgets.length - 1 ? 1.0 : 0.35
                                        Text { anchors.centerIn: parent; text: "→"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(12) }
                                        MouseArea { anchors.fill: parent; enabled: cardWrap.index < view.visibleWidgets.length - 1; cursorShape: Qt.PointingHandCursor; onClicked: { view.cancelInteractions(); hud.moveDashboardWidget(cardWrap.widgetId, 1); } }
                                    }
                                    Rectangle {
                                        height: 22; width: 22; radius: 4; color: hud.palette.buttonBg
                                        opacity: cardWrap.index > 0 ? 1.0 : 0.35
                                        Text { anchors.centerIn: parent; text: "↑"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(12) }
                                        MouseArea { anchors.fill: parent; enabled: cardWrap.index > 0; cursorShape: Qt.PointingHandCursor; onClicked: { view.cancelInteractions(); view.moveVertical(cardWrap.widgetId, -1); } }
                                    }
                                    Rectangle {
                                        height: 22; width: 22; radius: 4; color: hud.palette.buttonBg
                                        opacity: cardWrap.index < view.visibleWidgets.length - 1 ? 1.0 : 0.35
                                        Text { anchors.centerIn: parent; text: "↓"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(12) }
                                        MouseArea { anchors.fill: parent; enabled: cardWrap.index < view.visibleWidgets.length - 1; cursorShape: Qt.PointingHandCursor; onClicked: { view.cancelInteractions(); view.moveVertical(cardWrap.widgetId, 1); } }
                                    }

                                    // Hide button
                                    Rectangle {
                                        height: 22; width: 22; radius: 4; color: Qt.rgba(0.9, 0.25, 0.25, 0.22)
                                        Text { anchors.centerIn: parent; text: "×"; color: "#F87171"; font.pixelSize: hud.fs(13); font.bold: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { view.cancelInteractions(); hud.setDashboardWidgetVisible(cardWrap.widgetId, false); } }
                                    }
                                }
                            }

                            // Card container (Layered Glass + Visual Hierarchy + Session Ambient Glow)
                            Rectangle {
                                id: cardBody
                                readonly property bool isPrimaryCard: cardWrap.widgetId === "focus" || cardWrap.widgetId === "countdown"
                                readonly property bool isLightTheme: Boolean(hud.palette.isLight)
                                Layout.fillWidth: true
                                Layout.preferredHeight: cardWrap.activeHPx
                                radius: 12
                                color: cardBody.isLightTheme
                                    ? (cardBody.isPrimaryCard ? Qt.rgba(1, 1, 1, 0.84) : hud.palette.subCardBg)
                                    : Theme.rgba("#FFFFFF", cardBody.isPrimaryCard ? 0.068 : 0.042)
                                border.width: cardWrap.isDropTarget || cardWrap.isResizing ? 2 : 1
                                border.color: cardWrap.isDropTarget || cardWrap.isResizing
                                    ? hud.palette.accent
                                    : (view.editing
                                        ? Theme.rgba(hud.palette.accent, 0.42)
                                        : (cardHover.hovered
                                            ? (cardBody.isPrimaryCard
                                                ? Theme.rgba(hud.palette.accent, 0.45)
                                                : (cardBody.isLightTheme ? Theme.rgba(hud.palette.accent, 0.30) : Theme.rgba("#FFFFFF", 0.20)))
                                            : (cardBody.isPrimaryCard
                                                ? Theme.rgba(hud.palette.accent, cardBody.isLightTheme ? 0.28 : 0.24)
                                                : (cardBody.isLightTheme ? hud.palette.cardBorder : Theme.rgba("#FFFFFF", 0.09)))))
                                clip: true

                                HoverHandler { id: cardHover }

                                // Subtle radial ambient glow behind primary focus & countdown widgets
                                Canvas {
                                    id: cardAmbientGlow
                                    visible: cardBody.isPrimaryCard
                                    anchors.fill: parent
                                    readonly property string glowHex: cardWrap.widgetId === "focus"
                                        ? (hud.wbActive === "break"
                                            ? "#F59E0B"
                                            : (hud.wbActive === "work" ? String(hud.palette.accent || "#00E599") : "#6366F1"))
                                        : String(hud.palette.accent || "#00E599")
                                    readonly property real glowAlpha: cardBody.isLightTheme
                                        ? (cardWrap.widgetId === "focus" && hud.wbActive === "idle" ? 0.06 : 0.10)
                                        : (cardWrap.widgetId === "focus" && hud.wbActive === "idle" ? 0.11 : 0.17)
                                    onGlowHexChanged: requestPaint()
                                    onGlowAlphaChanged: requestPaint()
                                    onWidthChanged: requestPaint()
                                    onHeightChanged: requestPaint()
                                    Component.onCompleted: if (visible) requestPaint()
                                    onPaint: {
                                        if (!visible) return;
                                        var ctx = getContext("2d");
                                        if (!ctx || width <= 0 || height <= 0) return;
                                        ctx.clearRect(0, 0, width, height);
                                        var c = Theme.hexToRgb(glowHex);
                                        var r = Math.max(96, Math.min(width, height) * 0.68);
                                        var g = ctx.createRadialGradient(width * 0.5, height * 0.44, 4, width * 0.5, height * 0.44, r);
                                        g.addColorStop(0.0, "rgba(" + c.r + "," + c.g + "," + c.b + "," + glowAlpha + ")");
                                        g.addColorStop(0.58, "rgba(" + c.r + "," + c.g + "," + c.b + "," + (glowAlpha * 0.25) + ")");
                                        g.addColorStop(1.0, "rgba(" + c.r + "," + c.g + "," + c.b + ",0)");
                                        ctx.fillStyle = g;
                                        ctx.fillRect(0, 0, width, height);
                                    }
                                }

                                // Delicate 1px inner top-edge glass light reflection
                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    height: 1
                                    color: cardBody.isLightTheme
                                        ? Qt.rgba(1, 1, 1, 0.85)
                                        : Theme.rgba("#FFFFFF", cardBody.isPrimaryCard ? 0.18 : 0.10)
                                    z: 2
                                }

                                // Subtle inner bottom edge for layered glass depth
                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    height: 1
                                    color: cardBody.isLightTheme
                                        ? Qt.rgba(0, 0, 0, 0.06)
                                        : Qt.rgba(0, 0, 0, 0.28)
                                    z: 2
                                }

                                Loader {
                                    anchors.fill: parent
                                    readonly property var miniComp: view.componentForId(cardWrap.widgetId)
                                    active: miniComp !== null
                                    visible: active
                                    sourceComponent: miniComp
                                }

                                DashboardWidgetContent {
                                    anchors.fill: parent
                                    hud: view.hud
                                    visible: view.componentForId(cardWrap.widgetId) === null
                                    widgetId: view.componentForId(cardWrap.widgetId) === null ? cardWrap.widgetId : ""
                                }

                                // Live resize HUD badge (ONLY visible while actively resizing in Customize mode)
                                Rectangle {
                                    visible: cardWrap.isResizing
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: parent.top
                                    anchors.topMargin: 8
                                    height: 26
                                    width: hudBadgeTxt.implicitWidth + 18
                                    radius: 7
                                    color: hud.palette.accent
                                    z: 40
                                    Text {
                                        id: hudBadgeTxt
                                        anchors.centerIn: parent
                                        text: Math.round(view.resizePct) + "% · " + view.resizePx + "px"
                                        color: hud.palette.onAccent
                                        font.pixelSize: hud.fs(12)
                                        font.bold: true
                                        font.family: "monospace"
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: view.cancelInteractions()
                                    }
                                }

                                // Right-edge drag-to-resize width handle
                                Rectangle {
                                    visible: view.editing
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 24
                                    width: 7
                                    color: resizeRightArea.pressed || resizeRightArea.containsMouse ? Theme.rgba(hud.palette.accent, 0.35) : "transparent"
                                    z: 34

                                    MouseArea {
                                        id: resizeRightArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        preventStealing: true
                                        cursorShape: Qt.SizeHorCursor
                                        onPressed: function(mouse) {
                                            var pt = resizeRightArea.mapToItem(view, mouse.x, mouse.y);
                                            view.startResize(cardWrap.widgetId, "e", pt.x, pt.y, cardWrap.width, cardBody.height, cardWrap.modelData.wPct, cardWrap.modelData.hPx);
                                        }
                                        onPositionChanged: function(mouse) {
                                            if (view.resizingId !== cardWrap.widgetId) return;
                                            if (!(mouse.buttons & Qt.LeftButton)) { view.finishResize(); return; }
                                            var pt = resizeRightArea.mapToItem(view, mouse.x, mouse.y);
                                            view.updateResize(pt.x, pt.y);
                                        }
                                        onReleased: view.finishResize()
                                        onCanceled: view.cancelInteractions()
                                    }
                                }

                                // Bottom-edge drag-to-resize height handle
                                Rectangle {
                                    visible: view.editing
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.rightMargin: 24
                                    anchors.bottom: parent.bottom
                                    height: 7
                                    color: resizeBottomArea.pressed || resizeBottomArea.containsMouse ? Theme.rgba(hud.palette.accent, 0.35) : "transparent"
                                    z: 34

                                    MouseArea {
                                        id: resizeBottomArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        preventStealing: true
                                        cursorShape: Qt.SizeVerCursor
                                        onPressed: function(mouse) {
                                            var pt = resizeBottomArea.mapToItem(view, mouse.x, mouse.y);
                                            view.startResize(cardWrap.widgetId, "s", pt.x, pt.y, cardWrap.width, cardBody.height, cardWrap.modelData.wPct, cardWrap.modelData.hPx);
                                        }
                                        onPositionChanged: function(mouse) {
                                            if (view.resizingId !== cardWrap.widgetId) return;
                                            if (!(mouse.buttons & Qt.LeftButton)) { view.finishResize(); return; }
                                            var pt = resizeBottomArea.mapToItem(view, mouse.x, mouse.y);
                                            view.updateResize(pt.x, pt.y);
                                        }
                                        onReleased: view.finishResize()
                                        onCanceled: view.cancelInteractions()
                                    }
                                }

                                // Bottom-right diagonal corner drag-to-resize handle
                                Rectangle {
                                    visible: view.editing
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    width: 24
                                    height: 24
                                    radius: 6
                                    color: Theme.rgba(hud.palette.accent, resizeCornerArea.pressed ? 0.50 : 0.24)
                                    border.width: 1
                                    border.color: hud.palette.accent
                                    z: 35

                                    Text {
                                        anchors.centerIn: parent
                                        text: "◢"
                                        color: hud.palette.accent
                                        font.pixelSize: 13
                                    }

                                    MouseArea {
                                        id: resizeCornerArea
                                        anchors.fill: parent
                                        preventStealing: true
                                        cursorShape: Qt.SizeFDiagCursor
                                        onPressed: function(mouse) {
                                            var pt = resizeCornerArea.mapToItem(view, mouse.x, mouse.y);
                                            view.startResize(cardWrap.widgetId, "se", pt.x, pt.y, cardWrap.width, cardBody.height, cardWrap.modelData.wPct, cardWrap.modelData.hPx);
                                        }
                                        onPositionChanged: function(mouse) {
                                            if (view.resizingId !== cardWrap.widgetId) return;
                                            if (!(mouse.buttons & Qt.LeftButton)) { view.finishResize(); return; }
                                            var pt = resizeCornerArea.mapToItem(view, mouse.x, mouse.y);
                                            view.updateResize(pt.x, pt.y);
                                        }
                                        onReleased: view.finishResize()
                                        onCanceled: view.cancelInteractions()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // 1. CLOCK
    Component {
        id: compClock
        Item {
            id: clockCardRoot
            anchors.fill: parent
            readonly property bool useFlip: Plasmoid.configuration.digitStyle !== "plain"
            readonly property int digitSz: Math.max(32, Math.min(64, Math.round(Math.min(width / 8.8, height / 2.5))))
            ColumnLayout {
                anchors.centerIn: parent
                spacing: 8
                FlipTimeRow {
                    Layout.alignment: Qt.AlignHCenter
                    hud: view.hud
                    parts: [hud.clockHours, hud.clockMinutes, hud.clockSeconds]
                    highlightIndex: 2
                    useFlip: clockCardRoot.useFlip
                    targetCardSize: clockCardRoot.digitSz
                    availableWidth: Math.max(160, clockCardRoot.width - 32)
                    showColons: true
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: hud.clockWeekday + " · " + hud.clockDateStr + " · " + hud.clockTimeZone
                    color: hud.palette.textMuted
                    font.pixelSize: hud.fs(12)
                    font.bold: true
                }
            }
        }
    }

    // 2. COUNTDOWN
    Component {
        id: compCountdown
        Item {
            id: cdCardRoot
            anchors.fill: parent
            readonly property bool useFlip: Plasmoid.configuration.digitStyle !== "plain"
            readonly property bool showMs: Boolean(Plasmoid.configuration.showMilliseconds)
            readonly property var cdParts: {
                var arr = [hud.countdown.days, hud.countdown.hours, hud.countdown.minutes, hud.countdown.seconds];
                if (showMs) arr.push(hud.countdown.centis);
                return arr;
            }
            readonly property var cdLabels: {
                var arr = [hud.tr("DAYS"), hud.tr("HOURS"), hud.tr("MINUTES"), hud.tr("SECONDS")];
                if (showMs) arr.push(hud.uiLang === "en" ? "MS" : "SAL");
                return arr;
            }
            ColumnLayout {
                anchors.centerIn: parent
                width: Math.max(120, parent.width - 32)
                spacing: 8

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: (Plasmoid.configuration.customTitle || "YKS").toUpperCase()
                    color: hud.palette.textMuted
                    font.pixelSize: hud.fs(12)
                    font.bold: true
                    font.letterSpacing: 1.6
                }

                FlipTimeRow {
                    Layout.alignment: Qt.AlignHCenter
                    hud: view.hud
                    parts: cdCardRoot.cdParts
                    labels: cdCardRoot.cdLabels
                    highlightIndex: cdCardRoot.cdParts.length - 1
                    fastFromIndex: cdCardRoot.showMs ? 4 : -1
                    useFlip: cdCardRoot.useFlip
                    showColons: false
                    targetCardSize: Math.max(24, Math.min(56, Math.round(cdCardRoot.height / 3.4)))
                    availableWidth: Math.max(160, cdCardRoot.width - 32)
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 8; radius: 4; color: hud.palette.isLight ? hud.palette.rowAlt : Theme.rgba("#FFFFFF", 0.08)
                    Rectangle { height: parent.height; width: Math.max(4, parent.width * hud.countdown.ratio); radius: 4; color: hud.palette.accent }
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: hud.countdown.percent
                    color: hud.palette.accent
                    font.pixelSize: hud.fs(12)
                    font.bold: true
                    font.family: "monospace"
                }
            }
        }
    }



    // 4. FOCUS / POMODORO mini card
    Component {
        id: compFocus
        ColumnLayout {
            id: focusCardRoot
            anchors.fill: parent
            anchors.margins: 16
            spacing: 8
            readonly property bool useFlip: Plasmoid.configuration.digitStyle !== "plain"
            readonly property string rawTime: Plasmoid.configuration.pomodoroEnabled
                ? hud.wbPhaseRemaining
                : Format.formatHms(hud.wbActive === "break" ? hud.wbBreakMs : hud.wbWorkMs)
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text { text: (hud.tr("FOCUS") + " · " + (Plasmoid.configuration.activeSubject || "-")).toUpperCase(); color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true; font.letterSpacing: 1.2; Layout.fillWidth: true; elide: Text.ElideRight }
                Rectangle {
                    height: 24; width: pModeTxt.implicitWidth + 16; radius: 8
                    color: Theme.rgba(hud.palette.accent, 0.14)
                    border.width: 1
                    border.color: Theme.rgba(hud.palette.accent, 0.32)
                    Text {
                        id: pModeTxt; anchors.centerIn: parent
                        text: Plasmoid.configuration.pomodoroEnabled ? "POMO" : hud.tr("FREE")
                        color: hud.palette.accent; font.pixelSize: hud.fs(11); font.bold: true
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.setPomodoroMode(!Plasmoid.configuration.pomodoroEnabled) }
                }
            }

            FlipTimeRow {
                visible: focusCardRoot.useFlip
                Layout.alignment: Qt.AlignHCenter
                hud: view.hud
                parts: String(focusCardRoot.rawTime || "00:00").split(":")
                highlightIndex: String(focusCardRoot.rawTime || "00:00").split(":").length - 1
                accentAll: hud.wbActive === "work"
                useFlip: true
                targetCardSize: Math.max(28, Math.min(56, Math.round(focusCardRoot.height / 4.5)))
                availableWidth: Math.max(150, focusCardRoot.width - 32)
                showColons: true
            }

            Text {
                visible: !focusCardRoot.useFlip
                Layout.alignment: Qt.AlignHCenter
                text: focusCardRoot.rawTime
                color: hud.wbActive === "break" ? "#F59E0B" : (hud.wbActive === "work" ? hud.palette.accent : hud.palette.textPrimary)
                font.pixelSize: hud.fs(48)
                font.bold: true
                font.family: "monospace"
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: hud.wbActive === "idle" ? hud.tr("READY") : (hud.wbActive === "work" ? hud.tr("WORK") : hud.tr("BREAK"))
                color: hud.wbActive === "break" ? "#F59E0B" : (hud.wbActive === "work" ? hud.palette.accent : hud.palette.textMuted)
                font.pixelSize: hud.fs(12)
                font.bold: true
                font.letterSpacing: 1.4
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Rectangle {
                    Layout.fillWidth: true; height: 32; radius: 8
                    color: hud.wbActive === "work" ? hud.palette.dangerBg : hud.palette.accent
                    Text {
                        anchors.centerIn: parent
                        text: hud.wbActive === "idle" ? hud.tr("START WORK") : (hud.wbActive === "work" ? hud.tr("TAKE BREAK") : hud.tr("BACK TO WORK"))
                        color: hud.wbActive === "work" ? hud.palette.onDanger : hud.palette.onAccent
                        font.pixelSize: hud.fs(12); font.bold: true
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.toggleFocus() }
                }
                Rectangle {
                    width: 80; height: 32; radius: 8
                    color: hud.palette.isLight ? hud.palette.buttonBg : Theme.rgba("#FFFFFF", 0.06)
                    border.width: 1
                    border.color: hud.palette.isLight ? hud.palette.cardBorder : Theme.rgba("#FFFFFF", 0.12)
                    opacity: hud.wbActive === "idle" ? 0.45 : 1.0
                    Text { anchors.centerIn: parent; text: hud.tr("PAUSE"); color: hud.palette.textPrimary; font.pixelSize: hud.fs(12); font.bold: true }
                    MouseArea { anchors.fill: parent; enabled: hud.wbActive !== "idle"; cursorShape: Qt.PointingHandCursor; onClicked: hud.pauseFocus() }
                }
            }
            Item { Layout.fillHeight: true }
        }
    }

    // 5. CALENDAR mini card
    Component {
        id: compCalendar
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 4
            readonly property date nowDt: new Date()
            readonly property int cYear: nowDt.getFullYear()
            readonly property int cMonth: nowDt.getMonth()
            readonly property var miniCells: {
                var cells = [];
                var first = new Date(cYear, cMonth, 1);
                var startCol = (first.getDay() + 6) % 7;
                var dim = new Date(cYear, cMonth + 1, 0).getDate();
                var totalCells = Math.ceil((startCol + dim) / 7) * 7;
                for (var i = 0; i < totalCells; i++) {
                    var dayNum = i - startCol + 1;
                    var valid = dayNum >= 1 && dayNum <= dim;
                    var hol = valid ? Holidays.forDate(cYear, cMonth + 1, dayNum, hud.uiLang, true, true) : { official: [], special: [] };
                    cells.push({ d: valid ? dayNum : 0, isToday: valid && dayNum === nowDt.getDate(), off: hol.official.length > 0, sp: hol.special.length > 0 });
                }
                return cells;
            }
            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: Format.monthFull(hud.uiLang, cMonth).toUpperCase() + " " + cYear
                    color: hud.palette.accent; font.pixelSize: hud.fs(12); font.bold: true; font.letterSpacing: 1
                    Layout.fillWidth: true
                }
                Text {
                    text: "↗"; color: hud.palette.textMuted; font.pixelSize: hud.fs(13); font.bold: true
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.openTab(4) }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 2
                Repeater {
                    model: Format.weekdayShortMon(hud.uiLang)
                    delegate: Text {
                        required property string modelData
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.minimumWidth: 0
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        color: hud.palette.textMuted
                        font.pixelSize: hud.fs(11)
                        font.bold: true
                    }
                }
            }
            GridLayout {
                Layout.fillWidth: true; Layout.fillHeight: true
                columns: 7; rowSpacing: 2; columnSpacing: 2
                Repeater {
                    model: miniCells
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: 1
                        Layout.minimumWidth: 0
                        Layout.minimumHeight: 0
                        radius: 4
                        color: modelData.isToday ? Theme.rgba(hud.palette.accent, 0.25) : (modelData.d > 0 ? hud.palette.rowAlt : "transparent")
                        border.width: modelData.isToday ? 1 : 0; border.color: hud.palette.accent
                        Text {
                            anchors.centerIn: parent
                            text: modelData.d > 0 ? String(modelData.d) : ""
                            color: modelData.off ? "#F87171" : (modelData.isToday ? hud.palette.accent : hud.palette.textPrimary)
                            font.pixelSize: hud.fs(11); font.bold: modelData.isToday || modelData.off
                        }
                    }
                }
            }
        }
    }

    // 6. NOTES interactive mini card (add note inline, pin, delete, click to open in Notes tab!)
    Component {
        id: compNotes
        ColumnLayout {
            id: notesCard
            anchors.fill: parent
            anchors.margins: 12
            spacing: 6
            property bool adding: false

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    text: hud.tr("NOTES") + " (" + view.activeNotes.length + ")"
                    color: hud.palette.textMuted
                    font.pixelSize: hud.fs(12)
                    font.bold: true
                    font.letterSpacing: 1
                    Layout.fillWidth: true
                }
                Rectangle {
                    height: 24
                    width: addNoteTxt.implicitWidth + 14
                    radius: 6
                    color: notesCard.adding ? hud.palette.buttonBg : Theme.rgba(hud.palette.accent, 0.16)
                    border.width: 1
                    border.color: hud.palette.accent
                    Text {
                        id: addNoteTxt
                        anchors.centerIn: parent
                        text: notesCard.adding
                            ? (hud.uiLang === "en" ? "Cancel" : "Vazgeç")
                            : (hud.uiLang === "en" ? "+ Note" : "+ Not")
                        color: hud.palette.accent
                        font.pixelSize: hud.fs(11)
                        font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            notesCard.adding = !notesCard.adding;
                            if (notesCard.adding) miniNoteTitle.forceActiveFocus();
                        }
                    }
                }
                Rectangle {
                    width: 24; height: 24; radius: 6
                    color: hud.palette.buttonBg
                    border.width: 1; border.color: hud.palette.cardBorder
                    Text { anchors.centerIn: parent; text: "↗"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(12); font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.openTab(5) }
                }
            }

            // Inline quick-add note form
            ColumnLayout {
                visible: notesCard.adding
                Layout.fillWidth: true
                spacing: 4

                QQC2.TextField {
                    id: miniNoteTitle
                    Layout.fillWidth: true
                    placeholderText: hud.uiLang === "en" ? "Note title" : "Not başlığı"
                    color: hud.palette.textPrimary
                    font.pixelSize: hud.fs(12)
                    background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.accent }
                    onAccepted: {
                        if (hud.addNote(miniNoteTitle.text, miniNoteBody.text)) {
                            miniNoteTitle.text = "";
                            miniNoteBody.text = "";
                            notesCard.adding = false;
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    QQC2.TextField {
                        id: miniNoteBody
                        Layout.fillWidth: true
                        placeholderText: hud.uiLang === "en" ? "Write a quick note..." : "Kısa not yazın..."
                        color: hud.palette.textPrimary
                        font.pixelSize: hud.fs(12)
                        background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                        onAccepted: {
                            if (hud.addNote(miniNoteTitle.text, miniNoteBody.text)) {
                                miniNoteTitle.text = "";
                                miniNoteBody.text = "";
                                notesCard.adding = false;
                            }
                        }
                    }
                    Rectangle {
                        width: 56; height: 28; radius: 6; color: hud.palette.accent
                        Text { anchors.centerIn: parent; text: hud.tr("ADD"); color: hud.palette.onAccent; font.pixelSize: hud.fs(11); font.bold: true }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (hud.addNote(miniNoteTitle.text, miniNoteBody.text)) {
                                    miniNoteTitle.text = "";
                                    miniNoteBody.text = "";
                                    notesCard.adding = false;
                                }
                            }
                        }
                    }
                }
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                model: view.activeNotes
                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width
                    height: 44
                    radius: 7
                    color: noteRowHover.containsMouse ? Theme.rgba(hud.palette.accent, 0.14) : hud.palette.rowAlt
                    border.width: noteRowHover.containsMouse ? 1 : 0
                    border.color: Theme.rgba(hud.palette.accent, 0.45)

                    MouseArea {
                        id: noteRowHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hud.openNoteInTab(modelData.id)
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 6
                        spacing: 6

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            Text {
                                text: (modelData.pinned ? "📌 " : "") + (modelData.title || hud.tr("TITLE"))
                                color: hud.palette.textPrimary
                                font.pixelSize: hud.fs(12)
                                font.bold: true
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Text {
                                text: String(modelData.body || "").replace(/\n/g, " ")
                                color: hud.palette.textMuted
                                font.pixelSize: hud.fs(11)
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        Text {
                            text: "📌"
                            opacity: modelData.pinned ? 1.0 : 0.45
                            font.pixelSize: hud.fs(12)
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: hud.updateNoteField(modelData.id, "pinned", !modelData.pinned)
                            }
                        }

                        Text {
                            text: "×"
                            color: hud.palette.dangerBg
                            font.pixelSize: hud.fs(15)
                            font.bold: true
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: hud.deleteNoteById(modelData.id)
                            }
                        }
                    }
                }
            }

            Text {
                visible: view.activeNotes.length === 0 && !notesCard.adding
                text: hud.uiLang === "en" ? "No notes yet — click '+ Note' above." : "Henüz not yok — yukarıdan '+ Not' düğmesine bas."
                color: hud.palette.textMuted
                font.pixelSize: hud.fs(12)
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
        }
    }

    // 7. STOPWATCH mini card
    Component {
        id: compStopwatch
        ColumnLayout {
            id: swCardRoot
            anchors.fill: parent
            anchors.margins: 12
            spacing: 6
            readonly property bool useFlip: Plasmoid.configuration.digitStyle !== "plain"
            readonly property var swParts: String(hud.swDisplay || "00:00.00").split(".")[0].split(":")
            readonly property string swCentis: {
                var arr = String(hud.swDisplay || "00:00.00").split(".");
                return arr.length > 1 ? arr[1] : "00";
            }
            Text { text: hud.tr("STOPWATCH"); color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true; font.letterSpacing: 1 }
            RowLayout {
                visible: swCardRoot.useFlip
                Layout.alignment: Qt.AlignHCenter
                spacing: 4
                FlipTimeRow {
                    id: swMiniFlip
                    hud: view.hud
                    parts: swCardRoot.swParts
                    highlightIndex: swCardRoot.swParts.length - 1
                    accentAll: hud.swRunning
                    useFlip: true
                    targetCardSize: Math.max(26, Math.min(46, Math.round(swCardRoot.height / 5.0)))
                    availableWidth: Math.max(120, swCardRoot.width - 78)
                    showColons: true
                }
                Text {
                    text: "."
                    color: hud.palette.accent
                    font.pixelSize: Math.max(14, Math.round(swMiniFlip.effectiveSize * 0.48))
                    font.bold: true
                    Layout.alignment: Qt.AlignBottom
                }
                FlipDigit {
                    digit: swCardRoot.swCentis[0] || "0"
                    cardSize: Math.max(20, Math.round(swMiniFlip.effectiveSize * 0.65))
                    cardBg: hud.palette.flipBg
                    textColor: hud.palette.accent
                    accentBorder: Theme.rgba(hud.palette.accent, 0.45)
                    fastMode: true
                }
                FlipDigit {
                    digit: swCardRoot.swCentis[1] || "0"
                    cardSize: Math.max(20, Math.round(swMiniFlip.effectiveSize * 0.65))
                    cardBg: hud.palette.flipBg
                    textColor: hud.palette.accent
                    accentBorder: Theme.rgba(hud.palette.accent, 0.45)
                    fastMode: true
                }
            }
            Text {
                visible: !swCardRoot.useFlip
                Layout.alignment: Qt.AlignHCenter
                text: hud.swDisplay
                color: hud.swRunning ? hud.palette.accent : hud.palette.textPrimary
                font.pixelSize: hud.fs(34); font.bold: true; font.family: "monospace"
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                Rectangle {
                    Layout.fillWidth: true; height: 32; radius: 7; color: hud.swRunning ? hud.palette.dangerBg : hud.palette.accent
                    Text { anchors.centerIn: parent; text: hud.swRunning ? hud.tr("PAUSE") : hud.tr("START"); color: hud.swRunning ? hud.palette.onDanger : hud.palette.onAccent; font.pixelSize: hud.fs(12); font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.swRunning ? hud.pauseStopwatch() : hud.startStopwatch() }
                }
                Rectangle {
                    width: 62; height: 32; radius: 7; color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                    opacity: hud.swRunning ? 1.0 : 0.45
                    Text { anchors.centerIn: parent; text: hud.tr("LAP"); color: hud.palette.textPrimary; font.pixelSize: hud.fs(12); font.bold: true }
                    MouseArea { anchors.fill: parent; enabled: hud.swRunning; cursorShape: Qt.PointingHandCursor; onClicked: hud.lapStopwatch() }
                }
                Rectangle {
                    width: 44; height: 32; radius: 7; color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                    Text { anchors.centerIn: parent; text: "↺"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(14); font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.resetStopwatch() }
                }
            }
            Repeater {
                model: hud.swLaps.slice(0, 2)
                delegate: RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    Text { text: "#" + modelData.lap; color: hud.palette.textMuted; font.pixelSize: hud.fs(12); Layout.fillWidth: true }
                    Text { text: modelData.total; color: hud.palette.textPrimary; font.pixelSize: hud.fs(12); font.family: "monospace" }
                }
            }
            Item { Layout.fillHeight: true }
        }
    }

    // 8. PROGRESS mini card
    Component {
        id: compProgress
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 6
            RowLayout {
                Layout.fillWidth: true
                Text { text: hud.tr("LAST 7 DAYS"); color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true; Layout.fillWidth: true }
                Text { text: Format.formatDurationShort(view.weekBars.total, hud.uiLang); color: hud.palette.accent; font.pixelSize: hud.fs(13); font.bold: true }
            }
            RowLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 5
                Repeater {
                    model: view.weekBars.items
                    delegate: ColumnLayout {
                        required property var modelData
                        Layout.fillWidth: true; Layout.fillHeight: true; spacing: 3
                        Item {
                            Layout.fillWidth: true; Layout.fillHeight: true
                            Rectangle {
                                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                height: Math.max(4, parent.height * (modelData.sec / Math.max(1, view.weekBars.maxSec)))
                                radius: 4
                                color: modelData.isToday ? hud.palette.accent : Theme.rgba(hud.palette.accent, 0.42)
                            }
                        }
                        Text { Layout.alignment: Qt.AlignHCenter; text: modelData.label; color: modelData.isToday ? hud.palette.accent : hud.palette.textMuted; font.pixelSize: hud.fs(11); font.bold: modelData.isToday }
                    }
                }
            }
        }
    }
}
