// To-do list logic. Every function returns a new list and never changes its input.
// A task is { id, t, done, pin, at, doneAt }: t is the text, pin marks it important,
// at is when it was added and doneAt when it was ticked off (milliseconds, 0 = not done).
// Ideas for the completed-task retention and the undo come from Noty Linux (MIT, Viktor Rodin).

var MAX_TEXT = 500;
var MAX_NAME = 40;
var MAX_NOTES = 50000;

function makeId() {
    return Date.now().toString(36) + Math.floor(Math.random() * 1679616).toString(36);
}

function isValid(task) {
    return !!task && typeof task.t === "string" && task.t.trim().length > 0;
}

function normalize(task) {
    return {
        id: String(task.id || makeId()),
        t: task.t.trim().substring(0, MAX_TEXT),
        done: task.done === true,
        pin: task.pin === true,
        at: Number(task.at) || 0,
        doneAt: task.done === true ? (Number(task.doneAt) || 0) : 0,
        color: typeof task.color === "string" ? task.color : ""
    };
}

function parse(json) {
    try {
        var data = JSON.parse(json || "[]");
        return Array.isArray(data) ? data.filter(isValid).map(normalize) : [];
    } catch (err) {
        return [];
    }
}

function serialize(list) {
    return JSON.stringify(list);
}

function add(list, text, pinned, now) {
    var t = String(text || "").trim();
    if (t.length === 0) {
        return list;
    }
    return list.concat([normalize({ t: t, pin: pinned === true, at: now, done: false })]);
}

function mapTask(list, id, fn) {
    return list.map(function (task) { return task.id === id ? fn(task) : task; });
}

function toggle(list, id, now) {
    return mapTask(list, id, function (task) {
        var done = !task.done;
        return { id: task.id, t: task.t, done: done, pin: task.pin, at: task.at, doneAt: done ? now : 0, color: task.color || "" };
    });
}

function togglePin(list, id) {
    return mapTask(list, id, function (task) {
        return { id: task.id, t: task.t, done: task.done, pin: !task.pin, at: task.at, doneAt: task.doneAt, color: task.color || "" };
    });
}

function setColor(list, id, color) {
    return mapTask(list, id, function (task) {
        return { id: task.id, t: task.t, done: task.done, pin: task.pin, at: task.at, doneAt: task.doneAt, color: String(color || "") };
    });
}

function duplicateTask(list, id, now) {
    var idx = -1;
    for (var i = 0; i < list.length; ++i) {
        if (list[i].id === id) { idx = i; break; }
    }
    if (idx === -1) return list;
    var src = list[idx];
    var copy = { id: makeId(), t: src.t, done: false, pin: src.pin, at: now, doneAt: 0, color: src.color || "" };
    var out = list.slice();
    out.splice(idx + 1, 0, copy);
    return out;
}

function moveTask(list, id, direction) {
    var open = openTasks(list);
    var idx = -1;
    for (var i = 0; i < open.length; ++i) {
        if (open[i].id === id) { idx = i; break; }
    }
    var targetIdx = idx + direction;
    if (idx === -1 || targetIdx < 0 || targetIdx >= open.length) return list;
    var a = open[idx];
    var b = open[targetIdx];
    if (a.pin !== b.pin) return list;
    var swapAt = a.at === b.at ? (direction < 0 ? b.at - 1 : b.at + 1) : b.at;
    return list.map(function (task) {
        if (task.id === a.id) return { id: task.id, t: task.t, done: task.done, pin: task.pin, at: swapAt, doneAt: task.doneAt, color: task.color || "" };
        if (task.id === b.id) return { id: task.id, t: task.t, done: task.done, pin: task.pin, at: a.at, doneAt: task.doneAt, color: task.color || "" };
        return task;
    });
}

function reorderTask(list, fromId, toId) {
    if (fromId === toId) return list;
    var open = openTasks(list);
    var fromIdx = -1;
    var toIdx = -1;
    for (var i = 0; i < open.length; ++i) {
        if (open[i].id === fromId) fromIdx = i;
        if (open[i].id === toId) toIdx = i;
    }
    if (fromIdx === -1 || toIdx === -1) return list;
    var moving = open[fromIdx];
    var target = open[toIdx];
    if (moving.pin !== target.pin) return list;
    var reordered = open.slice();
    reordered.splice(fromIdx, 1);
    reordered.splice(toIdx, 0, moving);
    var base = Date.now();
    var atById = {};
    for (var j = 0; j < reordered.length; ++j) {
        atById[reordered[j].id] = base + j;
    }
    return list.map(function (task) {
        if (!task.done && Object.prototype.hasOwnProperty.call(atById, task.id)) {
            return { id: task.id, t: task.t, done: task.done, pin: task.pin, at: atById[task.id], doneAt: task.doneAt, color: task.color || "" };
        }
        return task;
    });
}

// Empty text keeps the old text
function edit(list, id, text) {
    var t = String(text || "").trim();
    if (t.length === 0) {
        return list;
    }
    return mapTask(list, id, function (task) {
        return { id: task.id, t: t.substring(0, MAX_TEXT), done: task.done, pin: task.pin, at: task.at, doneAt: task.doneAt, color: task.color || "" };
    });
}

function remove(list, id) {
    return list.filter(function (task) { return task.id !== id; });
}

function clearDone(list) {
    return list.filter(function (task) { return !task.done; });
}

// Milliseconds a finished task is kept. 0 means forever.
function retentionMs(code) {
    if (code === "1d") { return 24 * 3600000; }
    if (code === "7d") { return 7 * 24 * 3600000; }
    if (code === "30d") { return 30 * 24 * 3600000; }
    return 0;
}

// Drops finished tasks older than the retention time. Returns the same list when nothing expired.
function purge(list, now, keepMs) {
    if (keepMs <= 0) {
        return list;
    }
    var kept = list.filter(function (task) {
        return !(task.done && task.doneAt > 0 && now - task.doneAt > keepMs);
    });
    return kept.length === list.length ? list : kept;
}

// Open tasks: important first, then oldest first
function openTasks(list) {
    return list.filter(function (task) { return !task.done; }).sort(function (a, b) {
        if (a.pin !== b.pin) { return a.pin ? -1 : 1; }
        return a.at - b.at;
    });
}

// Finished tasks: most recently finished first
function doneTasks(list) {
    return list.filter(function (task) { return task.done; }).sort(function (a, b) { return b.doneAt - a.doneAt; });
}

// ---------------------------------------------------------------------------
// Lists. A list is { id, name, notes, tasks }: notes is a free text pad without tick boxes.
// There is no limit on the number of lists or tasks.
// ---------------------------------------------------------------------------

function normalizeList(list) {
    return {
        id: String(list.id || makeId()),
        name: String(list.name).trim().substring(0, MAX_NAME),
        notes: typeof list.notes === "string" ? list.notes.substring(0, MAX_NOTES) : "",
        tasks: Array.isArray(list.tasks) ? list.tasks.filter(isValid).map(normalize) : []
    };
}

function parseLists(json) {
    try {
        var data = JSON.parse(json || "[]");
        if (!Array.isArray(data)) {
            return [];
        }
        return data.filter(function (l) {
            return !!l && typeof l.name === "string" && l.name.trim().length > 0;
        }).map(normalizeList);
    } catch (err) {
        return [];
    }
}

function serializeLists(lists) {
    return JSON.stringify(lists);
}

function listById(lists, id) {
    for (var i = 0; i < lists.length; ++i) {
        if (lists[i].id === id) {
            return lists[i];
        }
    }
    return null;
}

// Tasks of the old single list become the first list
function migrate(oldTasks, name) {
    return [normalizeList({ name: name, tasks: oldTasks, notes: "" })];
}

// Returns { lists, id } with the new list added at the end. An empty name changes nothing.
function addList(lists, name) {
    var n = String(name || "").trim();
    if (n.length === 0) {
        return { lists: lists, id: "" };
    }
    var created = normalizeList({ name: n, tasks: [], notes: "" });
    return { lists: lists.concat([created]), id: created.id };
}

function mapList(lists, id, fn) {
    return lists.map(function (l) { return l.id === id ? fn(l) : l; });
}

function renameList(lists, id, name) {
    var n = String(name || "").trim();
    if (n.length === 0) {
        return lists;
    }
    return mapList(lists, id, function (l) {
        return { id: l.id, name: n.substring(0, MAX_NAME), notes: l.notes, tasks: l.tasks };
    });
}

function removeList(lists, id) {
    return lists.filter(function (l) { return l.id !== id; });
}

function setNotes(lists, id, text) {
    return mapList(lists, id, function (l) {
        return { id: l.id, name: l.name, notes: String(text || "").substring(0, MAX_NOTES), tasks: l.tasks };
    });
}

// Applies a task function (add, toggle, ...) to the tasks of one list
function updateTasks(lists, id, fn) {
    return mapList(lists, id, function (l) {
        return { id: l.id, name: l.name, notes: l.notes, tasks: fn(l.tasks) };
    });
}

// Same list when nothing expired
function purgeAll(lists, now, keepMs) {
    var changed = false;
    var out = lists.map(function (l) {
        var tasks = purge(l.tasks, now, keepMs);
        if (tasks === l.tasks) {
            return l;
        }
        changed = true;
        return { id: l.id, name: l.name, notes: l.notes, tasks: tasks };
    });
    return changed ? out : lists;
}

function stripBullet(line) {
    return line.replace(/^\s*(?:[-*\u2022]\s+|\[[ xX]?\]\s*)/, "").trim();
}

// Free text to task texts. Blank lines separate multi-line tasks; without blank lines
// every line is one task. Bullet marks (-, *, a dot, [ ]) are removed.
function textToTasks(text) {
    var s = String(text || "").replace(/[\u2028\u2029]/g, "\n").replace(/\r\n?/g, "\n").trim();
    if (s.length === 0) {
        return [];
    }
    var blocks = /\n[ \t]*\n/.test(s) ? s.split(/\n[ \t]*\n/) : s.split("\n");
    return blocks.map(function (block) {
        return block.split("\n").map(stripBullet).filter(function (x) { return x.length > 0; }).join("\n");
    }).filter(function (x) { return x.length > 0; });
}

// Adds many tasks at once
function addMany(tasks, texts, now) {
    var out = tasks;
    for (var i = 0; i < texts.length; ++i) {
        out = add(out, texts[i], false, now + i);
    }
    return out;
}

function listToMarkdown(list) {
    if (!list) return "";
    var lines = ["# " + list.name, ""];
    var open = openTasks(list.tasks);
    var done = doneTasks(list.tasks);
    if (open.length > 0) {
        lines.push("## Yapılacaklar");
        open.forEach(function (t) {
            lines.push("- [ ] " + (t.pin ? "★ " : "") + t.t);
        });
        lines.push("");
    }
    if (done.length > 0) {
        lines.push("## Tamamlananlar");
        done.forEach(function (t) {
            lines.push("- [x] " + t.t);
        });
        lines.push("");
    }
    if (list.notes && list.notes.trim().length > 0) {
        lines.push("## Notlar");
        lines.push(list.notes.trim());
        lines.push("");
    }
    return lines.join("\n");
}

export { parse, serialize, add, toggle, togglePin, setColor, duplicateTask, moveTask, reorderTask, edit, remove, clearDone, retentionMs, purge, openTasks, doneTasks, parseLists, serializeLists, listById, migrate, addList, renameList, removeList, setNotes, updateTasks, purgeAll, textToTasks, addMany, listToMarkdown };
