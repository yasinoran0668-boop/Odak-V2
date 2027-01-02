import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import "../code/Theme.js" as Theme

Rectangle {
    id: pdfRoot
    required property var hud
    property var subjects: []
    property var topics: []
    property var tests: []
    property var questions: []
    property var notes: []
    property string mode: "questions" // "questions" | "notes"

    signal closed()
    signal exportRequested(string mode, string optsJson)

    readonly property bool isEn: hud.uiLang === "en"
    readonly property int cardR: Math.max(6, Math.min(14, Number(hud.palette.cardRadius) || 9))

    visible: false
    anchors.fill: parent
    z: 48
    radius: cardR
    color: Qt.rgba(0.02, 0.02, 0.03, 0.88)

    property string scope: "all"
    property string testId: ""
    property string filterMode: "all" // "all" | "due" | "star"
    property int spacingMm: 20
    property string gridStyle: "dots" // "dots" | "grid" | "lined" | "blank"
    property string pdfTheme: "light" // "light" | "dark"
    property bool includeCover: true
    property bool includeAnswerKey: true
    property bool newPagePerTopic: false
    property bool showDivider: true
    property bool excludeSolved: false
    property bool openAfter: true

    function openForMode(m, initScope) {
        mode = (m === "notes") ? "notes" : "questions";
        scope = initScope || "all";
        testId = "";
        visible = true;
    }

    readonly property var scopeModel: {
        var out = [{ id: "all", label: isEn ? "All Subjects & Topics" : "Tüm Dersler ve Konular" }];
        for (var i = 0; i < subjects.length; i++) {
            var s = subjects[i];
            out.push({ id: "sub:" + String(s.id), label: (isEn ? "Subject: " : "Ders: ") + String(s.name) });
            for (var j = 0; j < topics.length; j++) {
                var t = topics[j];
                if (String(t.subjectId) === String(s.id)) {
                    out.push({ id: "top:" + String(t.id), label: "   ↳ " + String(s.name) + " / " + String(t.name) });
                }
            }
        }
        return out;
    }

    readonly property var testModel: {
        var out = [{ id: "", name: isEn ? "All Tests" : "Tüm Testler" }];
        var topId = scope.indexOf("top:") === 0 ? scope.slice(4) : "";
        var subId = scope.indexOf("sub:") === 0 ? scope.slice(4) : "";
        for (var i = 0; i < tests.length; i++) {
            var tst = tests[i];
            if (topId && String(tst.topicId) !== topId) continue;
            if (subId) {
                var belongs = false;
                for (var k = 0; k < topics.length; k++) {
                    if (String(topics[k].id) === String(tst.topicId) && String(topics[k].subjectId) === subId) {
                        belongs = true; break;
                    }
                }
                if (!belongs) continue;
            }
            out.push({ id: String(tst.id), name: String(tst.name) });
        }
        return out;
    }

    readonly property int matchingCount: {
        var c = 0;
        var nowMs = Date.now();
        if (mode === "questions") {
            for (var i = 0; i < questions.length; i++) {
                var q = questions[i];
                if (scope.indexOf("sub:") === 0 && scope.slice(4) !== String(q.subjectId)) continue;
                if (scope.indexOf("top:") === 0 && scope.slice(4) !== String(q.topicId)) continue;
                if (testId && String(q.testId || "") !== testId) continue;
                if (excludeSolved && q.solved) continue;
                if (filterMode === "due" && (q.solved || Number(q.nextReviewAt || 0) > nowMs)) continue;
                if (filterMode === "star" && !q.starred) continue;
                c++;
            }
        } else {
            for (var j = 0; j < notes.length; j++) {
                var n = notes[j];
                var hasBody = String(n.content || "").trim().length > 0 || (n.images && n.images.length > 0) || (n.folders && n.folders.length > 0);
                if (!hasBody) continue;
                if (scope.indexOf("sub:") === 0 && scope.slice(4) !== String(n.subjectId)) continue;
                if (scope.indexOf("top:") === 0 && scope.slice(4) !== String(n.topicId)) continue;
                c++;
            }
        }
        return c;
    }

    MouseArea {
        anchors.fill: parent
        onClicked: pdfRoot.closed()
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(parent.width - 24, 540)
        height: Math.min(parent.height - 24, pdfRoot.mode === "questions" ? 500 : 340)
        radius: 12
        color: hud.palette.cardBg
        border.width: 1
        border.color: hud.palette.accent

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 8

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text {
                    text: pdfRoot.mode === "questions"
                        ? (isEn ? "📄 EXPORT QUESTION BOOK PDF" : "📄 SORU KİTABI PDF OLUŞTUR")
                        : (isEn ? "📄 EXPORT STUDY NOTES PDF" : "📄 DERS NOTLARI PDF OLUŞTUR")
                    color: hud.palette.textPrimary
                    font.pixelSize: hud.fs(13)
                    font.bold: true
                    Layout.fillWidth: true
                }
                Rectangle {
                    width: 26; height: 26; radius: 6; color: hud.palette.buttonBg
                    Text { anchors.centerIn: parent; text: "×"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(14) }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pdfRoot.closed() }
                }
            }

            QQC2.ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: availableWidth
                QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                ColumnLayout {
                    width: Math.max(220, parent.width - 6)
                    spacing: 8

                    Text { text: isEn ? "Scope (Subject / Topic)" : "Kapsam (Ders / Konu)"; color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true }
                    QQC2.ComboBox {
                        Layout.fillWidth: true
                        height: 28
                        model: pdfRoot.scopeModel
                        textRole: "label"
                        currentIndex: {
                            for (var i = 0; i < pdfRoot.scopeModel.length; i++) {
                                if (pdfRoot.scopeModel[i].id === pdfRoot.scope) return i;
                            }
                            return 0;
                        }
                        onActivated: function(idx) {
                            if (pdfRoot.scopeModel[idx]) {
                                pdfRoot.scope = pdfRoot.scopeModel[idx].id;
                                pdfRoot.testId = "";
                            }
                        }
                    }

                    // Question-specific filters & solution grid
                    ColumnLayout {
                        visible: pdfRoot.mode === "questions"
                        Layout.fillWidth: true
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 3
                                Text { text: isEn ? "Test Filter" : "Test Seçimi"; color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true }
                                QQC2.ComboBox {
                                    Layout.fillWidth: true
                                    height: 28
                                    model: pdfRoot.testModel
                                    textRole: "name"
                                    currentIndex: {
                                        for (var i = 0; i < pdfRoot.testModel.length; i++) {
                                            if (pdfRoot.testModel[i].id === pdfRoot.testId) return i;
                                        }
                                        return 0;
                                    }
                                    onActivated: function(idx) {
                                        if (pdfRoot.testModel[idx]) pdfRoot.testId = pdfRoot.testModel[idx].id;
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 3
                                Text { text: isEn ? "Question Filter" : "Özel Filtre"; color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true }
                                QQC2.ComboBox {
                                    Layout.fillWidth: true
                                    height: 28
                                    readonly property var fltList: [
                                        { id: "all", label: isEn ? "All Questions" : "Tüm Sorular" },
                                        { id: "due", label: isEn ? "Due Today" : "Bugün Tekrar Edilecek" },
                                        { id: "star", label: isEn ? "Starred Only" : "Sadece Yıldızlılar" }
                                    ]
                                    model: fltList
                                    textRole: "label"
                                    currentIndex: pdfRoot.filterMode === "due" ? 1 : (pdfRoot.filterMode === "star" ? 2 : 0)
                                    onActivated: function(idx) {
                                        if (fltList[idx]) pdfRoot.filterMode = fltList[idx].id;
                                    }
                                }
                            }
                        }

                        Text { text: isEn ? "Solution Space Height" : "Soru Altı Çözüm Boşluğu"; color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 5
                            Repeater {
                                model: [
                                    { mm: 6,  tr: "Kompakt (6mm)",  en: "Compact (6mm)" },
                                    { mm: 20, tr: "Standart (20mm)", en: "Standard (20mm)" },
                                    { mm: 35, tr: "Geniş (35mm)",    en: "Wide (35mm)" },
                                    { mm: 55, tr: "Çok Geniş (55mm)", en: "Extra (55mm)" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool sel: pdfRoot.spacingMm === modelData.mm
                                    Layout.fillWidth: true
                                    height: 26; radius: 6
                                    color: sel ? Theme.rgba(hud.palette.accent, 0.22) : hud.palette.buttonBg
                                    border.width: 1; border.color: sel ? hud.palette.accent : hud.palette.cardBorder
                                    Text {
                                        anchors.centerIn: parent
                                        text: pdfRoot.isEn ? modelData.en : modelData.tr
                                        color: sel ? hud.palette.accent : hud.palette.textSecondary
                                        font.pixelSize: hud.fs(9); font.bold: sel
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pdfRoot.spacingMm = modelData.mm }
                                }
                            }
                        }

                        Text { text: isEn ? "Solution Grid Background" : "Çözüm Alanı Zemini"; color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 5
                            Repeater {
                                model: [
                                    { id: "dots",  tr: "Noktalı", en: "Dots" },
                                    { id: "grid",  tr: "Kareli",  en: "Grid" },
                                    { id: "lined", tr: "Çizgili", en: "Lined" },
                                    { id: "blank", tr: "Düz",     en: "Blank" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool sel: pdfRoot.gridStyle === modelData.id
                                    Layout.fillWidth: true
                                    height: 26; radius: 6
                                    color: sel ? Theme.rgba(hud.palette.accent, 0.22) : hud.palette.buttonBg
                                    border.width: 1; border.color: sel ? hud.palette.accent : hud.palette.cardBorder
                                    Text {
                                        anchors.centerIn: parent
                                        text: pdfRoot.isEn ? modelData.en : modelData.tr
                                        color: sel ? hud.palette.accent : hud.palette.textSecondary
                                        font.pixelSize: hud.fs(10); font.bold: sel
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pdfRoot.gridStyle = modelData.id }
                                }
                            }
                        }
                    }

                    // Theme selection (both modes)
                    Text { text: isEn ? "PDF Page Theme" : "PDF Sayfa Teması"; color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Repeater {
                            model: [
                                { id: "light", tr: "☀ Açık Tema (Baskı)", en: "☀ Light (Print)" },
                                { id: "dark",  tr: "🌙 Koyu Tema (Tablet/Ekran)", en: "🌙 Dark (Tablet)" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool sel: pdfRoot.pdfTheme === modelData.id
                                Layout.fillWidth: true
                                height: 28; radius: 6
                                color: sel ? Theme.rgba(hud.palette.accent, 0.22) : hud.palette.buttonBg
                                border.width: 1; border.color: sel ? hud.palette.accent : hud.palette.cardBorder
                                Text {
                                    anchors.centerIn: parent
                                    text: pdfRoot.isEn ? modelData.en : modelData.tr
                                    color: sel ? hud.palette.accent : hud.palette.textSecondary
                                    font.pixelSize: hud.fs(10); font.bold: sel
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pdfRoot.pdfTheme = modelData.id }
                            }
                        }
                    }

                    // Checkboxes
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 8
                        rowSpacing: 2

                        QQC2.CheckBox {
                            checked: pdfRoot.includeCover
                            text: isEn ? "Cover & Contents" : "Kapak ve İçindekiler"
                            font.pixelSize: hud.fs(10)
                            onToggled: pdfRoot.includeCover = checked
                        }
                        QQC2.CheckBox {
                            visible: pdfRoot.mode === "questions"
                            checked: pdfRoot.includeAnswerKey
                            text: isEn ? "Answer Key Page" : "Sonda Cevap Anahtarı"
                            font.pixelSize: hud.fs(10)
                            onToggled: pdfRoot.includeAnswerKey = checked
                        }
                        QQC2.CheckBox {
                            visible: pdfRoot.mode === "questions"
                            checked: pdfRoot.newPagePerTopic
                            text: isEn ? "New Page Per Topic" : "Konu Değişince Yeni Sayfa"
                            font.pixelSize: hud.fs(10)
                            onToggled: pdfRoot.newPagePerTopic = checked
                        }
                        QQC2.CheckBox {
                            visible: pdfRoot.mode === "questions"
                            checked: pdfRoot.excludeSolved
                            text: isEn ? "Exclude Solved" : "Çözülenleri Hariç Tut"
                            font.pixelSize: hud.fs(10)
                            onToggled: pdfRoot.excludeSolved = checked
                        }
                        QQC2.CheckBox {
                            checked: pdfRoot.openAfter
                            text: isEn ? "Open File After Export" : "Oluşturduktan Sonra Aç"
                            font.pixelSize: hud.fs(10)
                            onToggled: pdfRoot.openAfter = checked
                        }
                    }
                }
            }

            // Footer summary + Export CTA
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text {
                    text: pdfRoot.mode === "questions"
                        ? (pdfRoot.matchingCount + (isEn ? " questions matched" : " soru kitaba eklenecek"))
                        : (pdfRoot.matchingCount + (isEn ? " notes matched" : " konu notu eklenecek"))
                    color: pdfRoot.matchingCount > 0 ? hud.palette.accent : "#EF4444"
                    font.pixelSize: hud.fs(11)
                    font.bold: true
                    Layout.fillWidth: true
                }
                Rectangle {
                    height: 32; width: cancelPdfLbl.implicitWidth + 16; radius: 7
                    color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                    Text { id: cancelPdfLbl; anchors.centerIn: parent; text: isEn ? "Cancel" : "İptal"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(11) }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pdfRoot.closed() }
                }
                Rectangle {
                    height: 32; width: goPdfLbl.implicitWidth + 20; radius: 7
                    color: pdfRoot.matchingCount > 0 ? hud.palette.accent : hud.palette.buttonBg
                    opacity: pdfRoot.matchingCount > 0 ? 1.0 : 0.45
                    Text {
                        id: goPdfLbl; anchors.centerIn: parent
                        text: isEn ? "Generate PDF / Book" : "PDF / Kitap Oluştur"
                        color: pdfRoot.matchingCount > 0 ? hud.palette.onAccent : hud.palette.textMuted
                        font.pixelSize: hud.fs(11); font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (pdfRoot.matchingCount <= 0) return;
                            var opts = {
                                scope: pdfRoot.scope,
                                testId: pdfRoot.testId,
                                filterMode: pdfRoot.filterMode,
                                spacingMm: pdfRoot.spacingMm,
                                gridStyle: pdfRoot.gridStyle,
                                theme: pdfRoot.pdfTheme,
                                includeCover: pdfRoot.includeCover,
                                includeAnswerKey: pdfRoot.includeAnswerKey,
                                newPagePerTopic: pdfRoot.newPagePerTopic,
                                showDivider: pdfRoot.showDivider,
                                excludeSolved: pdfRoot.excludeSolved,
                                openAfter: pdfRoot.openAfter
                            };
                            pdfRoot.exportRequested(pdfRoot.mode, JSON.stringify(opts));
                            pdfRoot.closed();
                        }
                    }
                }
            }
        }
    }
}
