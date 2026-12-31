import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme
import "../code/Format.js" as Format

Item {
    id: view
    required property var hud

    property var notes: Format.safeJsonParse(Plasmoid.configuration.notesJson, [])
    property int selectedIdx: notes.length > 0 ? 0 : -1

    function saveNotes(arr) {
        notes = arr;
        Plasmoid.configuration.notesJson = JSON.stringify(arr);
    }

    function addNote() {
        var next = [{
            id: "n_" + Date.now().toString(36),
            title: hud.tr("ADD NOTE"),
            body: "",
            color: 0,
            pinned: false
        }];
        for (var i = 0; i < notes.length; i++) next.push(notes[i]);
        selectedIdx = 0;
        saveNotes(next);
    }

    function updateSelected(field, value) {
        if (selectedIdx < 0 || selectedIdx >= notes.length) return;
        var next = notes.slice();
        var item = Object.assign({}, next[selectedIdx]);
        item[field] = value;
        next[selectedIdx] = item;
        saveNotes(next);
    }

    function deleteSelected() {
        if (selectedIdx < 0 || selectedIdx >= notes.length) return;
        var next = [];
        for (var i = 0; i < notes.length; i++) {
            if (i !== selectedIdx) next.push(notes[i]);
        }
        selectedIdx = next.length > 0 ? Math.min(selectedIdx, next.length - 1) : -1;
        saveNotes(next);
    }

    RowLayout {
        anchors.fill: parent
        spacing: 8

        // Left note list
        ColumnLayout {
            Layout.preferredWidth: 165
            Layout.fillHeight: true
            spacing: 6

            Rectangle {
                Layout.fillWidth: true
                height: 28
                radius: 7
                color: hud.palette.accent

                Text {
                    anchors.centerIn: parent
                    text: "+ " + hud.tr("ADD NOTE")
                    color: hud.palette.onAccent
                    font.pixelSize: 10.5
                    font.bold: true
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: view.addNote()
                }
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: view.notes
                spacing: 4

                delegate: Rectangle {
                    required property int index
                    required property var modelData
                    readonly property bool sel: view.selectedIdx === index

                    width: ListView.view.width
                    height: 44
                    radius: 7
                    color: sel ? Theme.rgba(hud.palette.accent, 0.16) : hud.palette.subCardBg
                    border.width: 1
                    border.color: sel ? hud.palette.accent : hud.palette.cardBorder

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 2

                        Text {
                            text: (modelData.pinned ? "📌 " : "") + (modelData.title || hud.tr("TITLE"))
                            color: hud.palette.textPrimary
                            font.pixelSize: 10.5
                            font.bold: true
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Text {
                            text: String(modelData.body || "").replace(/\n/g, " ")
                            color: hud.palette.textMuted
                            font.pixelSize: 9.5
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: view.selectedIdx = index
                    }
                }
            }
        }

        // Right note editor
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 10
            color: hud.palette.subCardBg
            border.width: 1
            border.color: hud.palette.cardBorder

            ColumnLayout {
                visible: view.selectedIdx >= 0 && view.selectedIdx < view.notes.length
                anchors.fill: parent
                anchors.margins: 10
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    QQC2.TextField {
                        Layout.fillWidth: true
                        text: (view.selectedIdx >= 0 && view.selectedIdx < view.notes.length)
                              ? (view.notes[view.selectedIdx].title || "") : ""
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

                    Rectangle {
                        width: 28
                        height: 28
                        radius: 6
                        color: (view.selectedIdx >= 0 && view.selectedIdx < view.notes.length && view.notes[view.selectedIdx].pinned)
                               ? Theme.rgba(hud.palette.accent, 0.22) : hud.palette.buttonBg
                        border.width: 1
                        border.color: hud.palette.cardBorder

                        Text {
                            anchors.centerIn: parent
                            text: "📌"
                            font.pixelSize: 11
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (view.selectedIdx >= 0 && view.selectedIdx < view.notes.length) {
                                    view.updateSelected("pinned", !view.notes[view.selectedIdx].pinned);
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: 28
                        height: 28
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

                QQC2.ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    QQC2.TextArea {
                        text: (view.selectedIdx >= 0 && view.selectedIdx < view.notes.length)
                              ? (view.notes[view.selectedIdx].body || "") : ""
                        placeholderText: hud.tr("NOTE_BODY")
                        color: hud.palette.textPrimary
                        font.pixelSize: 11.5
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
            }
        }
    }
}
