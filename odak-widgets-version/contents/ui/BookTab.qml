import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Dialogs as Dialogs
import "../code/Theme.js" as Theme
import "../code/Format.js" as Format
import "../code/BookImageProc.js" as BookImageProc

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
    property var tests: []
    property var questions: []
    property var notes: []

    // Sub-tab: "questions" | "notes" | "manage"
    property string subTab: "questions"

    // Questions composer & filters
    property string filterMode: "all" // "all" | "due" | "starred" | "unsolved" | "solved"
    property string filterSubjectId: ""
    property string filterReason: ""
    property string searchQuery: ""
    property string addSubjectId: ""
    property string addTopicId: ""
    property string addTestId: ""
    property string addFilterMode: "clean_marks"

    // Quick inline add prompts in Questions bar
    property bool quickTopicOpen: false
    property bool quickTestOpen: false
    property string spectacleMode: "single" // "single" | "slicer"

    // Offscreen upload / clean / quick-rotate canvas job
    property string jobSrcUrl: ""
    property int jobW: 1
    property int jobH: 1
    property var activeImgJob: null // { type: "upload" | "rotate", ... }

    // Active question detail/editor overlay
    property string selectedQuestionId: ""
    readonly property var selectedQuestion: {
        if (!selectedQuestionId) return null;
        for (var i = 0; i < questions.length; i++) {
            if (String(questions[i].id) === selectedQuestionId) return questions[i];
        }
        return null;
    }

    // Notes state (with nested folders & debounced autosave)
    property string noteSubjectId: ""
    property string activeNoteTopicId: ""
    property string activeFolderId: "" // "" = root topic note, else folder.id
    property bool noteDirty: false
    property bool noteSaving: false
    property string lastSavedClock: ""
    property string folderPromptMode: "" // "" | "addRoot" | "addChild" | "rename"
    property string folderPromptTargetId: ""
    property bool suppressNoteEditorSignal: false

    // Image lightbox overlay
    property string previewImageUrl: ""

    // Manage state
    property string manageSubjectId: ""
    property string manageTopicId: ""
    property string newSubjectColor: BookImageProc.SUBJECT_COLORS[0]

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

    function testById(tstId) {
        var k = String(tstId || "");
        if (!k) return null;
        for (var i = 0; i < tests.length; i++) {
            if (String(tests[i].id) === k) return tests[i];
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

    function testsForTopic(tid) {
        var k = String(tid || "");
        var out = [];
        for (var i = 0; i < tests.length; i++) {
            if (String(tests[i].topicId) === k) out.push(tests[i]);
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

    function findFolderInTree(folders, fid) {
        var k = String(fid || "");
        if (!k || !folders) return null;
        for (var i = 0; i < folders.length; i++) {
            var f = folders[i];
            if (String(f.id) === k) return f;
            var sub = findFolderInTree(f.children, k);
            if (sub) return sub;
        }
        return null;
    }

    function flattenFolders(folders, depth) {
        var out = [];
        if (!folders) return out;
        for (var i = 0; i < folders.length; i++) {
            var f = folders[i];
            out.push({ folder: f, depth: depth });
            if (f.children && f.children.length > 0) {
                var sub = flattenFolders(f.children, depth + 1);
                for (var j = 0; j < sub.length; j++) out.push(sub[j]);
            }
        }
        return out;
    }

    function cloneAndPatchFolderContent(folders, fid, newContent) {
        if (!folders) return [];
        var out = [];
        for (var i = 0; i < folders.length; i++) {
            var f = folders[i];
            var copy = {
                id: f.id,
                name: f.name,
                content: (String(f.id) === String(fid)) ? newContent : f.content,
                images: f.images || [],
                children: cloneAndPatchFolderContent(f.children || [], fid, newContent),
                createdAt: f.createdAt || 0,
                updatedAt: (String(f.id) === String(fid)) ? Date.now() : (f.updatedAt || 0)
            };
            out.push(copy);
        }
        return out;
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

        var addTsts = testsForTopic(addTopicId);
        var okTst = false;
        for (var k = 0; k < addTsts.length; k++) {
            if (String(addTsts[k].id) === addTestId) { okTst = true; break; }
        }
        if (!okTst) addTestId = "";

        var noteTops = topicsForSubject(noteSubjectId);
        if (noteTops.length > 0) {
            var okNote = false;
            for (var j = 0; j < noteTops.length; j++) {
                if (String(noteTops[j].id) === activeNoteTopicId) { okNote = true; break; }
            }
            if (!okNote) selectNoteTarget(String(noteTops[0].id), "");
        } else {
            activeNoteTopicId = "";
            activeFolderId = "";
        }

        var mTops = topicsForSubject(manageSubjectId);
        if (mTops.length > 0) {
            var okM = false;
            for (var m = 0; m < mTops.length; m++) {
                if (String(mTops[m].id) === manageTopicId) { okM = true; break; }
            }
            if (!okM) manageTopicId = String(mTops[0].id);
        } else {
            manageTopicId = "";
        }
    }

    function flushDirtyNote() {
        if (noteDirty && activeNoteTopicId) {
            noteAutosaveTimer.stop();
            saveCurrentNote(true);
        }
    }

    function selectNoteTarget(tid, fid) {
        if (noteDirty && activeNoteTopicId) {
            flushDirtyNote();
        }
        activeNoteTopicId = String(tid || "");
        activeFolderId = String(fid || "");
        var n = noteForTopic(activeNoteTopicId);
        var desired = "";
        if (n) {
            if (activeFolderId) {
                var fld = findFolderInTree(n.folders || [], activeFolderId);
                if (fld) desired = String(fld.content || "");
                else activeFolderId = "";
            }
            if (!activeFolderId) desired = String(n.content || "");
        }
        suppressNoteEditorSignal = true;
        noteEditor.text = desired;
        suppressNoteEditorSignal = false;
        noteDirty = false;
    }

    function showStatus(msg, isErr) {
        statusMsg = String(msg || "");
        statusIsError = Boolean(isErr);
        if (msg && hud && hud.showToast) hud.showToast(msg);
        statusClearTimer.restart();
    }

    function formatClockNow() {
        var d = new Date();
        var hh = String(d.getHours());
        var mm = String(d.getMinutes());
        if (hh.length < 2) hh = "0" + hh;
        if (mm.length < 2) mm = "0" + mm;
        return hh + ":" + mm;
    }

    readonly property var subjectFilterModel: {
        var arr = [{ id: "", name: isEn ? "All Subjects" : "Tüm Dersler" }];
        for (var i = 0; i < subjects.length; i++) arr.push(subjects[i]);
        return arr;
    }

    readonly property var reasonFilterModel: {
        var arr = [{ val: "", label: isEn ? "All Reasons" : "Tüm Hata Sebepleri" }];
        for (var i = 0; i < BookImageProc.ERROR_REASONS.length; i++) {
            arr.push({ val: BookImageProc.ERROR_REASONS[i], label: BookImageProc.ERROR_REASONS[i] });
        }
        return arr;
    }

    readonly property var addTopicsModel: topicsForSubject(addSubjectId)
    readonly property var addTestsModel: {
        var arr = [{ id: "", name: isEn ? "No Test" : "Test Seçilmedi" }];
        var list = testsForTopic(addTopicId);
        for (var i = 0; i < list.length; i++) arr.push(list[i]);
        return arr;
    }
    readonly property var noteTopicsModel: topicsForSubject(noteSubjectId)
    readonly property var manageTopicsModel: topicsForSubject(manageSubjectId)
    readonly property var manageTestsModel: testsForTopic(manageTopicId)

    readonly property var activeNoteObj: noteForTopic(activeNoteTopicId)
    readonly property var activeFoldersFlat: flattenFolders(activeNoteObj ? (activeNoteObj.folders || []) : [], 0)
    readonly property var activeFolderObj: (activeNoteObj && activeFolderId) ? findFolderInTree(activeNoteObj.folders || [], activeFolderId) : null
    readonly property var activeDisplayedImages: {
        if (activeFolderObj && activeFolderObj.images) return activeFolderObj.images;
        if (activeNoteObj && activeNoteObj.images) return activeNoteObj.images;
        return [];
    }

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
            if (String(n.content || "").trim().length > 0 || (n.images && n.images.length > 0) || (n.folders && n.folders.length > 0)) c++;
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
            if (filterReason && String(item.reason || "") !== filterReason) continue;
            if (filterMode === "due" && (item.solved || Number(item.nextReviewAt || 0) > nowMs)) continue;
            if (filterMode === "starred" && !item.starred) continue;
            if (filterMode === "unsolved" && item.solved) continue;
            if (filterMode === "solved" && !item.solved) continue;
            if (qTxt) {
                var sub = subjectById(item.subjectId);
                var top = topicById(item.topicId);
                var tst = testById(item.testId);
                var hay = [
                    sub ? sub.name : "",
                    top ? top.name : "",
                    tst ? tst.name : "",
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
        tests = Array.isArray(res.tests) ? res.tests : [];
        questions = Array.isArray(res.questions) ? res.questions : [];
        notes = Array.isArray(res.notes) ? res.notes : [];
        loaded = true;
        if (res.addedTopicId) addTopicId = String(res.addedTopicId);
        if (res.addedTestId) addTestId = String(res.addedTestId);
        ensureSelections();
        if (activeNoteTopicId && !noteDirty) {
            var n = noteForTopic(activeNoteTopicId);
            var desired = "";
            if (n) {
                if (activeFolderId) {
                    var fld = findFolderInTree(n.folders || [], activeFolderId);
                    if (fld) desired = String(fld.content || "");
                    else activeFolderId = "";
                }
                if (!activeFolderId) desired = String(n.content || "");
            }
            if (noteEditor.text !== desired) {
                suppressNoteEditorSignal = true;
                noteEditor.text = desired;
                suppressNoteEditorSignal = false;
            }
        }
        if (selectedQuestionId && !selectedQuestion) {
            selectedQuestionId = "";
        }
    }

    property var _cmdQueue: []
    property bool _cmdRunning: false

    function runBook(args, busyLabel) {
        if (!bookExec.available) {
            showStatus(isEn ? "System backend unavailable." : "Sistem servisi kullanılamıyor.", true);
            return false;
        }
        if (_cmdRunning) {
            var q = _cmdQueue.slice();
            q.push({ args: args, label: busyLabel || "" });
            _cmdQueue = q;
            busy = true;
            return true;
        }
        _cmdRunning = true;
        busy = true;
        if (busyLabel) {
            statusMsg = busyLabel;
            statusIsError = false;
        }
        return bookExec.run(args);
    }

    function _pumpBookQueue() {
        if (_cmdRunning || _cmdQueue.length === 0) return;
        var q = _cmdQueue.slice();
        var next = q.shift();
        _cmdQueue = q;
        _cmdRunning = true;
        busy = true;
        if (next.label) {
            statusMsg = next.label;
            statusIsError = false;
        }
        bookExec.run(next.args);
    }

    function saveCurrentNote(silent) {
        if (!activeNoteTopicId) return;
        var n = noteForTopic(activeNoteTopicId);
        var payload;
        if (activeFolderId && n) {
            var updatedFolders = cloneAndPatchFolderContent(n.folders || [], activeFolderId, noteEditor.text);
            payload = JSON.stringify({ content: String(n.content || ""), folders: updatedFolders });
        } else if (n && n.folders && n.folders.length > 0) {
            payload = JSON.stringify({ content: noteEditor.text, folders: n.folders });
        } else {
            payload = noteEditor.text;
        }
        noteSaving = true;
        runBook(["book-save-note", activeNoteTopicId, payload], silent ? "" : (isEn ? "Saving note..." : "Not kaydediliyor..."));
    }

    function startUploadWithFilter(urlStr, sid, tid, testId, fMode) {
        if (!fMode || fMode === "original") {
            runBook(["book-add-question-file", sid, tid, urlStr, testId || "", "original"], isEn ? "Adding question..." : "Soru ekleniyor...");
            return;
        }
        if (jobSrcUrl && jobSrcUrl !== urlStr && jobOrigCanvas.isImageLoaded(jobSrcUrl)) {
            jobOrigCanvas.unloadImage(jobSrcUrl);
        }
        jobSrcUrl = urlStr;
        activeImgJob = {
            type: "upload",
            sid: sid,
            tid: tid,
            testId: testId || "",
            filterMode: fMode,
            stage: "load"
        };
        if (jobMetaImg.status === Image.Ready && jobOrigCanvas.isImageLoaded(urlStr)) {
            executeImgJob();
        } else {
            jobOrigCanvas.loadImage(urlStr);
        }
    }

    function startQuickRotate(q) {
        if (!q) return;
        var src = String(q.originalUrl || q.imageUrl || "");
        if (!src) return;
        if (src.toLowerCase().indexOf(".svg") >= 0) {
            runBook(["book-rotate-question", String(q.id)], "");
            return;
        }
        if (jobSrcUrl && jobSrcUrl !== src && jobOrigCanvas.isImageLoaded(jobSrcUrl)) {
            jobOrigCanvas.unloadImage(jobSrcUrl);
        }
        jobSrcUrl = src;
        activeImgJob = {
            type: "rotate",
            qid: String(q.id),
            filterMode: String(q.filterMode || "clean_marks"),
            strength: Number(q.cleanStrength !== undefined ? q.cleanStrength : 65),
            rmHi: q.removeHighlighter !== false,
            stage: "load"
        };
        if (jobMetaImg.status === Image.Ready && jobOrigCanvas.isImageLoaded(src)) {
            executeImgJob();
        } else {
            jobOrigCanvas.loadImage(src);
        }
    }

    function executeImgJob() {
        if (!activeImgJob || activeImgJob.stage !== "load") return;
        if (jobMetaImg.status !== Image.Ready || !jobOrigCanvas.isImageLoaded(jobSrcUrl)) return;
        var natW = Math.max(1, jobMetaImg.implicitWidth || 800);
        var natH = Math.max(1, jobMetaImg.implicitHeight || 600);
        var maxDim = 1350;
        var sc = Math.min(1, maxDim / Math.max(natW, natH));
        var tw = Math.max(1, Math.round(natW * sc));
        var th = Math.max(1, Math.round(natH * sc));

        if (activeImgJob.type === "rotate") {
            jobW = th;
            jobH = tw;
            activeImgJob.srcW = tw;
            activeImgJob.srcH = th;
        } else {
            jobW = tw;
            jobH = th;
        }
        activeImgJob.stage = "orig";
        jobOrigCanvas.requestPaint();
    }

    Timer {
        id: statusClearTimer
        interval: 4200
        repeat: false
        onTriggered: root.statusMsg = ""
    }

    Timer {
        id: noteAutosaveTimer
        interval: 750
        repeat: false
        onTriggered: {
            if (root.noteDirty && root.activeNoteTopicId) {
                root.saveCurrentNote(true);
            }
        }
    }

    // Offscreen hidden worker canvases for paper filtering & quick 90° rotation
    Item {
        width: 1; height: 1; clip: true; opacity: 0.001
        Image {
            id: jobMetaImg
            source: root.jobSrcUrl
            asynchronous: false
            cache: false
            onStatusChanged: root.executeImgJob()
        }
        Canvas {
            id: jobOrigCanvas
            width: Math.max(1, root.jobW)
            height: Math.max(1, root.jobH)
            renderTarget: Canvas.Image
            onImageLoaded: root.executeImgJob()
            onPaint: {
                var job = root.activeImgJob;
                if (!job || job.stage !== "orig") return;
                var ctx = getContext("2d");
                if (!ctx) return;
                if (job.type === "rotate") {
                    ctx.save();
                    ctx.fillStyle = "#ffffff";
                    ctx.fillRect(0, 0, root.jobW, root.jobH);
                    ctx.translate(root.jobW, 0);
                    ctx.rotate(Math.PI / 2);
                    ctx.drawImage(root.jobSrcUrl, 0, 0, job.srcW, job.srcH);
                    ctx.restore();
                } else {
                    ctx.fillStyle = "#ffffff";
                    ctx.fillRect(0, 0, root.jobW, root.jobH);
                    ctx.drawImage(root.jobSrcUrl, 0, 0, root.jobW, root.jobH);
                }
            }
            onPainted: {
                var job = root.activeImgJob;
                if (!job || job.stage !== "orig") return;
                var ts = Date.now();
                job.origPath = "/tmp/odak-book-wk-orig-" + ts + ".png";
                job.procPath = "/tmp/odak-book-wk-proc-" + ts + ".png";
                jobOrigCanvas.save(job.origPath);
                job.stage = "proc";
                jobProcCanvas.requestPaint();
            }
        }
        Canvas {
            id: jobProcCanvas
            width: Math.max(1, root.jobW)
            height: Math.max(1, root.jobH)
            renderTarget: Canvas.Image
            onPaint: {
                var job = root.activeImgJob;
                if (!job || job.stage !== "proc") return;
                var octx = jobOrigCanvas.getContext("2d");
                var pctx = getContext("2d");
                if (!octx || !pctx) return;
                var imgData = octx.getImageData(0, 0, root.jobW, root.jobH);
                var str = (job.strength !== undefined) ? job.strength : 65;
                var rmHi = (job.rmHi !== undefined) ? job.rmHi : true;
                BookImageProc.applyPaperFilterToImageData(imgData, job.filterMode, str, rmHi);
                pctx.putImageData(imgData, 0, 0);
            }
            onPainted: {
                var job = root.activeImgJob;
                if (!job || job.stage !== "proc") return;
                jobProcCanvas.save(job.procPath);
                root.activeImgJob = null;
                if (job.type === "rotate") {
                    root.runBook([
                        "book-update-question-images",
                        job.qid,
                        job.filterMode,
                        String(job.strength),
                        job.rmHi ? "1" : "0",
                        job.origPath,
                        job.procPath
                    ], isEn ? "Rotating question..." : "Soru döndürülüyor...");
                } else {
                    root.runBook([
                        "book-add-question-processed",
                        job.sid,
                        job.tid,
                        job.testId || "",
                        job.filterMode,
                        job.origPath,
                        job.procPath
                    ], isEn ? "Cleaning & saving question..." : "Kağıt temizlenip kaydediliyor...");
                }
            }
        }
    }

    SystemExec {
        id: bookExec
        onAvailableChanged: {
            if (available && !root.loaded) {
                root.runBook(["book-load"], "");
            }
        }
        onFinished: function(command, stdout, stderr, exitCode) {
            root._cmdRunning = false;
            root.noteSaving = false;
            root._handleExecResult(command, stdout);
            root.busy = (root._cmdQueue.length > 0);
            root._pumpBookQueue();
        }
    }

    function _handleExecResult(command, stdout) {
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

        if (command.indexOf("'book-capture-temp'") >= 0) {
            var capUrl = String(res.url || "");
            if (root.spectacleMode === "slicer") {
                slicerOverlay.loadPageUrl(capUrl);
            } else {
                root.startUploadWithFilter(capUrl, root.addSubjectId, root.addTopicId, root.addTestId, root.addFilterMode);
            }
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
            root.lastSavedClock = root.formatClockNow();
        } else if (command.indexOf("'book-load-demos'") >= 0) {
            var ad = Number(res.addedCount) || 0;
            root.showStatus(ad + (isEn ? " demo questions loaded" : " örnek soru yüklendi"), false);
        } else if (command.indexOf("'book-add-question-") >= 0) {
            root.showStatus(isEn ? "Question added to local book" : "Soru yerel kitaba eklendi", false);
        } else if (command.indexOf("'book-add-note-image'") >= 0 || command.indexOf("'book-add-folder-image'") >= 0) {
            root.showStatus(isEn ? "Image attached to note" : "Görsel nota eklendi", false);
        } else if (command.indexOf("'book-add-folder'") >= 0 && res.addedFolderId) {
            root.selectNoteTarget(root.activeNoteTopicId, String(res.addedFolderId));
        } else if (command.indexOf("'book-delete-question'") >= 0) {
            root.selectedQuestionId = "";
            root.showStatus(isEn ? "Question deleted" : "Soru silindi", false);
        }
    }

    // Native File Dialogs
    Dialogs.FileDialog {
        id: questionFileDialog
        title: isEn ? "Select Question Image" : "Soru Görseli Seç"
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp *.bmp *.gif)", "All files (*)"]
        onAccepted: {
            if (selectedFile && selectedFile.toString().length > 0) {
                root.startUploadWithFilter(selectedFile.toString(), root.addSubjectId, root.addTopicId, root.addTestId, root.addFilterMode);
            }
        }
    }

    Dialogs.FileDialog {
        id: noteImageDialog
        title: isEn ? "Attach Image to Note" : "Nota Görsel Ekle"
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp *.bmp *.gif)", "All files (*)"]
        onAccepted: {
            if (selectedFile && selectedFile.toString().length > 0 && root.activeNoteTopicId) {
                if (root.activeFolderId) {
                    root.runBook(["book-add-folder-image", root.activeNoteTopicId, root.activeFolderId, selectedFile.toString()], isEn ? "Attaching image..." : "Görsel ekleniyor...");
                } else {
                    root.runBook(["book-add-note-image", root.activeNoteTopicId, selectedFile.toString()], isEn ? "Attaching image..." : "Görsel ekleniyor...");
                }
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
            height: 24
            radius: 6
            color: root.statusIsError ? Qt.rgba(0.95, 0.25, 0.25, 0.18) : Theme.rgba(hud.palette.accent, 0.14)
            border.width: 1
            border.color: root.statusIsError ? "#EF4444" : Theme.rgba(hud.palette.accent, 0.40)
            Text {
                anchors.left: parent.left; anchors.right: parent.right
                anchors.leftMargin: 10; anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                text: root.statusMsg.length > 0 ? root.statusMsg : (isEn ? "Working..." : "İşleniyor...")
                color: root.statusIsError ? "#F87171" : hud.palette.accent
                font.pixelSize: hud.fs(10); font.bold: true; elide: Text.ElideMiddle
            }
        }

        // ============================================================
        // SUB-TAB 1: YANLIŞ SORULAR
        // ============================================================
        ColumnLayout {
            visible: root.subTab === "questions"
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 7

            // Quick Add Bar (Subject + Topic + +Topic + Test + +Test + FilterMode + Actions)
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: addComposerCol.implicitHeight + 12
                radius: root.cardR
                color: hud.palette.rowAlt
                border.width: 1
                border.color: hud.palette.cardBorder

                ColumnLayout {
                    id: addComposerCol
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    anchors.margins: 6
                    spacing: 6

                    Flow {
                        Layout.fillWidth: true
                        spacing: 5

                        QQC2.ComboBox {
                            width: 118; height: 28
                            model: root.subjects; textRole: "name"
                            currentIndex: {
                                for (var i = 0; i < root.subjects.length; i++) if (String(root.subjects[i].id) === root.addSubjectId) return i;
                                return 0;
                            }
                            onActivated: function(idx) {
                                if (root.subjects[idx]) {
                                    root.addSubjectId = String(root.subjects[idx].id);
                                    root.ensureSelections();
                                }
                            }
                        }

                        Row {
                            spacing: 2
                            QQC2.ComboBox {
                                width: 126; height: 28
                                model: root.addTopicsModel; textRole: "name"
                                currentIndex: {
                                    for (var i = 0; i < root.addTopicsModel.length; i++) if (String(root.addTopicsModel[i].id) === root.addTopicId) return i;
                                    return 0;
                                }
                                onActivated: function(idx) {
                                    if (root.addTopicsModel[idx]) {
                                        root.addTopicId = String(root.addTopicsModel[idx].id);
                                        root.addTestId = "";
                                    }
                                }
                            }
                            Rectangle {
                                width: 24; height: 28; radius: 5
                                color: root.quickTopicOpen ? hud.palette.accent : hud.palette.buttonBg
                                border.width: 1; border.color: hud.palette.cardBorder
                                Text { anchors.centerIn: parent; text: "+"; color: root.quickTopicOpen ? hud.palette.onAccent : hud.palette.textPrimary; font.pixelSize: hud.fs(13); font.bold: true }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.quickTopicOpen = !root.quickTopicOpen;
                                        root.quickTestOpen = false;
                                        if (root.quickTopicOpen) quickTopicInput.forceActiveFocus();
                                    }
                                }
                            }
                        }

                        Row {
                            spacing: 2
                            QQC2.ComboBox {
                                width: 108; height: 28
                                model: root.addTestsModel; textRole: "name"
                                currentIndex: {
                                    for (var i = 0; i < root.addTestsModel.length; i++) if (String(root.addTestsModel[i].id) === root.addTestId) return i;
                                    return 0;
                                }
                                onActivated: function(idx) {
                                    if (root.addTestsModel[idx]) root.addTestId = String(root.addTestsModel[idx].id);
                                }
                            }
                            Rectangle {
                                width: 24; height: 28; radius: 5
                                color: root.quickTestOpen ? hud.palette.accent : hud.palette.buttonBg
                                border.width: 1; border.color: hud.palette.cardBorder
                                Text { anchors.centerIn: parent; text: "+"; color: root.quickTestOpen ? hud.palette.onAccent : hud.palette.textPrimary; font.pixelSize: hud.fs(13); font.bold: true }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.quickTestOpen = !root.quickTestOpen;
                                        root.quickTopicOpen = false;
                                        if (root.quickTestOpen) quickTestInput.forceActiveFocus();
                                    }
                                }
                            }
                        }

                        QQC2.ComboBox {
                            width: 142; height: 28
                            model: BookImageProc.FILTER_MODES
                            textRole: root.isEn ? "en" : "tr"
                            currentIndex: {
                                for (var i = 0; i < BookImageProc.FILTER_MODES.length; i++) if (BookImageProc.FILTER_MODES[i].id === root.addFilterMode) return i;
                                return 0;
                            }
                            onActivated: function(idx) {
                                if (BookImageProc.FILTER_MODES[idx]) root.addFilterMode = BookImageProc.FILTER_MODES[idx].id;
                            }
                        }

                        Rectangle {
                            height: 28; width: specLbl.implicitWidth + 14; radius: 6
                            color: hud.palette.accent
                            Text { id: specLbl; anchors.centerIn: parent; text: isEn ? "📷 Spectacle" : "📷 Ekran Yakala"; color: hud.palette.onAccent; font.pixelSize: hud.fs(10); font.bold: true }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.addFilterMode === "original") {
                                        root.runBook(["book-add-question-spectacle", root.addSubjectId, root.addTopicId, root.addTestId, "original"], isEn ? "Select a region with Spectacle..." : "Spectacle ile soru alanını seç...");
                                    } else {
                                        root.spectacleMode = "single";
                                        root.runBook(["book-capture-temp"], isEn ? "Select a region with Spectacle..." : "Spectacle ile soru alanını seç...");
                                    }
                                }
                            }
                        }

                        Rectangle {
                            height: 28; width: fileLbl.implicitWidth + 14; radius: 6
                            color: Theme.rgba(hud.palette.accent, 0.16); border.width: 1; border.color: hud.palette.accent
                            Text { id: fileLbl; anchors.centerIn: parent; text: isEn ? "+ Image" : "+ Dosyadan"; color: hud.palette.accent; font.pixelSize: hud.fs(10); font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: questionFileDialog.open() }
                        }

                        Rectangle {
                            height: 28; width: slcLbl.implicitWidth + 14; radius: 6
                            color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                            Text { id: slcLbl; anchors.centerIn: parent; text: isEn ? "✂ Slice Page" : "✂ Sayfa Doğra"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(10); font.bold: true }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: slicerOverlay.openWithDefaults()
                            }
                        }

                        Rectangle {
                            height: 28; width: pdfTopLbl.implicitWidth + 14; radius: 6
                            color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                            Text { id: pdfTopLbl; anchors.centerIn: parent; text: isEn ? "📄 PDF Book" : "📄 PDF Kitap"; color: hud.palette.accent; font.pixelSize: hud.fs(10); font.bold: true }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: pdfOverlay.openForMode("questions", root.filterSubjectId ? ("sub:" + root.filterSubjectId) : "all")
                            }
                        }
                    }

                    // Inline quick Topic creation
                    RowLayout {
                        visible: root.quickTopicOpen
                        Layout.fillWidth: true
                        spacing: 6
                        QQC2.TextField {
                            id: quickTopicInput
                            Layout.fillWidth: true; height: 26
                            placeholderText: isEn ? "New topic name..." : "Hızlı yeni konu adı..."
                            color: hud.palette.textPrimary; font.pixelSize: hud.fs(11)
                            background: Rectangle { radius: 6; color: hud.palette.subCardBg; border.width: 1; border.color: hud.palette.accent }
                            onAccepted: {
                                if (root.addSubjectId && text.trim().length > 0) {
                                    root.runBook(["book-add-topic", root.addSubjectId, text.trim()], "");
                                    text = ""; root.quickTopicOpen = false;
                                }
                            }
                        }
                        Rectangle {
                            height: 26; width: qtAddLbl.implicitWidth + 14; radius: 6; color: hud.palette.accent
                            Text { id: qtAddLbl; anchors.centerIn: parent; text: isEn ? "Add Topic" : "Konu Ekle"; color: hud.palette.onAccent; font.pixelSize: hud.fs(10); font.bold: true }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.addSubjectId && quickTopicInput.text.trim().length > 0) {
                                        root.runBook(["book-add-topic", root.addSubjectId, quickTopicInput.text.trim()], "");
                                        quickTopicInput.text = ""; root.quickTopicOpen = false;
                                    }
                                }
                            }
                        }
                    }

                    // Inline quick Test creation
                    RowLayout {
                        visible: root.quickTestOpen
                        Layout.fillWidth: true
                        spacing: 6
                        QQC2.TextField {
                            id: quickTestInput
                            Layout.fillWidth: true; height: 26
                            placeholderText: isEn ? "New test/exam name (e.g. Test 1)..." : "Yeni test / deneme adı (Örn: Test 1)..."
                            color: hud.palette.textPrimary; font.pixelSize: hud.fs(11)
                            background: Rectangle { radius: 6; color: hud.palette.subCardBg; border.width: 1; border.color: hud.palette.accent }
                            onAccepted: {
                                if (root.addTopicId && text.trim().length > 0) {
                                    root.runBook(["book-add-test", root.addTopicId, text.trim()], "");
                                    text = ""; root.quickTestOpen = false;
                                }
                            }
                        }
                        Rectangle {
                            height: 26; width: qtsAddLbl.implicitWidth + 14; radius: 6; color: hud.palette.accent
                            Text { id: qtsAddLbl; anchors.centerIn: parent; text: isEn ? "Add Test" : "Test Ekle"; color: hud.palette.onAccent; font.pixelSize: hud.fs(10); font.bold: true }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.addTopicId && quickTestInput.text.trim().length > 0) {
                                        root.runBook(["book-add-test", root.addTopicId, quickTestInput.text.trim()], "");
                                        quickTestInput.text = ""; root.quickTestOpen = false;
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Filter chips + Subject filter + Error Reason filter + Search
            Flow {
                Layout.fillWidth: true
                spacing: 5

                Repeater {
                    model: [
                        { id: "all",      tr: "Tümü",         en: "All" },
                        { id: "due",      tr: "Tekrar (" + root.dueCount + ")", en: "Due (" + root.dueCount + ")" },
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
                            id: fChipLbl; anchors.centerIn: parent
                            text: root.isEn ? modelData.en : modelData.tr
                            color: active ? hud.palette.accent : hud.palette.textSecondary
                            font.pixelSize: hud.fs(10); font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: root.filterMode = modelData.id
                        }
                    }
                }

                QQC2.ComboBox {
                    width: 122; height: 25
                    model: root.subjectFilterModel; textRole: "name"
                    currentIndex: {
                        for (var i = 0; i < root.subjectFilterModel.length; i++) if (String(root.subjectFilterModel[i].id) === root.filterSubjectId) return i;
                        return 0;
                    }
                    onActivated: function(idx) {
                        if (root.subjectFilterModel[idx]) root.filterSubjectId = String(root.subjectFilterModel[idx].id);
                    }
                }

                QQC2.ComboBox {
                    width: 132; height: 25
                    model: root.reasonFilterModel; textRole: "label"
                    currentIndex: {
                        for (var i = 0; i < root.reasonFilterModel.length; i++) if (root.reasonFilterModel[i].val === root.filterReason) return i;
                        return 0;
                    }
                    onActivated: function(idx) {
                        if (root.reasonFilterModel[idx]) root.filterReason = String(root.reasonFilterModel[idx].val);
                    }
                }

                QQC2.TextField {
                    width: 140; height: 25
                    placeholderText: isEn ? "Search..." : "Soru/konu/test ara..."
                    color: hud.palette.textPrimary; font.pixelSize: hud.fs(11)
                    background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                    onTextEdited: root.searchQuery = text
                }
            }

            // Empty state (with Slice Page + Load Demos buttons)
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
                    spacing: 10
                    width: Math.min(parent.width - 40, 420)

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.questions.length === 0
                            ? (isEn ? "No wrong questions yet" : "Henüz yanlış soru eklenmedi")
                            : (isEn ? "No questions match this filter" : "Bu filtreye uyan soru yok")
                        color: hud.palette.textPrimary
                        font.pixelSize: hud.fs(14); font.bold: true
                    }
                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: root.questions.length === 0
                            ? (isEn
                                ? "Capture with Spectacle, slice multiple questions from a page, load sample questions, or import your HTML backup."
                                : "Spectacle ile soru yakala, tam sayfadan çoklu soru kes, örnek soruları yükle veya HTML yedeğini içe aktar.")
                            : (isEn ? "Try clearing your search or switching filters." : "Aramayı temizlemeyi veya başka bir filtre seçmeyi dene.")
                        color: hud.palette.textMuted
                        font.pixelSize: hud.fs(11)
                    }
                    RowLayout {
                        visible: root.questions.length === 0
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 8
                        Rectangle {
                            height: 30; width: empSliceLbl.implicitWidth + 18; radius: 7
                            color: hud.palette.accent
                            Text { id: empSliceLbl; anchors.centerIn: parent; text: isEn ? "✂ Open Page Slicer" : "✂ Sayfa Doğrama Aç"; color: hud.palette.onAccent; font.pixelSize: hud.fs(11); font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: slicerOverlay.openWithDefaults() }
                        }
                        Rectangle {
                            height: 30; width: empDemoLbl.implicitWidth + 18; radius: 7
                            color: Theme.rgba(hud.palette.accent, 0.16)
                            border.width: 1; border.color: hud.palette.accent
                            Text { id: empDemoLbl; anchors.centerIn: parent; text: isEn ? "✨ Load Demo Questions" : "✨ Örnek Soruları Yükle"; color: hud.palette.accent; font.pixelSize: hud.fs(11); font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.runBook(["book-load-demos"], isEn ? "Loading demos..." : "Örnekler yükleniyor...") }
                        }
                    }
                }
            }

            // Scrollable Question Grid (QuestionCard parity)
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
                    columns: Math.max(1, Math.floor((width + 8) / 225))
                    spacing: 8

                    Repeater {
                        model: root.filteredQuestions
                        delegate: Rectangle {
                            id: qCard
                            required property var modelData
                            required property int index
                            readonly property var subObj: root.subjectById(modelData.subjectId)
                            readonly property var topObj: root.topicById(modelData.topicId)
                            readonly property var tstObj: root.testById(modelData.testId)
                            readonly property bool isDue: !modelData.solved && Number(modelData.nextReviewAt || 0) <= Date.now()
                            readonly property int cardW: Math.floor((qGrid.width - (qGrid.columns - 1) * qGrid.spacing) / qGrid.columns)

                            width: Math.max(175, cardW)
                            height: 236
                            radius: root.cardR
                            color: hud.palette.rowAlt
                            border.width: qCardMouse.containsMouse ? 1.5 : 1
                            border.color: qCardMouse.containsMouse
                                ? hud.palette.accent
                                : (isDue ? Theme.rgba(hud.palette.accent, 0.50) : hud.palette.cardBorder)
                            clip: true

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 7
                                spacing: 4

                                // Header row: Subject dot + name + badges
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
                                        font.pixelSize: hud.fs(10); font.bold: true
                                        Layout.fillWidth: true; elide: Text.ElideRight
                                    }
                                    Rectangle {
                                        visible: Boolean(modelData.fullWidth)
                                        height: 15; width: wideLbl.implicitWidth + 8; radius: 4
                                        color: Theme.rgba(hud.palette.accent, 0.22)
                                        Text { id: wideLbl; anchors.centerIn: parent; text: isEn ? "Wide" : "Geniş"; color: hud.palette.accent; font.pixelSize: hud.fs(8); font.bold: true }
                                    }
                                    Text { visible: Boolean(modelData.starred); text: "★"; color: "#FBBF24"; font.pixelSize: hud.fs(11) }
                                    Text { visible: Boolean(modelData.solved); text: "✓"; color: "#22C55E"; font.pixelSize: hud.fs(11); font.bold: true }
                                }

                                // Thumbnail area
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 6
                                    color: Qt.rgba(0, 0, 0, 0.24)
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
                                        anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 4
                                        height: 15; width: dueLbl.implicitWidth + 8; radius: 4
                                        color: hud.palette.accent
                                        Text { id: dueLbl; anchors.centerIn: parent; text: isEn ? "DUE" : "TEKRAR"; color: hud.palette.onAccent; font.pixelSize: hud.fs(8); font.bold: true }
                                    }
                                    MouseArea {
                                        id: qCardMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.selectedQuestionId = String(modelData.id)
                                    }
                                }

                                // Meta row: #idx · Answer · TestName / Topic
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    Text {
                                        text: "#" + (qCard.index + 1)
                                        color: hud.palette.textMuted
                                        font.pixelSize: hud.fs(9); font.family: hud.palette.fontMono || "monospace"
                                    }
                                    Text {
                                        text: (topObj ? String(topObj.name) : "") + (tstObj ? (" · " + String(tstObj.name)) : "")
                                        color: hud.palette.textSecondary
                                        font.pixelSize: hud.fs(9); font.bold: true
                                        Layout.fillWidth: true; elide: Text.ElideRight
                                    }
                                    Rectangle {
                                        visible: String(modelData.answer || "").length > 0
                                        height: 15; width: ansChipLbl.implicitWidth + 8; radius: 4
                                        color: Theme.rgba(hud.palette.accent, 0.20)
                                        Text { id: ansChipLbl; anchors.centerIn: parent; text: String(modelData.answer || ""); color: hud.palette.accent; font.pixelSize: hud.fs(9); font.bold: true }
                                    }
                                }

                                // Optional reason / note preview
                                Text {
                                    visible: String(modelData.reason || "").length > 0 || String(modelData.note || "").length > 0
                                    Layout.fillWidth: true
                                    text: (modelData.reason ? ("[" + modelData.reason + "] ") : "") + String(modelData.note || "")
                                    color: hud.palette.textMuted
                                    font.pixelSize: hud.fs(9)
                                    elide: Text.ElideRight
                                }

                                // Quick Action Bar (✎, ↻, ★, 🔔, ✓, 🗑)
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 4

                                    Rectangle {
                                        height: 22; Layout.fillWidth: true; radius: 5
                                        color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                                        Text { anchors.centerIn: parent; text: isEn ? "✎ Edit" : "✎ Düzenle"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(9); font.bold: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.selectedQuestionId = String(modelData.id) }
                                    }
                                    Rectangle {
                                        width: 24; height: 22; radius: 5
                                        color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                                        Text { anchors.centerIn: parent; text: "↻"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(11); font.bold: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.startQuickRotate(modelData) }
                                    }
                                    Rectangle {
                                        width: 24; height: 22; radius: 5
                                        color: modelData.starred ? Qt.rgba(0.98, 0.75, 0.14, 0.22) : hud.palette.buttonBg
                                        border.width: 1; border.color: modelData.starred ? "#FBBF24" : hud.palette.cardBorder
                                        Text { anchors.centerIn: parent; text: "★"; color: modelData.starred ? "#FBBF24" : hud.palette.textMuted; font.pixelSize: hud.fs(11) }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: root.runBook(["book-update-question", JSON.stringify({ id: String(modelData.id), starred: !modelData.starred })], "")
                                        }
                                    }
                                    Rectangle {
                                        width: 24; height: 22; radius: 5
                                        color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                                        Text { anchors.centerIn: parent; text: "🔔"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(10) }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.runBook(["book-update-question", JSON.stringify({ id: String(modelData.id), solved: false, nextReviewAt: Date.now() })], "");
                                                root.showStatus(isEn ? "Moved to today's review" : "Bugünkü tekrar listesine alındı", false);
                                            }
                                        }
                                    }
                                    Rectangle {
                                        width: 24; height: 22; radius: 5
                                        color: modelData.solved ? Qt.rgba(0.13, 0.77, 0.37, 0.22) : hud.palette.buttonBg
                                        border.width: 1; border.color: modelData.solved ? "#22C55E" : hud.palette.cardBorder
                                        Text { anchors.centerIn: parent; text: "✓"; color: modelData.solved ? "#22C55E" : hud.palette.textMuted; font.pixelSize: hud.fs(11); font.bold: true }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: root.runBook(["book-update-question", JSON.stringify({ id: String(modelData.id), solved: !modelData.solved })], "")
                                        }
                                    }
                                    Rectangle {
                                        width: 24; height: 22; radius: 5
                                        color: Qt.rgba(0.95, 0.25, 0.25, 0.14); border.width: 1; border.color: Qt.rgba(0.95, 0.25, 0.25, 0.45)
                                        Text { anchors.centerIn: parent; text: "×"; color: "#F87171"; font.pixelSize: hud.fs(12); font.bold: true }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: root.runBook(["book-delete-question", String(modelData.id)], "")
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
        // SUB-TAB 2: DERS NOTLARI (OTOMATİK KAYIT & ALT KLASÖR AĞACI)
        // ============================================================
        RowLayout {
            visible: root.subTab === "notes"
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10

            // Left sidebar: Subject + Topic list + Nested Subfolders tree
            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: 226
                Layout.minimumWidth: 180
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

                    Text { text: isEn ? "TOPICS" : "KONULAR"; color: hud.palette.textMuted; font.pixelSize: hud.fs(9); font.bold: true; font.letterSpacing: 0.8 }
                    ListView {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.min(180, Math.max(84, parent.height * 0.36))
                        clip: true
                        spacing: 3
                        model: root.noteTopicsModel
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool sel: root.activeNoteTopicId === String(modelData.id)
                            readonly property var nObj: root.noteForTopic(modelData.id)
                            readonly property bool hasContent: Boolean(nObj && (String(nObj.content || "").trim().length > 0 || (nObj.images && nObj.images.length > 0) || (nObj.folders && nObj.folders.length > 0)))

                            width: ListView.view.width
                            height: 28
                            radius: 6
                            color: sel ? Theme.rgba(hud.palette.accent, 0.22) : (tMouse.containsMouse ? hud.palette.buttonBg : "transparent")
                            border.width: sel ? 1 : 0
                            border.color: hud.palette.accent

                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 5
                                Rectangle { width: 6; height: 6; radius: 3; color: hasContent ? hud.palette.accent : hud.palette.cardBorder }
                                Text {
                                    text: String(modelData.name || "")
                                    color: sel ? hud.palette.accent : hud.palette.textPrimary
                                    font.pixelSize: hud.fs(11); font.bold: sel
                                    Layout.fillWidth: true; elide: Text.ElideRight
                                }
                            }
                            MouseArea {
                                id: tMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectNoteTarget(modelData.id, "")
                            }
                        }
                    }

                    // Topic root note item + Subfolder Tree header
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Text { text: isEn ? "SUBFOLDERS" : "ALT KLASÖRLER"; color: hud.palette.textMuted; font.pixelSize: hud.fs(9); font.bold: true; Layout.fillWidth: true }
                        Rectangle {
                            height: 20; width: addRFldLbl.implicitWidth + 10; radius: 5
                            color: Theme.rgba(hud.palette.accent, 0.16); border.width: 1; border.color: hud.palette.accent
                            Text { id: addRFldLbl; anchors.centerIn: parent; text: isEn ? "+ Folder" : "+ Klasör"; color: hud.palette.accent; font.pixelSize: hud.fs(9); font.bold: true }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (!root.activeNoteTopicId) return;
                                    root.folderPromptMode = "addRoot";
                                    root.folderPromptTargetId = "";
                                    folderNameField.text = "";
                                    folderNameField.forceActiveFocus();
                                }
                            }
                        }
                    }

                    // Inline add/rename folder prompt
                    RowLayout {
                        visible: root.folderPromptMode.length > 0
                        Layout.fillWidth: true
                        spacing: 4
                        QQC2.TextField {
                            id: folderNameField
                            Layout.fillWidth: true; height: 24
                            placeholderText: root.folderPromptMode === "rename" ? (isEn ? "Rename..." : "Yeni ad...") : (isEn ? "Folder name..." : "Klasör adı...")
                            color: hud.palette.textPrimary; font.pixelSize: hud.fs(10)
                            background: Rectangle { radius: 5; color: hud.palette.subCardBg; border.width: 1; border.color: hud.palette.accent }
                            onAccepted: confirmFolderBtn.submit()
                        }
                        Rectangle {
                            id: confirmFolderBtn
                            width: 24; height: 24; radius: 5; color: hud.palette.accent
                            function submit() {
                                var nm = folderNameField.text.trim();
                                if (!nm || !root.activeNoteTopicId) { root.folderPromptMode = ""; return; }
                                if (root.folderPromptMode === "addRoot") {
                                    root.runBook(["book-add-folder", root.activeNoteTopicId, "", nm], "");
                                } else if (root.folderPromptMode === "addChild") {
                                    root.runBook(["book-add-folder", root.activeNoteTopicId, root.folderPromptTargetId, nm], "");
                                } else if (root.folderPromptMode === "rename") {
                                    root.runBook(["book-rename-folder", root.activeNoteTopicId, root.folderPromptTargetId, nm], "");
                                }
                                root.folderPromptMode = "";
                                folderNameField.text = "";
                            }
                            Text { anchors.centerIn: parent; text: "✓"; color: hud.palette.onAccent; font.pixelSize: hud.fs(11); font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: confirmFolderBtn.submit() }
                        }
                    }

                    // Root topic note selector button
                    Rectangle {
                        visible: root.activeNoteTopicId.length > 0
                        Layout.fillWidth: true
                        height: 26; radius: 6
                        color: root.activeFolderId === "" ? Theme.rgba(hud.palette.accent, 0.22) : hud.palette.subCardBg
                        border.width: root.activeFolderId === "" ? 1 : 0; border.color: hud.palette.accent
                        Text {
                            anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 8
                            text: isEn ? "📄 Topic Main Note" : "📄 Konu Ana Notu"
                            color: root.activeFolderId === "" ? hud.palette.accent : hud.palette.textPrimary
                            font.pixelSize: hud.fs(10); font.bold: root.activeFolderId === ""
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.selectNoteTarget(root.activeNoteTopicId, "") }
                    }

                    // Indented recursive folder list
                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 3
                        model: root.activeFoldersFlat
                        delegate: Rectangle {
                            required property var modelData
                            readonly property var fld: modelData.folder
                            readonly property int depth: modelData.depth
                            readonly property bool sel: root.activeFolderId === String(fld.id)

                            width: ListView.view.width
                            height: 26; radius: 6
                            color: sel ? Theme.rgba(hud.palette.accent, 0.22) : (fRowMouse.containsMouse ? hud.palette.buttonBg : "transparent")
                            border.width: sel ? 1 : 0; border.color: hud.palette.accent

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6 + Math.min(depth, 4) * 12
                                anchors.rightMargin: 4
                                spacing: 3

                                Text { text: "▸"; color: sel ? hud.palette.accent : hud.palette.textMuted; font.pixelSize: hud.fs(10) }
                                Text {
                                    text: String(fld.name || "")
                                    color: sel ? hud.palette.accent : hud.palette.textPrimary
                                    font.pixelSize: hud.fs(10); font.bold: sel
                                    Layout.fillWidth: true; elide: Text.ElideRight
                                }
                                // + Alt Klasör
                                Text {
                                    text: "+"; color: hud.palette.accent; font.pixelSize: hud.fs(12); font.bold: true
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.folderPromptMode = "addChild";
                                            root.folderPromptTargetId = String(fld.id);
                                            folderNameField.text = "";
                                            folderNameField.forceActiveFocus();
                                        }
                                    }
                                }
                                // Rename
                                Text {
                                    text: "✎"; color: hud.palette.textMuted; font.pixelSize: hud.fs(10)
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.folderPromptMode = "rename";
                                            root.folderPromptTargetId = String(fld.id);
                                            folderNameField.text = String(fld.name || "");
                                            folderNameField.forceActiveFocus();
                                        }
                                    }
                                }
                                // Delete
                                Text {
                                    text: "×"; color: "#F87171"; font.pixelSize: hud.fs(12); font.bold: true
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (root.activeFolderId === String(fld.id)) root.activeFolderId = "";
                                            root.runBook(["book-delete-folder", root.activeNoteTopicId, String(fld.id)], "");
                                        }
                                    }
                                }
                            }
                            MouseArea {
                                id: fRowMouse; anchors.fill: parent; z: -1; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectNoteTarget(root.activeNoteTopicId, String(fld.id))
                            }
                        }
                    }
                }
            }

            // Right side: Note editor + autosave status + attached images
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
                            text: (tObj ? String(tObj.name) : (isEn ? "Select a topic" : "Bir konu seç"))
                                + (root.activeFolderObj ? (" › " + String(root.activeFolderObj.name)) : "")
                            color: hud.palette.textPrimary
                            font.pixelSize: hud.fs(13); font.bold: true
                            Layout.fillWidth: true; elide: Text.ElideRight
                        }
                        Text {
                            text: root.noteSaving
                                ? (isEn ? "Saving..." : "Kaydediliyor...")
                                : (root.noteDirty
                                    ? (isEn ? "• Unsaved" : "• Değişiklik var")
                                    : (root.lastSavedClock ? ((isEn ? "✓ Saved · " : "✓ Kaydedildi · ") + root.lastSavedClock) : ""))
                            color: root.noteDirty ? "#F59E0B" : (root.noteSaving ? hud.palette.accent : "#22C55E")
                            font.pixelSize: hud.fs(10); font.bold: true
                        }
                        Rectangle {
                            height: 26; width: snLbl.implicitWidth + 14; radius: 6
                            color: hud.palette.accent; opacity: root.activeNoteTopicId ? 1.0 : 0.45
                            Text { id: snLbl; anchors.centerIn: parent; text: isEn ? "Save" : "Kaydet"; color: hud.palette.onAccent; font.pixelSize: hud.fs(11); font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.saveCurrentNote(false) }
                        }
                        Rectangle {
                            height: 26; width: sImgLbl.implicitWidth + 12; radius: 6
                            color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                            Text { id: sImgLbl; anchors.centerIn: parent; text: "📷"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(12) }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (!root.activeNoteTopicId) return;
                                    if (root.activeFolderId) {
                                        root.runBook(["book-add-folder-image", root.activeNoteTopicId, root.activeFolderId, "spectacle"], isEn ? "Capturing with Spectacle..." : "Spectacle ile görsel seç...");
                                    } else {
                                        root.runBook(["book-add-note-image", root.activeNoteTopicId, "spectacle"], isEn ? "Capturing with Spectacle..." : "Spectacle ile görsel seç...");
                                    }
                                }
                            }
                        }
                        Rectangle {
                            height: 26; width: fImgLbl.implicitWidth + 12; radius: 6
                            color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                            Text { id: fImgLbl; anchors.centerIn: parent; text: isEn ? "+ Img" : "+ Görsel"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(10); font.bold: true }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: if (root.activeNoteTopicId) noteImageDialog.open()
                            }
                        }
                        Rectangle {
                            height: 26; width: nPdfLbl.implicitWidth + 12; radius: 6
                            color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                            Text { id: nPdfLbl; anchors.centerIn: parent; text: "PDF"; color: hud.palette.accent; font.pixelSize: hud.fs(10); font.bold: true }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: pdfOverlay.openForMode("notes", root.activeNoteTopicId ? ("top:" + root.activeNoteTopicId) : "all")
                            }
                        }
                    }

                    QQC2.ScrollView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true

                        QQC2.TextArea {
                            id: noteEditor
                            placeholderText: root.activeFolderObj
                                ? (isEn ? "Notes for this subfolder..." : "Bu alt klasörün notlarını, formüllerini yaz...")
                                : (isEn ? "Write your topic summary, formulas, or key takeaways here..." : "Konu özetini, formülleri ve önemli noktaları buraya yaz...")
                            color: hud.palette.textPrimary
                            font.pixelSize: hud.fs(12)
                            wrapMode: TextEdit.Wrap
                            selectByMouse: true
                            background: Rectangle {
                                radius: 7; color: hud.palette.subCardBg
                                border.width: 1; border.color: hud.palette.cardBorder
                            }
                            onTextChanged: {
                                if (!root.suppressNoteEditorSignal && activeFocus) {
                                    root.noteDirty = true;
                                    noteAutosaveTimer.restart();
                                }
                            }
                        }
                    }

                    // Attached images horizontal strip (Topic or Active Subfolder)
                    Flickable {
                        visible: root.activeDisplayedImages.length > 0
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
                                model: root.activeDisplayedImages
                                delegate: Rectangle {
                                    required property var modelData
                                    width: 108; height: 78; radius: 7
                                    color: Qt.rgba(0, 0, 0, 0.25)
                                    border.width: 1; border.color: hud.palette.cardBorder
                                    clip: true

                                    Image {
                                        anchors.fill: parent; anchors.margins: 3
                                        source: String(modelData.url || "")
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true; cache: false
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.previewImageUrl = String(modelData.url || "")
                                    }
                                    Rectangle {
                                        anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 3
                                        width: 18; height: 18; radius: 9; color: Qt.rgba(0, 0, 0, 0.72)
                                        Text { anchors.centerIn: parent; text: "×"; color: "#F87171"; font.pixelSize: hud.fs(12); font.bold: true }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (root.activeFolderId) {
                                                    root.runBook(["book-delete-folder-image", root.activeNoteTopicId, root.activeFolderId, String(modelData.file || "")], "");
                                                } else {
                                                    root.runBook(["book-delete-note-image", root.activeNoteTopicId, String(modelData.file || "")], "");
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
                                    color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true; font.letterSpacing: 1
                                }
                                Text {
                                    text: root.storageDir
                                    color: hud.palette.textPrimary; font.pixelSize: hud.fs(11)
                                    font.family: hud.palette.fontMono || "monospace"; elide: Text.ElideMiddle; Layout.fillWidth: true
                                }
                            }
                            Rectangle {
                                height: 28; width: openDirLbl.implicitWidth + 16; radius: 6
                                color: Theme.rgba(hud.palette.accent, 0.16); border.width: 1; border.color: hud.palette.accent
                                Text { id: openDirLbl; anchors.centerIn: parent; text: isEn ? "Open Folder" : "Klasörü Aç"; color: hud.palette.accent; font.pixelSize: hud.fs(11); font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.runBook(["book-open-dir"], "") }
                            }
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: 6
                            Repeater {
                                model: [
                                    { l: isEn ? "Subjects" : "Ders", v: root.subjects.length },
                                    { l: isEn ? "Topics" : "Konu", v: root.topics.length },
                                    { l: isEn ? "Tests" : "Test", v: root.tests.length },
                                    { l: isEn ? "Questions" : "Soru", v: root.questions.length },
                                    { l: isEn ? "Solved" : "Çözülen", v: root.solvedCount },
                                    { l: isEn ? "Notes" : "Not", v: root.nonEmptyNotesCount }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    height: 28; width: statTxt.implicitWidth + 16; radius: 6
                                    color: hud.palette.subCardBg; border.width: 1; border.color: hud.palette.cardBorder
                                    Text {
                                        id: statTxt; anchors.centerIn: parent
                                        text: modelData.l + ": " + modelData.v
                                        color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: true; font.family: hud.palette.fontMono || "monospace"
                                    }
                                }
                            }
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: 6

                            Rectangle {
                                height: 30; width: impLbl.implicitWidth + 18; radius: 7; color: hud.palette.accent
                                Text { id: impLbl; anchors.centerIn: parent; text: isEn ? "Import Backup (.json)" : "Yedeği İçe Aktar (.json)"; color: hud.palette.onAccent; font.pixelSize: hud.fs(11); font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: importJsonDialog.open() }
                            }
                            Rectangle {
                                height: 30; width: expLbl.implicitWidth + 16; radius: 7
                                color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                                Text { id: expLbl; anchors.centerIn: parent; text: isEn ? "Export Backup (.json)" : "Yedek Dışa Aktar (.json)"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.runBook(["book-export-json"], isEn ? "Exporting JSON backup..." : "Yedek hazırlanıyor...") }
                            }
                            Rectangle {
                                height: 30; width: demoMgLbl.implicitWidth + 16; radius: 7
                                color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                                Text { id: demoMgLbl; anchors.centerIn: parent; text: isEn ? "✨ Load Demos" : "✨ Örnekleri Yükle"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.runBook(["book-load-demos"], isEn ? "Loading demos..." : "Örnekler yükleniyor...") }
                            }
                            Rectangle {
                                height: 30; width: qPdfLbl.implicitWidth + 16; radius: 7
                                color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                                Text { id: qPdfLbl; anchors.centerIn: parent; text: isEn ? "Questions PDF" : "Soru Kitabı PDF (Ayarlı)"; color: hud.palette.accent; font.pixelSize: hud.fs(11); font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pdfOverlay.openForMode("questions", "all") }
                            }
                            Rectangle {
                                height: 30; width: mPdfLbl.implicitWidth + 16; radius: 7
                                color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                                Text { id: mPdfLbl; anchors.centerIn: parent; text: isEn ? "Notes PDF" : "Ders Notları PDF (Ayarlı)"; color: hud.palette.accent; font.pixelSize: hud.fs(11); font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pdfOverlay.openForMode("notes", "all") }
                            }
                        }
                    }
                }

                // Subjects, Topics & Tests CRUD
                GridLayout {
                    Layout.fillWidth: true
                    columns: width > 640 ? 3 : 1
                    columnSpacing: 10
                    rowSpacing: 10

                    // 1. Subjects panel
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 270
                        radius: root.cardR
                        color: hud.palette.rowAlt
                        border.width: 1; border.color: hud.palette.cardBorder

                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 10; spacing: 6
                            Text { text: isEn ? "SUBJECTS" : "DERSLER"; color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true; font.letterSpacing: 1 }

                            Row {
                                spacing: 4
                                Repeater {
                                    model: BookImageProc.SUBJECT_COLORS
                                    delegate: Rectangle {
                                        required property string modelData
                                        width: 16; height: 16; radius: 8
                                        color: modelData
                                        border.width: root.newSubjectColor === modelData ? 2 : 0
                                        border.color: hud.palette.textPrimary
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.newSubjectColor = modelData }
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true; spacing: 5
                                QQC2.TextField {
                                    id: newSubInput; Layout.fillWidth: true; height: 28
                                    placeholderText: isEn ? "New subject..." : "Yeni ders..."
                                    color: hud.palette.textPrimary; font.pixelSize: hud.fs(11)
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
                                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 4
                                model: root.subjects
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool sel: root.manageSubjectId === String(modelData.id)
                                    width: ListView.view.width; height: 28; radius: 6
                                    color: sel ? Theme.rgba(hud.palette.accent, 0.20) : hud.palette.subCardBg
                                    border.width: sel ? 1 : 0; border.color: hud.palette.accent
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 6; spacing: 6
                                        Rectangle { width: 8; height: 8; radius: 4; color: modelData.color || hud.palette.accent }
                                        Text { text: String(modelData.name || ""); color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: sel; Layout.fillWidth: true; elide: Text.ElideRight }
                                        Text {
                                            text: "×"; color: "#F87171"; font.pixelSize: hud.fs(14); font.bold: true
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.runBook(["book-delete-subject", String(modelData.id)], "") }
                                        }
                                    }
                                    MouseArea {
                                        anchors.fill: parent; z: -1; cursorShape: Qt.PointingHandCursor
                                        onClicked: { root.manageSubjectId = String(modelData.id); root.ensureSelections(); }
                                    }
                                }
                            }
                        }
                    }

                    // 2. Topics panel
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 270
                        radius: root.cardR
                        color: hud.palette.rowAlt
                        border.width: 1; border.color: hud.palette.cardBorder

                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 10; spacing: 6
                            Text {
                                readonly property var sObj: root.subjectById(root.manageSubjectId)
                                text: (isEn ? "TOPICS: " : "KONULAR: ") + (sObj ? String(sObj.name).toUpperCase() : "-")
                                color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true; font.letterSpacing: 1
                                elide: Text.ElideRight; Layout.fillWidth: true
                            }

                            RowLayout {
                                Layout.fillWidth: true; spacing: 5
                                QQC2.TextField {
                                    id: newTopInput; Layout.fillWidth: true; height: 28
                                    placeholderText: isEn ? "New topic..." : "Yeni konu..."
                                    color: hud.palette.textPrimary; font.pixelSize: hud.fs(11)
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
                                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 4
                                model: root.manageTopicsModel
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool sel: root.manageTopicId === String(modelData.id)
                                    width: ListView.view.width; height: 28; radius: 6
                                    color: sel ? Theme.rgba(hud.palette.accent, 0.20) : hud.palette.subCardBg
                                    border.width: sel ? 1 : 0; border.color: hud.palette.accent
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 6; spacing: 6
                                        Text { text: String(modelData.name || ""); color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: sel; Layout.fillWidth: true; elide: Text.ElideRight }
                                        Text {
                                            text: "×"; color: "#F87171"; font.pixelSize: hud.fs(14); font.bold: true
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.runBook(["book-delete-topic", String(modelData.id)], "") }
                                        }
                                    }
                                    MouseArea {
                                        anchors.fill: parent; z: -1; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.manageTopicId = String(modelData.id)
                                    }
                                }
                            }
                        }
                    }

                    // 3. Tests panel
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 270
                        radius: root.cardR
                        color: hud.palette.rowAlt
                        border.width: 1; border.color: hud.palette.cardBorder

                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 10; spacing: 6
                            Text {
                                readonly property var tObj: root.topicById(root.manageTopicId)
                                text: (isEn ? "TESTS: " : "TESTLER: ") + (tObj ? String(tObj.name).toUpperCase() : "-")
                                color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true; font.letterSpacing: 1
                                elide: Text.ElideRight; Layout.fillWidth: true
                            }

                            RowLayout {
                                Layout.fillWidth: true; spacing: 5
                                QQC2.TextField {
                                    id: newTestInput; Layout.fillWidth: true; height: 28
                                    placeholderText: isEn ? "New test / exam..." : "Yeni test / deneme..."
                                    color: hud.palette.textPrimary; font.pixelSize: hud.fs(11)
                                    background: Rectangle { radius: 6; color: hud.palette.subCardBg; border.width: 1; border.color: hud.palette.cardBorder }
                                    onAccepted: {
                                        if (root.manageTopicId && text.trim().length > 0) {
                                            root.runBook(["book-add-test", root.manageTopicId, text.trim()], "");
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
                                            if (root.manageTopicId && newTestInput.text.trim().length > 0) {
                                                root.runBook(["book-add-test", root.manageTopicId, newTestInput.text.trim()], "");
                                                newTestInput.text = "";
                                            }
                                        }
                                    }
                                }
                            }

                            ListView {
                                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 4
                                model: root.manageTestsModel
                                delegate: Rectangle {
                                    required property var modelData
                                    width: ListView.view.width; height: 28; radius: 6
                                    color: hud.palette.subCardBg
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 6; spacing: 6
                                        Text { text: String(modelData.name || ""); color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); Layout.fillWidth: true; elide: Text.ElideRight }
                                        Text {
                                            text: "×"; color: "#F87171"; font.pixelSize: hud.fs(14); font.bold: true
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.runBook(["book-delete-test", String(modelData.id)], "") }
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
    // QUESTION EDITOR OVERLAY (Crop, Eraser, Rotate, Paper Filter, Metadata)
    // ============================================================
    BookQuestionEditorOverlay {
        id: questionEditorOverlay
        hud: root.hud
        question: root.selectedQuestion
        subjects: root.subjects
        topics: root.topics
        tests: root.tests
        onClosed: root.selectedQuestionId = ""
        onSaveMetadata: function(patch) {
            root.runBook(["book-update-question", JSON.stringify(patch)], "");
            root.showStatus(root.isEn ? "Question saved" : "Soru kaydedildi", false);
        }
        onSaveEditedImages: function(qid, filterMode, strength, rmHi, origPath, procPath) {
            root.runBook([
                "book-update-question-images",
                qid,
                filterMode,
                String(strength),
                rmHi ? "1" : "0",
                origPath,
                procPath
            ], root.isEn ? "Updating edited image..." : "Düzenlenen görsel kaydediliyor...");
        }
        onDeleteQuestion: function(qid) {
            root.runBook(["book-delete-question", qid], "");
        }
        onRequestZoom: function(url) {
            root.previewImageUrl = url;
        }
    }

    // ============================================================
    // PAGE SLICER OVERLAY
    // ============================================================
    BookSlicerOverlay {
        id: slicerOverlay
        hud: root.hud
        subjects: root.subjects
        topics: root.topics
        tests: root.tests
        initialSubjectId: root.addSubjectId
        initialTopicId: root.addTopicId
        initialTestId: root.addTestId
        initialFilterMode: root.addFilterMode
        onClosed: visible = false
        onRequestSpectaclePage: {
            root.spectacleMode = "slicer";
            root.runBook(["book-capture-temp"], root.isEn ? "Select page area with Spectacle..." : "Spectacle ile sayfa alanını yakala...");
        }
        onQuestionSliced: function(sid, tid, testId, filterMode, origPath, procPath) {
            root.runBook([
                "book-add-question-processed",
                sid,
                tid,
                testId || "",
                filterMode,
                origPath,
                procPath
            ], root.isEn ? "Adding sliced question..." : "Kesilen soru ekleniyor...");
        }
    }

    // ============================================================
    // ADVANCED PDF EXPORT OVERLAY
    // ============================================================
    BookPdfOverlay {
        id: pdfOverlay
        hud: root.hud
        subjects: root.subjects
        topics: root.topics
        tests: root.tests
        questions: root.questions
        notes: root.notes
        onClosed: visible = false
        onExportRequested: function(mode, optsJson) {
            root.runBook(["book-export-pdf", mode, optsJson], root.isEn ? "Generating PDF / Book..." : "PDF / Kitap oluşturuluyor...");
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
            anchors.fill: parent; anchors.margins: 18
            source: root.previewImageUrl
            fillMode: Image.PreserveAspectFit
            asynchronous: true; cache: false
        }
        Rectangle {
            anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 12
            width: 32; height: 32; radius: 8
            color: hud.palette.cardBg; border.width: 1; border.color: hud.palette.cardBorder
            Text { anchors.centerIn: parent; text: "×"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(16); font.bold: true }
        }
        MouseArea {
            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
            onClicked: root.previewImageUrl = ""
        }
    }
}
