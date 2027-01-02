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
    readonly property int cardR: Math.max(6, Math.min(14, Number(hud.palette.cardRadius) || 10))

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

    // Top navigation: "questions" | "notes" | "manage"
    property string subTab: "questions"
    onSubTabChanged: flushDirtyNote()

    // Sidebar accordion & search
    property string sidebarSearch: ""
    property var expandedSubjects: ({})

    // Questions composer & filters
    property string filterMode: "all" // "all" | "due" | "starred" | "unsolved"
    property string filterSubjectId: ""
    property string filterTopicId: ""
    property string filterReason: ""
    property string addSubjectId: ""
    property string addTopicId: ""
    property string addTestId: ""
    property string addFilterMode: "clean_marks"

    // Inline prompts
    property bool quickTestOpen: false
    property string spectacleMode: "single" // "single" | "slicer"

    // Offscreen upload / clean / rotate queue
    property string jobSrcUrl: ""
    property int jobW: 1
    property int jobH: 1
    property var activeImgJob: null
    property var _imgJobQueue: []

    // Question editor overlay
    property string selectedQuestionId: ""
    readonly property var selectedQuestion: {
        if (!selectedQuestionId) return null;
        for (var i = 0; i < questions.length; i++) {
            if (String(questions[i].id) === selectedQuestionId) return questions[i];
        }
        return null;
    }

    // Notes workspace state
    property string activeNoteTopicId: ""
    property string activeFolderId: ""
    property string notesPdfTheme: "dark" // "light" | "dark"
    property bool noteDirty: false
    property bool noteSaving: false
    property string lastSavedClock: ""
    property string folderPromptMode: "" // "" | "addRoot" | "addChild" | "rename"
    property string folderPromptTargetId: ""
    property bool suppressNoteEditorSignal: false
    property bool noteImgTargetIsFolder: false

    // Image lightbox overlay
    property string previewImageUrl: ""

    // Manage state
    property string manageSubjectId: ""
    property string manageTopicId: ""
    property string newSubjectColor: BookImageProc.SUBJECT_COLORS[0]

    // Sequential backend queue (eliminates concurrent book.json races)
    property var _cmdQueue: []
    property bool _cmdRunning: false

    // ============================================================
    // HELPERS & LOOKUPS
    // ============================================================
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

    function countQuestionsForSubject(sid) {
        var k = String(sid || "");
        var c = 0;
        for (var i = 0; i < questions.length; i++) if (String(questions[i].subjectId) === k) c++;
        return c;
    }

    function countQuestionsForTopic(tid) {
        var k = String(tid || "");
        var c = 0;
        for (var i = 0; i < questions.length; i++) if (String(questions[i].topicId) === k) c++;
        return c;
    }

    function folderListHasContent(folders) {
        if (!folders) return false;
        for (var i = 0; i < folders.length; i++) {
            var f = folders[i];
            if (String(f.content || "").trim().length > 0 || (f.images && f.images.length > 0) || folderListHasContent(f.children)) {
                return true;
            }
        }
        return false;
    }

    function topicHasNote(tid) {
        var n = noteForTopic(tid);
        if (!n) return false;
        return String(n.content || "").trim().length > 0 || (n.images && n.images.length > 0) || folderListHasContent(n.folders);
    }

    function countNotesForSubject(sid) {
        var k = String(sid || "");
        var c = 0;
        for (var i = 0; i < topics.length; i++) {
            if (String(topics[i].subjectId) === k && topicHasNote(topics[i].id)) c++;
        }
        return c;
    }

    function isSubjectExpanded(sid) {
        var k = String(sid || "");
        if (String(sidebarSearch || "").trim().length > 0) return true;
        if (expandedSubjects[k] !== undefined) return Boolean(expandedSubjects[k]);
        if (subTab === "questions" && filterSubjectId === k) return true;
        if (subTab === "notes" && activeNoteTopicId) {
            var t = topicById(activeNoteTopicId);
            if (t && String(t.subjectId) === k) return true;
        }
        if (subTab === "questions") return countQuestionsForSubject(k) > 0;
        return countNotesForSubject(k) > 0;
    }

    function toggleSubjectExpand(sid) {
        var k = String(sid || "");
        var next = {};
        for (var key in expandedSubjects) next[key] = expandedSubjects[key];
        next[k] = !isSubjectExpanded(k);
        expandedSubjects = next;
    }

    function expandSubject(sid) {
        var k = String(sid || "");
        var next = {};
        for (var key in expandedSubjects) next[key] = expandedSubjects[key];
        next[k] = true;
        expandedSubjects = next;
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
            out.push({
                id: f.id,
                name: f.name,
                content: (String(f.id) === String(fid)) ? newContent : f.content,
                images: f.images || [],
                children: cloneAndPatchFolderContent(f.children || [], fid, newContent),
                createdAt: f.createdAt || 0,
                updatedAt: (String(f.id) === String(fid)) ? Date.now() : (f.updatedAt || 0)
            });
        }
        return out;
    }

    function ensureSelections() {
        if (filterSubjectId && !subjectById(filterSubjectId)) filterSubjectId = "";
        if (filterTopicId && !topicById(filterTopicId)) filterTopicId = "";

        if (subjects.length > 0) {
            if (!addSubjectId || !subjectById(addSubjectId)) addSubjectId = String(subjects[0].id);
            if (!manageSubjectId || !subjectById(manageSubjectId)) manageSubjectId = String(subjects[0].id);
        } else {
            addSubjectId = "";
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

        if (!activeNoteTopicId || !topicById(activeNoteTopicId)) {
            if (topics.length > 0) {
                selectNoteTarget(String(topics[0].id), "");
            } else {
                activeNoteTopicId = "";
                activeFolderId = "";
            }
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
            saveNotePayload(true, false);
        }
    }

    function selectNoteTarget(tid, fid) {
        if (noteDirty && activeNoteTopicId) {
            flushDirtyNote();
        }
        activeNoteTopicId = String(tid || "");
        activeFolderId = String(fid || "");
        var tObj = topicById(activeNoteTopicId);
        if (tObj) expandSubject(String(tObj.subjectId));

        var n = noteForTopic(activeNoteTopicId);
        suppressNoteEditorSignal = true;
        mainNoteEditor.text = n ? String(n.content || "") : "";
        if (activeFolderId && n) {
            var fld = findFolderInTree(n.folders || [], activeFolderId);
            if (fld) folderNoteEditor.text = String(fld.content || "");
            else { activeFolderId = ""; folderNoteEditor.text = ""; }
        } else {
            folderNoteEditor.text = "";
        }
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

    // Sidebar flattened accordion items
    readonly property var sidebarRows: {
        var q = String(sidebarSearch || "").trim().toLowerCase();
        var out = [];
        for (var i = 0; i < subjects.length; i++) {
            var s = subjects[i];
            var subMatch = !q || String(s.name || "").toLowerCase().indexOf(q) >= 0;
            var allTops = topicsForSubject(s.id);
            var matchedTops = [];
            for (var j = 0; j < allTops.length; j++) {
                var t = allTops[j];
                if (!q || subMatch || String(t.name || "").toLowerCase().indexOf(q) >= 0) {
                    matchedTops.push(t);
                }
            }
            if (q && !subMatch && matchedTops.length === 0) continue;
            var open = isSubjectExpanded(s.id);
            out.push({ kind: "subject", subject: s, open: open });
            if (open) {
                for (var k = 0; k < matchedTops.length; k++) {
                    out.push({ kind: "topic", subject: s, topic: matchedTops[k] });
                }
            }
        }
        return out;
    }

    readonly property var reasonFilterModel: {
        var arr = [{ val: "", label: isEn ? "Mistake Reason: All" : "Hata Sebebi: Tümü" }];
        for (var i = 0; i < BookImageProc.ERROR_REASONS.length; i++) {
            arr.push({ val: BookImageProc.ERROR_REASONS[i], label: BookImageProc.ERROR_REASONS[i] });
        }
        return arr;
    }

    readonly property var addTopicsModel: topicsForSubject(addSubjectId)
    readonly property var addTestsModel: {
        var arr = [{ id: "", name: isEn ? "No test specified" : "Test belirtilmedi" }];
        var list = testsForTopic(addTopicId);
        for (var i = 0; i < list.length; i++) arr.push(list[i]);
        return arr;
    }
    readonly property var manageTopicsModel: topicsForSubject(manageSubjectId)
    readonly property var manageTestsModel: testsForTopic(manageTopicId)

    readonly property var activeNoteTopicObj: topicById(activeNoteTopicId)
    readonly property var activeNoteSubjectObj: activeNoteTopicObj ? subjectById(activeNoteTopicObj.subjectId) : null
    readonly property var activeNoteObj: noteForTopic(activeNoteTopicId)
    readonly property var activeNoteImages: (activeNoteObj && activeNoteObj.images) ? activeNoteObj.images : []
    readonly property var activeFoldersFlat: flattenFolders(activeNoteObj ? (activeNoteObj.folders || []) : [], 0)
    readonly property var activeFolderObj: (activeNoteObj && activeFolderId) ? findFolderInTree(activeNoteObj.folders || [], activeFolderId) : null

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
        for (var i = 0; i < topics.length; i++) {
            if (topicHasNote(topics[i].id)) c++;
        }
        return c;
    }

    readonly property var filteredQuestions: {
        var nowMs = Date.now();
        var out = [];
        for (var i = 0; i < questions.length; i++) {
            var item = questions[i];
            if (!item) continue;
            if (filterSubjectId && String(item.subjectId) !== filterSubjectId) continue;
            if (filterTopicId && String(item.topicId) !== filterTopicId) continue;
            if (filterReason && String(item.reason || "") !== filterReason) continue;
            if (filterMode === "due" && (item.solved || Number(item.nextReviewAt || 0) > nowMs)) continue;
            if (filterMode === "starred" && !item.starred) continue;
            if (filterMode === "unsolved" && item.solved) continue;
            out.push(item);
        }
        return out;
    }

    // Grouped by subject + topic just like App.tsx
    readonly property var questionGroups: {
        var groups = [];
        var mapIdx = {};
        for (var i = 0; i < filteredQuestions.length; i++) {
            var q = filteredQuestions[i];
            var key = String(q.subjectId || "") + ":" + String(q.topicId || "");
            if (mapIdx[key] === undefined) {
                var sub = subjectById(q.subjectId);
                var top = topicById(q.topicId);
                mapIdx[key] = groups.length;
                groups.push({
                    key: key,
                    subjectName: sub ? String(sub.name) : (isEn ? "General" : "Genel"),
                    subjectColor: sub && sub.color ? String(sub.color) : String(hud.palette.accent),
                    topicName: top ? String(top.name) : (isEn ? "Topic" : "Konu"),
                    items: []
                });
            }
            groups[mapIdx[key]].items.push(q);
        }
        return groups;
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
            var desiredMain = n ? String(n.content || "") : "";
            var desiredFolder = "";
            if (activeFolderId && n) {
                var fld = findFolderInTree(n.folders || [], activeFolderId);
                if (fld) desiredFolder = String(fld.content || "");
                else activeFolderId = "";
            }
            suppressNoteEditorSignal = true;
            if (mainNoteEditor.text !== desiredMain) mainNoteEditor.text = desiredMain;
            if (folderNoteEditor.text !== desiredFolder) folderNoteEditor.text = desiredFolder;
            suppressNoteEditorSignal = false;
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

    function saveNotePayload(silent, showSavedToast) {
        if (!activeNoteTopicId) return;
        var n = noteForTopic(activeNoteTopicId);
        var foldersPayload = (n && n.folders) ? n.folders : [];
        if (activeFolderId && n) {
            foldersPayload = cloneAndPatchFolderContent(foldersPayload, activeFolderId, folderNoteEditor.text);
        }
        var payload = JSON.stringify({ content: mainNoteEditor.text, folders: foldersPayload });
        noteSaving = true;
        runBook(["book-save-note", activeNoteTopicId, payload], silent ? "" : (isEn ? "Saving note..." : "Not kaydediliyor..."));
        if (showSavedToast && hud && hud.showToast) {
            hud.showToast(isEn ? "Note saved." : "Ders notu kaydedildi.");
        }
    }

    function queueUploadFiles(urlsList) {
        if (!urlsList || urlsList.length === 0) return;
        for (var i = 0; i < urlsList.length; i++) {
            var u = String(urlsList[i] || "");
            if (!u) continue;
            enqueueUploadOrFilter(u, addSubjectId, addTopicId, addTestId, addFilterMode);
        }
    }

    function enqueueUploadOrFilter(urlStr, sid, tid, testId, fMode) {
        if (!fMode || fMode === "original") {
            runBook(["book-add-question-file", sid, tid, urlStr, testId || "", "original"], isEn ? "Adding question..." : "Soru ekleniyor...");
            return;
        }
        var job = {
            type: "upload",
            url: urlStr,
            sid: sid,
            tid: tid,
            testId: testId || "",
            filterMode: fMode
        };
        if (activeImgJob) {
            var jq = _imgJobQueue.slice();
            jq.push(job);
            _imgJobQueue = jq;
        } else {
            _startImgJob(job);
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
        var job = {
            type: "rotate",
            url: src,
            qid: String(q.id),
            filterMode: String(q.filterMode || "clean_marks"),
            strength: Number(q.cleanStrength !== undefined ? q.cleanStrength : 65),
            rmHi: q.removeHighlighter !== false
        };
        if (activeImgJob) {
            var jq = _imgJobQueue.slice();
            jq.push(job);
            _imgJobQueue = jq;
        } else {
            _startImgJob(job);
        }
    }

    function _startImgJob(job) {
        var u = job.url;
        if (jobSrcUrl && jobSrcUrl !== u && jobOrigCanvas.isImageLoaded(jobSrcUrl)) {
            jobOrigCanvas.unloadImage(jobSrcUrl);
        }
        jobSrcUrl = u;
        job.stage = "load";
        activeImgJob = job;
        if (jobMetaImg.status === Image.Ready && jobOrigCanvas.isImageLoaded(u)) {
            executeImgJob();
        } else {
            jobOrigCanvas.loadImage(u);
        }
    }

    function _pumpImgJobQueue() {
        if (activeImgJob || _imgJobQueue.length === 0) return;
        var jq = _imgJobQueue.slice();
        var next = jq.shift();
        _imgJobQueue = jq;
        _startImgJob(next);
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
                root.saveNotePayload(true, false);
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
                root._pumpImgJobQueue();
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
            root.showStatus(isEn ? "Local book command failed." : "Yerel kitap komutu yanıt vermedi.", true);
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
                root.enqueueUploadOrFilter(capUrl, root.addSubjectId, root.addTopicId, root.addTestId, root.addFilterMode);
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

        root.applyBookState(res);

        if (command.indexOf("'book-import-json'") >= 0) {
            var iq = Number(res.importedQuestions) || 0;
            var ino = Number(res.importedNotes) || 0;
            root.showStatus(
                isEn ? ("Imported " + iq + " questions, " + ino + " notes") : (iq + " soru, " + ino + " not içe aktarıldı"),
                false
            );
        } else if (command.indexOf("'book-save-note'") >= 0) {
            root.noteDirty = false;
            root.lastSavedClock = root.formatClockNow();
        } else if (command.indexOf("'book-load-demos'") >= 0) {
            var ad = Number(res.addedCount) || 0;
            root.showStatus(ad + (isEn ? " demo questions loaded" : " örnek soru yüklendi"), false);
        } else if (command.indexOf("'book-add-question-") >= 0) {
            root.showStatus(isEn ? "Question added" : "Soru kitaba eklendi", false);
        } else if (command.indexOf("'book-add-note-image'") >= 0 || command.indexOf("'book-add-folder-image'") >= 0) {
            root.showStatus(isEn ? "Image attached" : "Görsel eklendi", false);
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
        title: isEn ? "Select Question Image(s)" : "Soru Görseli Seç"
        fileMode: Dialogs.FileDialog.OpenFiles
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp *.bmp *.gif)", "All files (*)"]
        onAccepted: {
            if (selectedFiles && selectedFiles.length > 0) {
                root.queueUploadFiles(selectedFiles);
            } else if (selectedFile && selectedFile.toString().length > 0) {
                root.queueUploadFiles([selectedFile.toString()]);
            }
        }
    }

    Dialogs.FileDialog {
        id: noteImageDialog
        title: isEn ? "Attach Image to Note" : "Nota Görsel Ekle"
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp *.bmp *.gif)", "All files (*)"]
        onAccepted: {
            if (selectedFile && selectedFile.toString().length > 0 && root.activeNoteTopicId) {
                if (root.noteImgTargetIsFolder && root.activeFolderId) {
                    root.runBook(["book-add-folder-image", root.activeNoteTopicId, root.activeFolderId, selectedFile.toString()], isEn ? "Attaching image..." : "Görsel ekleniyor...");
                } else {
                    root.runBook(["book-add-note-image", root.activeNoteTopicId, selectedFile.toString()], isEn ? "Attaching image..." : "Görsel ekleniyor...");
                }
            }
        }
    }

    Dialogs.FileDialog {
        id: importJsonDialog
        title: isEn ? "Import Backup (.json)" : "Yedeği İçe Aktar (.json)"
        nameFilters: ["JSON Backup (*.json)", "All files (*)"]
        onAccepted: {
            if (selectedFile && selectedFile.toString().length > 0) {
                root.runBook(["book-import-json", selectedFile.toString()], isEn ? "Importing backup..." : "Yedek içe aktarılıyor...");
            }
        }
    }

    // ============================================================
    // ROOT VERTICAL LAYOUT: TOPBAR + WORKSPACE SPLIT
    // ============================================================
    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // TOPBAR (1-to-1 TopBar.tsx)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 48
            color: hud.palette.subCardBg

            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                height: 1; color: hud.palette.cardBorder
            }

            // Left Wordmark
            Text {
                anchors.left: parent.left; anchors.leftMargin: 16; anchors.verticalCenter: parent.verticalCenter
                text: isEn ? "Wrong Questions" : "Yanlış Sorular"
                color: hud.palette.textPrimary
                font.pixelSize: hud.fs(15)
                font.bold: true
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: root.subTab = "questions"
                }
            }

            // Center Segmented Pill Navigation (Sorular | Ders Notları)
            Rectangle {
                anchors.centerIn: parent
                height: 32
                width: navRow.implicitWidth + 6
                radius: 8
                color: hud.palette.rowAlt
                border.width: 1; border.color: hud.palette.cardBorder

                Row {
                    id: navRow
                    anchors.centerIn: parent
                    spacing: 2

                    Repeater {
                        model: [
                            { id: "questions", tr: "Sorular",      en: "Questions" },
                            { id: "notes",     tr: "Ders Notları", en: "Study Notes" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: root.subTab === modelData.id
                            height: 26
                            width: navLbl.implicitWidth + 22
                            radius: 6
                            color: active ? hud.palette.buttonBg : "transparent"
                            border.width: active ? 1 : 0
                            border.color: active ? hud.palette.cardBorder : "transparent"
                            Text {
                                id: navLbl; anchors.centerIn: parent
                                text: root.isEn ? modelData.en : modelData.tr
                                color: active ? hud.palette.textPrimary : hud.palette.textMuted
                                font.pixelSize: hud.fs(11); font.bold: active
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: root.subTab = modelData.id
                            }
                        }
                    }
                }
            }

            // Right Action Cluster (Refresh, Settings/Manage, Divider, PDF Oluştur)
            Row {
                anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Rectangle {
                    width: 30; height: 30; radius: 7
                    color: rfrMouse.containsMouse ? hud.palette.buttonBg : "transparent"
                    Text { anchors.centerIn: parent; text: "↻"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(14); font.bold: true }
                    MouseArea {
                        id: rfrMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: root.runBook(["book-load"], "")
                    }
                }

                Rectangle {
                    width: 30; height: 30; radius: 7
                    color: root.subTab === "manage" ? Theme.rgba(hud.palette.accent, 0.22) : (setMouse.containsMouse ? hud.palette.buttonBg : "transparent")
                    border.width: root.subTab === "manage" ? 1 : 0; border.color: hud.palette.accent
                    Text {
                        anchors.centerIn: parent; text: "⚙"
                        color: root.subTab === "manage" ? hud.palette.accent : hud.palette.textSecondary
                        font.pixelSize: hud.fs(14)
                    }
                    MouseArea {
                        id: setMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: root.subTab = (root.subTab === "manage" ? "questions" : "manage")
                    }
                }

                Rectangle { width: 1; height: 18; anchors.verticalCenter: parent.verticalCenter; color: hud.palette.cardBorder }

                Rectangle {
                    height: 30; width: topPdfLbl.implicitWidth + 22; radius: 7
                    color: hud.palette.accent
                    Text {
                        id: topPdfLbl; anchors.centerIn: parent
                        text: isEn ? "⤓ Create PDF" : "⤓ PDF Oluştur"
                        color: hud.palette.onAccent
                        font.pixelSize: hud.fs(11); font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: pdfOverlay.openForMode(
                            root.subTab === "notes" ? "notes" : "questions",
                            root.subTab === "notes"
                                ? (root.activeNoteTopicId ? ("top:" + root.activeNoteTopicId) : "all")
                                : (root.filterTopicId ? ("top:" + root.filterTopicId) : (root.filterSubjectId ? ("sub:" + root.filterSubjectId) : "all"))
                        )
                    }
                }
            }
        }

        // Subtle inline status bar (when busy or feedback)
        Rectangle {
            visible: root.statusMsg.length > 0 || root.busy
            Layout.fillWidth: true
            Layout.preferredHeight: 24
            color: root.statusIsError ? Qt.rgba(0.95, 0.25, 0.25, 0.18) : Theme.rgba(hud.palette.accent, 0.14)
            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: root.statusIsError ? "#EF4444" : Theme.rgba(hud.palette.accent, 0.35) }
            Text {
                anchors.left: parent.left; anchors.right: parent.right; anchors.leftMargin: 16; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                text: root.statusMsg.length > 0 ? root.statusMsg : (isEn ? "Working..." : "İşleniyor...")
                color: root.statusIsError ? "#F87171" : hud.palette.accent
                font.pixelSize: hud.fs(10); font.bold: true; elide: Text.ElideMiddle
            }
        }

        // ============================================================
        // MAIN WORKSPACE: LEFT SIDEBAR + RIGHT CONTENT
        // ============================================================
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // PERSISTENT LEFT ACCORDION SIDEBAR (Sidebar.tsx 1-to-1)
            Rectangle {
                visible: root.subTab !== "manage"
                Layout.fillHeight: true
                Layout.preferredWidth: 246
                Layout.minimumWidth: 210
                color: Theme.rgba(hud.palette.subCardBg, 0.72)

                Rectangle {
                    anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right
                    width: 1; color: hud.palette.cardBorder
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8

                    // Header ("Dersler ve Konular" / "Not Defteri" + count)
                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: root.subTab === "questions"
                                ? (isEn ? "Subjects & Topics" : "Dersler ve Konular")
                                : (isEn ? "Notebook" : "Not Defteri")
                            color: hud.palette.textMuted
                            font.pixelSize: hud.fs(11); font.bold: true
                            Layout.fillWidth: true
                        }
                        Text {
                            text: root.subTab === "questions"
                                ? String(root.questions.length)
                                : (root.nonEmptyNotesCount + (isEn ? " notes" : " not"))
                            color: hud.palette.textMuted
                            font.pixelSize: hud.fs(11)
                            font.family: "monospace"
                        }
                    }

                    // Search box ("Ders veya konu ara...")
                    Rectangle {
                        Layout.fillWidth: true
                        height: 32; radius: 7
                        color: hud.palette.rowAlt
                        border.width: 1; border.color: sideSearchInput.activeFocus ? hud.palette.accent : hud.palette.cardBorder

                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 6; spacing: 5
                            Text { text: "⌕"; color: hud.palette.textMuted; font.pixelSize: hud.fs(13) }
                            QQC2.TextField {
                                id: sideSearchInput
                                Layout.fillWidth: true; height: 30
                                placeholderText: isEn ? "Search subject or topic..." : "Ders veya konu ara..."
                                placeholderTextColor: hud.palette.textMuted
                                color: hud.palette.textPrimary; font.pixelSize: hud.fs(11)
                                background: Item {}
                                onTextChanged: root.sidebarSearch = text
                            }
                            Text {
                                visible: root.sidebarSearch.length > 0
                                text: "×"; color: hud.palette.textMuted; font.pixelSize: hud.fs(13)
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sideSearchInput.text = "" }
                            }
                        }
                    }

                    // "Tüm Sorular" row (only in Questions mode)
                    Rectangle {
                        id: allBtnRect
                        visible: root.subTab === "questions"
                        Layout.fillWidth: true
                        height: 30; radius: 7
                        readonly property bool selAll: !root.filterSubjectId && !root.filterTopicId
                        color: selAll ? Theme.rgba(hud.palette.accent, 0.20) : (allMouse.containsMouse ? hud.palette.buttonBg : "transparent")

                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 6
                            Text { text: "☷"; color: allBtnRect.selAll ? hud.palette.accent : hud.palette.textMuted; font.pixelSize: hud.fs(12) }
                            Text {
                                text: isEn ? "All Questions" : "Tüm Sorular"
                                color: allBtnRect.selAll ? hud.palette.accent : hud.palette.textPrimary
                                font.pixelSize: hud.fs(11); font.bold: allBtnRect.selAll
                                Layout.fillWidth: true
                            }
                            Text {
                                text: String(root.questions.length)
                                color: hud.palette.textMuted
                                font.pixelSize: hud.fs(10); font.family: "monospace"
                            }
                        }
                        MouseArea {
                            id: allMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { root.filterSubjectId = ""; root.filterTopicId = ""; }
                        }
                    }

                    // Accordion Subject & Topic List
                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 2
                        model: root.sidebarRows
                        delegate: Item {
                            required property var modelData
                            width: ListView.view.width
                            height: modelData.kind === "subject" ? 30 : 27

                            // SUBJECT ROW
                            Rectangle {
                                id: subjectRowRect
                                visible: modelData.kind === "subject"
                                anchors.fill: parent; radius: 7
                                readonly property var sub: modelData.subject
                                readonly property bool isSel: sub ? (root.subTab === "questions" && root.filterSubjectId === String(sub.id) && !root.filterTopicId) : false
                                readonly property int cnt: sub ? (root.subTab === "questions" ? root.countQuestionsForSubject(sub.id) : root.countNotesForSubject(sub.id)) : 0

                                color: subjectRowRect.isSel ? Theme.rgba(hud.palette.accent, 0.20) : (sRowMouse.containsMouse ? hud.palette.buttonBg : "transparent")

                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 4; anchors.rightMargin: 6; spacing: 5
                                    Text {
                                        text: modelData.open ? "⌄" : "›"
                                        color: hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true
                                        Layout.preferredWidth: 14; horizontalAlignment: Text.AlignHCenter
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: if (subjectRowRect.sub) root.toggleSubjectExpand(subjectRowRect.sub.id)
                                        }
                                    }
                                    Rectangle {
                                        width: 7; height: 7; radius: 3.5
                                        color: (subjectRowRect.sub && subjectRowRect.sub.color) ? subjectRowRect.sub.color : hud.palette.accent
                                    }
                                    Text {
                                        text: subjectRowRect.sub ? String(subjectRowRect.sub.name || "") : ""
                                        color: subjectRowRect.isSel ? hud.palette.accent : hud.palette.textPrimary
                                        font.pixelSize: hud.fs(11); font.bold: subjectRowRect.isSel
                                        Layout.fillWidth: true; elide: Text.ElideRight
                                    }
                                    Text {
                                        visible: subjectRowRect.cnt > 0
                                        text: String(subjectRowRect.cnt)
                                        color: hud.palette.textMuted
                                        font.pixelSize: hud.fs(10); font.family: "monospace"
                                    }
                                    Text {
                                        visible: root.subTab === "questions" && sRowMouse.containsMouse
                                        text: "×"; color: "#F87171"; font.pixelSize: hud.fs(12); font.bold: true
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: if (subjectRowRect.sub) root.runBook(["book-delete-subject", String(subjectRowRect.sub.id)], "")
                                        }
                                    }
                                }
                                MouseArea {
                                    id: sRowMouse; anchors.fill: parent; z: -1; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (!subjectRowRect.sub) return;
                                        if (root.subTab === "questions") {
                                            root.filterSubjectId = String(subjectRowRect.sub.id);
                                            root.filterTopicId = "";
                                            root.expandSubject(subjectRowRect.sub.id);
                                        } else {
                                            root.toggleSubjectExpand(subjectRowRect.sub.id);
                                        }
                                    }
                                }
                            }

                            // TOPIC ROW (indented with vertical guide line)
                            Item {
                                id: topicRowItem
                                visible: modelData.kind === "topic"
                                anchors.fill: parent
                                readonly property var sub: modelData.subject
                                readonly property var topicItem: modelData.topic
                                readonly property bool isSel: topicItem ? (root.subTab === "questions"
                                    ? (root.filterTopicId === String(topicItem.id))
                                    : (root.activeNoteTopicId === String(topicItem.id))) : false
                                readonly property int tqCnt: topicItem ? root.countQuestionsForTopic(topicItem.id) : 0
                                readonly property bool hasN: topicItem ? root.topicHasNote(topicItem.id) : false

                                Rectangle {
                                    anchors.left: parent.left; anchors.leftMargin: 10
                                    anchors.top: parent.top; anchors.bottom: parent.bottom
                                    width: 1; color: hud.palette.cardBorder
                                }

                                Rectangle {
                                    anchors.left: parent.left; anchors.leftMargin: 17; anchors.right: parent.right
                                    anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.topMargin: 1; anchors.bottomMargin: 1
                                    radius: 6
                                    color: topicRowItem.isSel
                                        ? Theme.rgba(hud.palette.accent, 0.24)
                                        : (tRowMouse.containsMouse ? hud.palette.buttonBg : "transparent")

                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 6; spacing: 4
                                        Text {
                                            text: topicRowItem.topicItem ? String(topicRowItem.topicItem.name || "") : ""
                                            color: topicRowItem.isSel ? hud.palette.accent : hud.palette.textSecondary
                                            font.pixelSize: hud.fs(11); font.bold: topicRowItem.isSel
                                            Layout.fillWidth: true; elide: Text.ElideRight
                                        }
                                        Text {
                                            visible: root.subTab === "questions" && topicRowItem.tqCnt > 0
                                            text: String(topicRowItem.tqCnt)
                                            color: hud.palette.textMuted
                                            font.pixelSize: hud.fs(10); font.family: "monospace"
                                        }
                                        Text {
                                            visible: root.subTab === "questions" && tRowMouse.containsMouse
                                            text: "×"; color: "#F87171"; font.pixelSize: hud.fs(11); font.bold: true
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: if (topicRowItem.topicItem) root.runBook(["book-delete-topic", String(topicRowItem.topicItem.id)], "")
                                            }
                                        }
                                        Text {
                                            visible: root.subTab === "notes" && topicRowItem.hasN
                                            text: "📄"; color: "#22C55E"; font.pixelSize: hud.fs(10)
                                        }
                                    }

                                    MouseArea {
                                        id: tRowMouse; anchors.fill: parent; z: -1; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (!topicRowItem.topicItem || !topicRowItem.sub) return;
                                            if (root.subTab === "questions") {
                                                root.filterSubjectId = String(topicRowItem.sub.id);
                                                root.filterTopicId = String(topicRowItem.topicItem.id);
                                            } else {
                                                root.selectNoteTarget(topicRowItem.topicItem.id, "");
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Bottom "Yeni ders ekle..." (only in Questions mode)
                    RowLayout {
                        visible: root.subTab === "questions"
                        Layout.fillWidth: true
                        spacing: 5
                        QQC2.TextField {
                            id: sideNewSubField
                            Layout.fillWidth: true; height: 28
                            placeholderText: isEn ? "Add subject..." : "Yeni ders ekle..."
                            placeholderTextColor: hud.palette.textMuted
                            color: hud.palette.textPrimary; font.pixelSize: hud.fs(11)
                            background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                            onAccepted: {
                                if (text.trim().length > 0) {
                                    root.runBook(["book-add-subject", text.trim(), root.newSubjectColor], "");
                                    text = "";
                                }
                            }
                        }
                        Rectangle {
                            width: 28; height: 28; radius: 6; color: hud.palette.accent
                            opacity: sideNewSubField.text.trim().length > 0 ? 1.0 : 0.45
                            Text { anchors.centerIn: parent; text: "+"; color: hud.palette.onAccent; font.pixelSize: hud.fs(14); font.bold: true }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (sideNewSubField.text.trim().length > 0) {
                                        root.runBook(["book-add-subject", sideNewSubField.text.trim(), root.newSubjectColor], "");
                                        sideNewSubField.text = "";
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ============================================================
            // RIGHT WORKSPACE 1: SORULAR (App.tsx + UploadComposer + QuestionCard)
            // ============================================================
            QQC2.ScrollView {
                id: qMainScroll
                visible: root.subTab === "questions"
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: availableWidth
                QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                Item {
                    width: qMainScroll.availableWidth
                    implicitHeight: qCol.implicitHeight + 36

                    ColumnLayout {
                        id: qCol
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 18
                        width: Math.min(parent.width - 32, 1020)
                        spacing: 14

                        // Workspace Header ("Tüm Sorular" or Active Subject/Topic + "✨ Örnek Sorular")
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Row {
                                    id: filterCrumbRow
                                    visible: root.filterSubjectId.length > 0
                                    spacing: 6
                                    readonly property var fSub: root.subjectById(root.filterSubjectId)
                                    readonly property var fTop: root.topicById(root.filterTopicId)
                                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 7; height: 7; radius: 3.5; color: filterCrumbRow.fSub && filterCrumbRow.fSub.color ? filterCrumbRow.fSub.color : hud.palette.accent }
                                    Text {
                                        text: (filterCrumbRow.fSub ? String(filterCrumbRow.fSub.name) : "") + (filterCrumbRow.fTop ? (" / " + String(filterCrumbRow.fTop.name)) : "")
                                        color: hud.palette.textMuted; font.pixelSize: hud.fs(11)
                                    }
                                }
                                Text {
                                    readonly property var fSub: root.subjectById(root.filterSubjectId)
                                    readonly property var fTop: root.topicById(root.filterTopicId)
                                    text: fTop ? String(fTop.name) : (fSub ? String(fSub.name) : (isEn ? "All Questions" : "Tüm Sorular"))
                                    color: hud.palette.textPrimary
                                    font.pixelSize: hud.fs(20); font.bold: true
                                }
                            }

                            Rectangle {
                                height: 30; width: demoTopLbl.implicitWidth + 18; radius: 7
                                color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder
                                Text { id: demoTopLbl; anchors.centerIn: parent; text: isEn ? "✨ Sample Questions" : "✨ Örnek Sorular"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: true }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: root.runBook(["book-load-demos"], isEn ? "Loading demos..." : "Örnekler yükleniyor...")
                                }
                            }
                        }

                        // UploadComposer Card (5 selectors + Dropzone + Spectacle + Slice Page)
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: upCol.implicitHeight + 24
                            radius: 11
                            color: hud.palette.rowAlt
                            border.width: 1; border.color: hud.palette.cardBorder

                            ColumnLayout {
                                id: upCol
                                anchors.fill: parent; anchors.margins: 12; spacing: 10

                                // 5-column metadata row
                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: width > 680 ? 5 : (width > 420 ? 2 : 1)
                                    columnSpacing: 8; rowSpacing: 8

                                    // 1. Ders
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 3
                                        Text { text: isEn ? "Subject" : "Ders"; color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true }
                                        QQC2.ComboBox {
                                            Layout.fillWidth: true; height: 30
                                            model: root.subjects; textRole: "name"
                                            currentIndex: {
                                                for (var i = 0; i < root.subjects.length; i++) if (String(root.subjects[i].id) === root.addSubjectId) return i;
                                                return 0;
                                            }
                                            onActivated: function(idx) {
                                                if (root.subjects[idx]) { root.addSubjectId = String(root.subjects[idx].id); root.ensureSelections(); }
                                            }
                                        }
                                    }

                                    // 2. Konu
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 3
                                        Text { text: isEn ? "Topic" : "Konu"; color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true }
                                        QQC2.ComboBox {
                                            Layout.fillWidth: true; height: 30
                                            model: root.addTopicsModel; textRole: "name"
                                            currentIndex: {
                                                for (var i = 0; i < root.addTopicsModel.length; i++) if (String(root.addTopicsModel[i].id) === root.addTopicId) return i;
                                                return 0;
                                            }
                                            onActivated: function(idx) {
                                                if (root.addTopicsModel[idx]) { root.addTopicId = String(root.addTopicsModel[idx].id); root.addTestId = ""; }
                                            }
                                        }
                                    }

                                    // 3. Test + (+)
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 3
                                        Text { text: isEn ? "Test" : "Test"; color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true }
                                        RowLayout {
                                            Layout.fillWidth: true; spacing: 4
                                            QQC2.ComboBox {
                                                Layout.fillWidth: true; height: 30
                                                model: root.addTestsModel; textRole: "name"
                                                currentIndex: {
                                                    for (var i = 0; i < root.addTestsModel.length; i++) if (String(root.addTestsModel[i].id) === root.addTestId) return i;
                                                    return 0;
                                                }
                                                onActivated: function(idx) { if (root.addTestsModel[idx]) root.addTestId = String(root.addTestsModel[idx].id); }
                                            }
                                            Rectangle {
                                                width: 30; height: 30; radius: 6
                                                color: root.quickTestOpen ? hud.palette.accent : hud.palette.buttonBg
                                                border.width: 1; border.color: hud.palette.cardBorder
                                                Text { anchors.centerIn: parent; text: "+"; color: root.quickTestOpen ? hud.palette.onAccent : hud.palette.textPrimary; font.pixelSize: hud.fs(14); font.bold: true }
                                                MouseArea {
                                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: { root.quickTestOpen = !root.quickTestOpen; if (root.quickTestOpen) quickTestField.forceActiveFocus(); }
                                                }
                                            }
                                        }
                                    }

                                    // 4. Hızlı Konu Ekle
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 3
                                        Text { text: isEn ? "Quick Add Topic" : "Hızlı Konu Ekle"; color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true }
                                        RowLayout {
                                            Layout.fillWidth: true; spacing: 4
                                            QQC2.TextField {
                                                id: quickTopicField
                                                Layout.fillWidth: true; height: 30
                                                placeholderText: isEn ? "Topic name..." : "Konu adı..."
                                                placeholderTextColor: hud.palette.textMuted
                                                color: hud.palette.textPrimary; font.pixelSize: hud.fs(11)
                                                background: Rectangle { radius: 6; color: hud.palette.subCardBg; border.width: 1; border.color: hud.palette.cardBorder }
                                                onAccepted: {
                                                    if (root.addSubjectId && text.trim().length > 0) {
                                                        root.runBook(["book-add-topic", root.addSubjectId, text.trim()], "");
                                                        text = "";
                                                    }
                                                }
                                            }
                                            Rectangle {
                                                width: 30; height: 30; radius: 6
                                                color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                                                opacity: quickTopicField.text.trim().length > 0 ? 1.0 : 0.45
                                                Text { anchors.centerIn: parent; text: "+"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(14); font.bold: true }
                                                MouseArea {
                                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (root.addSubjectId && quickTopicField.text.trim().length > 0) {
                                                            root.runBook(["book-add-topic", root.addSubjectId, quickTopicField.text.trim()], "");
                                                            quickTopicField.text = "";
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // 5. Görsel Temizleme
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 3
                                        Text { text: isEn ? "Image Cleaning" : "Görsel Temizleme"; color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true }
                                        QQC2.ComboBox {
                                            Layout.fillWidth: true; height: 30
                                            model: BookImageProc.FILTER_MODES
                                            textRole: root.isEn ? "en" : "tr"
                                            currentIndex: {
                                                for (var i = 0; i < BookImageProc.FILTER_MODES.length; i++) if (BookImageProc.FILTER_MODES[i].id === root.addFilterMode) return i;
                                                return 0;
                                            }
                                            onActivated: function(idx) { if (BookImageProc.FILTER_MODES[idx]) root.addFilterMode = BookImageProc.FILTER_MODES[idx].id; }
                                        }
                                    }
                                }

                                // Optional inline Test Add bar
                                RowLayout {
                                    visible: root.quickTestOpen
                                    Layout.fillWidth: true
                                    spacing: 6
                                    QQC2.TextField {
                                        id: quickTestField
                                        Layout.fillWidth: true; height: 28
                                        placeholderText: isEn ? "New test / exam name (e.g. Test 1)..." : "Yeni test / deneme adı (Örn: Test 1)..."
                                        placeholderTextColor: hud.palette.textMuted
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
                                        height: 28; width: qtSaveLbl.implicitWidth + 16; radius: 6; color: hud.palette.accent
                                        Text { id: qtSaveLbl; anchors.centerIn: parent; text: isEn ? "Add Test" : "Test Ekle"; color: hud.palette.onAccent; font.pixelSize: hud.fs(10); font.bold: true }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (root.addTopicId && quickTestField.text.trim().length > 0) {
                                                    root.runBook(["book-add-test", root.addTopicId, quickTestField.text.trim()], "");
                                                    quickTestField.text = ""; root.quickTestOpen = false;
                                                }
                                            }
                                        }
                                    }
                                }

                                // Dropzone + Spectacle + Page Slicer row
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10

                                    // Dropzone Card
                                    Rectangle {
                                        id: dropCard
                                        Layout.fillWidth: true
                                        height: 62
                                        radius: 9
                                        color: dropArea.containsDrag ? Theme.rgba(hud.palette.accent, 0.14) : hud.palette.subCardBg
                                        border.width: 1.5
                                        border.color: dropArea.containsDrag ? hud.palette.accent : hud.palette.cardBorder

                                        RowLayout {
                                            anchors.centerIn: parent
                                            width: Math.min(parent.width - 24, 420)
                                            spacing: 10
                                            Rectangle {
                                                width: 36; height: 36; radius: 8
                                                color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                                                Text { anchors.centerIn: parent; text: "☁"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(16) }
                                            }
                                            ColumnLayout {
                                                Layout.fillWidth: true; spacing: 1
                                                Text {
                                                    text: isEn ? "Add or drag question photo" : "Soru fotoğrafı ekle veya sürükle"
                                                    color: hud.palette.textPrimary; font.pixelSize: hud.fs(12); font.bold: true; elide: Text.ElideRight; Layout.fillWidth: true
                                                }
                                                Text {
                                                    text: isEn ? "Pick single or multiple images; auto-cleaned." : "Tekli ya da çoklu görsel seçebilirsin; otomatik beyazlatılır."
                                                    color: hud.palette.textMuted; font.pixelSize: hud.fs(10); elide: Text.ElideRight; Layout.fillWidth: true
                                                }
                                            }
                                        }

                                        DropArea {
                                            id: dropArea
                                            anchors.fill: parent
                                            onDropped: function(drop) {
                                                if (drop.hasUrls && drop.urls.length > 0) root.queueUploadFiles(drop.urls);
                                            }
                                        }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: questionFileDialog.open()
                                        }
                                    }

                                    // Spectacle Card
                                    Rectangle {
                                        Layout.preferredWidth: 165
                                        height: 62
                                        radius: 9
                                        color: specCardMouse.containsMouse ? Theme.rgba(hud.palette.accent, 0.12) : hud.palette.subCardBg
                                        border.width: 1; border.color: specCardMouse.containsMouse ? hud.palette.accent : hud.palette.cardBorder

                                        RowLayout {
                                            anchors.fill: parent; anchors.margins: 10; spacing: 8
                                            Rectangle {
                                                width: 34; height: 34; radius: 8
                                                color: Theme.rgba(hud.palette.accent, 0.18)
                                                Text { anchors.centerIn: parent; text: "📷"; font.pixelSize: hud.fs(14) }
                                            }
                                            ColumnLayout {
                                                Layout.fillWidth: true; spacing: 1
                                                Text { text: isEn ? "Spectacle" : "Ekran Yakala"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: true }
                                                Text { text: isEn ? "Region capture" : "Alandan soru kes"; color: hud.palette.textMuted; font.pixelSize: hud.fs(9); elide: Text.ElideRight; Layout.fillWidth: true }
                                            }
                                        }
                                        MouseArea {
                                            id: specCardMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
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

                                    // Page Slicer Card ("Sayfa Doğrama")
                                    Rectangle {
                                        Layout.preferredWidth: 185
                                        height: 62
                                        radius: 9
                                        color: slcCardMouse.containsMouse ? Theme.rgba("#3B82F6", 0.12) : hud.palette.subCardBg
                                        border.width: 1; border.color: slcCardMouse.containsMouse ? "#3B82F6" : hud.palette.cardBorder

                                        RowLayout {
                                            anchors.fill: parent; anchors.margins: 10; spacing: 8
                                            Rectangle {
                                                width: 34; height: 34; radius: 8
                                                color: Theme.rgba("#3B82F6", 0.18)
                                                Text { anchors.centerIn: parent; text: "✂"; color: "#60A5FA"; font.pixelSize: hud.fs(15) }
                                            }
                                            ColumnLayout {
                                                Layout.fillWidth: true; spacing: 1
                                                Text { text: isEn ? "Page Slicer" : "Sayfa Doğrama"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: true }
                                                Text { text: isEn ? "Multi-cut from page" : "Tek sayfadan çoklu kes"; color: hud.palette.textMuted; font.pixelSize: hud.fs(9); elide: Text.ElideRight; Layout.fillWidth: true }
                                            }
                                        }
                                        MouseArea {
                                            id: slcCardMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: slicerOverlay.openWithDefaults()
                                        }
                                    }
                                }
                            }
                        }

                        // Segmented Filter Toolbar + Reason Dropdown
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                height: 32
                                width: fltSegRow.implicitWidth + 6
                                radius: 8
                                color: hud.palette.rowAlt
                                border.width: 1; border.color: hud.palette.cardBorder

                                Row {
                                    id: fltSegRow
                                    anchors.centerIn: parent
                                    spacing: 2

                                    Repeater {
                                        model: [
                                            { id: "all",      tr: "Tümü",                          en: "All" },
                                            { id: "due",      tr: "Bugün Tekrar (" + root.dueCount + ")", en: "Due (" + root.dueCount + ")" },
                                            { id: "starred",  tr: "Yıldızlılar",                   en: "Starred" },
                                            { id: "unsolved", tr: "Çözülecekler",                  en: "Unsolved" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool active: root.filterMode === modelData.id
                                            height: 26
                                            width: fsLbl.implicitWidth + 18
                                            radius: 6
                                            color: active ? hud.palette.buttonBg : "transparent"
                                            border.width: active ? 1 : 0
                                            border.color: active ? hud.palette.cardBorder : "transparent"
                                            Text {
                                                id: fsLbl; anchors.centerIn: parent
                                                text: root.isEn ? modelData.en : modelData.tr
                                                color: active ? hud.palette.textPrimary : hud.palette.textMuted
                                                font.pixelSize: hud.fs(11); font.bold: active
                                            }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: root.filterMode = modelData.id
                                            }
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            QQC2.ComboBox {
                                width: 175; height: 32
                                model: root.reasonFilterModel; textRole: "label"
                                currentIndex: {
                                    for (var i = 0; i < root.reasonFilterModel.length; i++) if (root.reasonFilterModel[i].val === root.filterReason) return i;
                                    return 0;
                                }
                                onActivated: function(idx) {
                                    if (root.reasonFilterModel[idx]) root.filterReason = String(root.reasonFilterModel[idx].val);
                                }
                            }
                        }

                        // Empty State
                        Rectangle {
                            visible: root.questionGroups.length === 0
                            Layout.fillWidth: true
                            Layout.preferredHeight: 230
                            radius: 11
                            color: hud.palette.rowAlt
                            border.width: 1; border.color: hud.palette.cardBorder

                            ColumnLayout {
                                anchors.centerIn: parent
                                width: Math.min(parent.width - 40, 420)
                                spacing: 10
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: root.questions.length === 0
                                        ? (isEn ? "No questions added yet" : "Henüz soru eklenmedi")
                                        : (isEn ? "No questions match this filter" : "Bu filtreye uygun soru yok")
                                    color: hud.palette.textPrimary; font.pixelSize: hud.fs(14); font.bold: true
                                }
                                Text {
                                    Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                                    text: isEn
                                        ? "Upload photos above, open Page Slicer to cut multiple questions from one page, or try with sample questions."
                                        : "Yukarıdan fotoğraf yükleyebilir, tek sayfadan birden fazla soru kesmek için Sayfa Doğrama modunu açabilir ya da örnek sorularla deneyebilirsin."
                                    color: hud.palette.textMuted; font.pixelSize: hud.fs(11)
                                }
                                RowLayout {
                                    Layout.alignment: Qt.AlignHCenter; spacing: 8
                                    Rectangle {
                                        height: 32; width: eSlLbl.implicitWidth + 20; radius: 7; color: hud.palette.accent
                                        Text { id: eSlLbl; anchors.centerIn: parent; text: isEn ? "✂ Open Page Slicer" : "✂ Sayfa Doğrama Aç"; color: hud.palette.onAccent; font.pixelSize: hud.fs(11); font.bold: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: slicerOverlay.openWithDefaults() }
                                    }
                                    Rectangle {
                                        height: 32; width: eDmLbl.implicitWidth + 20; radius: 7; color: hud.palette.buttonBg; border.width: 1; border.color: hud.palette.cardBorder
                                        Text { id: eDmLbl; anchors.centerIn: parent; text: isEn ? "Load Samples" : "Örnekleri Yükle"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.runBook(["book-load-demos"], isEn ? "Loading demos..." : "Örnekler yükleniyor...") }
                                    }
                                }
                            }
                        }

                        // Grouped Question Sections (Topic Header + 2-3 Col Cards)
                        Repeater {
                            model: root.questionGroups
                            delegate: ColumnLayout {
                                id: grpSec
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 10

                                // Section header: ● TopicName SubjectName   N soru
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 6
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 8
                                        Rectangle { width: 8; height: 8; radius: 4; color: grpSec.modelData.subjectColor }
                                        Text { text: grpSec.modelData.topicName; color: hud.palette.textPrimary; font.pixelSize: hud.fs(13); font.bold: true }
                                        Text { text: grpSec.modelData.subjectName; color: hud.palette.textMuted; font.pixelSize: hud.fs(11); Layout.fillWidth: true; elide: Text.ElideRight }
                                        Text {
                                            text: grpSec.modelData.items.length + (isEn ? " Q" : " soru")
                                            color: hud.palette.textMuted; font.pixelSize: hud.fs(11); font.family: "monospace"
                                        }
                                    }
                                    Rectangle { Layout.fillWidth: true; height: 1; color: hud.palette.cardBorder }
                                }

                                // Cards Grid (QuestionCard.tsx 1-to-1)
                                Grid {
                                    Layout.fillWidth: true
                                    columns: Math.max(1, Math.min(3, Math.floor((qCol.width + 12) / 260)))
                                    spacing: 12

                                    Repeater {
                                        model: grpSec.modelData.items
                                        delegate: Rectangle {
                                            id: qCard
                                            required property var modelData
                                            required property int index
                                            readonly property var tstObj: root.testById(modelData.testId)
                                            readonly property bool isDue: !modelData.solved && Number(modelData.nextReviewAt || 0) <= Date.now()
                                            readonly property int colCount: Math.max(1, Math.min(3, Math.floor((qCol.width + 12) / 260)))
                                            width: Math.floor((qCol.width - (colCount - 1) * 12) / colCount)
                                            height: 292
                                            radius: 11
                                            color: hud.palette.rowAlt
                                            border.width: 1
                                            border.color: cardHover.containsMouse ? hud.palette.accent : hud.palette.cardBorder
                                            opacity: modelData.solved && !cardHover.containsMouse ? 0.72 : 1.0
                                            clip: true

                                            MouseArea { id: cardHover; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }

                                            ColumnLayout {
                                                anchors.fill: parent
                                                spacing: 0

                                                // Clean WHITE paper image stage (exactly matching QuestionCard.tsx)
                                                Rectangle {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 172
                                                    color: "#FFFFFF"
                                                    clip: true

                                                    Image {
                                                        anchors.fill: parent; anchors.margins: 10
                                                        source: String(modelData.imageUrl || "")
                                                        fillMode: Image.PreserveAspectFit
                                                        asynchronous: true; cache: false
                                                    }
                                                    Rectangle {
                                                        visible: imgStageMouse.containsMouse
                                                        anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 8
                                                        width: 26; height: 26; radius: 6; color: Qt.rgba(0.08, 0.08, 0.1, 0.80)
                                                        Text { anchors.centerIn: parent; text: "⤢"; color: "#FFFFFF"; font.pixelSize: hud.fs(12) }
                                                    }
                                                    Rectangle {
                                                        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                                        height: 1; color: "#E4E4E7"
                                                    }
                                                    MouseArea {
                                                        id: imgStageMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                        onClicked: if (modelData.imageUrl) root.previewImageUrl = String(modelData.imageUrl)
                                                    }
                                                }

                                                // Metadata & Actions
                                                ColumnLayout {
                                                    Layout.fillWidth: true; Layout.fillHeight: true
                                                    Layout.margins: 10
                                                    spacing: 5

                                                    RowLayout {
                                                        Layout.fillWidth: true; spacing: 5
                                                        Text {
                                                            text: "#" + (qCard.index + 1)
                                                                + (modelData.answer ? (" · " + modelData.answer) : "")
                                                                + (qCard.tstObj ? (" · " + qCard.tstObj.name) : "")
                                                            color: hud.palette.textPrimary
                                                            font.pixelSize: hud.fs(11); font.bold: true
                                                            Layout.fillWidth: true; elide: Text.ElideRight
                                                        }
                                                        Text { visible: Boolean(modelData.fullWidth); text: isEn ? "Wide" : "Geniş"; color: "#A78BFA"; font.pixelSize: hud.fs(10); font.bold: true }
                                                        Text {
                                                            visible: modelData.solved || qCard.isDue
                                                            text: modelData.solved ? (isEn ? "Solved" : "Çözüldü") : (isEn ? "Due" : "Tekrar")
                                                            color: modelData.solved ? "#34D399" : "#FBBF24"
                                                            font.pixelSize: hud.fs(10); font.bold: true
                                                        }
                                                    }

                                                    Text {
                                                        visible: String(modelData.reason || "").length > 0
                                                        Layout.fillWidth: true; elide: Text.ElideRight
                                                        text: String(modelData.reason || "")
                                                        color: hud.palette.textMuted; font.pixelSize: hud.fs(10)
                                                    }

                                                    Rectangle {
                                                        visible: String(modelData.note || "").length > 0
                                                        Layout.fillWidth: true; Layout.preferredHeight: 32; radius: 6
                                                        color: hud.palette.subCardBg; border.width: 1; border.color: hud.palette.cardBorder
                                                        Text {
                                                            anchors.fill: parent; anchors.margins: 6
                                                            text: String(modelData.note || "")
                                                            color: hud.palette.textSecondary; font.pixelSize: hud.fs(10)
                                                            elide: Text.ElideRight; maximumLineCount: 1; verticalAlignment: Text.AlignVCenter
                                                        }
                                                    }

                                                    Item { Layout.fillHeight: true }

                                                    Rectangle { Layout.fillWidth: true; height: 1; color: hud.palette.cardBorder }

                                                    RowLayout {
                                                        Layout.fillWidth: true; spacing: 3
                                                        Rectangle {
                                                            height: 24; width: edCardLbl.implicitWidth + 12; radius: 5
                                                            color: edCardMouse.containsMouse ? hud.palette.buttonBg : "transparent"
                                                            Text { id: edCardLbl; anchors.centerIn: parent; text: isEn ? "✎ Edit" : "✎ Düzenle"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(10); font.bold: true }
                                                            MouseArea { id: edCardMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.selectedQuestionId = String(modelData.id) }
                                                        }
                                                        Rectangle {
                                                            width: 24; height: 24; radius: 5
                                                            color: rotCardMouse.containsMouse ? hud.palette.buttonBg : "transparent"
                                                            Text { anchors.centerIn: parent; text: "↻"; color: hud.palette.textMuted; font.pixelSize: hud.fs(12) }
                                                            MouseArea { id: rotCardMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.startQuickRotate(modelData) }
                                                        }
                                                        Rectangle {
                                                            width: 24; height: 24; radius: 5
                                                            color: modelData.starred ? Qt.rgba(0.98, 0.75, 0.14, 0.16) : "transparent"
                                                            Text { anchors.centerIn: parent; text: "★"; color: modelData.starred ? "#FBBF24" : hud.palette.textMuted; font.pixelSize: hud.fs(12) }
                                                            MouseArea {
                                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                                onClicked: root.runBook(["book-update-question", JSON.stringify({ id: String(modelData.id), starred: !modelData.starred })], "")
                                                            }
                                                        }
                                                        Rectangle {
                                                            visible: !modelData.solved
                                                            width: 24; height: 24; radius: 5
                                                            color: bellMouse.containsMouse ? hud.palette.buttonBg : "transparent"
                                                            Text { anchors.centerIn: parent; text: "🔔"; color: hud.palette.textMuted; font.pixelSize: hud.fs(11) }
                                                            MouseArea {
                                                                id: bellMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                                onClicked: {
                                                                    var cur = Number(modelData.reviewCount) || 0;
                                                                    var nextDays = cur === 0 ? 1 : (cur === 1 ? 3 : 7);
                                                                    root.runBook(["book-update-question", JSON.stringify({ id: String(modelData.id), reviewCount: cur + 1, nextReviewAt: Date.now() + nextDays * 86400000 })], "");
                                                                    root.showStatus((isEn ? "Next review in " : "Sonraki tekrar: ") + nextDays + (isEn ? "d" : " gün"), false);
                                                                }
                                                            }
                                                        }
                                                        Item { Layout.fillWidth: true }
                                                        Rectangle {
                                                            width: 24; height: 24; radius: 5
                                                            color: modelData.solved ? Qt.rgba(0.13, 0.77, 0.37, 0.16) : "transparent"
                                                            Text { anchors.centerIn: parent; text: modelData.solved ? "↶" : "✓"; color: modelData.solved ? "#34D399" : hud.palette.textMuted; font.pixelSize: hud.fs(12); font.bold: true }
                                                            MouseArea {
                                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                                onClicked: root.runBook(["book-update-question", JSON.stringify({ id: String(modelData.id), solved: !modelData.solved })], "")
                                                            }
                                                        }
                                                        Rectangle {
                                                            width: 24; height: 24; radius: 5
                                                            color: delCardMouse.containsMouse ? Qt.rgba(0.95, 0.25, 0.25, 0.16) : "transparent"
                                                            Text { anchors.centerIn: parent; text: "🗑"; color: delCardMouse.containsMouse ? "#F87171" : hud.palette.textMuted; font.pixelSize: hud.fs(11) }
                                                            MouseArea {
                                                                id: delCardMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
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
                        }
                    }
                }
            }

            // ============================================================
            // RIGHT WORKSPACE 2: DERS NOTLARI (NotesWorkspace.tsx 1-to-1!)
            // ============================================================
            QQC2.ScrollView {
                id: nMainScroll
                visible: root.subTab === "notes"
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: availableWidth
                QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                Item {
                    width: nMainScroll.availableWidth
                    implicitHeight: nCol.implicitHeight + 36

                    ColumnLayout {
                        id: nCol
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 22
                        width: Math.min(parent.width - 36, 860)
                        spacing: 18

                        // Header Row (1-to-1 with screenshot!)
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 3
                                    Row {
                                        spacing: 6
                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 7; height: 7; radius: 3.5
                                            color: root.activeNoteSubjectObj && root.activeNoteSubjectObj.color ? root.activeNoteSubjectObj.color : hud.palette.accent
                                        }
                                        Text {
                                            readonly property string statusTxt: root.noteSaving
                                                ? (isEn ? "Saving..." : "Kaydediliyor...")
                                                : (root.noteDirty
                                                    ? (isEn ? "Unsaved changes" : "Kaydedilmemiş")
                                                    : (root.lastSavedClock
                                                        ? ((isEn ? "Saved · " : "Son kayıt: ") + root.lastSavedClock)
                                                        : (root.topicHasNote(root.activeNoteTopicId) ? (isEn ? "Saved on disk" : "Bilgisayarda kayıtlı") : (isEn ? "No notes yet" : "Henüz not yok"))))
                                            text: (root.activeNoteSubjectObj ? String(root.activeNoteSubjectObj.name) : "") + " · " + statusTxt
                                            color: root.noteDirty ? "#F59E0B" : hud.palette.textMuted
                                            font.pixelSize: hud.fs(11)
                                        }
                                    }
                                    Text {
                                        text: root.activeNoteTopicObj ? String(root.activeNoteTopicObj.name) : (isEn ? "Study Notes" : "Ders Notları")
                                        color: hud.palette.textPrimary
                                        font.pixelSize: hud.fs(21); font.bold: true
                                        elide: Text.ElideRight; Layout.fillWidth: true
                                    }
                                }

                                // Right button cluster: [PDF Açık | PDF Koyu]  [💾 Kaydet]  [📄 Notları PDF İndir]
                                Row {
                                    spacing: 8
                                    Layout.alignment: Qt.AlignVCenter

                                    Rectangle {
                                        height: 30
                                        width: pdfThemeRow.implicitWidth + 6
                                        radius: 7
                                        color: hud.palette.rowAlt
                                        border.width: 1; border.color: hud.palette.cardBorder

                                        Row {
                                            id: pdfThemeRow
                                            anchors.centerIn: parent
                                            spacing: 2
                                            Repeater {
                                                model: [
                                                    { id: "light", tr: "PDF Açık", en: "PDF Light" },
                                                    { id: "dark",  tr: "PDF Koyu", en: "PDF Dark" }
                                                ]
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    readonly property bool act: root.notesPdfTheme === modelData.id
                                                    height: 24; width: ptLbl.implicitWidth + 14; radius: 5
                                                    color: act ? hud.palette.accent : "transparent"
                                                    Text {
                                                        id: ptLbl; anchors.centerIn: parent
                                                        text: root.isEn ? modelData.en : modelData.tr
                                                        color: act ? hud.palette.onAccent : hud.palette.textMuted
                                                        font.pixelSize: hud.fs(10); font.bold: act
                                                    }
                                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.notesPdfTheme = modelData.id }
                                                }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        height: 30; width: svBtnLbl.implicitWidth + 18; radius: 7
                                        color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder
                                        Text { id: svBtnLbl; anchors.centerIn: parent; text: isEn ? "Save" : "Kaydet"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.saveNotePayload(false, true) }
                                    }

                                    Rectangle {
                                        height: 30; width: npdfBtnLbl.implicitWidth + 20; radius: 7
                                        color: hud.palette.accent
                                        Text { id: npdfBtnLbl; anchors.centerIn: parent; text: isEn ? "⤓ Download Notes PDF" : "⤓ Notları PDF İndir"; color: hud.palette.onAccent; font.pixelSize: hud.fs(11); font.bold: true }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.flushDirtyNote();
                                                root.runBook([
                                                    "book-export-pdf",
                                                    "notes",
                                                    JSON.stringify({ scope: "all", theme: root.notesPdfTheme, includeCover: true, openAfter: true })
                                                ], isEn ? "Exporting notes PDF..." : "Ders notları PDF hazırlanıyor...");
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: hud.palette.cardBorder }
                        }

                        // Section 1: Main Topic Note TextArea (comfortable fixed height, matching screenshot)
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            QQC2.ScrollView {
                                id: mainNoteScroll
                                Layout.fillWidth: true
                                Layout.preferredHeight: 225
                                clip: true
                                contentWidth: availableWidth
                                QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                                QQC2.TextArea {
                                    id: mainNoteEditor
                                    placeholderText: isEn ? "Write your notes, formulas and summaries for this topic..." : "Bu konuya ait ders notlarını, formülleri ve özetlerini buraya yaz..."
                                    placeholderTextColor: hud.palette.textMuted
                                    color: hud.palette.textPrimary
                                    selectionColor: Theme.rgba(hud.palette.accent, 0.35)
                                    selectedTextColor: hud.palette.textPrimary
                                    font.pixelSize: hud.fs(13)
                                    wrapMode: TextEdit.Wrap
                                    selectByMouse: true
                                    padding: 14
                                    background: Rectangle {
                                        radius: 10
                                        color: hud.palette.rowAlt
                                        border.width: 1
                                        border.color: mainNoteEditor.activeFocus ? hud.palette.accent : hud.palette.cardBorder
                                    }
                                    onTextChanged: {
                                        if (!root.suppressNoteEditorSignal && activeFocus) {
                                            root.noteDirty = true;
                                            noteAutosaveTimer.restart();
                                        }
                                    }
                                }
                            }

                            Text {
                                text: isEn
                                    ? "Changes are saved automatically to your local computer storage."
                                    : "Değişiklikler otomatik olarak bilgisayar hafızasına kaydedilir."
                                color: hud.palette.textMuted
                                font.pixelSize: hud.fs(11)
                            }
                        }

                        // Divider
                        Rectangle { Layout.fillWidth: true; height: 1; color: hud.palette.cardBorder }

                        // Section 2: Görsel ve Ekran Görüntüleri (1-to-1)
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 2
                                    Text {
                                        text: isEn ? "Images & Screenshots" : "Görsel ve Ekran Görüntüleri"
                                        color: hud.palette.textPrimary; font.pixelSize: hud.fs(14); font.bold: true
                                    }
                                    Text {
                                        text: isEn
                                            ? "Images align cleanly in 2 columns in PDF output without page splits."
                                            : "Görseller PDF çıktısında doğal oranlarıyla, sayfa bölünmeden 2 sütunlu olarak hizalanır."
                                        color: hud.palette.textMuted; font.pixelSize: hud.fs(11); wrapMode: Text.WordWrap; Layout.fillWidth: true
                                    }
                                }
                                Rectangle {
                                    height: 30; width: nSpecLbl.implicitWidth + 16; radius: 7
                                    color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder
                                    Text { id: nSpecLbl; anchors.centerIn: parent; text: "📷 Spectacle"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: true }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: if (root.activeNoteTopicId) root.runBook(["book-add-note-image", root.activeNoteTopicId, "spectacle"], isEn ? "Capturing..." : "Spectacle ile seç...")
                                    }
                                }
                                Rectangle {
                                    height: 30; width: nAddImgLbl.implicitWidth + 18; radius: 7
                                    color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder
                                    Text { id: nAddImgLbl; anchors.centerIn: parent; text: isEn ? "🖼 Add Image" : "🖼 Görsel Ekle"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: true }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (!root.activeNoteTopicId) return;
                                            root.noteImgTargetIsFolder = false;
                                            noteImageDialog.open();
                                        }
                                    }
                                }
                            }

                            Grid {
                                visible: root.activeNoteImages.length > 0
                                Layout.fillWidth: true
                                columns: Math.max(2, Math.min(4, Math.floor((nCol.width + 10) / 195)))
                                spacing: 10

                                Repeater {
                                    model: root.activeNoteImages
                                    delegate: Rectangle {
                                        required property var modelData
                                        required property int index
                                        readonly property int cols: Math.max(2, Math.min(4, Math.floor((nCol.width + 10) / 195)))
                                        width: Math.floor((nCol.width - (cols - 1) * 10) / cols)
                                        height: 148; radius: 8
                                        color: "#FFFFFF"
                                        border.width: 1; border.color: hud.palette.cardBorder
                                        clip: true

                                        ColumnLayout {
                                            anchors.fill: parent; spacing: 0
                                            Item {
                                                Layout.fillWidth: true; Layout.fillHeight: true
                                                Image {
                                                    anchors.fill: parent; anchors.margins: 6
                                                    source: String(modelData.url || "")
                                                    fillMode: Image.PreserveAspectFit; asynchronous: true; cache: false
                                                }
                                                MouseArea {
                                                    id: niMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.previewImageUrl = String(modelData.url || "")
                                                }
                                                Rectangle {
                                                    anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 5
                                                    width: 22; height: 22; radius: 5; color: Qt.rgba(0, 0, 0, 0.78)
                                                    Text { anchors.centerIn: parent; text: "×"; color: "#FFFFFF"; font.pixelSize: hud.fs(12); font.bold: true }
                                                    MouseArea {
                                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                        onClicked: root.runBook(["book-delete-note-image", root.activeNoteTopicId, String(modelData.file || "")], "")
                                                    }
                                                }
                                            }
                                            Rectangle {
                                                Layout.fillWidth: true; height: 22; color: hud.palette.rowAlt
                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 8
                                                    text: "#" + (index + 1)
                                                    color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.family: "monospace"
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Divider
                        Rectangle { Layout.fillWidth: true; height: 1; color: hud.palette.cardBorder }

                        // Section 3: Alt Başlık Klasörleri (1-to-1)
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 2
                                    Text {
                                        text: isEn ? "Sub-heading Folders" : "Alt Başlık Klasörleri"
                                        color: hud.palette.textPrimary; font.pixelSize: hud.fs(14); font.bold: true
                                    }
                                    Text {
                                        text: isEn
                                            ? "Create nested folders; store separate notes and images for each."
                                            : "İç içe klasörler oluştur; her biri için ayrı not ve görsel sakla."
                                        color: hud.palette.textMuted; font.pixelSize: hud.fs(11); wrapMode: Text.WordWrap; Layout.fillWidth: true
                                    }
                                }
                                Rectangle {
                                    height: 30; width: nAddFldLbl.implicitWidth + 18; radius: 7
                                    color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder
                                    Text { id: nAddFldLbl; anchors.centerIn: parent; text: isEn ? "📁 Add Root Folder" : "📁 Ana Klasör Ekle"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: true }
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

                            // Inline folder add/rename bar
                            RowLayout {
                                visible: root.folderPromptMode.length > 0
                                Layout.fillWidth: true; spacing: 6
                                QQC2.TextField {
                                    id: folderNameField
                                    Layout.fillWidth: true; height: 30
                                    placeholderText: root.folderPromptMode === "rename" ? (isEn ? "New folder name..." : "Yeni klasör adı...") : (isEn ? "Folder name..." : "Klasör adı...")
                                    placeholderTextColor: hud.palette.textMuted
                                    color: hud.palette.textPrimary; font.pixelSize: hud.fs(11)
                                    background: Rectangle { radius: 7; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.accent }
                                    onAccepted: confirmFldBtn.submit()
                                }
                                Rectangle {
                                    id: confirmFldBtn
                                    height: 30; width: cfbLbl.implicitWidth + 16; radius: 7; color: hud.palette.accent
                                    function submit() {
                                        var nm = folderNameField.text.trim();
                                        if (!nm || !root.activeNoteTopicId) { root.folderPromptMode = ""; return; }
                                        if (root.folderPromptMode === "addRoot") root.runBook(["book-add-folder", root.activeNoteTopicId, "", nm], "");
                                        else if (root.folderPromptMode === "addChild") root.runBook(["book-add-folder", root.activeNoteTopicId, root.folderPromptTargetId, nm], "");
                                        else if (root.folderPromptMode === "rename") root.runBook(["book-rename-folder", root.activeNoteTopicId, root.folderPromptTargetId, nm], "");
                                        root.folderPromptMode = "";
                                        folderNameField.text = "";
                                    }
                                    Text { id: cfbLbl; anchors.centerIn: parent; text: isEn ? "Save" : "Kaydet"; color: hud.palette.onAccent; font.pixelSize: hud.fs(11); font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: confirmFldBtn.submit() }
                                }
                                Rectangle {
                                    height: 30; width: xfbLbl.implicitWidth + 14; radius: 7; color: hud.palette.buttonBg
                                    Text { id: xfbLbl; anchors.centerIn: parent; text: isEn ? "Cancel" : "İptal"; color: hud.palette.textMuted; font.pixelSize: hud.fs(11) }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.folderPromptMode = "" }
                                }
                            }

                            // Empty folder text (exact match!)
                            Text {
                                visible: root.activeFoldersFlat.length === 0
                                Layout.fillWidth: true
                                text: isEn
                                    ? "No folders yet. Use \"Add Root Folder\" to organize the topic into sub-headings."
                                    : "Henüz klasör eklenmedi. Konuyu alt başlıklara bölmek için \"Ana Klasör Ekle\" düğmesini kullan."
                                color: hud.palette.textMuted; font.pixelSize: hud.fs(11); wrapMode: Text.WordWrap
                            }

                            // Nested folder tree rows
                            ColumnLayout {
                                visible: root.activeFoldersFlat.length > 0
                                Layout.fillWidth: true; spacing: 3

                                Repeater {
                                    model: root.activeFoldersFlat
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property var fld: modelData.folder
                                        readonly property int depth: modelData.depth
                                        readonly property bool sel: root.activeFolderId === String(fld.id)

                                        Layout.fillWidth: true
                                        Layout.leftMargin: Math.min(depth, 5) * 18
                                        height: 32; radius: 7
                                        color: sel ? Theme.rgba(hud.palette.accent, 0.18) : (fldHover.containsMouse ? hud.palette.rowAlt : "transparent")
                                        border.width: sel ? 1 : 0; border.color: hud.palette.accent

                                        RowLayout {
                                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 8
                                            Text { text: "📁"; font.pixelSize: hud.fs(12) }
                                            Text {
                                                text: String(fld.name || "")
                                                color: sel ? hud.palette.accent : hud.palette.textPrimary
                                                font.pixelSize: hud.fs(12); font.bold: sel
                                                Layout.fillWidth: true; elide: Text.ElideRight
                                            }
                                            Text {
                                                visible: String(fld.content || "").trim().length > 0 || (fld.images && fld.images.length > 0)
                                                text: isEn ? "Filled" : "Dolu"; color: "#34D399"; font.pixelSize: hud.fs(10); font.bold: true
                                            }
                                            Text {
                                                text: "+"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(14); font.bold: true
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
                                            Text {
                                                text: "✎"; color: hud.palette.textMuted; font.pixelSize: hud.fs(12)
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
                                            Text {
                                                text: "🗑"; color: "#F87171"; font.pixelSize: hud.fs(11)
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
                                            id: fldHover; anchors.fill: parent; z: -1; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: root.selectNoteTarget(root.activeNoteTopicId, String(fld.id))
                                        }
                                    }
                                }
                            }

                            // Active Selected Subfolder Editor + Folder Images (1-to-1 with NotesWorkspace.tsx)
                            ColumnLayout {
                                visible: root.activeFolderObj !== null
                                Layout.fillWidth: true
                                spacing: 10

                                Rectangle { Layout.fillWidth: true; height: 1; color: hud.palette.cardBorder }

                                RowLayout {
                                    Layout.fillWidth: true; spacing: 8
                                    Text { text: "📁"; font.pixelSize: hud.fs(14) }
                                    Text {
                                        text: root.activeFolderObj ? String(root.activeFolderObj.name) : ""
                                        color: hud.palette.textPrimary; font.pixelSize: hud.fs(14); font.bold: true
                                        Layout.fillWidth: true
                                    }
                                    Rectangle {
                                        height: 28; width: fSpecLbl.implicitWidth + 14; radius: 6
                                        color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder
                                        Text { id: fSpecLbl; anchors.centerIn: parent; text: "📷"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(12) }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: if (root.activeNoteTopicId && root.activeFolderId) root.runBook(["book-add-folder-image", root.activeNoteTopicId, root.activeFolderId, "spectacle"], "")
                                        }
                                    }
                                    Rectangle {
                                        height: 28; width: fImgAddLbl.implicitWidth + 16; radius: 6
                                        color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder
                                        Text { id: fImgAddLbl; anchors.centerIn: parent; text: isEn ? "+ Folder Image" : "🖼 Klasöre Görsel Ekle"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: true }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: { root.noteImgTargetIsFolder = true; noteImageDialog.open(); }
                                        }
                                    }
                                }

                                QQC2.ScrollView {
                                    id: folderNoteScroll
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 150
                                    clip: true
                                    contentWidth: availableWidth
                                    QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                                    QQC2.TextArea {
                                        id: folderNoteEditor
                                        placeholderText: isEn ? "Notes for this subfolder..." : "Bu alt başlığa özel notlarını yaz..."
                                        placeholderTextColor: hud.palette.textMuted
                                        color: hud.palette.textPrimary; font.pixelSize: hud.fs(12)
                                        selectionColor: Theme.rgba(hud.palette.accent, 0.35)
                                        selectedTextColor: hud.palette.textPrimary
                                        wrapMode: TextEdit.Wrap; selectByMouse: true; padding: 12
                                        background: Rectangle {
                                            radius: 9; color: hud.palette.rowAlt
                                            border.width: 1; border.color: folderNoteEditor.activeFocus ? hud.palette.accent : hud.palette.cardBorder
                                        }
                                        onTextChanged: {
                                            if (!root.suppressNoteEditorSignal && activeFocus) {
                                                root.noteDirty = true;
                                                noteAutosaveTimer.restart();
                                            }
                                        }
                                    }
                                }

                                Grid {
                                    visible: root.activeFolderObj && root.activeFolderObj.images && root.activeFolderObj.images.length > 0
                                    Layout.fillWidth: true
                                    columns: Math.max(2, Math.min(4, Math.floor((nCol.width + 10) / 195)))
                                    spacing: 10

                                    Repeater {
                                        model: (root.activeFolderObj && root.activeFolderObj.images) ? root.activeFolderObj.images : []
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property int cols: Math.max(2, Math.min(4, Math.floor((nCol.width + 10) / 195)))
                                            width: Math.floor((nCol.width - (cols - 1) * 10) / cols)
                                            height: 126; radius: 8; color: "#FFFFFF"
                                            border.width: 1; border.color: hud.palette.cardBorder; clip: true

                                            Image {
                                                anchors.fill: parent; anchors.margins: 6
                                                source: String(modelData.url || "")
                                                fillMode: Image.PreserveAspectFit; asynchronous: true; cache: false
                                            }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: root.previewImageUrl = String(modelData.url || "")
                                            }
                                            Rectangle {
                                                anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 5
                                                width: 20; height: 20; radius: 5; color: Qt.rgba(0, 0, 0, 0.78)
                                                Text { anchors.centerIn: parent; text: "×"; color: "#FFFFFF"; font.pixelSize: hud.fs(11); font.bold: true }
                                                MouseArea {
                                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.runBook(["book-delete-folder-image", root.activeNoteTopicId, root.activeFolderId, String(modelData.file || "")], "")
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
            // RIGHT WORKSPACE 3: YÖNETİM & YEDEKLEME (SettingsModal parity)
            // ============================================================
            QQC2.ScrollView {
                id: mgScroll
                visible: root.subTab === "manage"
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: availableWidth
                QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                Item {
                    width: mgScroll.availableWidth
                    implicitHeight: mgCol.implicitHeight + 36

                    ColumnLayout {
                        id: mgCol
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 20
                        width: Math.min(parent.width - 36, 920)
                        spacing: 14

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: isEn ? "Settings, Local Storage & Backup" : "Ayarlar, Yerel Depolama ve Yedekleme"
                                color: hud.palette.textPrimary; font.pixelSize: hud.fs(18); font.bold: true; Layout.fillWidth: true
                            }
                            Rectangle {
                                height: 30; width: bkBtnLbl.implicitWidth + 18; radius: 7
                                color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder
                                Text { id: bkBtnLbl; anchors.centerIn: parent; text: isEn ? "← Back" : "← Geri Dön"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.subTab = "questions" }
                            }
                        }

                        // Storage & Backup card
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: stCol.implicitHeight + 24
                            radius: 11; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder

                            ColumnLayout {
                                id: stCol
                                anchors.fill: parent; anchors.margins: 12; spacing: 10

                                RowLayout {
                                    Layout.fillWidth: true; spacing: 8
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 2
                                        Text { text: isEn ? "LOCAL PC STORAGE" : "YEREL BİLGİSAYAR DEPOLAMASI"; color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true; font.letterSpacing: 1 }
                                        Text { text: root.storageDir; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.family: "monospace"; elide: Text.ElideMiddle; Layout.fillWidth: true }
                                    }
                                    Rectangle {
                                        height: 30; width: openDirLbl.implicitWidth + 18; radius: 7
                                        color: Theme.rgba(hud.palette.accent, 0.16); border.width: 1; border.color: hud.palette.accent
                                        Text { id: openDirLbl; anchors.centerIn: parent; text: isEn ? "Open Folder" : "Klasörü Aç"; color: hud.palette.accent; font.pixelSize: hud.fs(11); font.bold: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.runBook(["book-open-dir"], "") }
                                    }
                                }

                                Flow {
                                    Layout.fillWidth: true; spacing: 6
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
                                            Text { id: statTxt; anchors.centerIn: parent; text: modelData.l + ": " + modelData.v; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: true; font.family: "monospace" }
                                        }
                                    }
                                }

                                Flow {
                                    Layout.fillWidth: true; spacing: 8
                                    Rectangle {
                                        height: 32; width: expLbl.implicitWidth + 20; radius: 7; color: hud.palette.accent
                                        Text { id: expLbl; anchors.centerIn: parent; text: isEn ? "⬇ Export Backup (.json)" : "⬇ Yedeği İndir (.json)"; color: hud.palette.onAccent; font.pixelSize: hud.fs(11); font.bold: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.runBook(["book-export-json"], isEn ? "Exporting JSON backup..." : "Yedek hazırlanıyor...") }
                                    }
                                    Rectangle {
                                        height: 32; width: impLbl.implicitWidth + 20; radius: 7
                                        color: hud.palette.subCardBg; border.width: 1; border.color: hud.palette.cardBorder
                                        Text { id: impLbl; anchors.centerIn: parent; text: isEn ? "⬆ Import Backup (.json)" : "⬆ Yedek Yükle (.json)"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(11); font.bold: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: importJsonDialog.open() }
                                    }
                                    Rectangle {
                                        height: 32; width: qPdfLbl.implicitWidth + 18; radius: 7
                                        color: hud.palette.subCardBg; border.width: 1; border.color: hud.palette.cardBorder
                                        Text { id: qPdfLbl; anchors.centerIn: parent; text: isEn ? "📄 Questions PDF" : "📄 Soru Kitabı PDF"; color: hud.palette.accent; font.pixelSize: hud.fs(11); font.bold: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pdfOverlay.openForMode("questions", "all") }
                                    }
                                    Rectangle {
                                        height: 32; width: mPdfLbl.implicitWidth + 18; radius: 7
                                        color: hud.palette.subCardBg; border.width: 1; border.color: hud.palette.cardBorder
                                        Text { id: mPdfLbl; anchors.centerIn: parent; text: isEn ? "📄 Notes PDF" : "📄 Ders Notları PDF"; color: hud.palette.accent; font.pixelSize: hud.fs(11); font.bold: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pdfOverlay.openForMode("notes", "all") }
                                    }
                                }
                            }
                        }

                        // Subjects, Topics & Tests CRUD
                        GridLayout {
                            Layout.fillWidth: true
                            columns: width > 640 ? 3 : 1
                            columnSpacing: 10; rowSpacing: 10

                            // Subjects
                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 270; radius: 11
                                color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder
                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: 10; spacing: 6
                                    Text { text: isEn ? "SUBJECTS" : "DERSLER"; color: hud.palette.textMuted; font.pixelSize: hud.fs(10); font.bold: true; font.letterSpacing: 1 }
                                    Row {
                                        spacing: 4
                                        Repeater {
                                            model: BookImageProc.SUBJECT_COLORS
                                            delegate: Rectangle {
                                                required property string modelData
                                                width: 16; height: 16; radius: 8; color: modelData
                                                border.width: root.newSubjectColor === modelData ? 2 : 0; border.color: hud.palette.textPrimary
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.newSubjectColor = modelData }
                                            }
                                        }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 5
                                        QQC2.TextField {
                                            id: newSubInput; Layout.fillWidth: true; height: 28
                                            placeholderText: isEn ? "New subject..." : "Yeni ders..."
                                            placeholderTextColor: hud.palette.textMuted
                                            color: hud.palette.textPrimary; font.pixelSize: hud.fs(11)
                                            background: Rectangle { radius: 6; color: hud.palette.subCardBg; border.width: 1; border.color: hud.palette.cardBorder }
                                            onAccepted: { if (text.trim().length > 0) { root.runBook(["book-add-subject", text.trim(), root.newSubjectColor], ""); text = ""; } }
                                        }
                                        Rectangle {
                                            width: 28; height: 28; radius: 6; color: hud.palette.accent
                                            Text { anchors.centerIn: parent; text: "+"; color: hud.palette.onAccent; font.pixelSize: hud.fs(14); font.bold: true }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { if (newSubInput.text.trim().length > 0) { root.runBook(["book-add-subject", newSubInput.text.trim(), root.newSubjectColor], ""); newSubInput.text = ""; } } }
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
                                            MouseArea { anchors.fill: parent; z: -1; cursorShape: Qt.PointingHandCursor; onClicked: { root.manageSubjectId = String(modelData.id); root.ensureSelections(); } }
                                        }
                                    }
                                }
                            }

                            // Topics
                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 270; radius: 11
                                color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder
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
                                            placeholderTextColor: hud.palette.textMuted
                                            color: hud.palette.textPrimary; font.pixelSize: hud.fs(11)
                                            background: Rectangle { radius: 6; color: hud.palette.subCardBg; border.width: 1; border.color: hud.palette.cardBorder }
                                            onAccepted: { if (root.manageSubjectId && text.trim().length > 0) { root.runBook(["book-add-topic", root.manageSubjectId, text.trim()], ""); text = ""; } }
                                        }
                                        Rectangle {
                                            width: 28; height: 28; radius: 6; color: hud.palette.accent
                                            Text { anchors.centerIn: parent; text: "+"; color: hud.palette.onAccent; font.pixelSize: hud.fs(14); font.bold: true }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { if (root.manageSubjectId && newTopInput.text.trim().length > 0) { root.runBook(["book-add-topic", root.manageSubjectId, newTopInput.text.trim()], ""); newTopInput.text = ""; } } }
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
                                            MouseArea { anchors.fill: parent; z: -1; cursorShape: Qt.PointingHandCursor; onClicked: root.manageTopicId = String(modelData.id) }
                                        }
                                    }
                                }
                            }

                            // Tests
                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 270; radius: 11
                                color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder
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
                                            placeholderTextColor: hud.palette.textMuted
                                            color: hud.palette.textPrimary; font.pixelSize: hud.fs(11)
                                            background: Rectangle { radius: 6; color: hud.palette.subCardBg; border.width: 1; border.color: hud.palette.cardBorder }
                                            onAccepted: { if (root.manageTopicId && text.trim().length > 0) { root.runBook(["book-add-test", root.manageTopicId, text.trim()], ""); text = ""; } }
                                        }
                                        Rectangle {
                                            width: 28; height: 28; radius: 6; color: hud.palette.accent
                                            Text { anchors.centerIn: parent; text: "+"; color: hud.palette.onAccent; font.pixelSize: hud.fs(14); font.bold: true }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { if (root.manageTopicId && newTestInput.text.trim().length > 0) { root.runBook(["book-add-test", root.manageTopicId, newTestInput.text.trim()], ""); newTestInput.text = ""; } } }
                                        }
                                    }
                                    ListView {
                                        Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 4
                                        model: root.manageTestsModel
                                        delegate: Rectangle {
                                            required property var modelData
                                            width: ListView.view.width; height: 28; radius: 6; color: hud.palette.subCardBg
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
        }
    }

    // ============================================================
    // OVERLAYS: QUESTION EDITOR, PAGE SLICER, PDF EXPORT, ZOOM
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
                qid, filterMode, String(strength), rmHi ? "1" : "0", origPath, procPath
            ], root.isEn ? "Updating edited image..." : "Düzenlenen görsel kaydediliyor...");
        }
        onDeleteQuestion: function(qid) {
            root.runBook(["book-delete-question", qid], "");
        }
        onRequestZoom: function(url) {
            root.previewImageUrl = url;
        }
    }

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
                sid, tid, testId || "", filterMode, origPath, procPath
            ], root.isEn ? "Adding sliced question..." : "Kesilen soru ekleniyor...");
        }
    }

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
