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
    readonly property int cardR: 16
    readonly property bool isLightTheme: Boolean(hud.palette.isLight)

    // Strict 8-Point Grid System
    readonly property int sp1: 8
    readonly property int sp2: 16
    readonly property int sp3: 24
    readonly property int sp4: 32

    // Strict 4-Step Type Scale (Display / Heading / Body / Caption)
    readonly property int fsDisplay: hud.fs(40)
    readonly property int fsHeading: hud.fs(20)
    readonly property int fsBody: hud.fs(15)
    readonly property int fsCaption: hud.fs(12)

    // Layered Glassmorphism & Ambient Light Tokens (100% theme-adaptive)
    readonly property color glassSurface: isLightTheme
        ? Qt.rgba(1, 1, 1, 0.72)
        : Theme.rgba("#FFFFFF", 0.055)
    readonly property color glassSurfaceHover: isLightTheme
        ? Qt.rgba(1, 1, 1, 0.86)
        : Theme.rgba("#FFFFFF", 0.095)
    readonly property color glassSurfaceDeep: isLightTheme
        ? Qt.rgba(0.06, 0.09, 0.16, 0.045)
        : Theme.rgba("#000000", 0.24)
    readonly property color glassBorder: isLightTheme
        ? Qt.rgba(0.06, 0.09, 0.16, 0.12)
        : Theme.rgba("#FFFFFF", 0.12)
    readonly property color glassHighlight: isLightTheme
        ? Qt.rgba(1, 1, 1, 0.85)
        : Theme.rgba("#FFFFFF", 0.16)
    readonly property color glassShadow: Qt.rgba(0, 0, 0, isLightTheme ? 0.08 : 0.34)
    readonly property string ambientSecondaryHex: isLightTheme ? "#6366F1" : "#6366F1"
    readonly property string paletteAccentStr: String(hud.palette.accent || "#00E599")
    onPaletteAccentStrChanged: {
        if (typeof ambientCanvas !== "undefined" && ambientCanvas) ambientCanvas.requestPaint();
        if (typeof heroGlowCanvas !== "undefined" && heroGlowCanvas) heroGlowCanvas.requestPaint();
    }
    onIsLightThemeChanged: {
        if (typeof ambientCanvas !== "undefined" && ambientCanvas) ambientCanvas.requestPaint();
        if (typeof heroGlowCanvas !== "undefined" && heroGlowCanvas) heroGlowCanvas.requestPaint();
    }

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
    property bool composerOpen: false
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

    readonly property int unsolvedCount: Math.max(0, questions.length - solvedCount)

    readonly property int starredCount: {
        var c = 0;
        for (var i = 0; i < questions.length; i++) if (questions[i].starred) c++;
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

    function formatShortDate(ms) {
        var n = Number(ms || 0);
        if (!n) return "";
        var d = new Date(n);
        if (isNaN(d.getTime())) return "";
        var dd = String(d.getDate());
        var mm = String(d.getMonth() + 1);
        if (dd.length < 2) dd = "0" + dd;
        if (mm.length < 2) mm = "0" + mm;
        return dd + "." + mm + "." + d.getFullYear();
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
    // 4. FULL-BLEED HERO CANVAS & 6. AMBIENT LIGHT BACKDROP
    // ============================================================
    Rectangle {
        anchors.fill: parent
        radius: 0
        gradient: Gradient {
            GradientStop {
                position: 0.0
                color: root.isLightTheme
                    ? Theme.rgba(hud.palette.cardBg, 1.0)
                    : Qt.rgba(Math.max(0.02, hud.palette.cardBg.r * 0.85), Math.max(0.02, hud.palette.cardBg.g * 0.85), Math.max(0.03, hud.palette.cardBg.b * 0.90), 0.96)
            }
            GradientStop {
                position: 1.0
                color: root.isLightTheme
                    ? Theme.rgba(hud.palette.subCardBg, 1.0)
                    : Qt.rgba(Math.max(0.015, hud.palette.cardBg.r * 0.65), Math.max(0.015, hud.palette.cardBg.g * 0.65), Math.max(0.025, hud.palette.cardBg.b * 0.72), 0.98)
            }
        }
    }

    Canvas {
        id: ambientCanvas
        anchors.fill: parent
        antialiasing: true
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()
        onPaint: {
            var ctx = getContext("2d");
            if (!ctx || width <= 0 || height <= 0) return;
            ctx.clearRect(0, 0, width, height);

            // Soft 32px geometric study grid (strict 8pt grid rhythm)
            var step = 32;
            ctx.strokeStyle = root.isLightTheme ? "rgba(15, 23, 42, 0.035)" : "rgba(255, 255, 255, 0.028)";
            ctx.lineWidth = 1;
            ctx.beginPath();
            for (var x = step; x < width; x += step) {
                ctx.moveTo(x + 0.5, 0);
                ctx.lineTo(x + 0.5, height);
            }
            for (var y = step; y < height; y += step) {
                ctx.moveTo(0, y + 0.5);
                ctx.lineTo(width, y + 0.5);
            }
            ctx.stroke();

            // Primary ambient radial glow behind top hero metric
            var ac = Theme.hexToRgb(hud.palette.accent);
            var g1x = Math.min(width * 0.42, 520);
            var g1y = 128;
            var g1r = Math.max(260, Math.min(width, height) * 0.48);
            var grad1 = ctx.createRadialGradient(g1x, g1y, 8, g1x, g1y, g1r);
            grad1.addColorStop(0.0, "rgba(" + ac.r + "," + ac.g + "," + ac.b + "," + (root.isLightTheme ? "0.10" : "0.14") + ")");
            grad1.addColorStop(0.5, "rgba(" + ac.r + "," + ac.g + "," + ac.b + "," + (root.isLightTheme ? "0.03" : "0.04") + ")");
            grad1.addColorStop(1.0, "rgba(" + ac.r + "," + ac.g + "," + ac.b + ",0)");
            ctx.fillStyle = grad1;
            ctx.fillRect(0, 0, width, height);

            // Secondary soft indigo night-study ambient glow (bottom-right)
            var sc = Theme.hexToRgb(root.ambientSecondaryHex);
            var g2x = width * 0.86;
            var g2y = height * 0.78;
            var g2r = Math.max(280, Math.min(width, height) * 0.55);
            var grad2 = ctx.createRadialGradient(g2x, g2y, 8, g2x, g2y, g2r);
            grad2.addColorStop(0.0, "rgba(" + sc.r + "," + sc.g + "," + sc.b + "," + (root.isLightTheme ? "0.07" : "0.11") + ")");
            grad2.addColorStop(0.55, "rgba(" + sc.r + "," + sc.g + "," + sc.b + "," + (root.isLightTheme ? "0.02" : "0.03") + ")");
            grad2.addColorStop(1.0, "rgba(" + sc.r + "," + sc.g + "," + sc.b + ",0)");
            ctx.fillStyle = grad2;
            ctx.fillRect(0, 0, width, height);
        }
    }

    // ============================================================
    // ROOT VERTICAL LAYOUT: GLASS TOPBAR + FULL-BLEED WORKSPACE
    // ============================================================
    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // GLASS TOPBAR (height: 64 = 8 * 8)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 64
            color: root.glassSurface

            // Delicate inner top-edge highlight
            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                height: 1; color: root.glassHighlight
            }
            Rectangle {
                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                height: 1; color: root.glassBorder
            }

            // Left Wordmark
            Row {
                anchors.left: parent.left; anchors.leftMargin: root.sp3; anchors.verticalCenter: parent.verticalCenter
                spacing: root.sp1
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 8; height: 8; radius: 4
                    color: hud.palette.accent
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: isEn ? "Wrong Questions" : "Yanlış Sorular"
                    color: hud.palette.textPrimary
                    font.pixelSize: root.fsHeading
                    font.weight: Font.DemiBold
                }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: root.subTab = "questions"
                }
            }

            // Center Glass Segmented Pill Navigation (Sorular | Ders Notları)
            Rectangle {
                anchors.centerIn: parent
                height: 40
                width: navRow.implicitWidth + root.sp1
                radius: 12
                color: root.glassSurfaceDeep
                border.width: 1; border.color: root.glassBorder

                Row {
                    id: navRow
                    anchors.centerIn: parent
                    spacing: 4

                    Repeater {
                        model: [
                            { id: "questions", tr: "Sorular",      en: "Questions" },
                            { id: "notes",     tr: "Ders Notları", en: "Study Notes" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: root.subTab === modelData.id
                            height: 32
                            width: navLbl.implicitWidth + root.sp4
                            radius: 8
                            color: active ? root.glassSurfaceHover : "transparent"
                            border.width: active ? 1 : 0
                            border.color: active ? root.glassHighlight : "transparent"
                            Text {
                                id: navLbl; anchors.centerIn: parent
                                text: root.isEn ? modelData.en : modelData.tr
                                color: active ? hud.palette.textPrimary : hud.palette.textMuted
                                font.pixelSize: root.fsCaption
                                font.weight: Font.Medium
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: root.subTab = modelData.id
                            }
                        }
                    }
                }
            }

            // Right Action Cluster
            Row {
                anchors.right: parent.right; anchors.rightMargin: root.sp3; anchors.verticalCenter: parent.verticalCenter
                spacing: root.sp1

                Rectangle {
                    width: 40; height: 40; radius: 8
                    color: rfrMouse.containsMouse ? root.glassSurfaceHover : "transparent"
                    border.width: rfrMouse.containsMouse ? 1 : 0; border.color: root.glassBorder
                    Text { anchors.centerIn: parent; text: "↻"; color: hud.palette.textSecondary; font.pixelSize: root.fsBody; font.weight: Font.Medium }
                    MouseArea {
                        id: rfrMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: root.runBook(["book-load"], "")
                    }
                }

                Rectangle {
                    width: 40; height: 40; radius: 8
                    color: root.subTab === "manage"
                        ? Theme.rgba(hud.palette.accent, 0.20)
                        : (setMouse.containsMouse ? root.glassSurfaceHover : "transparent")
                    border.width: (root.subTab === "manage" || setMouse.containsMouse) ? 1 : 0
                    border.color: root.subTab === "manage" ? hud.palette.accent : root.glassBorder
                    Text {
                        anchors.centerIn: parent; text: "⚙"
                        color: root.subTab === "manage" ? hud.palette.accent : hud.palette.textSecondary
                        font.pixelSize: root.fsBody
                    }
                    MouseArea {
                        id: setMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: root.subTab = (root.subTab === "manage" ? "questions" : "manage")
                    }
                }

                Rectangle { width: 1; height: 24; anchors.verticalCenter: parent.verticalCenter; color: root.glassBorder }

                Rectangle {
                    height: 40; width: topPdfLbl.implicitWidth + root.sp4; radius: 8
                    color: root.glassSurfaceHover
                    border.width: 1; border.color: root.glassBorder
                    Rectangle {
                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.leftMargin: 6; anchors.rightMargin: 6
                        height: 1; color: root.glassHighlight
                    }
                    Text {
                        id: topPdfLbl; anchors.centerIn: parent
                        text: isEn ? "⤓ Create PDF" : "⤓ PDF Oluştur"
                        color: hud.palette.textPrimary
                        font.pixelSize: root.fsCaption; font.weight: Font.Medium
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

        // Subtle glass status banner (when busy or feedback)
        Rectangle {
            visible: root.statusMsg.length > 0 || root.busy
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            color: root.statusIsError ? Qt.rgba(0.94, 0.27, 0.27, 0.16) : Theme.rgba(hud.palette.accent, 0.14)
            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: root.statusIsError ? "#EF4444" : Theme.rgba(hud.palette.accent, 0.35) }
            Text {
                anchors.left: parent.left; anchors.right: parent.right; anchors.leftMargin: root.sp3; anchors.rightMargin: root.sp3; anchors.verticalCenter: parent.verticalCenter
                text: root.statusMsg.length > 0 ? root.statusMsg : (isEn ? "Working..." : "İşleniyor...")
                color: root.statusIsError ? "#F87171" : hud.palette.accent
                font.pixelSize: root.fsCaption; font.weight: Font.Medium; elide: Text.ElideMiddle
            }
        }

        // ============================================================
        // FULL-BLEED MAIN WORKSPACE: GLASS SIDEBAR + FLUID CONTENT
        // ============================================================
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // PERSISTENT GLASS ACCORDION SIDEBAR (width: 264 = 33 * 8)
            Rectangle {
                visible: root.subTab !== "manage"
                Layout.fillHeight: true
                Layout.preferredWidth: 264
                Layout.minimumWidth: 224
                color: root.glassSurfaceDeep

                Rectangle {
                    anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right
                    width: 1; color: root.glassBorder
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: root.sp2
                    spacing: root.sp2

                    // Sidebar Header
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: root.sp1
                        Text {
                            text: root.subTab === "questions"
                                ? (isEn ? "Subjects & Topics" : "Dersler ve Konular")
                                : (isEn ? "Notebook" : "Not Defteri")
                            color: hud.palette.textMuted
                            font.pixelSize: root.fsCaption; font.weight: Font.Medium
                            Layout.fillWidth: true
                        }
                        Rectangle {
                            height: 24; width: sideCntTxt.implicitWidth + root.sp2; radius: 12
                            color: root.glassSurface; border.width: 1; border.color: root.glassBorder
                            Text {
                                id: sideCntTxt; anchors.centerIn: parent
                                text: root.subTab === "questions"
                                    ? String(root.questions.length)
                                    : (root.nonEmptyNotesCount + (isEn ? " notes" : " not"))
                                color: hud.palette.textSecondary
                                font.pixelSize: root.fsCaption; font.weight: Font.Medium; font.family: "monospace"
                            }
                        }
                    }

                    // Glass Search Input (height: 40)
                    Rectangle {
                        Layout.fillWidth: true
                        height: 40; radius: 8
                        color: root.glassSurface
                        border.width: 1; border.color: sideSearchInput.activeFocus ? hud.palette.accent : root.glassBorder

                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: root.sp2; anchors.rightMargin: root.sp1; spacing: root.sp1
                            Text { text: "⌕"; color: hud.palette.textMuted; font.pixelSize: root.fsBody }
                            QQC2.TextField {
                                id: sideSearchInput
                                Layout.fillWidth: true; height: 32
                                placeholderText: isEn ? "Search subject..." : "Ders veya konu ara..."
                                placeholderTextColor: hud.palette.textMuted
                                color: hud.palette.textPrimary; font.pixelSize: root.fsCaption
                                background: Item {}
                                onTextChanged: root.sidebarSearch = text
                            }
                            Text {
                                visible: root.sidebarSearch.length > 0
                                text: "×"; color: hud.palette.textMuted; font.pixelSize: root.fsBody
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sideSearchInput.text = "" }
                            }
                        }
                    }

                    // "Tüm Sorular" Row (height: 40)
                    Rectangle {
                        id: allBtnRect
                        visible: root.subTab === "questions"
                        Layout.fillWidth: true
                        height: 40; radius: 8
                        readonly property bool selAll: !root.filterSubjectId && !root.filterTopicId
                        color: selAll ? Theme.rgba(hud.palette.accent, 0.16) : (allMouse.containsMouse ? root.glassSurfaceHover : "transparent")
                        border.width: selAll ? 1 : 0; border.color: Theme.rgba(hud.palette.accent, 0.38)

                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: root.sp2; anchors.rightMargin: root.sp2; spacing: root.sp1
                            Text { text: "☷"; color: allBtnRect.selAll ? hud.palette.accent : hud.palette.textMuted; font.pixelSize: root.fsCaption }
                            Text {
                                text: isEn ? "All Questions" : "Tüm Sorular"
                                color: allBtnRect.selAll ? hud.palette.accent : hud.palette.textPrimary
                                font.pixelSize: root.fsCaption; font.weight: Font.Medium
                                Layout.fillWidth: true
                            }
                            Text {
                                text: String(root.questions.length)
                                color: allBtnRect.selAll ? hud.palette.accent : hud.palette.textMuted
                                font.pixelSize: root.fsCaption; font.weight: Font.Medium; font.family: "monospace"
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
                        spacing: 4
                        model: root.sidebarRows
                        delegate: Item {
                            required property var modelData
                            width: ListView.view.width
                            height: modelData.kind === "subject" ? 40 : 32

                            // SUBJECT ROW with subtle ambient active glow
                            Rectangle {
                                id: subjectRowRect
                                visible: modelData.kind === "subject"
                                anchors.fill: parent; radius: 8
                                readonly property var sub: modelData.subject
                                readonly property bool isSel: sub ? (root.subTab === "questions" && root.filterSubjectId === String(sub.id) && !root.filterTopicId) : false
                                readonly property int cnt: sub ? (root.subTab === "questions" ? root.countQuestionsForSubject(sub.id) : root.countNotesForSubject(sub.id)) : 0

                                color: subjectRowRect.isSel
                                    ? Theme.rgba(hud.palette.accent, 0.16)
                                    : (sRowMouse.containsMouse ? root.glassSurfaceHover : "transparent")
                                border.width: subjectRowRect.isSel ? 1 : 0
                                border.color: Theme.rgba(hud.palette.accent, 0.36)

                                // Delicate active top-edge highlight
                                Rectangle {
                                    visible: subjectRowRect.isSel
                                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.leftMargin: 8; anchors.rightMargin: 8
                                    height: 1; color: root.glassHighlight
                                }

                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: root.sp1; anchors.rightMargin: root.sp1; spacing: root.sp1
                                    Text {
                                        text: modelData.open ? "⌄" : "›"
                                        color: hud.palette.textMuted; font.pixelSize: root.fsCaption; font.weight: Font.Medium
                                        Layout.preferredWidth: 16; horizontalAlignment: Text.AlignHCenter
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: if (subjectRowRect.sub) root.toggleSubjectExpand(subjectRowRect.sub.id)
                                        }
                                    }
                                    Rectangle {
                                        width: 8; height: 8; radius: 4
                                        color: (subjectRowRect.sub && subjectRowRect.sub.color) ? subjectRowRect.sub.color : hud.palette.accent
                                    }
                                    Text {
                                        text: subjectRowRect.sub ? String(subjectRowRect.sub.name || "") : ""
                                        color: subjectRowRect.isSel ? hud.palette.accent : hud.palette.textPrimary
                                        font.pixelSize: root.fsCaption; font.weight: Font.Medium
                                        Layout.fillWidth: true; elide: Text.ElideRight
                                    }
                                    Text {
                                        visible: subjectRowRect.cnt > 0
                                        text: String(subjectRowRect.cnt)
                                        color: subjectRowRect.isSel ? hud.palette.accent : hud.palette.textMuted
                                        font.pixelSize: root.fsCaption; font.weight: Font.Medium; font.family: "monospace"
                                    }
                                    Text {
                                        visible: root.subTab === "questions" && sRowMouse.containsMouse
                                        text: "×"; color: "#F87171"; font.pixelSize: root.fsCaption; font.weight: Font.Medium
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
                                    anchors.left: parent.left; anchors.leftMargin: 16
                                    anchors.top: parent.top; anchors.bottom: parent.bottom
                                    width: 1; color: root.glassBorder
                                }

                                Rectangle {
                                    anchors.left: parent.left; anchors.leftMargin: 24; anchors.right: parent.right
                                    anchors.top: parent.top; anchors.bottom: parent.bottom
                                    radius: 8
                                    color: topicRowItem.isSel
                                        ? Theme.rgba(hud.palette.accent, 0.20)
                                        : (tRowMouse.containsMouse ? root.glassSurfaceHover : "transparent")
                                    border.width: topicRowItem.isSel ? 1 : 0
                                    border.color: Theme.rgba(hud.palette.accent, 0.36)

                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: root.sp1; anchors.rightMargin: root.sp1; spacing: root.sp1
                                        Text {
                                            text: topicRowItem.topicItem ? String(topicRowItem.topicItem.name || "") : ""
                                            color: topicRowItem.isSel ? hud.palette.accent : hud.palette.textSecondary
                                            font.pixelSize: root.fsCaption; font.weight: Font.Medium
                                            Layout.fillWidth: true; elide: Text.ElideRight
                                        }
                                        Text {
                                            visible: root.subTab === "questions" && topicRowItem.tqCnt > 0
                                            text: String(topicRowItem.tqCnt)
                                            color: topicRowItem.isSel ? hud.palette.accent : hud.palette.textMuted
                                            font.pixelSize: root.fsCaption; font.weight: Font.Medium; font.family: "monospace"
                                        }
                                        Text {
                                            visible: root.subTab === "questions" && tRowMouse.containsMouse
                                            text: "×"; color: "#F87171"; font.pixelSize: root.fsCaption; font.weight: Font.Medium
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: if (topicRowItem.topicItem) root.runBook(["book-delete-topic", String(topicRowItem.topicItem.id)], "")
                                            }
                                        }
                                        Rectangle {
                                            visible: root.subTab === "notes" && topicRowItem.hasN
                                            width: 8; height: 8; radius: 4
                                            color: hud.palette.accent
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

                    // Bottom "Yeni ders ekle..." (height: 40)
                    RowLayout {
                        visible: root.subTab === "questions"
                        Layout.fillWidth: true
                        spacing: root.sp1
                        QQC2.TextField {
                            id: sideNewSubField
                            Layout.fillWidth: true; height: 40
                            placeholderText: isEn ? "Add subject..." : "Yeni ders ekle..."
                            placeholderTextColor: hud.palette.textMuted
                            color: hud.palette.textPrimary; font.pixelSize: root.fsCaption
                            background: Rectangle {
                                radius: 8; color: root.glassSurface
                                border.width: 1; border.color: sideNewSubField.activeFocus ? hud.palette.accent : root.glassBorder
                            }
                            onAccepted: {
                                if (text.trim().length > 0) {
                                    root.runBook(["book-add-subject", text.trim(), root.newSubjectColor], "");
                                    text = "";
                                }
                            }
                        }
                        Rectangle {
                            width: 40; height: 40; radius: 8; color: hud.palette.accent
                            opacity: sideNewSubField.text.trim().length > 0 ? 1.0 : 0.45
                            Text { anchors.centerIn: parent; text: "+"; color: hud.palette.onAccent; font.pixelSize: root.fsHeading; font.weight: Font.DemiBold }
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
            // RIGHT WORKSPACE 1: SORULAR (FULL-BLEED HERO + GLASS CARDS)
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
                    implicitHeight: qCol.implicitHeight + root.sp4 * 2

                    ColumnLayout {
                        id: qCol
                        anchors.left: parent.left; anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.leftMargin: parent.width > 640 ? root.sp4 : root.sp2
                        anchors.rightMargin: parent.width > 640 ? root.sp4 : root.sp2
                        anchors.topMargin: root.sp3
                        spacing: root.sp3

                        // 1. HERO VISUAL HIERARCHY CARD (Display Unresolved Stat + Primary "+ Yeni Yanlış Soru Ekle")
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: heroInner.implicitHeight + root.sp4 * 2

                            // Soft drop shadow
                            Rectangle {
                                anchors.fill: parent; anchors.topMargin: 8
                                radius: root.cardR; color: root.glassShadow
                            }

                            Rectangle {
                                id: heroCard
                                anchors.fill: parent
                                radius: root.cardR
                                color: root.glassSurface
                                border.width: 1; border.color: root.glassBorder
                                clip: true

                                // Inner top-edge glass highlight
                                Rectangle {
                                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                    height: 1; color: root.glassHighlight
                                }

                                // Soft ambient glow behind main stat counter
                                Canvas {
                                    id: heroGlowCanvas
                                    anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                                    width: Math.min(parent.width * 0.55, 420)
                                    opacity: root.isLightTheme ? 0.55 : 0.90
                                    onWidthChanged: requestPaint()
                                    onHeightChanged: requestPaint()
                                    Component.onCompleted: requestPaint()
                                    onPaint: {
                                        var ctx = getContext("2d");
                                        if (!ctx || width <= 0 || height <= 0) return;
                                        ctx.clearRect(0, 0, width, height);
                                        var ac = Theme.hexToRgb(hud.palette.accent);
                                        var g = ctx.createRadialGradient(88, height * 0.5, 4, 88, height * 0.5, Math.max(140, width * 0.72));
                                        g.addColorStop(0.0, "rgba(" + ac.r + "," + ac.g + "," + ac.b + ",0.22)");
                                        g.addColorStop(0.6, "rgba(" + ac.r + "," + ac.g + "," + ac.b + ",0.05)");
                                        g.addColorStop(1.0, "rgba(" + ac.r + "," + ac.g + "," + ac.b + ",0)");
                                        ctx.fillStyle = g;
                                        ctx.fillRect(0, 0, width, height);
                                    }
                                }

                                RowLayout {
                                    id: heroInner
                                    anchors.left: parent.left; anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.leftMargin: root.sp4; anchors.rightMargin: root.sp4
                                    spacing: root.sp3

                                    // Left: Bold core metric + active breadcrumb + secondary stats
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: root.sp1

                                        Row {
                                            id: filterCrumbRow
                                            spacing: root.sp1
                                            readonly property var fSub: root.subjectById(root.filterSubjectId)
                                            readonly property var fTop: root.topicById(root.filterTopicId)
                                            Rectangle {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 8; height: 8; radius: 4
                                                color: filterCrumbRow.fSub && filterCrumbRow.fSub.color ? filterCrumbRow.fSub.color : hud.palette.accent
                                            }
                                            Text {
                                                text: filterCrumbRow.fTop
                                                    ? (String(filterCrumbRow.fSub ? filterCrumbRow.fSub.name + " / " : "") + String(filterCrumbRow.fTop.name))
                                                    : (filterCrumbRow.fSub ? String(filterCrumbRow.fSub.name) : (isEn ? "All Subjects" : "Tüm Dersler"))
                                                color: hud.palette.textMuted
                                                font.pixelSize: root.fsCaption; font.weight: Font.Medium
                                            }
                                        }

                                        RowLayout {
                                            spacing: root.sp2
                                            Text {
                                                text: String(root.unsolvedCount)
                                                color: hud.palette.textPrimary
                                                font.pixelSize: root.fsDisplay
                                                font.weight: Font.Bold
                                            }
                                            ColumnLayout {
                                                spacing: 4
                                                Text {
                                                    text: isEn ? "Unresolved Wrong Questions" : "Çözülecek Yanlış Soru"
                                                    color: hud.palette.textPrimary
                                                    font.pixelSize: root.fsHeading
                                                    font.weight: Font.DemiBold
                                                }
                                                Text {
                                                    text: (isEn ? "Today's Review: " : "Bugün Tekrar: ") + root.dueCount
                                                        + "  ·  " + (isEn ? "Starred: " : "Yıldızlı: ") + root.starredCount
                                                        + "  ·  " + (isEn ? "Solved: " : "Çözüldü: ") + root.solvedCount
                                                    color: hud.palette.textMuted
                                                    font.pixelSize: root.fsCaption
                                                    font.weight: Font.Medium
                                                }
                                            }
                                        }
                                    }

                                    // Right: Primary "+ Yeni Yanlış Soru Ekle" CTA + quick actions
                                    ColumnLayout {
                                        Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                                        spacing: root.sp1

                                        Rectangle {
                                            Layout.alignment: Qt.AlignRight
                                            height: 48
                                            width: addHeroLbl.implicitWidth + root.sp4
                                            radius: 12
                                            color: hud.palette.accent
                                            Rectangle {
                                                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.leftMargin: 8; anchors.rightMargin: 8
                                                height: 1; color: Qt.rgba(1, 1, 1, 0.35)
                                            }
                                            Text {
                                                id: addHeroLbl; anchors.centerIn: parent
                                                text: root.composerOpen
                                                    ? (isEn ? "− Close Add Panel" : "− Ekleme Panelini Kapat")
                                                    : (isEn ? "+ Add Wrong Question" : "+ Yeni Yanlış Soru Ekle")
                                                color: hud.palette.onAccent
                                                font.pixelSize: root.fsCaption
                                                font.weight: Font.Medium
                                            }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: root.composerOpen = !root.composerOpen
                                            }
                                        }

                                        Row {
                                            Layout.alignment: Qt.AlignRight
                                            spacing: root.sp1

                                            Rectangle {
                                                height: 32; width: hSpecLbl.implicitWidth + root.sp2; radius: 8
                                                color: hSpecMouse.containsMouse ? root.glassSurfaceHover : root.glassSurfaceDeep
                                                border.width: 1; border.color: root.glassBorder
                                                Text { id: hSpecLbl; anchors.centerIn: parent; text: isEn ? "Screen Capture" : "Ekran Yakala"; color: hud.palette.textSecondary; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                                MouseArea {
                                                    id: hSpecMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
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
                                                height: 32; width: hSliceLbl.implicitWidth + root.sp2; radius: 8
                                                color: hSliceMouse.containsMouse ? root.glassSurfaceHover : root.glassSurfaceDeep
                                                border.width: 1; border.color: root.glassBorder
                                                Text { id: hSliceLbl; anchors.centerIn: parent; text: isEn ? "Page Slicer" : "Sayfa Doğrama"; color: hud.palette.textSecondary; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                                MouseArea {
                                                    id: hSliceMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                    onClicked: slicerOverlay.openWithDefaults()
                                                }
                                            }

                                            Rectangle {
                                                height: 32; width: hDemoLbl.implicitWidth + root.sp2; radius: 8
                                                color: hDemoMouse.containsMouse ? root.glassSurfaceHover : root.glassSurfaceDeep
                                                border.width: 1; border.color: root.glassBorder
                                                Text { id: hDemoLbl; anchors.centerIn: parent; text: isEn ? "Samples" : "Örnekler"; color: hud.palette.textSecondary; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                                MouseArea {
                                                    id: hDemoMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.runBook(["book-load-demos"], isEn ? "Loading demos..." : "Örnekler yükleniyor...")
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // 2. COLLAPSIBLE GLASS UPLOAD COMPOSER (8pt spacing)
                        Item {
                            visible: root.composerOpen
                            Layout.fillWidth: true
                            Layout.preferredHeight: upCol.implicitHeight + root.sp4

                            Rectangle {
                                anchors.fill: parent; anchors.topMargin: 8
                                radius: root.cardR; color: root.glassShadow
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: root.cardR
                                color: root.glassSurface
                                border.width: 1; border.color: Theme.rgba(hud.palette.accent, 0.30)

                                Rectangle {
                                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.leftMargin: 8; anchors.rightMargin: 8
                                    height: 1; color: root.glassHighlight
                                }

                                ColumnLayout {
                                    id: upCol
                                    anchors.fill: parent; anchors.margins: root.sp2; spacing: root.sp2

                                    // 5-column metadata row
                                    GridLayout {
                                        Layout.fillWidth: true
                                        columns: width > 720 ? 5 : (width > 420 ? 2 : 1)
                                        columnSpacing: root.sp2; rowSpacing: root.sp2

                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: root.sp1
                                            Text { text: isEn ? "Subject" : "Ders"; color: hud.palette.textMuted; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                            QQC2.ComboBox {
                                                Layout.fillWidth: true; height: 40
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

                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: root.sp1
                                            Text { text: isEn ? "Topic" : "Konu"; color: hud.palette.textMuted; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                            QQC2.ComboBox {
                                                Layout.fillWidth: true; height: 40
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

                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: root.sp1
                                            Text { text: isEn ? "Test" : "Test"; color: hud.palette.textMuted; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: root.sp1
                                                QQC2.ComboBox {
                                                    Layout.fillWidth: true; height: 40
                                                    model: root.addTestsModel; textRole: "name"
                                                    currentIndex: {
                                                        for (var i = 0; i < root.addTestsModel.length; i++) if (String(root.addTestsModel[i].id) === root.addTestId) return i;
                                                        return 0;
                                                    }
                                                    onActivated: function(idx) { if (root.addTestsModel[idx]) root.addTestId = String(root.addTestsModel[idx].id); }
                                                }
                                                Rectangle {
                                                    width: 40; height: 40; radius: 8
                                                    color: root.quickTestOpen ? hud.palette.accent : root.glassSurfaceDeep
                                                    border.width: 1; border.color: root.glassBorder
                                                    Text { anchors.centerIn: parent; text: "+"; color: root.quickTestOpen ? hud.palette.onAccent : hud.palette.textPrimary; font.pixelSize: root.fsHeading; font.weight: Font.DemiBold }
                                                    MouseArea {
                                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                        onClicked: { root.quickTestOpen = !root.quickTestOpen; if (root.quickTestOpen) quickTestField.forceActiveFocus(); }
                                                    }
                                                }
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: root.sp1
                                            Text { text: isEn ? "Quick Add Topic" : "Hızlı Konu Ekle"; color: hud.palette.textMuted; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                            RowLayout {
                                                Layout.fillWidth: true; spacing: root.sp1
                                                QQC2.TextField {
                                                    id: quickTopicField
                                                    Layout.fillWidth: true; height: 40
                                                    placeholderText: isEn ? "Topic name..." : "Konu adı..."
                                                    placeholderTextColor: hud.palette.textMuted
                                                    color: hud.palette.textPrimary; font.pixelSize: root.fsCaption
                                                    background: Rectangle { radius: 8; color: root.glassSurfaceDeep; border.width: 1; border.color: quickTopicField.activeFocus ? hud.palette.accent : root.glassBorder }
                                                    onAccepted: {
                                                        if (root.addSubjectId && text.trim().length > 0) {
                                                            root.runBook(["book-add-topic", root.addSubjectId, text.trim()], "");
                                                            text = "";
                                                        }
                                                    }
                                                }
                                                Rectangle {
                                                    width: 40; height: 40; radius: 8
                                                    color: root.glassSurfaceDeep; border.width: 1; border.color: root.glassBorder
                                                    opacity: quickTopicField.text.trim().length > 0 ? 1.0 : 0.45
                                                    Text { anchors.centerIn: parent; text: "+"; color: hud.palette.textPrimary; font.pixelSize: root.fsHeading; font.weight: Font.DemiBold }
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

                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: root.sp1
                                            Text { text: isEn ? "Image Cleaning" : "Görsel Temizleme"; color: hud.palette.textMuted; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                            QQC2.ComboBox {
                                                Layout.fillWidth: true; height: 40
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

                                    // Inline Test Add bar
                                    RowLayout {
                                        visible: root.quickTestOpen
                                        Layout.fillWidth: true
                                        spacing: root.sp1
                                        QQC2.TextField {
                                            id: quickTestField
                                            Layout.fillWidth: true; height: 40
                                            placeholderText: isEn ? "New test / exam name (e.g. Test 1)..." : "Yeni test / deneme adı (Örn: Test 1)..."
                                            placeholderTextColor: hud.palette.textMuted
                                            color: hud.palette.textPrimary; font.pixelSize: root.fsCaption
                                            background: Rectangle { radius: 8; color: root.glassSurfaceDeep; border.width: 1; border.color: hud.palette.accent }
                                            onAccepted: {
                                                if (root.addTopicId && text.trim().length > 0) {
                                                    root.runBook(["book-add-test", root.addTopicId, text.trim()], "");
                                                    text = ""; root.quickTestOpen = false;
                                                }
                                            }
                                        }
                                        Rectangle {
                                            height: 40; width: qtSaveLbl.implicitWidth + root.sp3; radius: 8; color: hud.palette.accent
                                            Text { id: qtSaveLbl; anchors.centerIn: parent; text: isEn ? "Add Test" : "Test Ekle"; color: hud.palette.onAccent; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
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
                                        spacing: root.sp2

                                        Rectangle {
                                            id: dropCard
                                            Layout.fillWidth: true
                                            height: 72
                                            radius: 12
                                            color: dropArea.containsDrag ? Theme.rgba(hud.palette.accent, 0.16) : root.glassSurfaceDeep
                                            border.width: 1
                                            border.color: dropArea.containsDrag ? hud.palette.accent : root.glassBorder

                                            RowLayout {
                                                anchors.centerIn: parent
                                                width: Math.min(parent.width - root.sp4, 460)
                                                spacing: root.sp2
                                                Rectangle {
                                                    width: 40; height: 40; radius: 8
                                                    color: root.glassSurface; border.width: 1; border.color: root.glassBorder
                                                    Text { anchors.centerIn: parent; text: "☁"; color: hud.palette.accent; font.pixelSize: root.fsBody }
                                                }
                                                ColumnLayout {
                                                    Layout.fillWidth: true; spacing: 4
                                                    Text {
                                                        text: isEn ? "Add or drag question photo" : "Soru fotoğrafı ekle veya sürükle"
                                                        color: hud.palette.textPrimary; font.pixelSize: root.fsBody; elide: Text.ElideRight; Layout.fillWidth: true
                                                    }
                                                    Text {
                                                        text: isEn ? "Single or multiple images; auto-cleaned." : "Tekli ya da çoklu görsel seçebilirsin; otomatik beyazlatılır."
                                                        color: hud.palette.textMuted; font.pixelSize: root.fsCaption; font.weight: Font.Medium; elide: Text.ElideRight; Layout.fillWidth: true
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

                                        Rectangle {
                                            Layout.preferredWidth: 184
                                            height: 72
                                            radius: 12
                                            color: specCardMouse.containsMouse ? Theme.rgba(hud.palette.accent, 0.14) : root.glassSurfaceDeep
                                            border.width: 1; border.color: specCardMouse.containsMouse ? hud.palette.accent : root.glassBorder

                                            RowLayout {
                                                anchors.fill: parent; anchors.margins: root.sp2; spacing: root.sp1
                                                Rectangle {
                                                    width: 40; height: 40; radius: 8
                                                    color: Theme.rgba(hud.palette.accent, 0.18)
                                                    Text { anchors.centerIn: parent; text: "⊡"; color: hud.palette.accent; font.pixelSize: root.fsHeading }
                                                }
                                                ColumnLayout {
                                                    Layout.fillWidth: true; spacing: 2
                                                    Text { text: isEn ? "Spectacle" : "Ekran Yakala"; color: hud.palette.textPrimary; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                                    Text { text: isEn ? "Region capture" : "Alandan kes"; color: hud.palette.textMuted; font.pixelSize: root.fsCaption; elide: Text.ElideRight; Layout.fillWidth: true }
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

                                        Rectangle {
                                            Layout.preferredWidth: 192
                                            height: 72
                                            radius: 12
                                            color: slcCardMouse.containsMouse ? Theme.rgba("#6366F1", 0.16) : root.glassSurfaceDeep
                                            border.width: 1; border.color: slcCardMouse.containsMouse ? "#6366F1" : root.glassBorder

                                            RowLayout {
                                                anchors.fill: parent; anchors.margins: root.sp2; spacing: root.sp1
                                                Rectangle {
                                                    width: 40; height: 40; radius: 8
                                                    color: Theme.rgba("#6366F1", 0.20)
                                                    Text { anchors.centerIn: parent; text: "✂"; color: "#A5B4FC"; font.pixelSize: root.fsBody }
                                                }
                                                ColumnLayout {
                                                    Layout.fillWidth: true; spacing: 2
                                                    Text { text: isEn ? "Page Slicer" : "Sayfa Doğrama"; color: hud.palette.textPrimary; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                                    Text { text: isEn ? "Multi-cut page" : "Çoklu soru kes"; color: hud.palette.textMuted; font.pixelSize: root.fsCaption; elide: Text.ElideRight; Layout.fillWidth: true }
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
                        }

                        // 3. GLASS FILTER PILL BAR + REASON DROPDOWN
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: root.sp2

                            Rectangle {
                                height: 40
                                width: fltSegRow.implicitWidth + root.sp1
                                radius: 12
                                color: root.glassSurface
                                border.width: 1; border.color: root.glassBorder

                                Row {
                                    id: fltSegRow
                                    anchors.centerIn: parent
                                    spacing: 4

                                    Repeater {
                                        model: [
                                            { id: "all",      tr: "Tümü",                               en: "All" },
                                            { id: "due",      tr: "Bugün Tekrar (" + root.dueCount + ")", en: "Due (" + root.dueCount + ")" },
                                            { id: "starred",  tr: "Yıldızlılar",                        en: "Starred" },
                                            { id: "unsolved", tr: "Çözülecekler",                       en: "Unsolved" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool active: root.filterMode === modelData.id
                                            height: 32
                                            width: fsLbl.implicitWidth + root.sp3
                                            radius: 8
                                            color: active ? root.glassSurfaceHover : "transparent"
                                            border.width: active ? 1 : 0
                                            border.color: active ? root.glassHighlight : "transparent"
                                            Text {
                                                id: fsLbl; anchors.centerIn: parent
                                                text: root.isEn ? modelData.en : modelData.tr
                                                color: active ? hud.palette.textPrimary : hud.palette.textMuted
                                                font.pixelSize: root.fsCaption; font.weight: Font.Medium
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
                                width: 208; height: 40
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

                        // Empty State Glass Card
                        Item {
                            visible: root.questionGroups.length === 0
                            Layout.fillWidth: true
                            Layout.preferredHeight: 256

                            Rectangle {
                                anchors.fill: parent; anchors.topMargin: 8
                                radius: root.cardR; color: root.glassShadow
                            }
                            Rectangle {
                                anchors.fill: parent; radius: root.cardR
                                color: root.glassSurface; border.width: 1; border.color: root.glassBorder
                                Rectangle {
                                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.leftMargin: 8; anchors.rightMargin: 8
                                    height: 1; color: root.glassHighlight
                                }

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    width: Math.min(parent.width - root.sp4 * 2, 520)
                                    spacing: root.sp2
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: root.questions.length === 0
                                            ? (isEn ? "No questions added yet" : "Henüz yanlış soru eklenmedi")
                                            : (isEn ? "No questions match this filter" : "Bu filtreye uygun soru yok")
                                        color: hud.palette.textPrimary; font.pixelSize: root.fsHeading; font.weight: Font.DemiBold
                                    }
                                    Text {
                                        Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                                        lineHeight: 1.6
                                        text: isEn
                                            ? "Click '+ Add Wrong Question' above to upload photos, open Page Slicer for multi-question pages, or load sample questions."
                                            : "Yukarıdan '+ Yeni Yanlış Soru Ekle' düğmesiyle fotoğraf yükleyebilir, tek sayfadan birden fazla soru kesmek için Sayfa Doğrama açabilir ya da örnek sorularla deneyebilirsin."
                                        color: hud.palette.textMuted; font.pixelSize: root.fsBody
                                    }
                                    RowLayout {
                                        Layout.alignment: Qt.AlignHCenter; spacing: root.sp2
                                        Rectangle {
                                            height: 40; width: eSlLbl.implicitWidth + root.sp3; radius: 8; color: hud.palette.accent
                                            Text { id: eSlLbl; anchors.centerIn: parent; text: isEn ? "✂ Open Page Slicer" : "✂ Sayfa Doğrama Aç"; color: hud.palette.onAccent; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: slicerOverlay.openWithDefaults() }
                                        }
                                        Rectangle {
                                            height: 40; width: eDmLbl.implicitWidth + root.sp3; radius: 8
                                            color: root.glassSurfaceHover; border.width: 1; border.color: root.glassBorder
                                            Text { id: eDmLbl; anchors.centerIn: parent; text: isEn ? "Load Samples" : "Örnekleri Yükle"; color: hud.palette.textPrimary; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.runBook(["book-load-demos"], isEn ? "Loading demos..." : "Örnekler yükleniyor...") }
                                        }
                                    }
                                }
                            }
                        }

                        // Grouped Question Sections (Heading + Floating Layered Glass Card Grid)
                        Repeater {
                            model: root.questionGroups
                            delegate: ColumnLayout {
                                id: grpSec
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: root.sp2

                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: root.sp1
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: root.sp1
                                        Rectangle { width: 8; height: 8; radius: 4; color: grpSec.modelData.subjectColor }
                                        Text {
                                            text: grpSec.modelData.topicName
                                            color: hud.palette.textPrimary
                                            font.pixelSize: root.fsHeading; font.weight: Font.DemiBold
                                        }
                                        Rectangle {
                                            height: 24; width: grpSubTag.implicitWidth + root.sp2; radius: 12
                                            color: root.glassSurface; border.width: 1; border.color: root.glassBorder
                                            Text { id: grpSubTag; anchors.centerIn: parent; text: grpSec.modelData.subjectName; color: hud.palette.textSecondary; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: grpSec.modelData.items.length + (isEn ? " Q" : " soru")
                                            color: hud.palette.textMuted; font.pixelSize: root.fsCaption; font.weight: Font.Medium; font.family: "monospace"
                                        }
                                    }
                                    Rectangle { Layout.fillWidth: true; height: 1; color: root.glassBorder }
                                }

                                // Full-bleed responsive Glass Question Cards Grid (8pt gaps: 16px)
                                Grid {
                                    Layout.fillWidth: true
                                    columns: Math.max(1, Math.min(4, Math.floor((qCol.width + root.sp2) / 296)))
                                    spacing: root.sp2

                                    Repeater {
                                        model: grpSec.modelData.items
                                        delegate: Item {
                                            id: qCard
                                            required property var modelData
                                            required property int index
                                            readonly property var tstObj: root.testById(modelData.testId)
                                            readonly property bool isDue: !modelData.solved && Number(modelData.nextReviewAt || 0) <= Date.now()
                                            readonly property string dateStr: root.formatShortDate(modelData.createdAt || modelData.updatedAt)
                                            readonly property int colCount: Math.max(1, Math.min(4, Math.floor((qCol.width + root.sp2) / 296)))
                                            width: Math.floor((qCol.width - (colCount - 1) * root.sp2) / colCount)
                                            height: 360

                                            // Soft drop shadow layer
                                            Rectangle {
                                                anchors.fill: parent; anchors.topMargin: 8
                                                radius: root.cardR; color: root.glassShadow
                                            }

                                            // Floating frosted glass card
                                            Rectangle {
                                                anchors.fill: parent
                                                radius: root.cardR
                                                color: cardHover.containsMouse ? root.glassSurfaceHover : root.glassSurface
                                                border.width: 1
                                                border.color: cardHover.containsMouse ? Theme.rgba(hud.palette.accent, 0.55) : root.glassBorder
                                                opacity: modelData.solved && !cardHover.containsMouse ? 0.72 : 1.0
                                                clip: true

                                                // Inner top-edge highlight
                                                Rectangle {
                                                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.leftMargin: 8; anchors.rightMargin: 8
                                                    height: 1; color: root.glassHighlight; z: 2
                                                }

                                                MouseArea { id: cardHover; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }

                                                ColumnLayout {
                                                    anchors.fill: parent
                                                    spacing: 0

                                                    // Crisp WHITE paper image stage for effortless formula/ink scanning
                                                    Rectangle {
                                                        Layout.fillWidth: true
                                                        Layout.preferredHeight: 184
                                                        color: "#FFFFFF"
                                                        clip: true

                                                        Image {
                                                            anchors.fill: parent; anchors.margins: root.sp1
                                                            source: String(modelData.imageUrl || "")
                                                            fillMode: Image.PreserveAspectFit
                                                            asynchronous: true; cache: false
                                                        }
                                                        Rectangle {
                                                            visible: imgStageMouse.containsMouse
                                                            anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: root.sp1
                                                            width: 32; height: 32; radius: 8; color: Qt.rgba(0.06, 0.06, 0.08, 0.82)
                                                            Text { anchors.centerIn: parent; text: "⤢"; color: "#FFFFFF"; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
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

                                                    // Generous 16px-padded metadata & readable note section
                                                    ColumnLayout {
                                                        Layout.fillWidth: true; Layout.fillHeight: true
                                                        Layout.margins: root.sp2
                                                        spacing: root.sp1

                                                        RowLayout {
                                                            Layout.fillWidth: true; spacing: root.sp1
                                                            Text {
                                                                text: "#" + (qCard.index + 1)
                                                                    + (modelData.answer ? (" · " + modelData.answer) : "")
                                                                    + (qCard.tstObj ? (" · " + qCard.tstObj.name) : "")
                                                                color: hud.palette.textPrimary
                                                                font.pixelSize: root.fsBody; font.weight: Font.Normal
                                                                Layout.fillWidth: true; elide: Text.ElideRight
                                                            }
                                                            Rectangle {
                                                                visible: modelData.solved || qCard.isDue
                                                                height: 24; width: stBadgeTxt.implicitWidth + root.sp2; radius: 12
                                                                color: modelData.solved ? Qt.rgba(0.06, 0.72, 0.50, 0.16) : Qt.rgba(0.96, 0.62, 0.04, 0.16)
                                                                border.width: 1
                                                                border.color: modelData.solved ? Qt.rgba(0.06, 0.72, 0.50, 0.38) : Qt.rgba(0.96, 0.62, 0.04, 0.38)
                                                                Text {
                                                                    id: stBadgeTxt; anchors.centerIn: parent
                                                                    text: modelData.solved ? (isEn ? "Solved" : "Çözüldü") : (isEn ? "Due" : "Tekrar")
                                                                    color: modelData.solved ? "#34D399" : "#FBBF24"
                                                                    font.pixelSize: root.fsCaption; font.weight: Font.Medium
                                                                }
                                                            }
                                                        }

                                                        RowLayout {
                                                            Layout.fillWidth: true; spacing: root.sp1
                                                            Text {
                                                                visible: String(modelData.reason || "").length > 0
                                                                text: String(modelData.reason || "")
                                                                color: hud.palette.textMuted; font.pixelSize: root.fsCaption; font.weight: Font.Medium
                                                                Layout.fillWidth: true; elide: Text.ElideRight
                                                            }
                                                            Text {
                                                                visible: qCard.dateStr.length > 0
                                                                text: qCard.dateStr
                                                                color: hud.palette.textMuted; font.pixelSize: root.fsCaption; font.weight: Font.Medium
                                                                font.family: "monospace"
                                                            }
                                                        }

                                                        Text {
                                                            visible: String(modelData.note || "").length > 0
                                                            Layout.fillWidth: true
                                                            text: String(modelData.note || "")
                                                            color: hud.palette.textSecondary
                                                            font.pixelSize: root.fsBody
                                                            lineHeight: 1.4
                                                            wrapMode: Text.WordWrap
                                                            maximumLineCount: 2
                                                            elide: Text.ElideRight
                                                        }

                                                        Item { Layout.fillHeight: true }

                                                        Rectangle { Layout.fillWidth: true; height: 1; color: root.glassBorder }

                                                        RowLayout {
                                                            Layout.fillWidth: true; spacing: 4
                                                            Rectangle {
                                                                height: 32; width: edCardLbl.implicitWidth + root.sp2; radius: 8
                                                                color: edCardMouse.containsMouse ? root.glassSurfaceHover : "transparent"
                                                                Text { id: edCardLbl; anchors.centerIn: parent; text: isEn ? "✎ Edit" : "✎ Düzenle"; color: hud.palette.textPrimary; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                                                MouseArea { id: edCardMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.selectedQuestionId = String(modelData.id) }
                                                            }
                                                            Rectangle {
                                                                width: 32; height: 32; radius: 8
                                                                color: rotCardMouse.containsMouse ? root.glassSurfaceHover : "transparent"
                                                                Text { anchors.centerIn: parent; text: "↻"; color: hud.palette.textMuted; font.pixelSize: root.fsBody }
                                                                MouseArea { id: rotCardMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.startQuickRotate(modelData) }
                                                            }
                                                            Rectangle {
                                                                width: 32; height: 32; radius: 8
                                                                color: modelData.starred ? Qt.rgba(0.98, 0.75, 0.14, 0.18) : "transparent"
                                                                Text { anchors.centerIn: parent; text: "★"; color: modelData.starred ? "#FBBF24" : hud.palette.textMuted; font.pixelSize: root.fsBody }
                                                                MouseArea {
                                                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                                    onClicked: root.runBook(["book-update-question", JSON.stringify({ id: String(modelData.id), starred: !modelData.starred })], "")
                                                                }
                                                            }
                                                            Rectangle {
                                                                visible: !modelData.solved
                                                                width: 32; height: 32; radius: 8
                                                                color: bellMouse.containsMouse ? root.glassSurfaceHover : "transparent"
                                                                Text { anchors.centerIn: parent; text: "🔔"; color: hud.palette.textMuted; font.pixelSize: root.fsCaption }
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
                                                                width: 32; height: 32; radius: 8
                                                                color: modelData.solved ? Qt.rgba(0.13, 0.77, 0.37, 0.18) : "transparent"
                                                                Text { anchors.centerIn: parent; text: modelData.solved ? "↶" : "✓"; color: modelData.solved ? "#34D399" : hud.palette.textMuted; font.pixelSize: root.fsBody; font.weight: Font.Medium }
                                                                MouseArea {
                                                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                                    onClicked: root.runBook(["book-update-question", JSON.stringify({ id: String(modelData.id), solved: !modelData.solved })], "")
                                                                }
                                                            }
                                                            Rectangle {
                                                                width: 32; height: 32; radius: 8
                                                                color: delCardMouse.containsMouse ? Qt.rgba(0.95, 0.25, 0.25, 0.18) : "transparent"
                                                                Text { anchors.centerIn: parent; text: "🗑"; color: delCardMouse.containsMouse ? "#F87171" : hud.palette.textMuted; font.pixelSize: root.fsCaption }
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
            }

            // ============================================================
            // RIGHT WORKSPACE 2: DERS NOTLARI (FULL-BLEED GLASS NOTEBOOK)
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
                    implicitHeight: nCol.implicitHeight + root.sp4 * 2

                    ColumnLayout {
                        id: nCol
                        anchors.left: parent.left; anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.leftMargin: parent.width > 640 ? root.sp4 : root.sp2
                        anchors.rightMargin: parent.width > 640 ? root.sp4 : root.sp2
                        anchors.topMargin: root.sp3
                        spacing: root.sp3

                        // Header Glass Card
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: nHdrRow.implicitHeight + root.sp4

                            Rectangle { anchors.fill: parent; anchors.topMargin: 8; radius: root.cardR; color: root.glassShadow }
                            Rectangle {
                                anchors.fill: parent; radius: root.cardR
                                color: root.glassSurface; border.width: 1; border.color: root.glassBorder
                                Rectangle {
                                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.leftMargin: 8; anchors.rightMargin: 8
                                    height: 1; color: root.glassHighlight
                                }

                                RowLayout {
                                    id: nHdrRow
                                    anchors.fill: parent; anchors.margins: root.sp2; spacing: root.sp2

                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: root.sp1
                                        Row {
                                            spacing: root.sp1
                                            Rectangle {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 8; height: 8; radius: 4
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
                                                font.pixelSize: root.fsCaption; font.weight: Font.Medium
                                            }
                                        }
                                        Text {
                                            text: root.activeNoteTopicObj ? String(root.activeNoteTopicObj.name) : (isEn ? "Study Notes" : "Ders Notları")
                                            color: hud.palette.textPrimary
                                            font.pixelSize: root.fsHeading; font.weight: Font.DemiBold
                                            elide: Text.ElideRight; Layout.fillWidth: true
                                        }
                                    }

                                    Row {
                                        spacing: root.sp1
                                        Layout.alignment: Qt.AlignVCenter

                                        Rectangle {
                                            height: 40; width: pdfThemeRow.implicitWidth + root.sp1; radius: 12
                                            color: root.glassSurfaceDeep; border.width: 1; border.color: root.glassBorder
                                            Row {
                                                id: pdfThemeRow
                                                anchors.centerIn: parent; spacing: 4
                                                Repeater {
                                                    model: [
                                                        { id: "light", tr: "PDF Açık", en: "PDF Light" },
                                                        { id: "dark",  tr: "PDF Koyu", en: "PDF Dark" }
                                                    ]
                                                    delegate: Rectangle {
                                                        required property var modelData
                                                        readonly property bool act: root.notesPdfTheme === modelData.id
                                                        height: 32; width: ptLbl.implicitWidth + root.sp2; radius: 8
                                                        color: act ? hud.palette.accent : "transparent"
                                                        Text {
                                                            id: ptLbl; anchors.centerIn: parent
                                                            text: root.isEn ? modelData.en : modelData.tr
                                                            color: act ? hud.palette.onAccent : hud.palette.textMuted
                                                            font.pixelSize: root.fsCaption; font.weight: Font.Medium
                                                        }
                                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.notesPdfTheme = modelData.id }
                                                    }
                                                }
                                            }
                                        }

                                        Rectangle {
                                            height: 40; width: svBtnLbl.implicitWidth + root.sp3; radius: 8
                                            color: root.glassSurfaceHover; border.width: 1; border.color: root.glassBorder
                                            Text { id: svBtnLbl; anchors.centerIn: parent; text: isEn ? "Save" : "Kaydet"; color: hud.palette.textPrimary; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.saveNotePayload(false, true) }
                                        }

                                        Rectangle {
                                            height: 40; width: npdfBtnLbl.implicitWidth + root.sp3; radius: 8
                                            color: hud.palette.accent
                                            Text { id: npdfBtnLbl; anchors.centerIn: parent; text: isEn ? "⤓ Download Notes PDF" : "⤓ Notları PDF İndir"; color: hud.palette.onAccent; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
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
                            }
                        }

                        // Section 1: Frosted Glass Main Note Editor (lineHeight: 1.6, padding: 24)
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 288

                            Rectangle { anchors.fill: parent; anchors.topMargin: 8; radius: root.cardR; color: root.glassShadow }
                            Rectangle {
                                anchors.fill: parent; radius: root.cardR
                                color: root.glassSurface
                                border.width: 1
                                border.color: mainNoteEditor.activeFocus ? hud.palette.accent : root.glassBorder
                                Rectangle {
                                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.leftMargin: 8; anchors.rightMargin: 8
                                    height: 1; color: root.glassHighlight; z: 2
                                }

                                QQC2.ScrollView {
                                    id: mainNoteScroll
                                    anchors.fill: parent
                                    anchors.margins: 4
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
                                        font.pixelSize: root.fsBody
                                        wrapMode: TextEdit.Wrap
                                        selectByMouse: true
                                        padding: root.sp3
                                        background: Item {}
                                        onTextChanged: {
                                            if (!root.suppressNoteEditorSignal && activeFocus) {
                                                root.noteDirty = true;
                                                noteAutosaveTimer.restart();
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            text: isEn
                                ? "Changes are saved automatically to your local computer storage."
                                : "Değişiklikler otomatik olarak bilgisayar hafızasına kaydedilir."
                            color: hud.palette.textMuted
                            font.pixelSize: root.fsCaption; font.weight: Font.Medium
                        }

                        // Section 2: Glass Images & Screenshots Panel
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: nImgPanelCol.implicitHeight + root.sp4

                            Rectangle { anchors.fill: parent; anchors.topMargin: 8; radius: root.cardR; color: root.glassShadow }
                            Rectangle {
                                anchors.fill: parent; radius: root.cardR
                                color: root.glassSurface; border.width: 1; border.color: root.glassBorder
                                Rectangle {
                                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.leftMargin: 8; anchors.rightMargin: 8
                                    height: 1; color: root.glassHighlight
                                }

                                ColumnLayout {
                                    id: nImgPanelCol
                                    anchors.fill: parent; anchors.margins: root.sp2; spacing: root.sp2

                                    RowLayout {
                                        Layout.fillWidth: true; spacing: root.sp2
                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: 4
                                            Text {
                                                text: isEn ? "Images & Screenshots" : "Görsel ve Ekran Görüntüleri"
                                                color: hud.palette.textPrimary; font.pixelSize: root.fsHeading; font.weight: Font.DemiBold
                                            }
                                            Text {
                                                text: isEn
                                                    ? "Images align cleanly in 2 columns in PDF output without page splits."
                                                    : "Görseller PDF çıktısında doğal oranlarıyla, sayfa bölünmeden 2 sütunlu olarak hizalanır."
                                                color: hud.palette.textMuted; font.pixelSize: root.fsCaption; font.weight: Font.Medium; wrapMode: Text.WordWrap; Layout.fillWidth: true
                                            }
                                        }
                                        Rectangle {
                                            height: 40; width: nSpecLbl.implicitWidth + root.sp3; radius: 8
                                            color: root.glassSurfaceHover; border.width: 1; border.color: root.glassBorder
                                            Text { id: nSpecLbl; anchors.centerIn: parent; text: "⊡ Spectacle"; color: hud.palette.textPrimary; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: if (root.activeNoteTopicId) root.runBook(["book-add-note-image", root.activeNoteTopicId, "spectacle"], isEn ? "Capturing..." : "Spectacle ile seç...")
                                            }
                                        }
                                        Rectangle {
                                            height: 40; width: nAddImgLbl.implicitWidth + root.sp3; radius: 8
                                            color: root.glassSurfaceHover; border.width: 1; border.color: root.glassBorder
                                            Text { id: nAddImgLbl; anchors.centerIn: parent; text: isEn ? "+ Add Image" : "+ Görsel Ekle"; color: hud.palette.textPrimary; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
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
                                        columns: Math.max(2, Math.min(4, Math.floor((nImgPanelCol.width + root.sp2) / 232)))
                                        spacing: root.sp2

                                        Repeater {
                                            model: root.activeNoteImages
                                            delegate: Rectangle {
                                                required property var modelData
                                                required property int index
                                                readonly property int cols: Math.max(2, Math.min(4, Math.floor((nImgPanelCol.width + root.sp2) / 232)))
                                                width: Math.floor((nImgPanelCol.width - (cols - 1) * root.sp2) / cols)
                                                height: 168; radius: 12
                                                color: "#FFFFFF"
                                                border.width: 1; border.color: root.glassBorder
                                                clip: true

                                                ColumnLayout {
                                                    anchors.fill: parent; spacing: 0
                                                    Item {
                                                        Layout.fillWidth: true; Layout.fillHeight: true
                                                        Image {
                                                            anchors.fill: parent; anchors.margins: root.sp1
                                                            source: String(modelData.url || "")
                                                            fillMode: Image.PreserveAspectFit; asynchronous: true; cache: false
                                                        }
                                                        MouseArea {
                                                            id: niMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                            onClicked: root.previewImageUrl = String(modelData.url || "")
                                                        }
                                                        Rectangle {
                                                            anchors.top: parent.top; anchors.right: parent.right; anchors.margins: root.sp1
                                                            width: 24; height: 24; radius: 8; color: Qt.rgba(0, 0, 0, 0.78)
                                                            Text { anchors.centerIn: parent; text: "×"; color: "#FFFFFF"; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                                            MouseArea {
                                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                                onClicked: root.runBook(["book-delete-note-image", root.activeNoteTopicId, String(modelData.file || "")], "")
                                                            }
                                                        }
                                                    }
                                                    Rectangle {
                                                        Layout.fillWidth: true; height: 24; color: root.glassSurfaceDeep
                                                        Text {
                                                            anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: root.sp1
                                                            text: "#" + (index + 1)
                                                            color: hud.palette.textSecondary; font.pixelSize: root.fsCaption; font.weight: Font.Medium; font.family: "monospace"
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Section 3: Glass Sub-heading Folders Panel
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: nFldPanelCol.implicitHeight + root.sp4

                            Rectangle { anchors.fill: parent; anchors.topMargin: 8; radius: root.cardR; color: root.glassShadow }
                            Rectangle {
                                anchors.fill: parent; radius: root.cardR
                                color: root.glassSurface; border.width: 1; border.color: root.glassBorder
                                Rectangle {
                                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.leftMargin: 8; anchors.rightMargin: 8
                                    height: 1; color: root.glassHighlight
                                }

                                ColumnLayout {
                                    id: nFldPanelCol
                                    anchors.fill: parent; anchors.margins: root.sp2; spacing: root.sp2

                                    RowLayout {
                                        Layout.fillWidth: true; spacing: root.sp2
                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: 4
                                            Text {
                                                text: isEn ? "Sub-heading Folders" : "Alt Başlık Klasörleri"
                                                color: hud.palette.textPrimary; font.pixelSize: root.fsHeading; font.weight: Font.DemiBold
                                            }
                                            Text {
                                                text: isEn
                                                    ? "Create nested folders; store separate notes and images for each."
                                                    : "İç içe klasörler oluştur; her biri için ayrı not ve görsel sakla."
                                                color: hud.palette.textMuted; font.pixelSize: root.fsCaption; font.weight: Font.Medium; wrapMode: Text.WordWrap; Layout.fillWidth: true
                                            }
                                        }
                                        Rectangle {
                                            height: 40; width: nAddFldLbl.implicitWidth + root.sp3; radius: 8
                                            color: root.glassSurfaceHover; border.width: 1; border.color: root.glassBorder
                                            Text { id: nAddFldLbl; anchors.centerIn: parent; text: isEn ? "+ Add Root Folder" : "+ Ana Klasör Ekle"; color: hud.palette.textPrimary; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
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
                                        Layout.fillWidth: true; spacing: root.sp1
                                        QQC2.TextField {
                                            id: folderNameField
                                            Layout.fillWidth: true; height: 40
                                            placeholderText: root.folderPromptMode === "rename" ? (isEn ? "New folder name..." : "Yeni klasör adı...") : (isEn ? "Folder name..." : "Klasör adı...")
                                            placeholderTextColor: hud.palette.textMuted
                                            color: hud.palette.textPrimary; font.pixelSize: root.fsCaption
                                            background: Rectangle { radius: 8; color: root.glassSurfaceDeep; border.width: 1; border.color: hud.palette.accent }
                                            onAccepted: confirmFldBtn.submit()
                                        }
                                        Rectangle {
                                            id: confirmFldBtn
                                            height: 40; width: cfbLbl.implicitWidth + root.sp3; radius: 8; color: hud.palette.accent
                                            function submit() {
                                                var nm = folderNameField.text.trim();
                                                if (!nm || !root.activeNoteTopicId) { root.folderPromptMode = ""; return; }
                                                if (root.folderPromptMode === "addRoot") root.runBook(["book-add-folder", root.activeNoteTopicId, "", nm], "");
                                                else if (root.folderPromptMode === "addChild") root.runBook(["book-add-folder", root.activeNoteTopicId, root.folderPromptTargetId, nm], "");
                                                else if (root.folderPromptMode === "rename") root.runBook(["book-rename-folder", root.activeNoteTopicId, root.folderPromptTargetId, nm], "");
                                                root.folderPromptMode = "";
                                                folderNameField.text = "";
                                            }
                                            Text { id: cfbLbl; anchors.centerIn: parent; text: isEn ? "Save" : "Kaydet"; color: hud.palette.onAccent; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: confirmFldBtn.submit() }
                                        }
                                        Rectangle {
                                            height: 40; width: xfbLbl.implicitWidth + root.sp3; radius: 8; color: root.glassSurfaceDeep; border.width: 1; border.color: root.glassBorder
                                            Text { id: xfbLbl; anchors.centerIn: parent; text: isEn ? "Cancel" : "İptal"; color: hud.palette.textMuted; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.folderPromptMode = "" }
                                        }
                                    }

                                    Text {
                                        visible: root.activeFoldersFlat.length === 0
                                        Layout.fillWidth: true
                                        text: isEn
                                            ? "No folders yet. Use '+ Add Root Folder' to divide the topic into sub-headings."
                                            : "Henüz klasör eklenmedi. Konuyu alt başlıklara bölmek için '+ Ana Klasör Ekle' düğmesini kullan."
                                        color: hud.palette.textMuted; font.pixelSize: root.fsBody; lineHeight: 1.6; wrapMode: Text.WordWrap
                                    }

                                    ColumnLayout {
                                        visible: root.activeFoldersFlat.length > 0
                                        Layout.fillWidth: true; spacing: root.sp1

                                        Repeater {
                                            model: root.activeFoldersFlat
                                            delegate: Rectangle {
                                                id: fldRow
                                                required property var modelData
                                                readonly property var fld: modelData.folder
                                                readonly property int depth: modelData.depth
                                                readonly property bool sel: root.activeFolderId === String(fld.id)

                                                Layout.fillWidth: true
                                                Layout.leftMargin: Math.min(depth, 5) * root.sp3
                                                height: 40; radius: 8
                                                color: fldRow.sel ? Theme.rgba(hud.palette.accent, 0.18) : (fldHover.containsMouse ? root.glassSurfaceHover : root.glassSurfaceDeep)
                                                border.width: 1; border.color: fldRow.sel ? hud.palette.accent : root.glassBorder

                                                RowLayout {
                                                    anchors.fill: parent; anchors.leftMargin: root.sp2; anchors.rightMargin: root.sp1; spacing: root.sp1
                                                    Text { text: "▸"; color: fldRow.sel ? hud.palette.accent : hud.palette.textMuted; font.pixelSize: root.fsCaption }
                                                    Text {
                                                        text: String(fldRow.fld.name || "")
                                                        color: fldRow.sel ? hud.palette.accent : hud.palette.textPrimary
                                                        font.pixelSize: root.fsCaption; font.weight: Font.Medium
                                                        Layout.fillWidth: true; elide: Text.ElideRight
                                                    }
                                                    Text {
                                                        visible: String(fldRow.fld.content || "").trim().length > 0 || (fldRow.fld.images && fldRow.fld.images.length > 0)
                                                        text: isEn ? "Filled" : "Dolu"; color: "#34D399"; font.pixelSize: root.fsCaption; font.weight: Font.Medium
                                                    }
                                                    Text {
                                                        text: "+"; color: hud.palette.textSecondary; font.pixelSize: root.fsBody; font.weight: Font.Medium
                                                        MouseArea {
                                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                            onClicked: {
                                                                root.folderPromptMode = "addChild";
                                                                root.folderPromptTargetId = String(fldRow.fld.id);
                                                                folderNameField.text = "";
                                                                folderNameField.forceActiveFocus();
                                                            }
                                                        }
                                                    }
                                                    Text {
                                                        text: "✎"; color: hud.palette.textMuted; font.pixelSize: root.fsCaption
                                                        MouseArea {
                                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                            onClicked: {
                                                                root.folderPromptMode = "rename";
                                                                root.folderPromptTargetId = String(fldRow.fld.id);
                                                                folderNameField.text = String(fldRow.fld.name || "");
                                                                folderNameField.forceActiveFocus();
                                                            }
                                                        }
                                                    }
                                                    Text {
                                                        text: "×"; color: "#F87171"; font.pixelSize: root.fsBody; font.weight: Font.Medium
                                                        MouseArea {
                                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                            onClicked: {
                                                                if (root.activeFolderId === String(fldRow.fld.id)) root.activeFolderId = "";
                                                                root.runBook(["book-delete-folder", root.activeNoteTopicId, String(fldRow.fld.id)], "");
                                                            }
                                                        }
                                                    }
                                                }
                                                MouseArea {
                                                    id: fldHover; anchors.fill: parent; z: -1; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.selectNoteTarget(root.activeNoteTopicId, String(fldRow.fld.id))
                                                }
                                            }
                                        }
                                    }

                                    // Selected Subfolder Editor
                                    ColumnLayout {
                                        visible: root.activeFolderObj !== null
                                        Layout.fillWidth: true
                                        spacing: root.sp2

                                        Rectangle { Layout.fillWidth: true; height: 1; color: root.glassBorder }

                                        RowLayout {
                                            Layout.fillWidth: true; spacing: root.sp1
                                            Text {
                                                text: root.activeFolderObj ? String(root.activeFolderObj.name) : ""
                                                color: hud.palette.textPrimary; font.pixelSize: root.fsHeading; font.weight: Font.DemiBold
                                                Layout.fillWidth: true
                                            }
                                            Rectangle {
                                                height: 32; width: fSpecLbl.implicitWidth + root.sp2; radius: 8
                                                color: root.glassSurfaceHover; border.width: 1; border.color: root.glassBorder
                                                Text { id: fSpecLbl; anchors.centerIn: parent; text: "⊡ Spectacle"; color: hud.palette.textPrimary; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                                MouseArea {
                                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: if (root.activeNoteTopicId && root.activeFolderId) root.runBook(["book-add-folder-image", root.activeNoteTopicId, root.activeFolderId, "spectacle"], "")
                                                }
                                            }
                                            Rectangle {
                                                height: 32; width: fImgAddLbl.implicitWidth + root.sp2; radius: 8
                                                color: root.glassSurfaceHover; border.width: 1; border.color: root.glassBorder
                                                Text { id: fImgAddLbl; anchors.centerIn: parent; text: isEn ? "+ Folder Image" : "+ Klasöre Görsel"; color: hud.palette.textPrimary; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                                MouseArea {
                                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: { root.noteImgTargetIsFolder = true; noteImageDialog.open(); }
                                                }
                                            }
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 168
                                            radius: 12
                                            color: root.glassSurfaceDeep
                                            border.width: 1; border.color: folderNoteEditor.activeFocus ? hud.palette.accent : root.glassBorder

                                            QQC2.ScrollView {
                                                id: folderNoteScroll
                                                anchors.fill: parent; anchors.margins: 4
                                                clip: true
                                                contentWidth: availableWidth
                                                QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                                                QQC2.TextArea {
                                                    id: folderNoteEditor
                                                    placeholderText: isEn ? "Notes for this subfolder..." : "Bu alt başlığa özel notlarını yaz..."
                                                    placeholderTextColor: hud.palette.textMuted
                                                    color: hud.palette.textPrimary; font.pixelSize: root.fsBody
                                                    selectionColor: Theme.rgba(hud.palette.accent, 0.35)
                                                    selectedTextColor: hud.palette.textPrimary
                                                    wrapMode: TextEdit.Wrap; selectByMouse: true; padding: root.sp2
                                                    background: Item {}
                                                    onTextChanged: {
                                                        if (!root.suppressNoteEditorSignal && activeFocus) {
                                                            root.noteDirty = true;
                                                            noteAutosaveTimer.restart();
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        Grid {
                                            visible: root.activeFolderObj && root.activeFolderObj.images && root.activeFolderObj.images.length > 0
                                            Layout.fillWidth: true
                                            columns: Math.max(2, Math.min(4, Math.floor((nFldPanelCol.width + root.sp2) / 232)))
                                            spacing: root.sp2

                                            Repeater {
                                                model: (root.activeFolderObj && root.activeFolderObj.images) ? root.activeFolderObj.images : []
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    readonly property int cols: Math.max(2, Math.min(4, Math.floor((nFldPanelCol.width + root.sp2) / 232)))
                                                    width: Math.floor((nFldPanelCol.width - (cols - 1) * root.sp2) / cols)
                                                    height: 144; radius: 12; color: "#FFFFFF"
                                                    border.width: 1; border.color: root.glassBorder; clip: true

                                                    Image {
                                                        anchors.fill: parent; anchors.margins: root.sp1
                                                        source: String(modelData.url || "")
                                                        fillMode: Image.PreserveAspectFit; asynchronous: true; cache: false
                                                    }
                                                    MouseArea {
                                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                        onClicked: root.previewImageUrl = String(modelData.url || "")
                                                    }
                                                    Rectangle {
                                                        anchors.top: parent.top; anchors.right: parent.right; anchors.margins: root.sp1
                                                        width: 24; height: 24; radius: 8; color: Qt.rgba(0, 0, 0, 0.78)
                                                        Text { anchors.centerIn: parent; text: "×"; color: "#FFFFFF"; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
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
                }
            }

            // ============================================================
            // RIGHT WORKSPACE 3: YÖNETİM & YEDEKLEME (FULL-BLEED GLASS)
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
                    implicitHeight: mgCol.implicitHeight + root.sp4 * 2

                    ColumnLayout {
                        id: mgCol
                        anchors.left: parent.left; anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.leftMargin: parent.width > 640 ? root.sp4 : root.sp2
                        anchors.rightMargin: parent.width > 640 ? root.sp4 : root.sp2
                        anchors.topMargin: root.sp3
                        spacing: root.sp3

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: isEn ? "Settings, Local Storage & Backup" : "Ayarlar, Yerel Depolama ve Yedekleme"
                                color: hud.palette.textPrimary; font.pixelSize: root.fsHeading; font.weight: Font.DemiBold; Layout.fillWidth: true
                            }
                            Rectangle {
                                height: 40; width: bkBtnLbl.implicitWidth + root.sp3; radius: 8
                                color: root.glassSurface; border.width: 1; border.color: root.glassBorder
                                Text { id: bkBtnLbl; anchors.centerIn: parent; text: isEn ? "← Back" : "← Geri Dön"; color: hud.palette.textPrimary; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.subTab = "questions" }
                            }
                        }

                        // Stats Row (Display scale tiles)
                        GridLayout {
                            Layout.fillWidth: true
                            columns: width > 720 ? 6 : (width > 420 ? 3 : 2)
                            columnSpacing: root.sp2; rowSpacing: root.sp2

                            Repeater {
                                model: [
                                    { l: isEn ? "Unresolved" : "Çözülecek", v: root.unsolvedCount, acc: true },
                                    { l: isEn ? "Solved" : "Çözülen", v: root.solvedCount, acc: false },
                                    { l: isEn ? "Notes" : "Not", v: root.nonEmptyNotesCount, acc: false },
                                    { l: isEn ? "Subjects" : "Ders", v: root.subjects.length, acc: false },
                                    { l: isEn ? "Topics" : "Konu", v: root.topics.length, acc: false },
                                    { l: isEn ? "Tests" : "Test", v: root.tests.length, acc: false }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true; Layout.preferredHeight: 96; radius: root.cardR
                                    color: modelData.acc ? Theme.rgba(hud.palette.accent, 0.12) : root.glassSurface
                                    border.width: 1; border.color: modelData.acc ? Theme.rgba(hud.palette.accent, 0.38) : root.glassBorder
                                    Rectangle {
                                        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.leftMargin: 8; anchors.rightMargin: 8
                                        height: 1; color: root.glassHighlight
                                    }
                                    ColumnLayout {
                                        anchors.centerIn: parent; spacing: 4
                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: String(modelData.v)
                                            color: modelData.acc ? hud.palette.accent : hud.palette.textPrimary
                                            font.pixelSize: root.fsDisplay; font.weight: Font.Bold
                                        }
                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: modelData.l
                                            color: hud.palette.textMuted
                                            font.pixelSize: root.fsCaption; font.weight: Font.Medium
                                        }
                                    }
                                }
                            }
                        }

                        // Storage & Backup Glass Card
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: stCol.implicitHeight + root.sp4

                            Rectangle { anchors.fill: parent; anchors.topMargin: 8; radius: root.cardR; color: root.glassShadow }
                            Rectangle {
                                anchors.fill: parent; radius: root.cardR
                                color: root.glassSurface; border.width: 1; border.color: root.glassBorder
                                Rectangle {
                                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.leftMargin: 8; anchors.rightMargin: 8
                                    height: 1; color: root.glassHighlight
                                }

                                ColumnLayout {
                                    id: stCol
                                    anchors.fill: parent; anchors.margins: root.sp2; spacing: root.sp2

                                    RowLayout {
                                        Layout.fillWidth: true; spacing: root.sp2
                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: 4
                                            Text { text: isEn ? "LOCAL PC STORAGE" : "YEREL BİLGİSAYAR DEPOLAMASI"; color: hud.palette.textMuted; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                            Text { text: root.storageDir; color: hud.palette.textPrimary; font.pixelSize: root.fsBody; font.family: "monospace"; elide: Text.ElideMiddle; Layout.fillWidth: true }
                                        }
                                        Rectangle {
                                            height: 40; width: openDirLbl.implicitWidth + root.sp3; radius: 8
                                            color: Theme.rgba(hud.palette.accent, 0.16); border.width: 1; border.color: hud.palette.accent
                                            Text { id: openDirLbl; anchors.centerIn: parent; text: isEn ? "Open Folder" : "Klasörü Aç"; color: hud.palette.accent; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.runBook(["book-open-dir"], "") }
                                        }
                                    }

                                    Flow {
                                        Layout.fillWidth: true; spacing: root.sp1
                                        Rectangle {
                                            height: 40; width: expLbl.implicitWidth + root.sp3; radius: 8; color: hud.palette.accent
                                            Text { id: expLbl; anchors.centerIn: parent; text: isEn ? "⬇ Export Backup (.json)" : "⬇ Yedeği İndir (.json)"; color: hud.palette.onAccent; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.runBook(["book-export-json"], isEn ? "Exporting JSON backup..." : "Yedek hazırlanıyor...") }
                                        }
                                        Rectangle {
                                            height: 40; width: impLbl.implicitWidth + root.sp3; radius: 8
                                            color: root.glassSurfaceDeep; border.width: 1; border.color: root.glassBorder
                                            Text { id: impLbl; anchors.centerIn: parent; text: isEn ? "⬆ Import Backup (.json)" : "⬆ Yedek Yükle (.json)"; color: hud.palette.textPrimary; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: importJsonDialog.open() }
                                        }
                                        Rectangle {
                                            height: 40; width: qPdfLbl.implicitWidth + root.sp3; radius: 8
                                            color: root.glassSurfaceDeep; border.width: 1; border.color: root.glassBorder
                                            Text { id: qPdfLbl; anchors.centerIn: parent; text: isEn ? "⤓ Questions PDF" : "⤓ Soru Kitabı PDF"; color: hud.palette.accent; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pdfOverlay.openForMode("questions", "all") }
                                        }
                                        Rectangle {
                                            height: 40; width: mPdfLbl.implicitWidth + root.sp3; radius: 8
                                            color: root.glassSurfaceDeep; border.width: 1; border.color: root.glassBorder
                                            Text { id: mPdfLbl; anchors.centerIn: parent; text: isEn ? "⤓ Notes PDF" : "⤓ Ders Notları PDF"; color: hud.palette.accent; font.pixelSize: root.fsCaption; font.weight: Font.Medium }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pdfOverlay.openForMode("notes", "all") }
                                        }
                                    }
                                }
                            }
                        }

                        // Subjects, Topics & Tests Glass CRUD Grid
                        GridLayout {
                            Layout.fillWidth: true
                            columns: width > 680 ? 3 : 1
                            columnSpacing: root.sp2; rowSpacing: root.sp2

                            // Subjects
                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 320; radius: root.cardR
                                color: root.glassSurface; border.width: 1; border.color: root.glassBorder
                                Rectangle {
                                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.leftMargin: 8; anchors.rightMargin: 8
                                    height: 1; color: root.glassHighlight
                                }
                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: root.sp2; spacing: root.sp1
                                    Text { text: isEn ? "Subjects" : "Dersler"; color: hud.palette.textPrimary; font.pixelSize: root.fsHeading; font.weight: Font.DemiBold }
                                    Row {
                                        spacing: root.sp1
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
                                        Layout.fillWidth: true; spacing: root.sp1
                                        QQC2.TextField {
                                            id: newSubInput; Layout.fillWidth: true; height: 40
                                            placeholderText: isEn ? "New subject..." : "Yeni ders..."
                                            placeholderTextColor: hud.palette.textMuted
                                            color: hud.palette.textPrimary; font.pixelSize: root.fsCaption
                                            background: Rectangle { radius: 8; color: root.glassSurfaceDeep; border.width: 1; border.color: root.glassBorder }
                                            onAccepted: { if (text.trim().length > 0) { root.runBook(["book-add-subject", text.trim(), root.newSubjectColor], ""); text = ""; } }
                                        }
                                        Rectangle {
                                            width: 40; height: 40; radius: 8; color: hud.palette.accent
                                            Text { anchors.centerIn: parent; text: "+"; color: hud.palette.onAccent; font.pixelSize: root.fsHeading; font.weight: Font.DemiBold }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { if (newSubInput.text.trim().length > 0) { root.runBook(["book-add-subject", newSubInput.text.trim(), root.newSubjectColor], ""); newSubInput.text = ""; } } }
                                        }
                                    }
                                    ListView {
                                        Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: root.sp1
                                        model: root.subjects
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool sel: root.manageSubjectId === String(modelData.id)
                                            width: ListView.view.width; height: 32; radius: 8
                                            color: sel ? Theme.rgba(hud.palette.accent, 0.20) : root.glassSurfaceDeep
                                            border.width: sel ? 1 : 0; border.color: hud.palette.accent
                                            RowLayout {
                                                anchors.fill: parent; anchors.leftMargin: root.sp1; anchors.rightMargin: root.sp1; spacing: root.sp1
                                                Rectangle { width: 8; height: 8; radius: 4; color: modelData.color || hud.palette.accent }
                                                Text { text: String(modelData.name || ""); color: hud.palette.textPrimary; font.pixelSize: root.fsCaption; font.weight: Font.Medium; Layout.fillWidth: true; elide: Text.ElideRight }
                                                Text {
                                                    text: "×"; color: "#F87171"; font.pixelSize: root.fsBody; font.weight: Font.Medium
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
                                Layout.fillWidth: true; Layout.preferredHeight: 320; radius: root.cardR
                                color: root.glassSurface; border.width: 1; border.color: root.glassBorder
                                Rectangle {
                                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.leftMargin: 8; anchors.rightMargin: 8
                                    height: 1; color: root.glassHighlight
                                }
                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: root.sp2; spacing: root.sp1
                                    Text {
                                        readonly property var sObj: root.subjectById(root.manageSubjectId)
                                        text: (isEn ? "Topics: " : "Konular: ") + (sObj ? String(sObj.name) : "-")
                                        color: hud.palette.textPrimary; font.pixelSize: root.fsHeading; font.weight: Font.DemiBold
                                        elide: Text.ElideRight; Layout.fillWidth: true
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: root.sp1
                                        QQC2.TextField {
                                            id: newTopInput; Layout.fillWidth: true; height: 40
                                            placeholderText: isEn ? "New topic..." : "Yeni konu..."
                                            placeholderTextColor: hud.palette.textMuted
                                            color: hud.palette.textPrimary; font.pixelSize: root.fsCaption
                                            background: Rectangle { radius: 8; color: root.glassSurfaceDeep; border.width: 1; border.color: root.glassBorder }
                                            onAccepted: { if (root.manageSubjectId && text.trim().length > 0) { root.runBook(["book-add-topic", root.manageSubjectId, text.trim()], ""); text = ""; } }
                                        }
                                        Rectangle {
                                            width: 40; height: 40; radius: 8; color: hud.palette.accent
                                            Text { anchors.centerIn: parent; text: "+"; color: hud.palette.onAccent; font.pixelSize: root.fsHeading; font.weight: Font.DemiBold }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { if (root.manageSubjectId && newTopInput.text.trim().length > 0) { root.runBook(["book-add-topic", root.manageSubjectId, newTopInput.text.trim()], ""); newTopInput.text = ""; } } }
                                        }
                                    }
                                    ListView {
                                        Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: root.sp1
                                        model: root.manageTopicsModel
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool sel: root.manageTopicId === String(modelData.id)
                                            width: ListView.view.width; height: 32; radius: 8
                                            color: sel ? Theme.rgba(hud.palette.accent, 0.20) : root.glassSurfaceDeep
                                            border.width: sel ? 1 : 0; border.color: hud.palette.accent
                                            RowLayout {
                                                anchors.fill: parent; anchors.leftMargin: root.sp1; anchors.rightMargin: root.sp1; spacing: root.sp1
                                                Text { text: String(modelData.name || ""); color: hud.palette.textPrimary; font.pixelSize: root.fsCaption; font.weight: Font.Medium; Layout.fillWidth: true; elide: Text.ElideRight }
                                                Text {
                                                    text: "×"; color: "#F87171"; font.pixelSize: root.fsBody; font.weight: Font.Medium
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
                                Layout.fillWidth: true; Layout.preferredHeight: 320; radius: root.cardR
                                color: root.glassSurface; border.width: 1; border.color: root.glassBorder
                                Rectangle {
                                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.leftMargin: 8; anchors.rightMargin: 8
                                    height: 1; color: root.glassHighlight
                                }
                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: root.sp2; spacing: root.sp1
                                    Text {
                                        readonly property var tObj: root.topicById(root.manageTopicId)
                                        text: (isEn ? "Tests: " : "Testler: ") + (tObj ? String(tObj.name) : "-")
                                        color: hud.palette.textPrimary; font.pixelSize: root.fsHeading; font.weight: Font.DemiBold
                                        elide: Text.ElideRight; Layout.fillWidth: true
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: root.sp1
                                        QQC2.TextField {
                                            id: newTestInput; Layout.fillWidth: true; height: 40
                                            placeholderText: isEn ? "New test / exam..." : "Yeni test / deneme..."
                                            placeholderTextColor: hud.palette.textMuted
                                            color: hud.palette.textPrimary; font.pixelSize: root.fsCaption
                                            background: Rectangle { radius: 8; color: root.glassSurfaceDeep; border.width: 1; border.color: root.glassBorder }
                                            onAccepted: { if (root.manageTopicId && text.trim().length > 0) { root.runBook(["book-add-test", root.manageTopicId, text.trim()], ""); text = ""; } }
                                        }
                                        Rectangle {
                                            width: 40; height: 40; radius: 8; color: hud.palette.accent
                                            Text { anchors.centerIn: parent; text: "+"; color: hud.palette.onAccent; font.pixelSize: root.fsHeading; font.weight: Font.DemiBold }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { if (root.manageTopicId && newTestInput.text.trim().length > 0) { root.runBook(["book-add-test", root.manageTopicId, newTestInput.text.trim()], ""); newTestInput.text = ""; } } }
                                        }
                                    }
                                    ListView {
                                        Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: root.sp1
                                        model: root.manageTestsModel
                                        delegate: Rectangle {
                                            required property var modelData
                                            width: ListView.view.width; height: 32; radius: 8; color: root.glassSurfaceDeep
                                            RowLayout {
                                                anchors.fill: parent; anchors.leftMargin: root.sp1; anchors.rightMargin: root.sp1; spacing: root.sp1
                                                Text { text: String(modelData.name || ""); color: hud.palette.textPrimary; font.pixelSize: root.fsCaption; font.weight: Font.Medium; Layout.fillWidth: true; elide: Text.ElideRight }
                                                Text {
                                                    text: "×"; color: "#F87171"; font.pixelSize: root.fsBody; font.weight: Font.Medium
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
