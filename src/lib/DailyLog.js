// Daily work log. One entry per day: { workSeconds, breakSeconds, sessions }.
// Keys are "YYYY-MM-DD". Older entries written as "YYYY-M-D" are converted when loading.
// Every function returns a new object and never changes its input.

function pad2(n) {
    return (n < 10 ? "0" : "") + n;
}

function dayKey(date) {
    return date.getFullYear() + "-" + pad2(date.getMonth() + 1) + "-" + pad2(date.getDate());
}

function normalizeKey(key) {
    var m = /^(\d{4})-(\d{1,2})-(\d{1,2})$/.exec(String(key));
    return m ? m[1] + "-" + pad2(Number(m[2])) + "-" + pad2(Number(m[3])) : null;
}

function emptyEntry() {
    return { workSeconds: 0, breakSeconds: 0, sessions: 0 };
}

function parse(json) {
    var out = {};
    try {
        var data = JSON.parse(json || "{}");
        for (var key in data) {
            var nk = normalizeKey(key);
            var v = data[key];
            if (!nk || !v || typeof v !== "object") {
                continue;
            }
            var prev = out[nk] || emptyEntry();
            out[nk] = {
                workSeconds: prev.workSeconds + Math.max(0, Number(v.workSeconds) || 0),
                breakSeconds: prev.breakSeconds + Math.max(0, Number(v.breakSeconds) || 0),
                sessions: prev.sessions + Math.max(0, Math.floor(Number(v.sessions) || 0))
            };
        }
    } catch (err) {
        return {};
    }
    return out;
}

function serialize(logs) {
    return JSON.stringify(logs);
}

// Drops days older than keepDays
function prune(logs, today, keepDays) {
    var limit = dayKey(new Date(today.getFullYear(), today.getMonth(), today.getDate() - keepDays));
    var out = {};
    for (var key in logs) {
        if (key >= limit) {
            out[key] = logs[key];
        }
    }
    return out;
}

function addTo(logs, key, field, amount) {
    var out = {};
    for (var k in logs) {
        out[k] = logs[k];
    }
    var e = logs[key] || emptyEntry();
    out[key] = {
        workSeconds: e.workSeconds + (field === "workSeconds" ? amount : 0),
        breakSeconds: e.breakSeconds + (field === "breakSeconds" ? amount : 0),
        sessions: e.sessions + (field === "sessions" ? amount : 0)
    };
    return out;
}

function addWork(logs, key, seconds) { return addTo(logs, key, "workSeconds", seconds); }
function addBreak(logs, key, seconds) { return addTo(logs, key, "breakSeconds", seconds); }
function addSession(logs, key) { return addTo(logs, key, "sessions", 1); }

function workSeconds(logs, key) {
    return logs[key] ? logs[key].workSeconds : 0;
}

function dayAt(today, offset) {
    return new Date(today.getFullYear(), today.getMonth(), today.getDate() + offset);
}

// The last `days` days, oldest first. weekday: 0 = Monday ... 6 = Sunday.
function weekStats(logs, today, days) {
    var out = [];
    for (var i = days - 1; i >= 0; --i) {
        var d = dayAt(today, -i);
        var key = dayKey(d);
        out.push({ key: key, weekday: (d.getDay() + 6) % 7, hours: workSeconds(logs, key) / 3600, isToday: i === 0 });
    }
    return out;
}

// Calendar heat map: 7 rows (Monday to Sunday), `weeks` columns, the last column is this week.
// Cells are listed row by row. Days after today are marked future.
function heat(logs, today, weeks) {
    var mondayOffset = (today.getDay() + 6) % 7;
    var thisMonday = dayAt(today, -mondayOffset);
    var cells = [];
    for (var row = 0; row < 7; ++row) {
        for (var col = 0; col < weeks; ++col) {
            var d = new Date(thisMonday.getFullYear(), thisMonday.getMonth(), thisMonday.getDate() - (weeks - 1 - col) * 7 + row);
            var future = d.getTime() > new Date(today.getFullYear(), today.getMonth(), today.getDate()).getTime();
            cells.push({ key: dayKey(d), seconds: future ? 0 : workSeconds(logs, dayKey(d)), future: future });
        }
    }
    return cells;
}

// Days in a row with at least minSeconds of work. If today has not reached it yet,
// the streak that ended yesterday still counts.
function streak(logs, today, minSeconds) {
    var count = 0;
    var start = workSeconds(logs, dayKey(today)) >= minSeconds ? 0 : 1;
    for (var i = start; i < 4000; ++i) {
        if (workSeconds(logs, dayKey(dayAt(today, -i))) >= minSeconds) {
            count++;
        } else {
            break;
        }
    }
    return count;
}

function totalSeconds(logs, today, days) {
    var sum = 0;
    for (var i = 0; i < days; ++i) {
        sum += workSeconds(logs, dayKey(dayAt(today, -i)));
    }
    return sum;
}

function formatHM(seconds) {
    var total = Math.floor(Math.max(0, seconds) / 60);
    return { h: Math.floor(total / 60), m: total % 60 };
}

export { dayKey, parse, serialize, prune, addWork, addBreak, addSession, workSeconds, weekStats, heat, streak, totalSeconds, formatHM };
