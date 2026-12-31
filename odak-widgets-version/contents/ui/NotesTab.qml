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

    property var notes: Format.safeJsonParse(Plasmoid.configuration.notesJson, [])
    property string selectedId: notes.length > 0 ? String(notes[0].id || "") : ""
    property string searchQuery: ""
    property bool showArchived: false
    property bool previewMode: false

    readonly property var filteredNotes: {
        var q = String(searchQuery || "").trim().toLowerCase();
        var pinned = [];
        var regular = [];
        for (var i = 0; i < notes.length; i++) {
            var n = notes[i];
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

    readonly property int selectedRawIdx: {
        for (var i = 0; i < notes.length; i++) {
            if (String(notes[i].id) === selectedId) return i;
        }
        return -1;
    }

    readonly property var currentNote: selectedRawIdx >= 0 ? notes[selectedRawIdx] : null

    function saveNotes(arr) {
        notes = arr;
        Plasmoid.configuration.notesJson = JSON.stringify(arr);
    }

    function addNote() {
        var id = "n_" + Date.now().toString(36);
        var next = [{
            id: id,
            title: hud.tr("ADD NOTE"),
            body: "",
            color: 0,
            pinned: false,
            archived: false
        }];
        for (var i = 0; i < notes.length; i++) next.push(notes[i]);
        showArchived = false;
        selectedId = id;
        saveNotes(next);
    }

    function updateSelected(field, value) {
        var idx = selectedRawIdx;
        if (idx < 0) return;
        var next = notes.slice();
        var item = Object.assign({}, next[idx]);
        item[field] = value;
        next[idx] = item;
        saveNotes(next);
    }

    function deleteSelected() {
        var idx = selectedRawIdx;
        if (idx < 0) return;
        var next = [];
        for (var i = 0; i < notes.length; i++) {
            if (i !== idx) next.push(notes[i]);
        }
        selectedId = next.length > 0 ? String(next[0].id || "") : "";
        saveNotes(next);
    }

    RowLayout {
        anchors.fill: parent
        spacing: 8

        // Left list + search + archive toggle
        ColumnLayout {
            Layout.fillWidth: false
            Layout.minimumWidth: 220
            Layout.preferredWidth: 270
            Layout.maximumWidth: 340
            Layout.fillHeight: true
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 4

                Rectangle {
                    Layout.fillWidth: true
                    height: 26
                    radius: 7
                    color: hud.palette.accent

                    Text {
                        anchors.centerIn: parent
                        text: "+ " + hud.tr("ADD NOTE")
                        color: hud.palette.onAccent
                        font.pixelSize: 10
                        font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: view.addNote()
                    }
                }

                Rectangle {
                    width: 60
                    height: 26
                    radius: 7
                    color: view.showArchived ? Theme.rgba(hud.palette.accent, 0.18) : hud.palette.buttonBg
                    border.width: 1
                    border.color: view.showArchived ? hud.palette.accent : hud.palette.cardBorder

                    Text {
                        anchors.centerIn: parent
                        text: view.showArchived ? hud.tr("ACTIVE") : hud.tr("ARCHIVE")
                        color: view.showArchived ? hud.palette.accent : hud.palette.textSecondary
                        font.pixelSize: 10
                        font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: view.showArchived = !view.showArchived
                    }
                }
            }

            QQC2.TextField {
                Layout.fillWidth: true
                placeholderText: hud.tr("SEARCH")
                color: hud.palette.textPrimary
                font.pixelSize: 11
                background: Rectangle {
                    radius: 6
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
                spacing: 4

                delegate: Rectangle {
                    required property var modelData
                    readonly property bool sel: view.selectedId === String(modelData.id)
                    readonly property color swatch: Theme.NOTE_COLORS[Math.max(0, Math.min(Theme.NOTE_COLORS.length - 1, Number(modelData.color) || 0))]

                    width: ListView.view.width
                    height: 46
                    radius: 7
                    color: sel ? Theme.rgba(hud.palette.accent, 0.16) : swatch
                    border.width: 1
                    border.color: sel ? hud.palette.accent : hud.palette.cardBorder

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 2

                        Text {
                            text: (modelData.pinned ? "📌 " : "") + (modelData.title || hud.tr("TITLE"))
                            color: hud.palette.isLight && !sel ? "#F8FAFC" : hud.palette.textPrimary
                            font.pixelSize: 11
                            font.bold: true
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Text {
                            text: String(modelData.body || "").replace(/\n/g, " ")
                            color: hud.palette.isLight && !sel ? "#CBD5E1" : hud.palette.textMuted
                            font.pixelSize: 10
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: view.selectedId = String(modelData.id)
                    }
                }
            }
        }

        // Right note editor
        Rectangle {
            Layout.fillWidth: true
            Layout.minimumWidth: 260
            Layout.fillHeight: true
            radius: 10
            color: hud.palette.subCardBg
            border.width: 1
            border.color: hud.palette.cardBorder

            ColumnLayout {
                visible: view.currentNote !== null
                anchors.fill: parent
                anchors.margins: 10
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 5

                    QQC2.TextField {
                        Layout.fillWidth: true
                        text: view.currentNote ? String(view.currentNote.title || "") : ""
                        placeholderText: hud.tr("TITLE")
                        color: hud.palette.textPrimary
                        font.pixelSize: 12
                        font.bold: true
                        background: Rectangle {
                            radius: 6
                            color: hud.palette.rowAlt
                            border.width: 1
                            border.color: hud.palette.cardBorder
                        }
                        onTextEdited: view.updateSelected("title", text)
                    }

                    // Markdown Preview toggle
                    Rectangle {
                        height: 26
                        width: mdLbl.implicitWidth + 14
                        radius: 6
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
                            font.pixelSize: 10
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
                        width: 26
                        height: 26
                        radius: 6
                        color: (view.currentNote && view.currentNote.pinned)
                               ? Theme.rgba(hud.palette.accent, 0.22) : hud.palette.buttonBg
                        border.width: 1
                        border.color: hud.palette.cardBorder
                        Text { anchors.centerIn: parent; text: "📌"; font.pixelSize: 11 }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (view.currentNote) view.updateSelected("pinned", !view.currentNote.pinned)
                        }
                    }

                    // Archive / Restore
                    Rectangle {
                        width: 26
                        height: 26
                        radius: 6
                        color: (view.currentNote && view.currentNote.archived)
                               ? Theme.rgba(hud.palette.accent, 0.22) : hud.palette.buttonBg
                        border.width: 1
                        border.color: hud.palette.cardBorder
                        Text {
                            anchors.centerIn: parent
                            text: (view.currentNote && view.currentNote.archived) ? "↩" : "🗄"
                            font.pixelSize: 11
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
                        width: 26
                        height: 26
                        radius: 6
                        color: hud.palette.buttonBg
                        border.width: 1
                        border.color: hud.palette.cardBorder
                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            color: hud.palette.dangerBg
                            font.pixelSize: 11
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: view.deleteSelected()
                        }
                    }
                }

                // 6 color tags
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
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
                }

                QQC2.ScrollView {
                    visible: !view.previewMode
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    QQC2.TextArea {
                        text: view.currentNote ? String(view.currentNote.body || "") : ""
                        placeholderText: hud.tr("NOTE_BODY")
                        color: hud.palette.textPrimary
                        font.pixelSize: 12
                        wrapMode: TextEdit.Wrap
                        background: Rectangle {
                            radius: 6
                            color: hud.palette.rowAlt
                        }
                        onTextChanged: {
                            if (activeFocus) view.updateSelected("body", text);
                        }
                    }
                }

                QQC2.ScrollView {
                    visible: view.previewMode
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                    Rectangle {
                        width: Math.max(100, parent.width)
                        implicitHeight: Math.max(120, mdText.implicitHeight + 20)
                        radius: 6
                        color: hud.palette.rowAlt

                        Text {
                            id: mdText
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 10
                            textFormat: Text.RichText
                            wrapMode: Text.Wrap
                            color: hud.palette.textPrimary
                            font.pixelSize: 12
                            text: {
                                var body = view.currentNote ? String(view.currentNote.body || "") : "";
                                if (!body.trim()) {
                                    return "<span style='color:#888888;'>"
                                         + (hud.uiLang === "en" ? "Empty note — switch to Edit to write Markdown." : "Boş not — Markdown yazmak için Düzenle moduna geçin.")
                                         + "</span>";
                                }
                                return MarkdownUtil.toRichText(body, hud.palette.accent);
                            }
                        }
                    }
                }
            }
        }
    }
}
