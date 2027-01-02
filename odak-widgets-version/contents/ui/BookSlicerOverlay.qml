import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Dialogs as Dialogs
import "../code/Theme.js" as Theme
import "../code/BookImageProc.js" as BookImageProc

Rectangle {
    id: slicerRoot
    required property var hud
    property var subjects: []
    property var topics: []
    property var tests: []
    property string initialSubjectId: ""
    property string initialTopicId: ""
    property string initialTestId: ""
    property string initialFilterMode: "clean_marks"

    signal closed()
    signal requestSpectaclePage()
    signal questionSliced(string sid, string tid, string testId, string filterMode, string origPath, string procPath)

    readonly property bool isEn: hud.uiLang === "en"
    readonly property int cardR: Math.max(6, Math.min(14, Number(hud.palette.cardRadius) || 9))

    visible: false
    anchors.fill: parent
    z: 46
    radius: cardR
    color: Qt.rgba(0.02, 0.02, 0.03, 0.90)

    property string targetSubjectId: ""
    property string targetTopicId: ""
    property string targetTestId: ""
    property string targetFilterMode: "clean_marks"

    property string pageUrl: ""
    property bool pageReady: false
    property int pageW: 1
    property int pageH: 1
    property var pendingPageOp: null // { type: "init" | "restore", ... }

    property var currentRect: null // { x, y, w, h }
    property var savedRects: []    // [{ x, y, w, h, num }]
    property bool dragging: false
    property real dragStartX: 0
    property real dragStartY: 0
    property int cutCount: 0

    // Slice output job state
    property int sliceW: 1
    property int sliceH: 1
    property var activeSliceJob: null
    property bool slicingBusy: false

    readonly property var topicsForTargetSub: {
        var out = [];
        for (var i = 0; i < topics.length; i++) {
            if (String(topics[i].subjectId) === targetSubjectId) out.push(topics[i]);
        }
        return out;
    }

    readonly property var testsForTargetTopic: {
        var out = [{ id: "", name: isEn ? "No Test" : "Test Yok" }];
        for (var i = 0; i < tests.length; i++) {
            if (String(tests[i].topicId) === targetTopicId) out.push(tests[i]);
        }
        return out;
    }

    function openWithDefaults() {
        targetSubjectId = initialSubjectId || (subjects.length > 0 ? String(subjects[0].id) : "");
        var tops = topicsForTargetSub;
        var okT = false;
        for (var i = 0; i < tops.length; i++) {
            if (String(tops[i].id) === initialTopicId) { okT = true; break; }
        }
        targetTopicId = okT ? initialTopicId : (tops.length > 0 ? String(tops[0].id) : "");
        targetTestId = initialTestId || "";
        targetFilterMode = initialFilterMode || "clean_marks";
        currentRect = null;
        savedRects = [];
        cutCount = 0;
        slicingBusy = false;
        visible = true;
    }

    function loadPageUrl(urlStr) {
        var u = String(urlStr || "");
        if (!u) return;
        if (pageUrl && pageUrl !== u && pageSourceCanvas.isImageLoaded(pageUrl)) {
            pageSourceCanvas.unloadImage(pageUrl);
        }
        pageUrl = u;
        pageReady = false;
        currentRect = null;
        savedRects = [];
        cutCount = 0;
        if (pageSourceCanvas.isImageLoaded(u) && pageMetaImg.status === Image.Ready) {
            initPageCanvas();
        } else {
            pageSourceCanvas.loadImage(u);
        }
    }

    function tryStartPage() {
        if (!pageUrl || pageReady) return;
        if (pageMetaImg.status === Image.Ready && pageSourceCanvas.isImageLoaded(pageUrl)) {
            initPageCanvas();
        }
    }

    function initPageCanvas() {
        var natW = Math.max(1, pageMetaImg.implicitWidth || 1000);
        var natH = Math.max(1, pageMetaImg.implicitHeight || 1400);
        var maxDim = 1500;
        var sc = Math.min(1, maxDim / Math.max(natW, natH));
        var tw = Math.max(1, Math.round(natW * sc));
        var th = Math.max(1, Math.round(natH * sc));
        pageW = tw;
        pageH = th;
        pendingPageOp = { type: "init", url: pageUrl, w: tw, h: th };
        pageSourceCanvas.requestPaint();
    }

    function rotatePage90() {
        if (!pageReady || slicingBusy) return;
        var ctx = pageSourceCanvas.getContext("2d");
        if (!ctx) return;
        var oldW = pageW;
        var oldH = pageH;
        var srcImg = ctx.getImageData(0, 0, oldW, oldH);
        var s = srcImg.data;
        var newW = oldH;
        var newH = oldW;
        var dst = new Uint8ClampedArray(newW * newH * 4);
        for (var y = 0; y < oldH; y++) {
            for (var x = 0; x < oldW; x++) {
                var si = (y * oldW + x) * 4;
                var nx = oldH - 1 - y;
                var ny = x;
                var di = (ny * newW + nx) * 4;
                dst[di] = s[si];
                dst[di + 1] = s[si + 1];
                dst[di + 2] = s[si + 2];
                dst[di + 3] = s[si + 3];
            }
        }
        pageW = newW;
        pageH = newH;
        currentRect = null;
        savedRects = [];
        pendingPageOp = { type: "restore", w: newW, h: newH, data: dst };
        pageSourceCanvas.requestPaint();
    }

    function sliceAndAddCurrentRect() {
        if (!pageReady || !currentRect || currentRect.w < 16 || currentRect.h < 16 || slicingBusy) return;
        if (!targetSubjectId || !targetTopicId) {
            if (hud && hud.showToast) hud.showToast(isEn ? "Select subject and topic first" : "Önce ders ve konu seç");
            return;
        }
        var ctx = pageSourceCanvas.getContext("2d");
        if (!ctx) return;
        var cx = Math.max(0, Math.min(pageW - 1, Math.round(currentRect.x)));
        var cy = Math.max(0, Math.min(pageH - 1, Math.round(currentRect.y)));
        var cw = Math.max(16, Math.min(pageW - cx, Math.round(currentRect.w)));
        var ch = Math.max(16, Math.min(pageH - cy, Math.round(currentRect.h)));

        var cropImg = ctx.getImageData(cx, cy, cw, ch);
        var origCopy = new Uint8ClampedArray(cropImg.data);
        var ts = Date.now();
        slicingBusy = true;
        sliceW = cw;
        sliceH = ch;
        activeSliceJob = {
            rect: { x: cx, y: cy, w: cw, h: ch, num: cutCount + 1 },
            origPixels: origCopy,
            w: cw,
            h: ch,
            sid: targetSubjectId,
            tid: targetTopicId,
            testId: targetTestId,
            filterMode: targetFilterMode,
            origPath: "/tmp/odak-book-sl-orig-" + ts + ".png",
            procPath: "/tmp/odak-book-sl-proc-" + ts + ".png",
            stage: "orig"
        };
        sliceOrigCanvas.requestPaint();
    }

    Dialogs.FileDialog {
        id: pageFileDialog
        title: isEn ? "Select Full Page Photo" : "Tam Sayfa Fotoğrafı Seç"
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp *.bmp)", "All files (*)"]
        onAccepted: {
            if (selectedFile && selectedFile.toString().length > 0) {
                slicerRoot.loadPageUrl(selectedFile.toString());
            }
        }
    }

    // Hidden worker canvases (kept visible:true inside 1x1 clipped item)
    Item {
        width: 1; height: 1; clip: true; opacity: 0.001
        Image {
            id: pageMetaImg
            source: slicerRoot.pageUrl
            asynchronous: false
            cache: false
            onStatusChanged: slicerRoot.tryStartPage()
        }
        Canvas {
            id: sliceOrigCanvas
            width: Math.max(1, slicerRoot.sliceW)
            height: Math.max(1, slicerRoot.sliceH)
            renderTarget: Canvas.Image
            onPaint: {
                var job = slicerRoot.activeSliceJob;
                if (!job || job.stage !== "orig") return;
                var ctx = getContext("2d");
                if (!ctx) return;
                var img = ctx.createImageData(job.w, job.h);
                img.data.set(job.origPixels);
                ctx.putImageData(img, 0, 0);
            }
            onPainted: {
                var job = slicerRoot.activeSliceJob;
                if (!job || job.stage !== "orig") return;
                sliceOrigCanvas.save(job.origPath);
                job.stage = "proc";
                sliceProcCanvas.requestPaint();
            }
        }
        Canvas {
            id: sliceProcCanvas
            width: Math.max(1, slicerRoot.sliceW)
            height: Math.max(1, slicerRoot.sliceH)
            renderTarget: Canvas.Image
            onPaint: {
                var job = slicerRoot.activeSliceJob;
                if (!job || job.stage !== "proc") return;
                var ctx = getContext("2d");
                if (!ctx) return;
                var img = ctx.createImageData(job.w, job.h);
                img.data.set(job.origPixels);
                BookImageProc.applyPaperFilterToImageData(img, job.filterMode, 65, true);
                ctx.putImageData(img, 0, 0);
            }
            onPainted: {
                var job = slicerRoot.activeSliceJob;
                if (!job || job.stage !== "proc") return;
                sliceProcCanvas.save(job.procPath);
                var list = slicerRoot.savedRects.slice();
                list.push(job.rect);
                slicerRoot.savedRects = list;
                slicerRoot.cutCount = slicerRoot.cutCount + 1;
                slicerRoot.currentRect = null;
                slicerRoot.activeSliceJob = null;
                slicerRoot.slicingBusy = false;
                pageOverlayCanvas.requestPaint();
                slicerRoot.questionSliced(job.sid, job.tid, job.testId, job.filterMode, job.origPath, job.procPath);
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: slicerRoot.closed()
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(parent.width - 20, 920)
        height: Math.min(parent.height - 20, 600)
        radius: 12
        color: hud.palette.cardBg
        border.width: 1
        border.color: hud.palette.accent

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            // Header bar
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: isEn ? "✂ PAGE SLICER MODE" : "✂ SAYFA DOĞRAMA MODU"
                    color: hud.palette.textPrimary
                    font.pixelSize: hud.fs(13)
                    font.bold: true
                    font.letterSpacing: 0.6
                }
                Rectangle {
                    visible: slicerRoot.cutCount > 0
                    height: 20; width: cutBadgeLbl.implicitWidth + 12; radius: 5
                    color: Qt.rgba(0.13, 0.77, 0.37, 0.20)
                    border.width: 1; border.color: "#22C55E"
                    Text {
                        id: cutBadgeLbl; anchors.centerIn: parent
                        text: slicerRoot.cutCount + (isEn ? " sliced" : " soru kesildi")
                        color: "#22C55E"; font.pixelSize: hud.fs(10); font.bold: true
                    }
                }
                Item { Layout.fillWidth: true }
                Rectangle {
                    width: 28; height: 26; radius: 6; color: hud.palette.buttonBg
                    Text { anchors.centerIn: parent; text: "×"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(15) }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: slicerRoot.closed() }
                }
            }

            // Target selectors & source buttons
            Flow {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    height: 28; width: pFileLbl.implicitWidth + 14; radius: 6
                    color: Theme.rgba(hud.palette.accent, 0.16)
                    border.width: 1; border.color: hud.palette.accent
                    Text { id: pFileLbl; anchors.centerIn: parent; text: isEn ? "📂 Select Page" : "📂 Sayfa Seç"; color: hud.palette.accent; font.pixelSize: hud.fs(10); font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pageFileDialog.open() }
                }

                Rectangle {
                    height: 28; width: pSpecLbl.implicitWidth + 14; radius: 6
                    color: hud.palette.accent
                    Text { id: pSpecLbl; anchors.centerIn: parent; text: isEn ? "📷 Spectacle Page" : "📷 Spectacle Sayfa Yakala"; color: hud.palette.onAccent; font.pixelSize: hud.fs(10); font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: slicerRoot.requestSpectaclePage() }
                }

                Rectangle {
                    visible: slicerRoot.pageReady
                    height: 28; width: pRotLbl.implicitWidth + 12; radius: 6
                    color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                    Text { id: pRotLbl; anchors.centerIn: parent; text: "↻ 90°"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(10); font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: slicerRoot.rotatePage90() }
                }

                QQC2.ComboBox {
                    width: 122; height: 28
                    model: slicerRoot.subjects
                    textRole: "name"
                    currentIndex: {
                        for (var i = 0; i < slicerRoot.subjects.length; i++) {
                            if (String(slicerRoot.subjects[i].id) === slicerRoot.targetSubjectId) return i;
                        }
                        return 0;
                    }
                    onActivated: function(idx) {
                        if (slicerRoot.subjects[idx]) {
                            slicerRoot.targetSubjectId = String(slicerRoot.subjects[idx].id);
                            var tops = slicerRoot.topicsForTargetSub;
                            slicerRoot.targetTopicId = tops.length > 0 ? String(tops[0].id) : "";
                            slicerRoot.targetTestId = "";
                        }
                    }
                }

                QQC2.ComboBox {
                    width: 132; height: 28
                    model: slicerRoot.topicsForTargetSub
                    textRole: "name"
                    currentIndex: {
                        for (var i = 0; i < slicerRoot.topicsForTargetSub.length; i++) {
                            if (String(slicerRoot.topicsForTargetSub[i].id) === slicerRoot.targetTopicId) return i;
                        }
                        return 0;
                    }
                    onActivated: function(idx) {
                        if (slicerRoot.topicsForTargetSub[idx]) {
                            slicerRoot.targetTopicId = String(slicerRoot.topicsForTargetSub[idx].id);
                            slicerRoot.targetTestId = "";
                        }
                    }
                }

                QQC2.ComboBox {
                    width: 112; height: 28
                    model: slicerRoot.testsForTargetTopic
                    textRole: "name"
                    currentIndex: {
                        for (var i = 0; i < slicerRoot.testsForTargetTopic.length; i++) {
                            if (String(slicerRoot.testsForTargetTopic[i].id) === slicerRoot.targetTestId) return i;
                        }
                        return 0;
                    }
                    onActivated: function(idx) {
                        if (slicerRoot.testsForTargetTopic[idx]) {
                            slicerRoot.targetTestId = String(slicerRoot.testsForTargetTopic[idx].id);
                        }
                    }
                }

                QQC2.ComboBox {
                    width: 138; height: 28
                    model: BookImageProc.FILTER_MODES
                    textRole: slicerRoot.isEn ? "en" : "tr"
                    currentIndex: {
                        for (var i = 0; i < BookImageProc.FILTER_MODES.length; i++) {
                            if (BookImageProc.FILTER_MODES[i].id === slicerRoot.targetFilterMode) return i;
                        }
                        return 0;
                    }
                    onActivated: function(idx) {
                        if (BookImageProc.FILTER_MODES[idx]) {
                            slicerRoot.targetFilterMode = BookImageProc.FILTER_MODES[idx].id;
                        }
                    }
                }
            }

            // Interactive Page Canvas Area
            Rectangle {
                id: pageViewport
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 8
                color: Qt.rgba(0, 0, 0, 0.38)
                border.width: 1
                border.color: hud.palette.cardBorder
                clip: true

                readonly property real fitScale: Math.min(
                    Math.max(10, width - 14) / Math.max(1, slicerRoot.pageW),
                    Math.max(10, height - 14) / Math.max(1, slicerRoot.pageH)
                )
                readonly property real fitW: Math.max(1, slicerRoot.pageW * fitScale)
                readonly property real fitH: Math.max(1, slicerRoot.pageH * fitScale)

                ColumnLayout {
                    visible: !slicerRoot.pageReady
                    anchors.centerIn: parent
                    spacing: 8
                    width: Math.min(parent.width - 40, 360)
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: isEn ? "Load a test page to slice multiple questions" : "Birden fazla soru kesmek için tam sayfa fotoğrafı yükle"
                        color: hud.palette.textPrimary
                        font.pixelSize: hud.fs(12); font.bold: true
                        horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: isEn
                            ? "Drag a box over each question on the page and click 'Add Selected Question' sequentially."
                            : "Sayfa üzerinde her soruyu fareyle dikdörtgen içine alıp sırayla 'Seçili Soruyu Ekle' düğmesine bas."
                        color: hud.palette.textMuted
                        font.pixelSize: hud.fs(11)
                        horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                }

                Item {
                    visible: slicerRoot.pageReady
                    anchors.centerIn: parent
                    width: pageViewport.fitW
                    height: pageViewport.fitH

                    Canvas {
                        id: pageSourceCanvas
                        width: Math.max(1, slicerRoot.pageW)
                        height: Math.max(1, slicerRoot.pageH)
                        transformOrigin: Item.TopLeft
                        scale: pageViewport.fitScale
                        renderTarget: Canvas.Image
                        onImageLoaded: slicerRoot.tryStartPage()
                        onPaint: {
                            var op = slicerRoot.pendingPageOp;
                            if (!op) return;
                            slicerRoot.pendingPageOp = null;
                            var ctx = getContext("2d");
                            if (!ctx) return;
                            if (op.type === "init") {
                                ctx.fillStyle = "#ffffff";
                                ctx.fillRect(0, 0, op.w, op.h);
                                ctx.drawImage(op.url, 0, 0, op.w, op.h);
                                slicerRoot.pageReady = true;
                            } else if (op.type === "restore") {
                                var imgData = ctx.createImageData(op.w, op.h);
                                imgData.data.set(op.data);
                                ctx.putImageData(imgData, 0, 0);
                            }
                            pageOverlayCanvas.requestPaint();
                        }
                    }

                    Canvas {
                        id: pageOverlayCanvas
                        anchors.fill: parent
                        onPaint: {
                            var ctx = getContext("2d");
                            if (!ctx) return;
                            ctx.clearRect(0, 0, width, height);
                            var sc = pageViewport.fitScale;

                            // Previously sliced boxes in green
                            for (var i = 0; i < slicerRoot.savedRects.length; i++) {
                                var sr = slicerRoot.savedRects[i];
                                ctx.fillStyle = "rgba(34, 197, 94, 0.16)";
                                ctx.fillRect(sr.x * sc, sr.y * sc, sr.w * sc, sr.h * sc);
                                ctx.strokeStyle = "#22c55e";
                                ctx.lineWidth = 2;
                                ctx.strokeRect(sr.x * sc, sr.y * sc, sr.w * sc, sr.h * sc);
                                ctx.fillStyle = "#16a34a";
                                ctx.fillRect(sr.x * sc, sr.y * sc, 24, 18);
                                ctx.fillStyle = "#ffffff";
                                ctx.font = "bold 11px sans-serif";
                                ctx.fillText("#" + sr.num, sr.x * sc + 4, sr.y * sc + 13);
                            }

                            // Active drag selection in blue
                            if (slicerRoot.currentRect) {
                                var cr = slicerRoot.currentRect;
                                ctx.fillStyle = "rgba(56, 189, 248, 0.18)";
                                ctx.fillRect(cr.x * sc, cr.y * sc, cr.w * sc, cr.h * sc);
                                ctx.strokeStyle = "#38bdf8";
                                ctx.lineWidth = 2.5;
                                ctx.strokeRect(cr.x * sc, cr.y * sc, cr.w * sc, cr.h * sc);
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.CrossCursor
                        function toPageX(mx) { return Math.max(0, Math.min(slicerRoot.pageW, mx / Math.max(0.01, pageViewport.fitScale))); }
                        function toPageY(my) { return Math.max(0, Math.min(slicerRoot.pageH, my / Math.max(0.01, pageViewport.fitScale))); }

                        onPressed: function(mouse) {
                            if (!slicerRoot.pageReady || slicerRoot.slicingBusy) return;
                            var ix = toPageX(mouse.x);
                            var iy = toPageY(mouse.y);
                            slicerRoot.dragging = true;
                            slicerRoot.dragStartX = ix;
                            slicerRoot.dragStartY = iy;
                            slicerRoot.currentRect = { x: ix, y: iy, w: 0, h: 0 };
                            pageOverlayCanvas.requestPaint();
                        }
                        onPositionChanged: function(mouse) {
                            if (!slicerRoot.dragging) return;
                            var ix = toPageX(mouse.x);
                            var iy = toPageY(mouse.y);
                            slicerRoot.currentRect = {
                                x: Math.min(slicerRoot.dragStartX, ix),
                                y: Math.min(slicerRoot.dragStartY, iy),
                                w: Math.abs(ix - slicerRoot.dragStartX),
                                h: Math.abs(iy - slicerRoot.dragStartY)
                            };
                            pageOverlayCanvas.requestPaint();
                        }
                        onReleased: slicerRoot.dragging = false
                    }
                }
            }

            // Bottom action bar
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text {
                    text: slicerRoot.currentRect && slicerRoot.currentRect.w > 16 && slicerRoot.currentRect.h > 16
                        ? (Math.round(slicerRoot.currentRect.w) + "×" + Math.round(slicerRoot.currentRect.h) + " px")
                        : (isEn ? "Drag on page to select a question area" : "Soru alanını seçmek için sayfa üzerinde sürükle")
                    color: hud.palette.textMuted
                    font.pixelSize: hud.fs(11)
                    Layout.fillWidth: true
                }

                Rectangle {
                    visible: slicerRoot.currentRect !== null
                    height: 30; width: clrSelLbl.implicitWidth + 14; radius: 7
                    color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                    Text { id: clrSelLbl; anchors.centerIn: parent; text: isEn ? "Clear Box" : "Seçimi Temizle"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(11) }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: { slicerRoot.currentRect = null; pageOverlayCanvas.requestPaint(); }
                    }
                }

                Rectangle {
                    height: 30; width: sliceAddLbl.implicitWidth + 18; radius: 7
                    readonly property bool canSlice: slicerRoot.pageReady && !slicerRoot.slicingBusy && slicerRoot.currentRect !== null && slicerRoot.currentRect.w > 16 && slicerRoot.currentRect.h > 16
                    color: canSlice ? hud.palette.accent : hud.palette.buttonBg
                    opacity: canSlice ? 1.0 : 0.45
                    Text {
                        id: sliceAddLbl; anchors.centerIn: parent
                        text: slicerRoot.slicingBusy
                            ? (isEn ? "Slicing..." : "Kesiliyor...")
                            : (isEn ? "+ Add Selected Question" : "+ Seçili Soruyu Ekle")
                        color: parent.canSlice ? hud.palette.onAccent : hud.palette.textMuted
                        font.pixelSize: hud.fs(11); font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: if (parent.canSlice) slicerRoot.sliceAndAddCurrentRect()
                    }
                }
            }
        }
    }
}
