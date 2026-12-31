import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import "../code/Theme.js" as Theme

Item {
    id: clipRoot
    required property var hud

    property string searchQuery: ""

    readonly property var mergedItems: {
        var pins = (hud.clipboardPins && typeof hud.clipboardPins.length === "number") ? hud.clipboardPins : [];
        var hist = (hud.clipboardHistory && typeof hud.clipboardHistory.length === "number") ? hud.clipboardHistory : [];
        var q = String(searchQuery || "").trim().toLowerCase();
        var seen = {};
        var out = [];
        var i, txt;
        for (i = 0; i < pins.length; i++) {
            txt = String(pins[i] || "");
            if (!txt || seen[txt]) continue;
            seen[txt] = true;
            if (!q || txt.toLowerCase().indexOf(q) >= 0) {
                out.push({ text: txt, pinned: true });
            }
        }
        for (i = 0; i < hist.length; i++) {
            txt = String(hist[i] || "");
            if (!txt || seen[txt]) continue;
            seen[txt] = true;
            if (!q || txt.toLowerCase().indexOf(q) >= 0) {
                out.push({ text: txt, pinned: false });
            }
        }
        return out;
    }

    onVisibleChanged: {
        if (visible) hud.refreshClipboard();
    }
    Component.onCompleted: {
        if (visible) hud.refreshClipboard();
    }

    Timer {
        interval: 4000
        running: clipRoot.visible
        repeat: true
        onTriggered: hud.refreshClipboard()
    }

    function sendToNote(txt) {
        var clean = String(txt || "").trim();
        if (!clean) return;
        var notes = (hud.notesList && typeof hud.notesList.length === "number") ? hud.notesList : [];
        var target = null;
        for (var i = 0; i < notes.length; i++) {
            if (String(notes[i].id) === String(hud.activeNoteId)) {
                target = notes[i];
                break;
            }
        }
        if (target) {
            var curBody = String(target.body || "");
            var sep = curBody.length > 0 && curBody[curBody.length - 1] !== "\n" ? "\n" : "";
            hud.updateNoteField(target.id, "body", curBody + sep + clean);
        } else {
            hud.addNote(hud.uiLang === "en" ? "Clipboard Snippet" : "Pano Notu", clean);
        }
        hud.showToast(hud.uiLang === "en" ? "Inserted into note" : "Nota eklendi");
        hud.openTab(5);
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: hud.tr("CLIPBOARD")
                color: hud.palette.textMuted
                font.pixelSize: hud.fs(12)
                font.bold: true
                font.letterSpacing: 1
                Layout.fillWidth: true
                elide: Text.ElideRight
            }

            Rectangle {
                visible: hud.clipboardPins && hud.clipboardPins.length > 0
                height: 22
                width: pinCntLbl.implicitWidth + 12
                radius: 6
                color: Theme.rgba(hud.palette.accent, 0.16)
                Text {
                    id: pinCntLbl
                    anchors.centerIn: parent
                    text: "📌 " + hud.clipboardPins.length
                    color: hud.palette.accent
                    font.pixelSize: hud.fs(10)
                    font.bold: true
                }
            }

            Rectangle {
                width: 26
                height: 26
                radius: 6
                color: hud.palette.buttonBg
                border.width: 1
                border.color: hud.palette.cardBorder
                Text {
                    anchors.centerIn: parent
                    text: "↻"
                    color: hud.palette.accent
                    font.pixelSize: hud.fs(14)
                    font.bold: true
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: hud.refreshClipboard()
                }
            }
        }

        QQC2.TextField {
            id: clipSearchField
            Layout.fillWidth: true
            implicitHeight: 30
            placeholderText: hud.uiLang === "en" ? "Search clipboard..." : "Panoda ara..."
            text: clipRoot.searchQuery
            color: hud.palette.textPrimary
            font.pixelSize: hud.fs(12)
            onTextChanged: clipRoot.searchQuery = text
            background: Rectangle {
                radius: 7
                color: hud.palette.rowAlt
                border.width: 1
                border.color: clipSearchField.activeFocus ? hud.palette.accent : hud.palette.cardBorder
            }
        }

        Item {
            visible: clipRoot.mergedItems.length === 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            Text {
                anchors.centerIn: parent
                width: parent.width - 16
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: hud.uiLang === "en"
                    ? "Clipboard history empty. Copy something or click ↻."
                    : "Kopyalama geçmişi boş. Bir metin kopyalayın veya ↻ ile yenileyin."
                color: hud.palette.textMuted
                font.pixelSize: hud.fs(12)
            }
        }

        QQC2.ScrollView {
            visible: clipRoot.mergedItems.length > 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: availableWidth
            QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

            ColumnLayout {
                width: parent.width
                spacing: 6

                Repeater {
                    model: clipRoot.mergedItems
                    delegate: Rectangle {
                        required property var modelData
                        readonly property string clipTxt: String(modelData.text || "")
                        readonly property bool isPinned: Boolean(modelData.pinned)
                        Layout.fillWidth: true
                        implicitHeight: Math.max(40, clipRow.implicitHeight + 12)
                        radius: 8
                        color: isPinned ? Theme.rgba(hud.palette.accent, 0.12) : hud.palette.rowAlt
                        border.width: 1
                        border.color: isPinned ? Theme.rgba(hud.palette.accent, 0.45) : hud.palette.cardBorder

                        RowLayout {
                            id: clipRow
                            anchors.fill: parent
                            anchors.margins: 6
                            spacing: 6

                            Rectangle {
                                width: 24
                                height: 24
                                radius: 6
                                color: isPinned ? Theme.rgba(hud.palette.accent, 0.22) : hud.palette.buttonBg
                                Text {
                                    anchors.centerIn: parent
                                    text: isPinned ? "📌" : "☆"
                                    color: isPinned ? hud.palette.accent : hud.palette.textMuted
                                    font.pixelSize: hud.fs(12)
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: hud.togglePinClipboard(clipTxt)
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: clipTxt.replace(/\s+/g, " ").trim()
                                color: hud.palette.textPrimary
                                font.pixelSize: hud.fs(12)
                                maximumLineCount: 2
                                wrapMode: Text.WrapAnywhere
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                height: 24
                                width: copyBtnTxt.implicitWidth + 10
                                radius: 6
                                color: hud.palette.accent
                                Text {
                                    id: copyBtnTxt
                                    anchors.centerIn: parent
                                    text: hud.uiLang === "en" ? "Copy" : "Kopyala"
                                    color: hud.palette.onAccent
                                    font.pixelSize: hud.fs(10)
                                    font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: hud.copyToClipboard(clipTxt)
                                }
                            }

                            Rectangle {
                                height: 24
                                width: noteBtnTxt.implicitWidth + 10
                                radius: 6
                                color: hud.palette.buttonBg
                                border.width: 1
                                border.color: hud.palette.cardBorder
                                Text {
                                    id: noteBtnTxt
                                    anchors.centerIn: parent
                                    text: hud.uiLang === "en" ? "Note" : "Not"
                                    color: hud.palette.textPrimary
                                    font.pixelSize: hud.fs(10)
                                    font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: clipRoot.sendToNote(clipTxt)
                                }
                            }

                            Rectangle {
                                visible: clipTxt.length <= 64
                                height: 24
                                width: calcBtnTxt.implicitWidth + 10
                                radius: 6
                                color: hud.palette.buttonBg
                                border.width: 1
                                border.color: hud.palette.cardBorder
                                Text {
                                    id: calcBtnTxt
                                    anchors.centerIn: parent
                                    text: hud.uiLang === "en" ? "Calc" : "Hesap"
                                    color: hud.palette.accent
                                    font.pixelSize: hud.fs(10)
                                    font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        hud.setCalcExpr(clipTxt, true, false);
                                        hud.openTabById("calculator");
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
