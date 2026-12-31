import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme
import "../code/Format.js" as Format
import "../code/MarkdownUtil.js" as MarkdownUtil

Item {
    id: view
    required property var hud

    property string searchQuery: ""
    property bool showArchived: false
    property bool previewMode: Boolean(Plasmoid.configuration.notesDefaultPreview)
    property bool loadingEditor: false
    property bool templatesOpen: false

    readonly property var notes: hud.notesList || []
    readonly property string selectedId: String(hud.activeNoteId || "")

    readonly property var filteredNotes: {
        var q = String(searchQuery || "").trim().toLowerCase();
        var pinned = [];
        var regular = [];
        for (var i = 0; i < notes.length; i++) {
            var n = notes[i];
            if (!n) continue;
            var isArch = Boolean(n.archived);
            if (isArch !== showArchived) continue;
            if (q) {
                var hay = (String(n.title || "") + " " + String(n.body || "")).toLowerCase();
                if (hay.indexOf(q) === -1) continue;
            }
            if (n.pinned) pinned.push(n);
            else regular.push(n);
        }
        return pinned.concat(regular);
    }

    readonly property var currentNote: {
        for (var i = 0; i < notes.length; i++) {
            if (notes[i] && String(notes[i].id) === selectedId) return notes[i];
        }
        return filteredNotes.length > 0 ? filteredNotes[0] : null;
    }

    readonly property var outLinks: currentNote ? MarkdownUtil.extractWikilinks(currentNote.body) : []
    readonly property var noteImages: currentNote ? MarkdownUtil.extractImages(currentNote.body) : []
    readonly property var backlinks: currentNote ? hud.findNoteBacklinks(currentNote.title) : []

    onCurrentNoteChanged: syncEditor()
    Component.onCompleted: syncEditor()

    function syncEditor() {
        loadingEditor = true;
        if (currentNote) {
            if (titleField.text !== String(currentNote.title || "")) {
                titleField.text = String(currentNote.title || "");
            }
            if (bodyArea.text !== String(currentNote.body || "")) {
                bodyArea.text = String(currentNote.body || "");
            }
        } else {
            titleField.text = "";
            bodyArea.text = "";
        }
        loadingEditor = false;
    }

    function addNote() {
        showArchived = false;
        previewMode = false;
        var id = hud.addNote(hud.uiLang === "en" ? "New Note" : "Yeni Not", "");
        if (id) {
            hud.activeNoteId = id;
            syncEditor();
            titleField.forceActiveFocus();
            titleField.selectAll();
        }
    }

    function insertWikilinkSnippet() {
        if (!currentNote) return;
        previewMode = false;
        var cur = bodyArea.text || "";
        var pos = bodyArea.cursorPosition >= 0 ? bodyArea.cursorPosition : cur.length;
        var tpl = "[[]]";
        var next = cur.slice(0, pos) + tpl + cur.slice(pos);
        bodyArea.text = next;
        updateSelected("body", next);
        bodyArea.forceActiveFocus();
        Qt.callLater(function() { bodyArea.cursorPosition = pos + 2; });
    }

    function updateSelected(field, value) {
        if (!currentNote) return;
        hud.updateNoteField(currentNote.id, field, value);
    }

    function deleteSelected() {
        if (!currentNote) return;
        hud.deleteNoteById(currentNote.id);
    }

    RowLayout {
        anchors.fill: parent
        spacing: 10

        // Left list + search + daily note + templates
        ColumnLayout {
            Layout.fillWidth: false
            Layout.minimumWidth: 235
            Layout.preferredWidth: 285
            Layout.maximumWidth: 360
            Layout.fillHeight: true
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                Rectangle {
                    Layout.fillWidth: true
                    height: 30
                    radius: 7
                    color: hud.palette.accent

                    Text {
                        anchors.centerIn: parent
                        text: "+ " + hud.tr("ADD NOTE")
                        color: hud.palette.onAccent
                        font.pixelSize: hud.fs(12)
                        font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: view.addNote()
                    }
                }

                Rectangle {
                    width: 68
                    height: 30
                    radius: 7
                    color: view.showArchived ? Theme.rgba(hud.palette.accent, 0.18) : hud.palette.buttonBg
                    border.width: 1
                    border.color: view.showArchived ? hud.palette.accent : hud.palette.cardBorder

                    Text {
                        anchors.centerIn: parent
                        text: view.showArchived ? hud.tr("ACTIVE") : hud.tr("ARCHIVE")
                        color: view.showArchived ? hud.palette.accent : hud.palette.textSecondary
                        font.pixelSize: hud.fs(11)
                        font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: view.showArchived = !view.showArchived
                    }
                }
            }

            // Logseq-inspired Daily Note + Templates row
            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                Rectangle {
                    Layout.fillWidth: true
                    height: 26
                    radius: 6
                    color: Theme.rgba(hud.palette.accent, 0.14)
                    border.width: 1
                    border.color: Theme.rgba(hud.palette.accent, 0.35)
                    Text {
                        anchors.centerIn: parent
                        text: hud.uiLang === "en" ? "📅 Daily Note" : "📅 Bugünün Notu"
                        color: hud.palette.accent
                        font.pixelSize: hud.fs(11)
                        font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            view.showArchived = false;
                            hud.openOrCreateDailyNote();
                        }
                    }
                }

                Rectangle {
                    width: tplBtnLbl.implicitWidth + 14
                    height: 26
                    radius: 6
                    color: view.templatesOpen ? Theme.rgba(hud.palette.accent, 0.18) : hud.palette.buttonBg
                    border.width: 1
                    border.color: view.templatesOpen ? hud.palette.accent : hud.palette.cardBorder
                    Text {
                        id: tplBtnLbl
                        anchors.centerIn: parent
                        text: hud.uiLang === "en" ? "📋 Templates" : "📋 Şablon"
                        color: view.templatesOpen ? hud.palette.accent : hud.palette.textSecondary
                        font.pixelSize: hud.fs(11)
                        font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: view.templatesOpen = !view.templatesOpen
                    }
                }
            }

            // Template quick chooser
            Flow {
                visible: view.templatesOpen
                Layout.fillWidth: true
                spacing: 4
                Repeater {
                    model: [
                        { id: "cornell", tr: "Ders Notu",      en: "Study Note" },
                        { id: "mistake", tr: "Yanlış Soru",    en: "Wrong Question" },
                        { id: "exam",    tr: "Deneme Analizi", en: "Exam Analysis" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        height: 24
                        width: tLbl.implicitWidth + 12
                        radius: 5
                        color: hud.palette.subCardBg
                        border.width: 1; border.color: Theme.rgba(hud.palette.accent, 0.35)
                        Text { id: tLbl; anchors.centerIn: parent; text: "+ " + (hud.uiLang === "en" ? modelData.en : modelData.tr); color: hud.palette.accent; font.pixelSize: hud.fs(10); font.bold: true }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                view.templatesOpen = false;
                                view.showArchived = false;
                                hud.applyNoteTemplate(modelData.id);
                            }
                        }
                    }
                }
            }

            QQC2.TextField {
                Layout.fillWidth: true
                placeholderText: hud.tr("SEARCH")
                color: hud.palette.textPrimary
                font.pixelSize: hud.fs(12)
                background: Rectangle {
                    radius: 7
                    color: hud.palette.subCardBg
                    border.width: 1
                    border.color: hud.palette.cardBorder
                }
                onTextChanged: view.searchQuery = text
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: view.filteredNotes
                spacing: 5

                delegate: Rectangle {
                    required property var modelData
                    readonly property bool sel: view.currentNote !== null && String(view.currentNote.id) === String(modelData.id)
                    readonly property color swatch: Theme.NOTE_COLORS[Math.max(0, Math.min(Theme.NOTE_COLORS.length - 1, Number(modelData.color) || 0))]

                    width: ListView.view.width
                    height: 54
                    radius: 8
                    color: sel ? Theme.rgba(hud.palette.accent, 0.18) : swatch
                    border.width: 1
                    border.color: sel ? hud.palette.accent : hud.palette.cardBorder

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 2

                        Text {
                            text: (modelData.pinned ? "📌 " : "") + (modelData.title || hud.tr("TITLE"))
                            color: hud.palette.isLight && !sel ? "#F8FAFC" : hud.palette.textPrimary
                            font.pixelSize: hud.fs(13)
                            font.bold: true
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Text {
                            text: String(modelData.body || "").replace(/\n/g, " ")
                            color: hud.palette.isLight && !sel ? "#CBD5E1" : hud.palette.textMuted
                            font.pixelSize: hud.fs(11)
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hud.activeNoteId = String(modelData.id)
                    }
                }
            }
        }

        // Right note editor
        Rectangle {
            Layout.fillWidth: true
            Layout.minimumWidth: 260
            Layout.fillHeight: true
            radius: 11
            color: hud.palette.subCardBg
            border.width: 1
            border.color: hud.palette.cardBorder

            // Empty state when no note exists
            ColumnLayout {
                visible: view.currentNote === null
                anchors.centerIn: parent
                spacing: 10
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: hud.uiLang === "en" ? "Select a note or create a new one" : "Bir not seçin veya yeni not oluşturun"
                    color: hud.palette.textMuted
                    font.pixelSize: hud.fs(14)
                }
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    height: 32; width: emptyAddTxt.implicitWidth + 24; radius: 7; color: hud.palette.accent
                    Text { id: emptyAddTxt; anchors.centerIn: parent; text: "+ " + hud.tr("ADD NOTE"); color: hud.palette.onAccent; font.pixelSize: hud.fs(12); font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: view.addNote() }
                }
            }

            ColumnLayout {
                visible: view.currentNote !== null
                anchors.fill: parent
                anchors.margins: 12
                spacing: 7

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 5

                    QQC2.TextField {
                        id: titleField
                        Layout.fillWidth: true
                        placeholderText: hud.tr("TITLE")
                        color: hud.palette.textPrimary
                        font.pixelSize: hud.fs(14)
                        font.bold: true
                        background: Rectangle {
                            radius: 7
                            color: hud.palette.rowAlt
                            border.width: 1
                            border.color: hud.palette.cardBorder
                        }
                        onTextEdited: if (!view.loadingEditor) view.updateSelected("title", text)
                    }

                    // Insert [[Wikilink]]
                    Rectangle {
                        height: 30
                        width: wlBtnLbl.implicitWidth + 12
                        radius: 7
                        color: hud.palette.buttonBg
                        border.width: 1
                        border.color: hud.palette.cardBorder
                        Text { id: wlBtnLbl; anchors.centerIn: parent; text: "[[+]]"; color: hud.palette.accent; font.pixelSize: hud.fs(11); font.bold: true; font.family: "monospace" }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: view.insertWikilinkSnippet() }
                    }

                    // Spectacle Screenshot -> Note
                    Rectangle {
                        height: 30
                        width: 32
                        radius: 7
                        color: hud.palette.buttonBg
                        border.width: 1
                        border.color: hud.palette.cardBorder
                        Text { anchors.centerIn: parent; text: "📷"; font.pixelSize: hud.fs(13) }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (view.currentNote) hud.captureNoteScreenshot(view.currentNote.id)
                        }
                    }

                    // Markdown Preview toggle
                    Rectangle {
                        height: 30
                        width: mdLbl.implicitWidth + 14
                        radius: 7
                        color: view.previewMode ? Theme.rgba(hud.palette.accent, 0.22) : hud.palette.buttonBg
                        border.width: 1
                        border.color: view.previewMode ? hud.palette.accent : hud.palette.cardBorder
                        Text {
                            id: mdLbl
                            anchors.centerIn: parent
                            text: view.previewMode
                                ? (hud.uiLang === "en" ? "Edit" : "Düzenle")
                                : (hud.uiLang === "en" ? "Preview" : "Önizle")
                            color: view.previewMode ? hud.palette.accent : hud.palette.textSecondary
                            font.pixelSize: hud.fs(12)
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: view.previewMode = !view.previewMode
                        }
                    }

                    // Pin
                    Rectangle {
                        width: 30
                        height: 30
                        radius: 7
                        color: (view.currentNote && view.currentNote.pinned)
                               ? Theme.rgba(hud.palette.accent, 0.22) : hud.palette.buttonBg
                        border.width: 1
                        border.color: hud.palette.cardBorder
                        Text { anchors.centerIn: parent; text: "📌"; font.pixelSize: hud.fs(13) }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (view.currentNote) view.updateSelected("pinned", !view.currentNote.pinned)
                        }
                    }

                    // Archive / Restore
                    Rectangle {
                        width: 30
                        height: 30
                        radius: 7
                        color: (view.currentNote && view.currentNote.archived)
                               ? Theme.rgba(hud.palette.accent, 0.22) : hud.palette.buttonBg
                        border.width: 1
                        border.color: hud.palette.cardBorder
                        Text {
                            anchors.centerIn: parent
                            text: (view.currentNote && view.currentNote.archived) ? "↩" : "🗄"
                            font.pixelSize: hud.fs(13)
                            color: hud.palette.textPrimary
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (view.currentNote) view.updateSelected("archived", !view.currentNote.archived)
                        }
                    }

                    // Delete
                    Rectangle {
                        width: 30
                        height: 30
                        radius: 7
                        color: hud.palette.buttonBg
                        border.width: 1
                        border.color: hud.palette.cardBorder
                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            color: hud.palette.dangerBg
                            font.pixelSize: hud.fs(13)
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: view.deleteSelected()
                        }
                    }
                }

                // 6 color tags + quick clickable [[Wikilink]] pills
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 7
                    Repeater {
                        model: Theme.NOTE_COLORS
                        delegate: Rectangle {
                            required property int index
                            required property string modelData
                            readonly property bool chosen: view.currentNote && Number(view.currentNote.color) === index
                            width: 18
                            height: 18
                            radius: 9
                            color: modelData
                            border.width: chosen ? 2 : 1
                            border.color: chosen ? hud.palette.accent : hud.palette.cardBorder
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: view.updateSelected("color", index)
                            }
                        }
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        visible: view.outLinks.length > 0
                        text: "[[→ " + view.outLinks.length + "]]"
                        color: hud.palette.accent
                        font.pixelSize: hud.fs(10)
                        font.family: "monospace"
                    }
                }

                QQC2.ScrollView {
                    visible: !view.previewMode
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    QQC2.TextArea {
                        id: bodyArea
                        placeholderText: hud.tr("NOTE_BODY")
                        color: hud.palette.textPrimary
                        font.pixelSize: hud.fs(13)
                        wrapMode: TextEdit.Wrap
                        background: Rectangle {
                            radius: 7
                            color: hud.palette.rowAlt
                        }
                        onTextChanged: {
                            if (!view.loadingEditor && activeFocus) view.updateSelected("body", text);
                        }
                    }
                }

                QQC2.ScrollView {
                    visible: view.previewMode
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentWidth: availableWidth
                    QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                    Rectangle {
                        width: Math.max(100, parent.width)
                        implicitHeight: Math.max(140, prevCol.implicitHeight + 24)
                        radius: 7
                        color: hud.palette.rowAlt

                        ColumnLayout {
                            id: prevCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 12
                            spacing: 10

                            Text {
                                id: mdText
                                Layout.fillWidth: true
                                textFormat: Text.RichText
                                wrapMode: Text.Wrap
                                color: hud.palette.textPrimary
                                font.pixelSize: hud.fs(14)
                                text: {
                                    var body = view.currentNote ? String(view.currentNote.body || "") : "";
                                    if (!body.trim()) {
                                        return "<span style='color:#888888;'>"
                                             + (hud.uiLang === "en" ? "Empty note — switch to Edit to write Markdown." : "Boş not — Markdown yazmak için Düzenle moduna geçin.")
                                             + "</span>";
                                    }
                                    return MarkdownUtil.toRichText(body, hud.palette.accent);
                                }
                                onLinkActivated: function(link) {
                                    if (String(link).indexOf("note:") === 0) {
                                        var target = decodeURIComponent(String(link).slice(5));
                                        hud.openNoteByTitle(target);
                                    }
                                }
                            }

                            // Embedded Spectacle / local note screenshots
                            Repeater {
                                model: view.noteImages
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Math.min(240, Math.max(120, noteImg.paintedHeight + 8))
                                    radius: 8
                                    color: hud.palette.subCardBg
                                    border.width: 1; border.color: hud.palette.cardBorder
                                    clip: true

                                    Image {
                                        id: noteImg
                                        anchors.fill: parent
                                        anchors.margins: 4
                                        source: modelData.url
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: hud.openExternal(modelData.url)
                                    }
                                }
                            }
                        }
                    }
                }

                // Logseq-style Outgoing [[Links]] & Backlinks Strip
                Rectangle {
                    visible: view.outLinks.length > 0 || view.backlinks.length > 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: linksFlow.implicitHeight + 10
                    radius: 7
                    color: hud.palette.rowAlt
                    border.width: 1
                    border.color: hud.palette.cardBorder

                    Flow {
                        id: linksFlow
                        anchors.fill: parent
                        anchors.margins: 5
                        spacing: 5

                        Text {
                            visible: view.outLinks.length > 0
                            height: 22
                            verticalAlignment: Text.AlignVCenter
                            text: hud.uiLang === "en" ? "Links:" : "Bağlantılar:"
                            color: hud.palette.textMuted
                            font.pixelSize: hud.fs(10)
                            font.bold: true
                        }
                        Repeater {
                            model: view.outLinks
                            delegate: Rectangle {
                                required property string modelData
                                height: 22; width: olTxt.implicitWidth + 12; radius: 5
                                color: Theme.rgba(hud.palette.accent, 0.14)
                                border.width: 1; border.color: Theme.rgba(hud.palette.accent, 0.35)
                                Text { id: olTxt; anchors.centerIn: parent; text: "[[" + modelData + "]]"; color: hud.palette.accent; font.pixelSize: hud.fs(10); font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.openNoteByTitle(modelData) }
                            }
                        }

                        Text {
                            visible: view.backlinks.length > 0
                            height: 22
                            verticalAlignment: Text.AlignVCenter
                            text: hud.uiLang === "en" ? "Backlinks:" : "Geri Bağlantılar:"
                            color: hud.palette.textMuted
                            font.pixelSize: hud.fs(10)
                            font.bold: true
                        }
                        Repeater {
                            model: view.backlinks
                            delegate: Rectangle {
                                required property var modelData
                                height: 22; width: blTxt.implicitWidth + 12; radius: 5
                                color: hud.palette.buttonBg
                                border.width: 1; border.color: hud.palette.cardBorder
                                Text { id: blTxt; anchors.centerIn: parent; text: "↩ " + String(modelData.title || ""); color: hud.palette.textPrimary; font.pixelSize: hud.fs(10); font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.openNoteInTab(modelData.id) }
                            }
                        }
                    }
                }
            }
        }
    }
}
