import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Dialogs as Dialogs
import "../code/Theme.js" as Theme
import "../code/Format.js" as Format

Item {
    id: root
    required property var hud

    readonly property bool isEn: hud.uiLang === "en"
    readonly property int cardR: Math.max(4, Math.min(14, Number(hud.palette.cardRadius) || 9))

    // Local disk storage state (synced from ~/.local/share/odak-hud/book via odak-sys.py)
    property bool loaded: false
    property bool busy: false
    property string statusMsg: ""
    property bool statusIsError: false
    property string storageDir: "~/.local/share/odak-hud/book"

    property var subjects: []
    property var topics: []
    property var questions: []
    property var notes: []

    // Sub-tab: "questions" | "notes" | "manage"
    property string subTab: "questions"

    // Questions filters & target selectors
    property string filterMode: "all" // "all" | "due" | "starred" | "unsolved" | "solved"
    property string filterSubjectId: ""
    property string searchQuery: ""
    property string addSubjectId: ""
    property string addTopicId: ""

    // Active question detail overlay
    property string selectedQuestionId: ""
    readonly property var selectedQuestion: {
        if (!selectedQuestionId) return null;
        for (var i = 0; i < questions.length; i++) {
            if (String(questions[i].id) === selectedQuestionId) return questions[i];
        }
        return null;
    }

    // Notes state
    property string noteSubjectId: ""
    property string activeNoteTopicId: ""
    property bool noteDirty: false

    // Image lightbox overlay (for note images or zoomed question image)
    property string previewImageUrl: ""

    // Manage state
    property string manageSubjectId: ""
    property string newSubjectColor: "#38BDF8"

    // Computed lists & helpers
    function subjectById(sid) {
        var k = String(sid || "");
        for (var i = 0; i < subjects.length; i++) {
            if (String(subjects[i].id) === k) return subjects[i];
        }
        return null;
    }

    function topicById(tid) {
        var k = String(tid || "");
        for (var i = 0; i < topics.length; i++) {
            if (String(topics[i].id) === k) return topics[i];
        }
        return null;
    }

    function topicsForSubject(sid) {
        var k = String(sid || "");
        var out = [];
        for (var i = 0; i < topics.length; i++) {
            if (String(topics[i].subjectId) === k) out.push(topics[i]);
        }
        return out;
    }

    function noteForTopic(tid) {
        var k = String(tid || "");
        for (var i = 0; i < notes.length; i++) {
            if (String(notes[i].topicId) === k) return notes[i];
        }
        return null;
    }

    function ensureSelections() {
        if (subjects.length > 0) {
            if (!addSubjectId || !subjectById(addSubjectId)) addSubjectId = String(subjects[0].id);
            if (!noteSubjectId || !subjectById(noteSubjectId)) noteSubjectId = String(subjects[0].id);
            if (!manageSubjectId || !subjectById(manageSubjectId)) manageSubjectId = String(subjects[0].id);
        } else {
            addSubjectId = "";
            noteSubjectId = "";
            manageSubjectId = "";
        }
        var addTops = topicsForSubject(addSubjectId);
        if (addTops.length > 0) {
            var okAdd = false;
            for (var i = 0; i < addTops.length; i++) {
                if (String(addTops[i].id) === addTopicId) { okAdd = true; break; }
            }
            if (!okAdd) addTopicId = String(addTops[0].id);
        } else {
            addTopicId = "";
        }
        var noteTops = topicsForSubject(noteSubjectId);
        if (noteTops.length > 0) {
            var okNote = false;
            for (var j = 0; j < noteTops.length; j++) {
                if (String(noteTops[j].id) === activeNoteTopicId) { okNote = true; break; }
            }
            if (!okNote) selectNoteTopic(String(noteTops[0].id));
        } else {
            activeNoteTopicId = "";
        }
    }

    function selectNoteTopic(tid) {
        activeNoteTopicId = String(tid || "");
        var n = noteForTopic(activeNoteTopicId);
        noteEditor.text = n ? String(n.content || "") : "";
        noteDirty = false;
    }

    function openQuestionDetail(q) {
        if (!q) return;
        selectedQuestionId = String(q.id || "");
        detailAnswerField.text = String(q.answer || "");
        detailReasonField.text = String(q.reason || "");
        detailNoteArea.text = String(q.note || "");
    }

    function showStatus(msg, isErr) {
        statusMsg = String(msg || "");
        statusIsError = Boolean(isErr);
        if (msg && hud && hud.showToast) hud.showToast(msg);
        statusClearTimer.restart();
    }

    readonly property var subjectFilterModel: {
        var arr = [{ id: "", name: isEn ? "All Subjects" : "Tüm Dersler" }];
        for (var i = 0; i < subjects.length; i++) arr.push(subjects[i]);
        return arr;
    }

    readonly property var addTopicsModel: topicsForSubject(addSubjectId)
    readonly property var noteTopicsModel: topicsForSubject(noteSubjectId)
    readonly property var manageTopicsModel: topicsForSubject(manageSubjectId)
    readonly property var activeNoteObj: noteForTopic(activeNoteTopicId)
    readonly property var activeNoteImages: (activeNoteObj && activeNoteObj.images) ? activeNoteObj.images : []

    readonly property int solvedCount: {
        var c = 0;
        for (var i = 0; i < questions.length; i++) if (questions[i].solved) c++;
        return c;
    }

    readonly property int dueCount: {
        var nowMs = Date.now();
        var c = 0;
        for (var i = 0; i < questions.length; i++) {
            if (!questions[i].solved && Number(questions[i].nextReviewAt || 0) <= nowMs) c++;
        }
        return c;
    }

    readonly property int nonEmptyNotesCount: {
        var c = 0;
        for (var i = 0; i < notes.length; i++) {
            var n = notes[i];
            if (String(n.content || "").trim().length > 0 || (n.images && n.images.length > 0)) c++;
        }
        return c;
    }

    readonly property var filteredQuestions: {
        var qTxt = String(searchQuery || "").trim().toLowerCase();
        var nowMs = Date.now();
        var out = [];
        for (var i = 0; i < questions.length; i++) {
            var item = questions[i];
            if (!item) continue;
            if (filterSubjectId && String(item.subjectId) !== filterSubjectId) continue;
            if (filterMode === "due" && (item.solved || Number(item.nextReviewAt || 0) > nowMs)) continue;
            if (filterMode === "starred" && !item.starred) continue;
            if (filterMode === "unsolved" && item.solved) continue;
            if (filterMode === "solved" && !item.solved) continue;
            if (qTxt) {
                var sub = subjectById(item.subjectId);
                var top = topicById(item.topicId);
                var hay = [
                    sub ? sub.name : "",
                    top ? top.name : "",
                    item.answer || "",
                    item.reason || "",
                    item.note || ""
                ].join(" ").toLowerCase();
                if (hay.indexOf(qTxt) < 0) continue;
            }
            out.push(item);
        }
        return out;
    }

    function applyBookState(res) {
        if (!res || !res.ok) return;
        storageDir = String(res.storageDir || storageDir);
        subjects = Array.isArray(res.subjects) ? res.subjects : [];
        topics = Array.isArray(res.topics) ? res.topics : [];
        questions = Array.isArray(res.questions) ? res.questions : [];
        notes = Array.isArray(res.notes) ? res.notes : [];
        loaded = true;
        ensureSelections();
        if (activeNoteTopicId && !noteDirty) {
            var n = noteForTopic(activeNoteTopicId);
            var desired = n ? String(n.content || "") : "";
            if (noteEditor.text !== desired) noteEditor.text = desired;
        }
        if (selectedQuestionId && !selectedQuestion) {
            selectedQuestionId = "";
        }
    }

    function runBook(args, busyLabel) {
        if (!bookExec.available) {
            showStatus(isEn ? "System backend unavailable." : "Sistem servisi kullanılamıyor.", true);
            return false;
        }
        busy = true;
        if (busyLabel) {
            statusMsg = busyLabel;
            statusIsError = false;
        }
        return bookExec.run(args);
    }

    function saveCurrentNote() {
        if (!activeNoteTopicId) return;
        runBook(["book-save-note", activeNoteTopicId, noteEditor.text], isEn ? "Saving note..." : "Not kaydediliyor...");
    }

    function saveSelectedQuestion(extraPatch) {
        if (!selectedQuestion) return;
        var patch = {
            id: String(selectedQuestion.id),
            answer: detailAnswerField.text,
            reason: detailReasonField.text,
            note: detailNoteArea.text
        };
        if (extraPatch) {
            for (var k in extraPatch) {
                patch[k] = extraPatch[k];
            }
        }
        runBook(["book-update-question", JSON.stringify(patch)], "");
    }

    function rateSelectedQuestion(days) {
        if (!selectedQuestion) return;
        var d = Number(days) || 0;
        var nextMs = Date.now() + d * 86400000;
        var curCount = Number(selectedQuestion.reviewCount) || 0;
        saveSelectedQuestion({
            reviewCount: curCount + 1,
            nextReviewAt: nextMs
        });
        showStatus(
            d === 0
                ? (isEn ? "Scheduled for review today" : "Tekrar listesine (bugün) eklendi")
                : ((isEn ? "Next review in " : "Sonraki tekrar: ") + d + (isEn ? " days" : " gün")),
            false
        );
    }

    function formatShortDate(ms) {
        var n = Number(ms) || 0;
        if (n <= 0) return "";
        var d = new Date(n);
        var dd = String(d.getDate());
        var mm = String(d.getMonth() + 1);
        if (dd.length < 2) dd = "0" + dd;
        if (mm.length < 2) mm = "0" + mm;
        return dd + "." + mm;
    }

    Timer {
        id: statusClearTimer
        interval: 4200
        repeat: false
        onTriggered: root.statusMsg = ""
    }

    SystemExec {
        id: bookExec
        onAvailableChanged: {
            if (available && !root.loaded) {
                root.runBook(["book-load"], "");
            }
        }
        onFinished: function(command, stdout, stderr, exitCode) {
            root.busy = false;
            var raw = String(stdout || "").trim();
            var res = Format.safeJsonParse(raw, null);
            if (!res) {
                root.showStatus(
                    isEn ? "Local book command failed." : "Yerel kitap komutu yanıt vermedi.",
                    true
                );
                return;
            }
            if (!res.ok) {
                root.showStatus(String(res.error || (isEn ? "Operation failed" : "İşlem başarısız")), true);
                return;
            }

            if (command.indexOf("'book-export-json'") >= 0) {
                root.showStatus((isEn ? "Backup saved: " : "Yedek kaydedildi: ") + String(res.path || ""), false);
                return;
            }
            if (command.indexOf("'book-export-pdf'") >= 0) {
                var fmt = String(res.format || "pdf").toUpperCase();
                root.showStatus(fmt + (isEn ? " exported: " : " oluşturuldu: ") + String(res.path || ""), false);
                return;
            }
            if (command.indexOf("'book-open-dir'") >= 0) {
                root.showStatus((isEn ? "Opened folder: " : "Klasör açıldı: ") + String(res.path || ""), false);
                return;
            }

            // State-updating commands
            root.applyBookState(res);

            if (command.indexOf("'book-import-json'") >= 0) {
                var iq = Number(res.importedQuestions) || 0;
                var ino = Number(res.importedNotes) || 0;
                root.showStatus(
                    isEn
                        ? ("Imported " + iq + " questions, " + ino + " notes")
                        : (iq + " soru, " + ino + " not içe aktarıldı"),
                    false
                );
            } else if (command.indexOf("'book-save-note'") >= 0) {
                root.noteDirty = false;
                root.showStatus(isEn ? "Note saved to disk" : "Not bilgisayara kaydedildi", false);
            } else if (command.indexOf("'book-add-question-") >= 0) {
                root.showStatus(isEn ? "Question added to local book" : "Soru yerel kitaba eklendi", false);
            } else if (command.indexOf("'book-add-note-image'") >= 0) {
                root.showStatus(isEn ? "Image attached to note" : "Görsel nota eklendi", false);
            } else if (command.indexOf("'book-delete-question'") >= 0) {
                root.selectedQuestionId = "";
                root.showStatus(isEn ? "Question deleted" : "Soru silindi", false);
            }
        }
    }

    // Native File Dialogs (KDE Dolphin / portal picker)
    Dialogs.FileDialog {
        id: questionFileDialog
        title: isEn ? "Select Question Image" : "Soru Görseli Seç"
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp *.bmp *.gif)", "All files (*)"]
        onAccepted: {
            if (selectedFile && selectedFile.toString().length > 0) {
                root.runBook(["book-add-question-file", root.addSubjectId, root.addTopicId, selectedFile.toString()], isEn ? "Adding question..." : "Soru ekleniyor...");
            }
        }
    }

    Dialogs.FileDialog {
        id: noteImageDialog
        title: isEn ? "Attach Image to Note" : "Nota Görsel Ekle"
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp *.bmp *.gif)", "All files (*)"]
        onAccepted: {
            if (selectedFile && selectedFile.toString().length > 0 && root.activeNoteTopicId) {
                root.runBook(["book-add-note-image", root.activeNoteTopicId, selectedFile.toString()], isEn ? "Attaching image..." : "Görsel ekleniyor...");
            }
        }
    }

    Dialogs.FileDialog {
        id: importJsonDialog
        title: isEn ? "Import HTML Book Backup (.json)" : "HTML Kitap Yedeğini İçe Aktar (.json)"
        nameFilters: ["JSON Backup (*.json)", "All files (*)"]
        onAccepted: {
            if (selectedFile && selectedFile.toString().length > 0) {
                root.runBook(["book-import-json", selectedFile.toString()], isEn ? "Importing backup..." : "Yedek içe aktarılıyor...");
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        // Top Header & Sub-tabs
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            ColumnLayout {
                spacing: 1
                Text {
                    text: isEn ? "MISTAKE BOOK & NOTES" : "YANLIŞ SORULAR KİTABIM"
                    color: hud.palette.textPrimary
                    font.pixelSize: hud.fs(13)
                    font.bold: true
                    font.letterSpacing: 0.8
                }
                Text {
                    text: root.questions.length + (isEn ? " Q · " : " soru · ") + root.dueCount + (isEn ? " due · " : " tekrar · ") + root.solvedCount + (isEn ? " solved" : " çözüldü")
                    color: hud.palette.textMuted
                    font.pixelSize: hud.fs(10)
                    font.family: hud.palette.fontMono || "monospace"
                }
            }

            Item { Layout.fillWidth: true }

            Repeater {
                model: [
                    { id: "questions", tr: "Sorular",  en: "Questions" },
                    { id: "notes",     tr: "Notlar",   en: "Notes" },
                    { id: "manage",    tr: "Yönetim",  en: "Manage" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool active: root.subTab === modelData.id
                    height: 28
                    width: tabLbl.implicitWidth + 18
                    radius: 7
                    color: active ? hud.palette.accent : hud.palette.buttonBg
                    border.width: 1
                    border.color: active ? hud.palette.accent : hud.palette.cardBorder
                    Text {
                        id: tabLbl
                        anchors.centerIn: parent
                        text: root.isEn ? modelData.en : modelData.tr
                        color: active ? hud.palette.onAccent : hud.palette.textSecondary
                        font.pixelSize: hud.fs(11)
                        font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.subTab = modelData.id
                    }
                }
            }

            Rectangle {
                width: 28; height: 28; radius: 7
                color: hud.palette.buttonBg
                border.width: 1; border.color: hud.palette.cardBorder
                Text { anchors.centerIn: parent; text: "↻"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(14); font.bold: true }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: root.runBook(["book-load"], "")
                }
            }
        }

        // Subtle inline status bar
        Rectangle {
            visible: root.statusMsg.length > 0 || root.busy
            Layout.fillWidth: true
            height: 26
            radius: 6
            color: root.statusIsError ? Qt.rgba(0.95, 0.25, 0.25, 0.18) : Theme.rgba(hud.palette.accent, 0.14)
            border.width: 1
            border.color: root.statusIsError ? "#EF4444" : Theme.rgba(hud.palette.accent, 0.40)
            Text {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                text: root.statusMsg.length > 0 ? root.statusMsg : (isEn ? "Working..." : "İşleniyor...")
                color: root.statusIsError ? "#F87171" : hud.palette.accent
                font.pixelSize: hud.fs(11)
                font.bold: true
                elide: Text.ElideMiddle
            }
        }

        // ============================================================
        // SUB-TAB 1: YANLIŞ SORULAR
        // ============================================================
        ColumnLayout {
            visible: root.subTab === "questions"
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8

            // Quick Add Bar (Subject + Topic + Spectacle / File)
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: addBarFlow.implicitHeight + 12
                radius: root.cardR
                color: hud.palette.rowAlt
                border.width: 1
                border.color: hud.palette.cardBorder

                Flow {
                    id: addBarFlow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 6
                    spacing: 6

                    QQC2.ComboBox {
                        id: addSubCombo
                        width: 132
                        height: 28
                        model: root.subjects
                        textRole: "name"
                        currentIndex: {
                            for (var i = 0; i < root.subjects.length; i++) {
                                if (String(root.subjects[i].id) === root.addSubjectId) return i;
                            }
                            return 0;
                        }
                        onActivated: function(idx) {
                            if (root.subjects[idx]) {
                                root.addSubjectId = String(root.subjects[idx].id);
                                root.ensureSelections();
                            }
                        }
                    }

                    QQC2.ComboBox {
                        id: addTopCombo
                        width: 158
                        height: 28
                        model: root.addTopicsModel
                        textRole: "name"
                        currentIndex: {
                            for (var i = 0; i < root.addTopicsModel.length; i++) {
                                if (String(root.addTopicsModel[i].id) === root.addTopicId) return i;
                            }
                            return 0;
                        }
                        onActivated: function(idx) {
                            if (root.addTopicsModel[idx]) {
                                root.addTopicId = String(root.addTopicsModel[idx].id);
                            }
                        }
                    }

                    Rectangle {
                        height: 28
                        width: specLbl.implicitWidth + 16
                        radius: 6
                        color: hud.palette.accent
                        Text {
                            id: specLbl
                            anchors.centerIn: parent
                            text: isEn ? "📷 Spectacle" : "📷 Ekran Yakala"
                            color: hud.palette.onAccent
                            font.pixelSize: hud.fs(11)
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.runBook(
                                ["book-add-question-spectacle", root.addSubjectId, root.addTopicId],
                                isEn ? "Select a region with Spectacle..." : "Spectacle ile soru alanını seç..."
                            )
                        }
                    }

                    Rectangle {
                        height: 28
                        width: fileLbl.implicitWidth + 16
                        radius: 6
                        color: Theme.rgba(hud.palette.accent, 0.16)
                        border.width: 1
                        border.color: hud.palette.accent
                        Text {
                            id: fileLbl
                            anchors.centerIn: parent
                            text: isEn ? "+ Image File" : "+ Dosyadan Ekle"
                            color: hud.palette.accent
                            font.pixelSize: hud.fs(11)
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: questionFileDialog.open()
                        }
                    }
                }
            }

            // Filter chips + Subject filter + Search
            Flow {
                Layout.fillWidth: true
                spacing: 5

                Repeater {
                    model: [
                        { id: "all",      tr: "Tümü",         en: "All" },
                        { id: "due",      tr: "Bugün Tekrar", en: "Due" },
                        { id: "starred",  tr: "★ Yıldızlı",   en: "★ Starred" },
                        { id: "unsolved", tr: "Çözülecek",    en: "Unsolved" },
                        { id: "solved",   tr: "✓ Çözüldü",    en: "✓ Solved" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool active: root.filterMode === modelData.id
                        height: 25
                        width: fChipLbl.implicitWidth + 14
                        radius: 6
                        color: active ? Theme.rgba(hud.palette.accent, 0.22) : hud.palette.buttonBg
                        border.width: 1
                        border.color: active ? hud.palette.accent : hud.palette.cardBorder
                        Text {
                            id: fChipLbl
                            anchors.centerIn: parent
                            text: root.isEn ? modelData.en : modelData.tr
                            color: active ? hud.palette.accent : hud.palette.textSecondary
                            font.pixelSize: hud.fs(10)
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.filterMode = modelData.id
                        }
                    }
                }

                QQC2.ComboBox {
                    width: 132
                    height: 25
                    model: root.subjectFilterModel
                    textRole: "name"
                    currentIndex: {
                        for (var i = 0; i < root.subjectFilterModel.length; i++) {
                            if (String(root.subjectFilterModel[i].id) === root.filterSubjectId) return i;
                        }
                        return 0;
                    }
                    onActivated: function(idx) {
                        if (root.subjectFilterModel[idx]) {
                            root.filterSubjectId = String(root.subjectFilterModel[idx].id);
                        }
                    }
                }

                QQC2.TextField {
                    width: 150
                    height: 25
                    placeholderText: isEn ? "Search..." : "Soru/konu ara..."
                    color: hud.palette.textPrimary
                    font.pixelSize: hud.fs(11)
                    background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                    onTextEdited: root.searchQuery = text
                }
            }

            // Empty state
            Rectangle {
                visible: root.filteredQuestions.length === 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: root.cardR
                color: hud.palette.rowAlt
                border.width: 1
                border.color: hud.palette.cardBorder

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 8
                    width: Math.min(parent.width - 40, 380)

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.questions.length === 0
                            ? (isEn ? "No wrong questions yet" : "Henüz yanlış soru eklenmedi")
                            : (isEn ? "No questions match this filter" : "Bu filtreye uyan soru yok")
                        color: hud.palette.textPrimary
                        font.pixelSize: hud.fs(14)
                        font.bold: true
                    }
                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: root.questions.length === 0
                            ? (isEn
                                ? "Capture a question with Spectacle, add an image file, or import your old HTML backup JSON from the Manage tab."
                                : "Yukarıdan Spectacle ile soru yakala, görsel ekle veya Yönetim sekmesinden eski HTML yedeğini (.json) içe aktar.")
                            : (isEn ? "Try clearing your search or switching filters." : "Aramayı temizlemeyi veya başka bir filtre seçmeyi dene.")
                        color: hud.palette.textMuted
                        font.pixelSize: hud.fs(11)
                    }
                }
            }

            // Scrollable Question Grid
            QQC2.ScrollView {
                id: qScroll
                visible: root.filteredQuestions.length > 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: availableWidth
                QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                Grid {
                    id: qGrid
                    width: Math.max(200, qScroll.availableWidth)
                    columns: Math.max(1, Math.floor((width + 8) / 210))
                    spacing: 8

                    Repeater {
                        model: root.filteredQuestions
                        delegate: Rectangle {
                            id: qCard
                            required property var modelData
                            readonly property var subObj: root.subjectById(modelData.subjectId)
                            readonly property var topObj: root.topicById(modelData.topicId)
                            readonly property bool isDue: !modelData.solved && Number(modelData.nextReviewAt || 0) <= Date.now()
                            readonly property int cardW: Math.floor((qGrid.width - (qGrid.columns - 1) * qGrid.spacing) / qGrid.columns)

                            width: Math.max(160, cardW)
                            height: 196
                            radius: root.cardR
                            color: hud.palette.rowAlt
                            border.width: qMouse.containsMouse ? 1.5 : 1
                            border.color: qMouse.containsMouse
                                ? hud.palette.accent
                                : (isDue ? Theme.rgba(hud.palette.accent, 0.50) : hud.palette.cardBorder)
                            clip: true

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 7
                                spacing: 5

                                // Top tag row
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    Rectangle {
                                        width: 8; height: 8; radius: 4
                                        color: subObj && subObj.color ? subObj.color : hud.palette.accent
                                    }
                                    Text {
                                        text: subObj ? String(subObj.name) : (isEn ? "General" : "Genel")
                                        color: hud.palette.textPrimary
                                        font.pixelSize: hud.fs(10)
                                        font.bold: true
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        visible: Boolean(modelData.starred)
                                        text: "★"
                                        color: "#FBBF24"
                                        font.pixelSize: hud.fs(12)
                                    }
                                    Text {
                                        visible: Boolean(modelData.solved)
                                        text: "✓"
                                        color: "#22C55E"
                                        font.pixelSize: hud.fs(12)
                                        font.bold: true
                                    }
                                }

                                // Thumbnail
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 6
                                    color: Qt.rgba(0, 0, 0, 0.25)
                                    clip: true

                                    Image {
                                        anchors.fill: parent
                                        anchors.margins: 3
                                        source: String(modelData.imageUrl || "")
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        cache: false
                                    }

                                    Rectangle {
                                        visible: qCard.isDue
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                        anchors.margins: 4
                                        height: 16
                                        width: dueLbl.implicitWidth + 8
                                        radius: 4
                                        color: hud.palette.accent
                                        Text {
                                            id: dueLbl
                                            anchors.centerIn: parent
                                            text: isEn ? "DUE" : "TEKRAR"
                                            color: hud.palette.onAccent
                                            font.pixelSize: hud.fs(8)
                                            font.bold: true
                                        }
                                    }
                                }

                                // Footer info
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    Text {
                                        text: topObj ? String(topObj.name) : ""
                                        color: hud.palette.textMuted
                                        font.pixelSize: hud.fs(10)
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        visible: String(modelData.answer || "").length > 0
                                        text: String(modelData.answer || "")
                                        color: hud.palette.accent
                                        font.pixelSize: hud.fs(10)
                                        font.bold: true
                                        font.family: hud.palette.fontMono || "monospace"
                                        elide: Text.ElideRight
                                        Layout.maximumWidth: 52
                                    }
                                }
                            }

                            MouseArea {
                                id: qMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.openQuestionDetail(modelData)
                            }
                        }
                    }
                }
            }
        }

        // ============================================================
        // SUB-TAB 2: DERS NOTLARI
        // ============================================================
        RowLayout {
            visible: root.subTab === "notes"
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10

            // Left sidebar: Subject selector + Topic list
            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: 196
                Layout.minimumWidth: 150
                radius: root.cardR
                color: hud.palette.rowAlt
                border.width: 1
                border.color: hud.palette.cardBorder

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 6

                    QQC2.ComboBox {
                        Layout.fillWidth: true
                        height: 28
                        model: root.subjects
                        textRole: "name"
                        currentIndex: {
                            for (var i = 0; i < root.subjects.length; i++) {
                                if (String(root.subjects[i].id) === root.noteSubjectId) return i;
                            }
                            return 0;
                        }
                        onActivated: function(idx) {
                            if (root.subjects[idx]) {
                                root.noteSubjectId = String(root.subjects[idx].id);
                                root.ensureSelections();
                            }
                        }
                    }

                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 4
                        model: root.noteTopicsModel
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool sel: root.activeNoteTopicId === String(modelData.id)
                            readonly property var nObj: root.noteForTopic(modelData.id)
                            readonly property bool hasContent: Boolean(nObj && (String(nObj.content || "").trim().length > 0 || (nObj.images && nObj.images.length > 0)))

                            width: ListView.view.width
                            height: 30
                            radius: 6
                            color: sel ? Theme.rgba(hud.palette.accent, 0.22) : (tMouse.containsMouse ? hud.palette.buttonBg : "transparent")
                            border.width: sel ? 1 : 0
                            border.color: hud.palette.accent

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 5
                                Rectangle {
                                    width: 6; height: 6; radius: 3
                                    color: hasContent ? hud.palette.accent : hud.palette.cardBorder
                                }
                                Text {
                                    text: String(modelData.name || "")
                                    color: sel ? hud.palette.accent : hud.palette.textPrimary
                                    font.pixelSize: hud.fs(11)
                                    font.bold: sel
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                }
                            }
                            MouseArea {
                                id: tMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectNoteTopic(modelData.id)
                            }
                        }
                    }
                }
            }

            // Right side: Note editor + attached images
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: root.cardR
                color: hud.palette.rowAlt
                border.width: 1
                border.color: hud.palette.cardBorder

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Text {
                            readonly property var tObj: root.topicById(root.activeNoteTopicId)
                            text: tObj ? String(tObj.name) : (isEn ? "Select a topic" : "Bir konu seç")
                            color: hud.palette.textPrimary
                            font.pixelSize: hud.fs(13)
                            font.bold: true
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }
                        Text {
                            visible: root.noteDirty
                            text: isEn ? "• Unsaved" : "• Kaydedilmedi"
                            color: "#F59E0B"
                            font.pixelSize: hud.fs(10)
                            font.bold: true
                        }
                        Rectangle {
                            height: 26; width: snLbl.implicitWidth + 14; radius: 6
                            color: hud.palette.accent
                            opacity: root.activeNoteTopicId ? 1.0 : 0.45
                            Text { id: snLbl; anchors.centerIn: parent; text: isEn ? "Save" : "Kaydet"; color: hud.palette.onAccent; font.pixelSize: hud.fs(11); font.bold: true }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: root.saveCurrentNote()
                            }
                        }
                        Rectangle {
                            height: 26; width: sImgLbl.implicitWidth + 12; radius: 6
                            color: hud.palette.buttonBg
                            border.width: 1; border.color: hud.palette.cardBorder
                            Text { id: sImgLbl; anchors.centerIn: parent; text: "📷"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(12) }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: if (root.activeNoteTopicId) root.runBook(["book-add-note-image", root.activeNoteTopicId, "spectacle"], isEn ? "Capturing with Spectacle..." : "Spectacle ile görsel seç...")
                            }
                        }
                        Rectangle {
                            height: 26; width: fImgLbl.implicitWidth + 12; radius: 6
                            color: hud.palette.buttonBg
                            border.width: 1; border.color: hud.palette.cardBorder
                            Text { id: fImgLbl; anchors.centerIn: parent; text: isEn ? "+ Img" : "+ Görsel"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(10); font.bold: true }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: if (root.activeNoteTopicId) noteImageDialog.open()
                            }
                        }
                        Rectangle {
                            height: 26; width: nPdfLbl.implicitWidth + 12; radius: 6
                            color: hud.palette.buttonBg
                            border.width: 1; border.color: hud.palette.cardBorder
                            Text { id: nPdfLbl; anchors.centerIn: parent; text: "PDF"; color: hud.palette.accent; font.pixelSize: hud.fs(10); font.bold: true }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: root.runBook(["book-export-pdf", "notes"], isEn ? "Exporting notes PDF..." : "Ders notları PDF hazırlanıyor...")
                            }
                        }
                    }

                    QQC2.ScrollView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true

                        QQC2.TextArea {
                            id: noteEditor
                            placeholderText: isEn ? "Write your topic summary, formulas, or key takeaways here..." : "Konu özetini, formülleri ve önemli noktaları buraya yaz..."
                            color: hud.palette.textPrimary
                            font.pixelSize: hud.fs(12)
                            wrapMode: TextEdit.Wrap
                            selectByMouse: true
                            background: Rectangle {
                                radius: 7
                                color: hud.palette.subCardBg
                                border.width: 1
                                border.color: hud.palette.cardBorder
                            }
                            onTextChanged: if (activeFocus) root.noteDirty = true
                        }
                    }

                    // Attached images horizontal strip
                    Flickable {
                        visible: root.activeNoteImages.length > 0
                        Layout.fillWidth: true
                        Layout.preferredHeight: 82
                        contentWidth: nImgRow.implicitWidth
                        contentHeight: 82
                        clip: true
                        flickableDirection: Flickable.HorizontalFlick

                        Row {
                            id: nImgRow
                            spacing: 8
                            height: 82

                            Repeater {
                                model: root.activeNoteImages
                                delegate: Rectangle {
                                    required property var modelData
                                    width: 108; height: 78; radius: 7
                                    color: Qt.rgba(0, 0, 0, 0.25)
                                    border.width: 1; border.color: hud.palette.cardBorder
                                    clip: true

                                    Image {
                                        anchors.fill: parent
                                        anchors.margins: 3
                                        source: String(modelData.url || "")
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        cache: false
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.previewImageUrl = String(modelData.url || "")
                                    }
                                    Rectangle {
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                        anchors.margins: 3
                                        width: 18; height: 18; radius: 9
                                        color: Qt.rgba(0, 0, 0, 0.72)
                                        Text { anchors.centerIn: parent; text: "×"; color: "#F87171"; font.pixelSize: hud.fs(12); font.bold: true }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: root.runBook(["book-delete-note-image", root.activeNoteTopicId, String(modelData.file || "")], "")
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // ============================================================
        // SUB-TAB 3: YÖNETİM & DEPOLAMA
        // ============================================================
        QQC2.ScrollView {
            visible: root.subTab === "manage"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: availableWidth
            QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

            ColumnLayout {
                width: Math.max(260, parent.width)
                spacing: 10

                // Local storage summary & actions
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: stCol.implicitHeight + 20
                    radius: root.cardR
                    color: hud.palette.rowAlt
                    border.width: 1
                    border.color: hud.palette.cardBorder

                    ColumnLayout {
                        id: stCol
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    text: isEn ? "LOCAL PC STORAGE" : "YEREL BİLGİSAYAR DEPOLAMASI"
                                    color: hud.palette.textMuted
                                    font.pixelSize: hud.fs(10)
                                    font.bold: true
                                    font.letterSpacing: 1
                                }
                                Text {
                                    text: root.storageDir
                                    color: hud.palette.textPrimary
                                    font.pixelSize: hud.fs(11)
                                    font.family: hud.palette.fontMono || "monospace"
                                    elide: Text.ElideMiddle
                                    Layout.fillWidth: true
                                }
                            }
                            Rectangle {
                                height: 28; width: openDirLbl.implicitWidth + 16; radius: 6
                                color: Theme.rgba(hud.palette.accent, 0.16)
                                border.width: 1; border.color: hud.palette.accent
                                Text { id: openDirLbl; anchors.centerIn: parent; text: isEn ? "Open Folder" : "Klasörü Aç"; color: hud.palette.accent; font.pixelSize: hud.fs(11); font.bold: true }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: root.runBook(["book-open-dir"], "")
                                }
                            }
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: 6
                            Repeater {
                                model: [
                                    { l: isEn ? "Subjects" : "Ders", v: root.subjects.length },
                                    { l: isEn ? "Topics" : "Konu", v: root.topics.length },
                                    { l: isEn ? "Questions" : "Soru", v: root.questions.length },
                                    { l: isEn ? "Solved" : "Çözülen", v: root.solvedCount },
                                    { l: isEn ? "Notes" : "Not", v: root.nonEmptyNotesCount }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    height: 28
                                    width: statTxt.implicitWidth + 16
                                    radius: 6
                                    color: hud.palette.subCardBg
                                    border.width: 1
                                    border.color: hud.palette.cardBorder
                                    Text {
                                        id: statTxt
                                        anchors.centerIn: parent
                                        text: modelData.l + ": " + modelData.v
                                        color: hud.palette.textPrimary
                                        font.pixelSize: hud.fs(11)
                                        font.bold: true
                                        font.family: hud.palette.fontMono || "monospace"
                                    }
                                }
                            }
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: 6

                            Rectangle {
                                height: 30; width: impLbl.implicitWidth + 18; radius: 7
                                color: hud.palette.accent
                                Text { id: impLbl; anchors.centerIn: parent; text: isEn ? "Import HTML Backup (.json)" : "HTML Yedeğini İçe Aktar (.json)"; color: hud.palette.onAccent; font.pixelSize: hud.fs(11); font.bold: true }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: importJsonDialog.open()
                                }
                            }
                            Rectangle {
                                height: 30; width: expLbl.implicitWidth + 16; radius: 7
                                color: hud.palette.buttonBg
                                border.width: 1; border.color: hud.palette.cardBorder
                                Text { id: expLbl; anchors.centerIn: parent; text: isEn ? "Export Backup (.json)" : "Yedek Dışa Aktar (.json)"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: true }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: root.runBook(["book-export-json"], isEn ? "Exporting JSON backup..." : "Yedek hazırlanıyor...")
                                }
                            }
                            Rectangle {
                                height: 30; width: qPdfLbl.implicitWidth + 16; radius: 7
                                color: hud.palette.buttonBg
                                border.width: 1; border.color: hud.palette.cardBorder
                                Text { id: qPdfLbl; anchors.centerIn: parent; text: isEn ? "Questions PDF" : "Soru Kitabı PDF"; color: hud.palette.accent; font.pixelSize: hud.fs(11); font.bold: true }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: root.runBook(["book-export-pdf", "questions"], isEn ? "Creating Questions PDF..." : "Soru kitabı PDF oluşturuluyor...")
                                }
                            }
                            Rectangle {
                                height: 30; width: mPdfLbl.implicitWidth + 16; radius: 7
                                color: hud.palette.buttonBg
                                border.width: 1; border.color: hud.palette.cardBorder
                                Text { id: mPdfLbl; anchors.centerIn: parent; text: isEn ? "Notes PDF" : "Ders Notları PDF"; color: hud.palette.accent; font.pixelSize: hud.fs(11); font.bold: true }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: root.runBook(["book-export-pdf", "notes"], isEn ? "Creating Notes PDF..." : "Ders notları PDF oluşturuluyor...")
                                }
                            }
                        }
                    }
                }

                // Subjects & Topics CRUD
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    // Subjects panel
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 260
                        radius: root.cardR
                        color: hud.palette.rowAlt
                        border.width: 1
                        border.color: hud.palette.cardBorder

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 6

                            Text {
                                text: isEn ? "SUBJECTS" : "DERSLER"
                                color: hud.palette.textMuted
                                font.pixelSize: hud.fs(10)
                                font.bold: true
                                font.letterSpacing: 1
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 5
                                QQC2.TextField {
                                    id: newSubInput
                                    Layout.fillWidth: true
                                    height: 28
                                    placeholderText: isEn ? "New subject..." : "Yeni ders..."
                                    color: hud.palette.textPrimary
                                    font.pixelSize: hud.fs(11)
                                    background: Rectangle { radius: 6; color: hud.palette.subCardBg; border.width: 1; border.color: hud.palette.cardBorder }
                                    onAccepted: {
                                        if (text.trim().length > 0) {
                                            root.runBook(["book-add-subject", text.trim(), root.newSubjectColor], "");
                                            text = "";
                                        }
                                    }
                                }
                                Rectangle {
                                    width: 30; height: 28; radius: 6; color: hud.palette.accent
                                    Text { anchors.centerIn: parent; text: "+"; color: hud.palette.onAccent; font.pixelSize: hud.fs(14); font.bold: true }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (newSubInput.text.trim().length > 0) {
                                                root.runBook(["book-add-subject", newSubInput.text.trim(), root.newSubjectColor], "");
                                                newSubInput.text = "";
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
                                model: root.subjects
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool sel: root.manageSubjectId === String(modelData.id)
                                    width: ListView.view.width
                                    height: 28
                                    radius: 6
                                    color: sel ? Theme.rgba(hud.palette.accent, 0.20) : hud.palette.subCardBg
                                    border.width: sel ? 1 : 0
                                    border.color: hud.palette.accent
                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 6
                                        spacing: 6
                                        Rectangle { width: 8; height: 8; radius: 4; color: modelData.color || hud.palette.accent }
                                        Text {
                                            text: String(modelData.name || "")
                                            color: hud.palette.textPrimary
                                            font.pixelSize: hud.fs(11)
                                            font.bold: sel
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            text: "×"; color: "#F87171"; font.pixelSize: hud.fs(14); font.bold: true
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: root.runBook(["book-delete-subject", String(modelData.id)], "")
                                            }
                                        }
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        z: -1
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.manageSubjectId = String(modelData.id)
                                    }
                                }
                            }
                        }
                    }

                    // Topics panel
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 260
                        radius: root.cardR
                        color: hud.palette.rowAlt
                        border.width: 1
                        border.color: hud.palette.cardBorder

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 6

                            Text {
                                readonly property var sObj: root.subjectById(root.manageSubjectId)
                                text: (isEn ? "TOPICS: " : "KONULAR: ") + (sObj ? String(sObj.name).toUpperCase() : "-")
                                color: hud.palette.textMuted
                                font.pixelSize: hud.fs(10)
                                font.bold: true
                                font.letterSpacing: 1
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 5
                                QQC2.TextField {
                                    id: newTopInput
                                    Layout.fillWidth: true
                                    height: 28
                                    placeholderText: isEn ? "New topic..." : "Yeni konu..."
                                    color: hud.palette.textPrimary
                                    font.pixelSize: hud.fs(11)
                                    background: Rectangle { radius: 6; color: hud.palette.subCardBg; border.width: 1; border.color: hud.palette.cardBorder }
                                    onAccepted: {
                                        if (root.manageSubjectId && text.trim().length > 0) {
                                            root.runBook(["book-add-topic", root.manageSubjectId, text.trim()], "");
                                            text = "";
                                        }
                                    }
                                }
                                Rectangle {
                                    width: 30; height: 28; radius: 6; color: hud.palette.accent
                                    Text { anchors.centerIn: parent; text: "+"; color: hud.palette.onAccent; font.pixelSize: hud.fs(14); font.bold: true }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (root.manageSubjectId && newTopInput.text.trim().length > 0) {
                                                root.runBook(["book-add-topic", root.manageSubjectId, newTopInput.text.trim()], "");
                                                newTopInput.text = "";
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
                                model: root.manageTopicsModel
                                delegate: Rectangle {
                                    required property var modelData
                                    width: ListView.view.width
                                    height: 28
                                    radius: 6
                                    color: hud.palette.subCardBg
                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 6
                                        spacing: 6
                                        Text {
                                            text: String(modelData.name || "")
                                            color: hud.palette.textPrimary
                                            font.pixelSize: hud.fs(11)
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            text: "×"; color: "#F87171"; font.pixelSize: hud.fs(14); font.bold: true
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: root.runBook(["book-delete-topic", String(modelData.id)], "")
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
    }

    // ============================================================
    // QUESTION DETAIL & SPACED REVIEW OVERLAY
    // ============================================================
    Rectangle {
        visible: root.selectedQuestion !== null
        anchors.fill: parent
        z: 40
        radius: root.cardR
        color: Qt.rgba(0.02, 0.02, 0.03, 0.88)

        MouseArea {
            anchors.fill: parent
            onClicked: root.selectedQuestionId = ""
        }

        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width - 24, 760)
            height: Math.min(parent.height - 24, 520)
            radius: 12
            color: hud.palette.cardBg
            border.width: 1
            border.color: hud.palette.accent

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    readonly property var sObj: root.selectedQuestion ? root.subjectById(root.selectedQuestion.subjectId) : null
                    readonly property var tObj: root.selectedQuestion ? root.topicById(root.selectedQuestion.topicId) : null
                    Text {
                        text: (parent.sObj ? parent.sObj.name : "Genel") + (parent.tObj ? (" / " + parent.tObj.name) : "")
                        color: hud.palette.accent
                        font.pixelSize: hud.fs(12)
                        font.bold: true
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }
                    Text {
                        visible: root.selectedQuestion !== null
                        text: root.selectedQuestion
                            ? ((isEn ? "Reviews: " : "Tekrar: ") + (Number(root.selectedQuestion.reviewCount) || 0) + " · " + root.formatShortDate(root.selectedQuestion.nextReviewAt))
                            : ""
                        color: hud.palette.textMuted
                        font.pixelSize: hud.fs(10)
                        font.family: hud.palette.fontMono || "monospace"
                    }
                    Rectangle {
                        width: 26; height: 26; radius: 6
                        color: root.selectedQuestion && root.selectedQuestion.starred ? Qt.rgba(0.98, 0.75, 0.14, 0.25) : hud.palette.buttonBg
                        border.width: 1
                        border.color: root.selectedQuestion && root.selectedQuestion.starred ? "#FBBF24" : hud.palette.cardBorder
                        Text { anchors.centerIn: parent; text: "★"; color: root.selectedQuestion && root.selectedQuestion.starred ? "#FBBF24" : hud.palette.textSecondary; font.pixelSize: hud.fs(13) }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: if (root.selectedQuestion) root.saveSelectedQuestion({ starred: !root.selectedQuestion.starred })
                        }
                    }
                    Rectangle {
                        height: 26; width: solLbl.implicitWidth + 12; radius: 6
                        color: root.selectedQuestion && root.selectedQuestion.solved ? Qt.rgba(0.13, 0.77, 0.37, 0.22) : hud.palette.buttonBg
                        border.width: 1
                        border.color: root.selectedQuestion && root.selectedQuestion.solved ? "#22C55E" : hud.palette.cardBorder
                        Text { id: solLbl; anchors.centerIn: parent; text: isEn ? "✓ Solved" : "✓ Çözüldü"; color: root.selectedQuestion && root.selectedQuestion.solved ? "#22C55E" : hud.palette.textSecondary; font.pixelSize: hud.fs(10); font.bold: true }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: if (root.selectedQuestion) root.saveSelectedQuestion({ solved: !root.selectedQuestion.solved })
                        }
                    }
                    Rectangle {
                        width: 26; height: 26; radius: 6
                        color: Qt.rgba(0.95, 0.25, 0.25, 0.18)
                        border.width: 1; border.color: "#EF4444"
                        Text { anchors.centerIn: parent; text: "🗑"; color: "#F87171"; font.pixelSize: hud.fs(12) }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: if (root.selectedQuestion) root.runBook(["book-delete-question", String(root.selectedQuestion.id)], "")
                        }
                    }
                    Rectangle {
                        width: 26; height: 26; radius: 6; color: hud.palette.buttonBg
                        Text { anchors.centerIn: parent; text: "×"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(14) }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.selectedQuestionId = "" }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10

                    // Image view (click to zoom full-screen inside tab)
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 8
                        color: Qt.rgba(0, 0, 0, 0.35)
                        clip: true

                        Image {
                            anchors.fill: parent
                            anchors.margins: 6
                            source: root.selectedQuestion ? String(root.selectedQuestion.imageUrl || "") : ""
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            cache: false
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (root.selectedQuestion && root.selectedQuestion.imageUrl) root.previewImageUrl = String(root.selectedQuestion.imageUrl)
                        }
                    }

                    // Editable metadata & review controls
                    ColumnLayout {
                        Layout.preferredWidth: Math.min(260, parent.width * 0.42)
                        Layout.fillHeight: true
                        spacing: 6

                        Text { text: isEn ? "Answer" : "Doğru Cevap"; color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true }
                        QQC2.TextField {
                            id: detailAnswerField
                            Layout.fillWidth: true
                            height: 28
                            placeholderText: isEn ? "e.g. C" : "Örn: C"
                            color: hud.palette.textPrimary
                            font.pixelSize: hud.fs(12)
                            background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                        }

                        Text { text: isEn ? "Mistake Reason" : "Hata Sebebi"; color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true }
                        QQC2.TextField {
                            id: detailReasonField
                            Layout.fillWidth: true
                            height: 28
                            placeholderText: isEn ? "Concept gap, carelessness..." : "Dikkat hatası, bilgi eksiği..."
                            color: hud.palette.textPrimary
                            font.pixelSize: hud.fs(11)
                            background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                        }

                        Text { text: isEn ? "Solution / Note" : "Çözüm / Not"; color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true }
                        QQC2.ScrollView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            QQC2.TextArea {
                                id: detailNoteArea
                                placeholderText: isEn ? "Key hint or solution steps..." : "Çözüm ipucu veya hatırlatma..."
                                color: hud.palette.textPrimary
                                font.pixelSize: hud.fs(11)
                                wrapMode: TextEdit.Wrap
                                selectByMouse: true
                                background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 30
                            radius: 7
                            color: hud.palette.accent
                            Text { anchors.centerIn: parent; text: isEn ? "Save Changes" : "Bilgileri Kaydet"; color: hud.palette.onAccent; font.pixelSize: hud.fs(11); font.bold: true }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.saveSelectedQuestion(null);
                                    root.showStatus(isEn ? "Question updated" : "Soru güncellendi", false);
                                }
                            }
                        }

                        Text { text: isEn ? "Spaced Review" : "Aralıklı Tekrar"; color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Repeater {
                                model: [
                                    { d: 0, tr: "Tekrar", en: "Again", col: "#EF4444" },
                                    { d: 1, tr: "Zor 1g", en: "1d",    col: "#F59E0B" },
                                    { d: 3, tr: "İyi 3g", en: "3d",    col: hud.palette.accent },
                                    { d: 7, tr: "Kolay 7g", en: "7d",  col: "#22C55E" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    height: 26
                                    radius: 5
                                    color: Theme.rgba(modelData.col, 0.18)
                                    border.width: 1
                                    border.color: modelData.col
                                    Text {
                                        anchors.centerIn: parent
                                        text: root.isEn ? modelData.en : modelData.tr
                                        color: modelData.col
                                        font.pixelSize: hud.fs(9)
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.rateSelectedQuestion(modelData.d)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Full-size image lightbox
    Rectangle {
        visible: root.previewImageUrl.length > 0
        anchors.fill: parent
        z: 60
        radius: root.cardR
        color: Qt.rgba(0, 0, 0, 0.92)

        Image {
            anchors.fill: parent
            anchors.margins: 18
            source: root.previewImageUrl
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            cache: false
        }
        Rectangle {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 12
            width: 32; height: 32; radius: 8
            color: hud.palette.cardBg
            border.width: 1; border.color: hud.palette.cardBorder
            Text { anchors.centerIn: parent; text: "×"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(16); font.bold: true }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.previewImageUrl = ""
        }
    }
}
