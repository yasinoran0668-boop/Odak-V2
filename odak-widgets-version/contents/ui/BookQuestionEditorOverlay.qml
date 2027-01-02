import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import "../code/Theme.js" as Theme
import "../code/BookImageProc.js" as BookImageProc

Rectangle {
    id: editorRoot
    required property var hud
    property var question: null
    property var subjects: []
    property var topics: []
    property var tests: []

    signal closed()
    signal saveMetadata(var patch)
    signal saveEditedImages(string qid, string filterMode, int strength, bool rmHi, string origPath, string procPath)
    signal deleteQuestion(string qid)
    signal requestZoom(string url)

    readonly property bool isEn: hud.uiLang === "en"
    readonly property int cardR: Math.max(6, Math.min(14, Number(hud.palette.cardRadius) || 9))

    visible: question !== null
    anchors.fill: parent
    z: 45
    radius: cardR
    color: Qt.rgba(0.02, 0.02, 0.03, 0.88)

    // Metadata state
    property string editSubjectId: ""
    property string editTopicId: ""
    property string editTestId: ""
    property string editReason: ""
    property bool editStarred: false
    property bool editFullWidth: false
    property bool editSolved: false
    property string editFilterMode: "clean_marks"
    property int editStrength: 65
    property bool editRmHi: true

    // Canvas & image manipulation state
    property string loadedImageUrl: ""
    property bool imgReady: false
    property int imgW: 1
    property int imgH: 1
    property string activeTool: "none" // "none" | "crop" | "erase"
    property int brushSize: 18
    property var cropRect: null // { x, y, w, h } in image coords
    property bool dragActive: false
    property real dragStartX: 0
    property real dragStartY: 0
    property real hoverImgX: -1
    property real hoverImgY: -1

    property bool imageDirty: false
    property bool filterDirty: false
    property var undoStack: []
    property var pendingEraseDots: []
    property var pendingWorkOp: null // { type: "init" | "restore" | "rotate" | "crop", ... }
    property string _activeQid: ""
    property string _activeImgSig: ""
    property var pendingSaveImgJob: null

    readonly property var topicsForEditSub: {
        var out = [];
        for (var i = 0; i < topics.length; i++) {
            if (String(topics[i].subjectId) === editSubjectId) out.push(topics[i]);
        }
        return out;
    }

    readonly property var testsForEditTopic: {
        var out = [{ id: "", name: isEn ? "No Test" : "Test Seçilmedi" }];
        for (var i = 0; i < tests.length; i++) {
            if (String(tests[i].topicId) === editTopicId) out.push(tests[i]);
        }
        return out;
    }

    readonly property var reasonOptions: {
        var out = [{ val: "", label: isEn ? "Select reason..." : "Hata sebebi seç..." }];
        for (var i = 0; i < BookImageProc.ERROR_REASONS.length; i++) {
            out.push({ val: BookImageProc.ERROR_REASONS[i], label: BookImageProc.ERROR_REASONS[i] });
        }
        return out;
    }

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

    onQuestionChanged: {
        if (!question) {
            _activeQid = "";
            _activeImgSig = "";
            loadedImageUrl = "";
            imgReady = false;
            undoStack = [];
            return;
        }
        var newId = String(question.id || "");
        var src = String(question.originalUrl || question.imageUrl || "");
        var newSig = src + "|" + String(question.imageUrl || "");
        var isSameQuestion = (newId === _activeQid);

        if (!isSameQuestion) {
            _activeQid = newId;
            editSubjectId = String(question.subjectId || "");
            editTopicId = String(question.topicId || "");
            editTestId = String(question.testId || "");
            answerField.text = String(question.answer || "");
            editReason = String(question.reason || "");
            customReasonField.text = editReason;
            noteArea.text = String(question.note || "");
            editStarred = Boolean(question.starred);
            editFullWidth = Boolean(question.fullWidth);
            editSolved = Boolean(question.solved);
            editFilterMode = String(question.filterMode || "clean_marks");
            editStrength = Number(question.cleanStrength !== undefined ? question.cleanStrength : 65);
            editRmHi = question.removeHighlighter !== false;

            activeTool = "none";
            cropRect = null;
            imageDirty = false;
            filterDirty = false;
            undoStack = [];
            pendingEraseDots = [];
            pendingSaveImgJob = null;
        }

        if (!isSameQuestion || (!imageDirty && !filterDirty && newSig !== _activeImgSig)) {
            _activeImgSig = newSig;
            if (loadedImageUrl && loadedImageUrl !== src && workCanvas.isImageLoaded(loadedImageUrl)) {
                workCanvas.unloadImage(loadedImageUrl);
            }
            loadedImageUrl = src;
            imgReady = false;
            if (src) {
                if (workCanvas.isImageLoaded(src) && metaImg.status === Image.Ready) {
                    initWorkFromLoaded();
                } else {
                    workCanvas.loadImage(src);
                }
            }
        }
    }

    function tryStartCanvas() {
        if (!question || !loadedImageUrl || imgReady) return;
        if (metaImg.status === Image.Ready && workCanvas.isImageLoaded(loadedImageUrl)) {
            initWorkFromLoaded();
        }
    }

    function initWorkFromLoaded() {
        var natW = Math.max(1, metaImg.implicitWidth || 800);
        var natH = Math.max(1, metaImg.implicitHeight || 600);
        var maxDim = 1350;
        var scale = Math.min(1, maxDim / Math.max(natW, natH));
        var tw = Math.max(1, Math.round(natW * scale));
        var th = Math.max(1, Math.round(natH * scale));
        imgW = tw;
        imgH = th;
        pendingWorkOp = { type: "init", url: loadedImageUrl, w: tw, h: th };
        workCanvas.requestPaint();
    }

    function pushUndoSnapshot() {
        if (!imgReady) return;
        var ctx = workCanvas.getContext("2d");
        if (!ctx) return;
        var img = ctx.getImageData(0, 0, imgW, imgH);
        var copy = new Uint8ClampedArray(img.data);
        var stack = undoStack.slice();
        stack.push({ w: imgW, h: imgH, data: copy });
        if (stack.length > 8) stack.shift();
        undoStack = stack;
    }

    function undoLast() {
        if (undoStack.length === 0) return;
        var stack = undoStack.slice();
        var snap = stack.pop();
        undoStack = stack;
        imgW = snap.w;
        imgH = snap.h;
        imageDirty = true;
        cropRect = null;
        pendingWorkOp = { type: "restore", w: snap.w, h: snap.h, data: snap.data };
        workCanvas.requestPaint();
    }

    function rotate90() {
        if (!imgReady) return;
        pushUndoSnapshot();
        var ctx = workCanvas.getContext("2d");
        if (!ctx) return;
        var oldW = imgW;
        var oldH = imgH;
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
        imgW = newW;
        imgH = newH;
        cropRect = null;
        imageDirty = true;
        pendingWorkOp = { type: "restore", w: newW, h: newH, data: dst };
        workCanvas.requestPaint();
    }

    function applyCropRect() {
        if (!imgReady || !cropRect || cropRect.w < 12 || cropRect.h < 12) return;
        pushUndoSnapshot();
        var cx = Math.max(0, Math.min(imgW - 1, Math.round(cropRect.x)));
        var cy = Math.max(0, Math.min(imgH - 1, Math.round(cropRect.y)));
        var cw = Math.max(12, Math.min(imgW - cx, Math.round(cropRect.w)));
        var ch = Math.max(12, Math.min(imgH - cy, Math.round(cropRect.h)));
        var ctx = workCanvas.getContext("2d");
        if (!ctx) return;
        var cropped = ctx.getImageData(cx, cy, cw, ch);
        var copy = new Uint8ClampedArray(cropped.data);
        imgW = cw;
        imgH = ch;
        cropRect = null;
        activeTool = "none";
        imageDirty = true;
        pendingWorkOp = { type: "restore", w: cw, h: ch, data: copy };
        workCanvas.requestPaint();
    }

    function triggerFilterRender() {
        if (!imgReady) return;
        filterDebounce.restart();
    }

    function saveAllChanges() {
        if (!question) return;
        var patch = {
            id: String(question.id),
            subjectId: editSubjectId,
            topicId: editTopicId,
            testId: editTestId,
            answer: answerField.text.trim(),
            reason: customReasonField.text.trim(),
            note: noteArea.text,
            starred: editStarred,
            fullWidth: editFullWidth,
            solved: editSolved,
            filterMode: editFilterMode,
            cleanStrength: editStrength,
            removeHighlighter: editRmHi
        };
        saveMetadata(patch);

        if ((imageDirty || filterDirty) && imgReady) {
            var ts = Date.now();
            var origPath = imageDirty ? ("/tmp/odak-book-ed-orig-" + ts + ".png") : "-";
            var procPath = "/tmp/odak-book-ed-proc-" + ts + ".png";
            if (filterDebounce.running) {
                filterDebounce.stop();
                pendingSaveImgJob = {
                    qid: String(question.id),
                    filterMode: editFilterMode,
                    strength: editStrength,
                    rmHi: editRmHi,
                    origPath: origPath,
                    procPath: procPath,
                    saveOrig: imageDirty
                };
                procCanvas.requestPaint();
            } else {
                if (imageDirty) workCanvas.save(origPath);
                procCanvas.save(procPath);
                saveEditedImages(String(question.id), editFilterMode, editStrength, editRmHi, origPath, procPath);
            }
            imageDirty = false;
            filterDirty = false;
        }
    }

    function rateQuestion(days) {
        if (!question) return;
        var d = Number(days) || 0;
        var nextMs = Date.now() + d * 86400000;
        var curCount = Number(question.reviewCount) || 0;
        saveMetadata({
            id: String(question.id),
            reviewCount: curCount + 1,
            nextReviewAt: nextMs
        });
        if (hud && hud.showToast) {
            hud.showToast(
                d === 0
                    ? (isEn ? "Scheduled for review today" : "Tekrar listesine (bugün) eklendi")
                    : ((isEn ? "Next review in " : "Sonraki tekrar: ") + d + (isEn ? " days" : " gün"))
            );
        }
    }

    Timer {
        id: filterDebounce
        interval: 45
        repeat: false
        onTriggered: procCanvas.requestPaint()
    }

    // Hidden metadata loader + offscreen workCanvas (kept visible:true, opacity:0.001 inside 1x1 clip so Qt paints reliably)
    Item {
        width: 1; height: 1; clip: true; opacity: 0.001
        Image {
            id: metaImg
            source: editorRoot.loadedImageUrl
            asynchronous: false
            cache: false
            onStatusChanged: editorRoot.tryStartCanvas()
        }
        Canvas {
            id: workCanvas
            width: Math.max(1, editorRoot.imgW)
            height: Math.max(1, editorRoot.imgH)
            renderTarget: Canvas.Image
            onImageLoaded: editorRoot.tryStartCanvas()
            onPaint: {
                var ctx = getContext("2d");
                if (!ctx) return;
                if (editorRoot.pendingWorkOp) {
                    var op = editorRoot.pendingWorkOp;
                    editorRoot.pendingWorkOp = null;
                    if (op.type === "init") {
                        ctx.fillStyle = "#ffffff";
                        ctx.fillRect(0, 0, op.w, op.h);
                        ctx.drawImage(op.url, 0, 0, op.w, op.h);
                        editorRoot.imgReady = true;
                        procCanvas.requestPaint();
                    } else if (op.type === "restore") {
                        var imgData = ctx.createImageData(op.w, op.h);
                        imgData.data.set(op.data);
                        ctx.putImageData(imgData, 0, 0);
                        procCanvas.requestPaint();
                    }
                }
                if (editorRoot.pendingEraseDots.length > 0) {
                    ctx.fillStyle = "#ffffff";
                    for (var i = 0; i < editorRoot.pendingEraseDots.length; i++) {
                        var d = editorRoot.pendingEraseDots[i];
                        ctx.beginPath();
                        ctx.arc(d.x, d.y, d.r, 0, Math.PI * 2);
                        ctx.fill();
                    }
                    editorRoot.pendingEraseDots = [];
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: editorRoot.closed()
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(parent.width - 20, 900)
        height: Math.min(parent.height - 20, 580)
        radius: 12
        color: hud.palette.cardBg
        border.width: 1
        border.color: hud.palette.accent

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            // Top bar
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                readonly property var sObj: editorRoot.subjectById(editorRoot.editSubjectId)
                readonly property var tObj: editorRoot.topicById(editorRoot.editTopicId)

                Rectangle {
                    width: 9; height: 9; radius: 4.5
                    color: parent.sObj && parent.sObj.color ? parent.sObj.color : hud.palette.accent
                }
                Text {
                    text: (parent.sObj ? parent.sObj.name : "Genel") + (parent.tObj ? (" / " + parent.tObj.name) : "")
                    color: hud.palette.accent
                    font.pixelSize: hud.fs(12)
                    font.bold: true
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
                Text {
                    visible: editorRoot.question !== null
                    text: editorRoot.question
                        ? ((isEn ? "Reviews: " : "Tekrar: ") + (Number(editorRoot.question.reviewCount) || 0) + " · " + editorRoot.formatShortDate(editorRoot.question.nextReviewAt))
                        : ""
                    color: hud.palette.textMuted
                    font.pixelSize: hud.fs(10)
                    font.family: hud.palette.fontMono || "monospace"
                }

                // Star button
                Rectangle {
                    width: 28; height: 26; radius: 6
                    color: editorRoot.editStarred ? Qt.rgba(0.98, 0.75, 0.14, 0.25) : hud.palette.buttonBg
                    border.width: 1; border.color: editorRoot.editStarred ? "#FBBF24" : hud.palette.cardBorder
                    Text { anchors.centerIn: parent; text: "★"; color: editorRoot.editStarred ? "#FBBF24" : hud.palette.textSecondary; font.pixelSize: hud.fs(13) }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: editorRoot.editStarred = !editorRoot.editStarred }
                }

                // Solved button
                Rectangle {
                    height: 26; width: solLbl.implicitWidth + 12; radius: 6
                    color: editorRoot.editSolved ? Qt.rgba(0.13, 0.77, 0.37, 0.22) : hud.palette.buttonBg
                    border.width: 1; border.color: editorRoot.editSolved ? "#22C55E" : hud.palette.cardBorder
                    Text { id: solLbl; anchors.centerIn: parent; text: isEn ? "✓ Solved" : "✓ Çözüldü"; color: editorRoot.editSolved ? "#22C55E" : hud.palette.textSecondary; font.pixelSize: hud.fs(10); font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: editorRoot.editSolved = !editorRoot.editSolved }
                }

                // Zoom full image
                Rectangle {
                    width: 28; height: 26; radius: 6
                    color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                    Text { anchors.centerIn: parent; text: "⤢"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(13) }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: if (editorRoot.question && editorRoot.question.imageUrl) editorRoot.requestZoom(String(editorRoot.question.imageUrl))
                    }
                }

                // Delete button
                Rectangle {
                    width: 28; height: 26; radius: 6
                    color: Qt.rgba(0.95, 0.25, 0.25, 0.18); border.width: 1; border.color: "#EF4444"
                    Text { anchors.centerIn: parent; text: "🗑"; color: "#F87171"; font.pixelSize: hud.fs(12) }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: if (editorRoot.question) editorRoot.deleteQuestion(String(editorRoot.question.id))
                    }
                }

                Rectangle {
                    width: 28; height: 26; radius: 6; color: hud.palette.buttonBg
                    Text { anchors.centerIn: parent; text: "×"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(15) }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: editorRoot.closed() }
                }
            }

            // Main Split: Left Canvas & Paper Tools | Right Metadata & Spaced Review
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10

                // LEFT PANE: Image Editor & Cleaning Controls
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 6

                    // Drawing & Crop toolbar
                    Flow {
                        Layout.fillWidth: true
                        spacing: 5

                        Rectangle {
                            height: 26; width: cropBtnLbl.implicitWidth + 14; radius: 6
                            color: editorRoot.activeTool === "crop" ? hud.palette.accent : hud.palette.buttonBg
                            border.width: 1; border.color: editorRoot.activeTool === "crop" ? hud.palette.accent : hud.palette.cardBorder
                            Text {
                                id: cropBtnLbl; anchors.centerIn: parent
                                text: isEn ? "✂ Crop" : "✂ Kırp"
                                color: editorRoot.activeTool === "crop" ? hud.palette.onAccent : hud.palette.textPrimary
                                font.pixelSize: hud.fs(10); font.bold: true
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    editorRoot.activeTool = (editorRoot.activeTool === "crop") ? "none" : "crop";
                                    editorRoot.cropRect = null;
                                    overlayCanvas.requestPaint();
                                }
                            }
                        }

                        Rectangle {
                            visible: editorRoot.cropRect !== null && editorRoot.cropRect.w > 12 && editorRoot.cropRect.h > 12
                            height: 26; width: apCropLbl.implicitWidth + 14; radius: 6
                            color: "#22C55E"
                            Text { id: apCropLbl; anchors.centerIn: parent; text: isEn ? "✓ Apply Crop" : "✓ Kırpmayı Uygula"; color: "#ffffff"; font.pixelSize: hud.fs(10); font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: editorRoot.applyCropRect() }
                        }

                        Rectangle {
                            height: 26; width: erBtnLbl.implicitWidth + 14; radius: 6
                            color: editorRoot.activeTool === "erase" ? hud.palette.accent : hud.palette.buttonBg
                            border.width: 1; border.color: editorRoot.activeTool === "erase" ? hud.palette.accent : hud.palette.cardBorder
                            Text {
                                id: erBtnLbl; anchors.centerIn: parent
                                text: isEn ? "🧹 Eraser" : "🧹 Kalem Silgisi"
                                color: editorRoot.activeTool === "erase" ? hud.palette.onAccent : hud.palette.textPrimary
                                font.pixelSize: hud.fs(10); font.bold: true
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    editorRoot.activeTool = (editorRoot.activeTool === "erase") ? "none" : "erase";
                                    editorRoot.cropRect = null;
                                    overlayCanvas.requestPaint();
                                }
                            }
                        }

                        Rectangle {
                            height: 26; width: rotBtnLbl.implicitWidth + 14; radius: 6
                            color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                            Text { id: rotBtnLbl; anchors.centerIn: parent; text: "↻ 90°"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(10); font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: editorRoot.rotate90() }
                        }

                        Rectangle {
                            visible: editorRoot.undoStack.length > 0
                            height: 26; width: undoLbl.implicitWidth + 14; radius: 6
                            color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                            Text { id: undoLbl; anchors.centerIn: parent; text: isEn ? "↶ Undo" : "↶ Geri Al"; color: hud.palette.accent; font.pixelSize: hud.fs(10); font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: editorRoot.undoLast() }
                        }

                        Row {
                            visible: editorRoot.activeTool === "erase"
                            spacing: 4
                            height: 26
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: (isEn ? "Brush: " : "Fırça: ") + editorRoot.brushSize
                                color: hud.palette.textMuted
                                font.pixelSize: hud.fs(10)
                            }
                            QQC2.Slider {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 80; height: 22
                                from: 6; to: 48; stepSize: 2
                                value: editorRoot.brushSize
                                onMoved: editorRoot.brushSize = Math.round(value)
                            }
                        }
                    }

                    // Canvas Preview Box
                    Rectangle {
                        id: previewBox
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 8
                        color: Qt.rgba(0, 0, 0, 0.35)
                        border.width: 1
                        border.color: editorRoot.activeTool !== "none" ? hud.palette.accent : hud.palette.cardBorder
                        clip: true

                        readonly property real fitScale: Math.min(
                            Math.max(10, width - 12) / Math.max(1, editorRoot.imgW),
                            Math.max(10, height - 12) / Math.max(1, editorRoot.imgH)
                        )
                        readonly property real fitW: Math.max(1, editorRoot.imgW * fitScale)
                        readonly property real fitH: Math.max(1, editorRoot.imgH * fitScale)

                        // Fallback instant Image while Canvas initializes
                        Image {
                            visible: !editorRoot.imgReady
                            anchors.fill: parent
                            anchors.margins: 6
                            source: editorRoot.question ? String(editorRoot.question.imageUrl || "") : ""
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            cache: false
                        }

                        // Fitted frame holding scaled procCanvas + interactive overlayCanvas
                        Item {
                            id: fittedFrame
                            visible: editorRoot.imgReady
                            anchors.centerIn: parent
                            width: previewBox.fitW
                            height: previewBox.fitH

                            Canvas {
                                id: procCanvas
                                width: Math.max(1, editorRoot.imgW)
                                height: Math.max(1, editorRoot.imgH)
                                transformOrigin: Item.TopLeft
                                scale: previewBox.fitScale
                                renderTarget: Canvas.Image
                                onPaint: {
                                    if (!editorRoot.imgReady) return;
                                    var wctx = workCanvas.getContext("2d");
                                    var pctx = getContext("2d");
                                    if (!wctx || !pctx) return;
                                    var imgData = wctx.getImageData(0, 0, editorRoot.imgW, editorRoot.imgH);
                                    BookImageProc.applyPaperFilterToImageData(
                                        imgData,
                                        editorRoot.editFilterMode,
                                        editorRoot.editStrength,
                                        editorRoot.editRmHi
                                    );
                                    pctx.putImageData(imgData, 0, 0);
                                    overlayCanvas.requestPaint();
                                }
                                onPainted: {
                                    if (editorRoot.pendingSaveImgJob) {
                                        var job = editorRoot.pendingSaveImgJob;
                                        editorRoot.pendingSaveImgJob = null;
                                        if (job.saveOrig) workCanvas.save(job.origPath);
                                        procCanvas.save(job.procPath);
                                        editorRoot.saveEditedImages(job.qid, job.filterMode, job.strength, job.rmHi, job.origPath, job.procPath);
                                    }
                                }
                            }

                            Canvas {
                                id: overlayCanvas
                                anchors.fill: parent
                                onPaint: {
                                    var ctx = getContext("2d");
                                    if (!ctx) return;
                                    ctx.clearRect(0, 0, width, height);
                                    var sc = previewBox.fitScale;
                                    if (editorRoot.cropRect) {
                                        var cr = editorRoot.cropRect;
                                        var rx = cr.x * sc;
                                        var ry = cr.y * sc;
                                        var rw = cr.w * sc;
                                        var rh = cr.h * sc;
                                        ctx.fillStyle = "rgba(0,0,0,0.48)";
                                        ctx.fillRect(0, 0, width, ry);
                                        ctx.fillRect(0, ry, rx, rh);
                                        ctx.fillRect(rx + rw, ry, width - (rx + rw), rh);
                                        ctx.fillRect(0, ry + rh, width, height - (ry + rh));
                                        ctx.strokeStyle = "#38bdf8";
                                        ctx.lineWidth = 2;
                                        ctx.strokeRect(rx, ry, rw, rh);
                                    }
                                    if (editorRoot.activeTool === "erase" && editorRoot.hoverImgX >= 0) {
                                        ctx.strokeStyle = "#f43f5e";
                                        ctx.lineWidth = 1.5;
                                        ctx.beginPath();
                                        ctx.arc(editorRoot.hoverImgX * sc, editorRoot.hoverImgY * sc, (editorRoot.brushSize * 0.5) * sc, 0, Math.PI * 2);
                                        ctx.stroke();
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: editorRoot.activeTool === "crop"
                                    ? Qt.CrossCursor
                                    : (editorRoot.activeTool === "erase" ? Qt.BlankCursor : Qt.PointingHandCursor)

                                function toImgX(mx) { return Math.max(0, Math.min(editorRoot.imgW, mx / Math.max(0.01, previewBox.fitScale))); }
                                function toImgY(my) { return Math.max(0, Math.min(editorRoot.imgH, my / Math.max(0.01, previewBox.fitScale))); }

                                onPressed: function(mouse) {
                                    if (!editorRoot.imgReady) return;
                                    var ix = toImgX(mouse.x);
                                    var iy = toImgY(mouse.y);
                                    if (editorRoot.activeTool === "crop") {
                                        editorRoot.dragActive = true;
                                        editorRoot.dragStartX = ix;
                                        editorRoot.dragStartY = iy;
                                        editorRoot.cropRect = { x: ix, y: iy, w: 0, h: 0 };
                                        overlayCanvas.requestPaint();
                                    } else if (editorRoot.activeTool === "erase") {
                                        editorRoot.pushUndoSnapshot();
                                        editorRoot.dragActive = true;
                                        editorRoot.imageDirty = true;
                                        var dots = editorRoot.pendingEraseDots.slice();
                                        dots.push({ x: ix, y: iy, r: editorRoot.brushSize * 0.5 });
                                        editorRoot.pendingEraseDots = dots;
                                        workCanvas.requestPaint();
                                        var pctx = procCanvas.getContext("2d");
                                        if (pctx) {
                                            pctx.fillStyle = "#ffffff";
                                            pctx.beginPath();
                                            pctx.arc(ix, iy, editorRoot.brushSize * 0.5, 0, Math.PI * 2);
                                            pctx.fill();
                                            procCanvas.requestPaint();
                                        }
                                    } else {
                                        if (editorRoot.question && editorRoot.question.imageUrl) {
                                            editorRoot.requestZoom(String(editorRoot.question.imageUrl));
                                        }
                                    }
                                }
                                onPositionChanged: function(mouse) {
                                    var ix = toImgX(mouse.x);
                                    var iy = toImgY(mouse.y);
                                    editorRoot.hoverImgX = ix;
                                    editorRoot.hoverImgY = iy;
                                    if (editorRoot.dragActive && editorRoot.activeTool === "crop") {
                                        var x0 = Math.min(editorRoot.dragStartX, ix);
                                        var y0 = Math.min(editorRoot.dragStartY, iy);
                                        editorRoot.cropRect = {
                                            x: x0,
                                            y: y0,
                                            w: Math.abs(ix - editorRoot.dragStartX),
                                            h: Math.abs(iy - editorRoot.dragStartY)
                                        };
                                    } else if (editorRoot.dragActive && editorRoot.activeTool === "erase") {
                                        var dots = editorRoot.pendingEraseDots.slice();
                                        dots.push({ x: ix, y: iy, r: editorRoot.brushSize * 0.5 });
                                        editorRoot.pendingEraseDots = dots;
                                        workCanvas.requestPaint();
                                        var pctx = procCanvas.getContext("2d");
                                        if (pctx) {
                                            pctx.fillStyle = "#ffffff";
                                            pctx.beginPath();
                                            pctx.arc(ix, iy, editorRoot.brushSize * 0.5, 0, Math.PI * 2);
                                            pctx.fill();
                                        }
                                    }
                                    if (editorRoot.activeTool !== "none") overlayCanvas.requestPaint();
                                }
                                onReleased: {
                                    if (editorRoot.dragActive && editorRoot.activeTool === "erase") {
                                        editorRoot.dragActive = false;
                                        editorRoot.triggerFilterRender();
                                    } else {
                                        editorRoot.dragActive = false;
                                    }
                                }
                                onExited: {
                                    editorRoot.hoverImgX = -1;
                                    editorRoot.hoverImgY = -1;
                                    if (editorRoot.activeTool === "erase") overlayCanvas.requestPaint();
                                }
                            }
                        }
                    }

                    // Paper Cleaning Controls
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: cleanCol.implicitHeight + 12
                        radius: 8
                        color: hud.palette.rowAlt
                        border.width: 1
                        border.color: hud.palette.cardBorder

                        ColumnLayout {
                            id: cleanCol
                            anchors.fill: parent
                            anchors.margins: 6
                            spacing: 5

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Text { text: isEn ? "Paper Filter:" : "Kağıt Temizleme:"; color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true }
                                QQC2.ComboBox {
                                    Layout.fillWidth: true
                                    height: 26
                                    model: BookImageProc.FILTER_MODES
                                    textRole: editorRoot.isEn ? "en" : "tr"
                                    currentIndex: {
                                        for (var i = 0; i < BookImageProc.FILTER_MODES.length; i++) {
                                            if (BookImageProc.FILTER_MODES[i].id === editorRoot.editFilterMode) return i;
                                        }
                                        return 0;
                                    }
                                    onActivated: function(idx) {
                                        if (BookImageProc.FILTER_MODES[idx]) {
                                            editorRoot.editFilterMode = BookImageProc.FILTER_MODES[idx].id;
                                            editorRoot.filterDirty = true;
                                            editorRoot.triggerFilterRender();
                                        }
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                visible: editorRoot.editFilterMode !== "original"

                                Text {
                                    text: (isEn ? "Strength: " : "Güç: ") + editorRoot.editStrength
                                    color: hud.palette.textSecondary
                                    font.pixelSize: hud.fs(10)
                                    Layout.preferredWidth: 62
                                }
                                QQC2.Slider {
                                    Layout.fillWidth: true
                                    height: 22
                                    from: 20; to: 95; stepSize: 1
                                    value: editorRoot.editStrength
                                    onMoved: {
                                        editorRoot.editStrength = Math.round(value);
                                        editorRoot.filterDirty = true;
                                        editorRoot.triggerFilterRender();
                                    }
                                }
                                QQC2.CheckBox {
                                    checked: editorRoot.editRmHi
                                    text: isEn ? "Erase Pen" : "Kalem/Fosforlu Sil"
                                    font.pixelSize: hud.fs(10)
                                    onToggled: {
                                        editorRoot.editRmHi = checked;
                                        editorRoot.filterDirty = true;
                                        editorRoot.triggerFilterRender();
                                    }
                                }
                            }
                        }
                    }
                }

                // RIGHT PANE: Metadata & Spaced Review
                QQC2.ScrollView {
                    Layout.preferredWidth: Math.min(310, parent.width * 0.43)
                    Layout.fillHeight: true
                    clip: true
                    contentWidth: availableWidth
                    QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                    ColumnLayout {
                        width: Math.max(200, parent.width - 6)
                        spacing: 6

                        // Subject / Topic / Test
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 5
                            QQC2.ComboBox {
                                Layout.fillWidth: true
                                height: 26
                                model: editorRoot.subjects
                                textRole: "name"
                                currentIndex: {
                                    for (var i = 0; i < editorRoot.subjects.length; i++) {
                                        if (String(editorRoot.subjects[i].id) === editorRoot.editSubjectId) return i;
                                    }
                                    return 0;
                                }
                                onActivated: function(idx) {
                                    if (editorRoot.subjects[idx]) {
                                        editorRoot.editSubjectId = String(editorRoot.subjects[idx].id);
                                        var tops = editorRoot.topicsForEditSub;
                                        editorRoot.editTopicId = tops.length > 0 ? String(tops[0].id) : "";
                                        editorRoot.editTestId = "";
                                    }
                                }
                            }
                            QQC2.ComboBox {
                                Layout.fillWidth: true
                                height: 26
                                model: editorRoot.topicsForEditSub
                                textRole: "name"
                                currentIndex: {
                                    for (var i = 0; i < editorRoot.topicsForEditSub.length; i++) {
                                        if (String(editorRoot.topicsForEditSub[i].id) === editorRoot.editTopicId) return i;
                                    }
                                    return 0;
                                }
                                onActivated: function(idx) {
                                    if (editorRoot.topicsForEditSub[idx]) {
                                        editorRoot.editTopicId = String(editorRoot.topicsForEditSub[idx].id);
                                        editorRoot.editTestId = "";
                                    }
                                }
                            }
                        }

                        QQC2.ComboBox {
                            Layout.fillWidth: true
                            height: 26
                            model: editorRoot.testsForEditTopic
                            textRole: "name"
                            currentIndex: {
                                for (var i = 0; i < editorRoot.testsForEditTopic.length; i++) {
                                    if (String(editorRoot.testsForEditTopic[i].id) === editorRoot.editTestId) return i;
                                }
                                return 0;
                            }
                            onActivated: function(idx) {
                                if (editorRoot.testsForEditTopic[idx]) {
                                    editorRoot.editTestId = String(editorRoot.testsForEditTopic[idx].id);
                                }
                            }
                        }

                        // Quick Answer buttons A-E + Clear
                        Text { text: isEn ? "Correct Answer" : "Doğru Cevap"; color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Repeater {
                                model: ["A", "B", "C", "D", "E"]
                                delegate: Rectangle {
                                    required property string modelData
                                    readonly property bool sel: answerField.text.trim().toUpperCase() === modelData
                                    width: 26; height: 24; radius: 5
                                    color: sel ? hud.palette.accent : hud.palette.buttonBg
                                    border.width: 1; border.color: sel ? hud.palette.accent : hud.palette.cardBorder
                                    Text {
                                        anchors.centerIn: parent; text: modelData
                                        color: sel ? hud.palette.onAccent : hud.palette.textPrimary
                                        font.pixelSize: hud.fs(10); font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: answerField.text = modelData
                                    }
                                }
                            }
                            QQC2.TextField {
                                id: answerField
                                Layout.fillWidth: true
                                height: 24
                                placeholderText: isEn ? "Ans" : "Cevap"
                                color: hud.palette.textPrimary
                                font.pixelSize: hud.fs(11)
                                background: Rectangle { radius: 5; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                            }
                            Rectangle {
                                height: 24; width: clrAnsLbl.implicitWidth + 10; radius: 5
                                color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                                Text { id: clrAnsLbl; anchors.centerIn: parent; text: isEn ? "Clr" : "Sil"; color: hud.palette.textMuted; font.pixelSize: hud.fs(9); font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: answerField.text = "" }
                            }
                        }

                        // Mistake Reason presets + custom
                        Text { text: isEn ? "Mistake Reason" : "Hata Sebebi"; color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true }
                        QQC2.ComboBox {
                            Layout.fillWidth: true
                            height: 26
                            model: editorRoot.reasonOptions
                            textRole: "label"
                            currentIndex: {
                                for (var i = 0; i < editorRoot.reasonOptions.length; i++) {
                                    if (editorRoot.reasonOptions[i].val === customReasonField.text.trim()) return i;
                                }
                                return 0;
                            }
                            onActivated: function(idx) {
                                if (editorRoot.reasonOptions[idx]) {
                                    customReasonField.text = editorRoot.reasonOptions[idx].val;
                                }
                            }
                        }
                        QQC2.TextField {
                            id: customReasonField
                            Layout.fillWidth: true
                            height: 26
                            placeholderText: isEn ? "Or type custom reason..." : "Veya özel sebep yaz..."
                            color: hud.palette.textPrimary
                            font.pixelSize: hud.fs(11)
                            background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                        }

                        // PDF full width option
                        QQC2.CheckBox {
                            checked: editorRoot.editFullWidth
                            text: isEn ? "Full-width row in PDF" : "PDF'de tam genişlik (tek sütun)"
                            font.pixelSize: hud.fs(10)
                            onToggled: editorRoot.editFullWidth = checked
                        }

                        // Solution / Note
                        Text { text: isEn ? "Solution / Note" : "Çözüm / Not"; color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true }
                        QQC2.TextArea {
                            id: noteArea
                            Layout.fillWidth: true
                            Layout.preferredHeight: 90
                            placeholderText: isEn ? "Key hint or solution steps..." : "Çözüm ipucu veya hatırlatma..."
                            color: hud.palette.textPrimary
                            font.pixelSize: hud.fs(11)
                            wrapMode: TextEdit.Wrap
                            selectByMouse: true
                            background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                        }

                        // Save button
                        Rectangle {
                            Layout.fillWidth: true
                            height: 30
                            radius: 7
                            color: hud.palette.accent
                            Text {
                                anchors.centerIn: parent
                                text: (editorRoot.imageDirty || editorRoot.filterDirty)
                                    ? (isEn ? "Save Image & Changes" : "Görseli ve Bilgileri Kaydet")
                                    : (isEn ? "Save Changes" : "Değişiklikleri Kaydet")
                                color: hud.palette.onAccent
                                font.pixelSize: hud.fs(11)
                                font.bold: true
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: editorRoot.saveAllChanges()
                            }
                        }

                        // Spaced Review intervals
                        Text { text: isEn ? "Spaced Review" : "Aralıklı Tekrar"; color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true }
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 3
                            columnSpacing: 4
                            rowSpacing: 4
                            Repeater {
                                model: [
                                    { d: 0,  tr: "Tekrar 0g", en: "Again", col: "#EF4444" },
                                    { d: 1,  tr: "Zor 1g",    en: "1d",    col: "#F59E0B" },
                                    { d: 3,  tr: "İyi 3g",    en: "3d",    col: hud.palette.accent },
                                    { d: 7,  tr: "Kolay 7g",  en: "7d",    col: "#22C55E" },
                                    { d: 14, tr: "14 Gün",    en: "14d",   col: "#10B981" },
                                    { d: 30, tr: "30 Gün",    en: "30d",   col: "#06B6D4" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    height: 24
                                    radius: 5
                                    color: Theme.rgba(modelData.col, 0.18)
                                    border.width: 1
                                    border.color: modelData.col
                                    Text {
                                        anchors.centerIn: parent
                                        text: editorRoot.isEn ? modelData.en : modelData.tr
                                        color: modelData.col
                                        font.pixelSize: hud.fs(9)
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: editorRoot.rateQuestion(modelData.d)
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
