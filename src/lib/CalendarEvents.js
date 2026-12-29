// Personal calendar notes. Stored as a JSON string in the widget settings.
// An event is { id, y, m, d, title, yearly }: m is 1-12, y is the year it was added.
// A yearly event (a birthday) shows on the same day every year, otherwise only in year y.

var MAX_TITLE = 80;

function isValid(e) {
    return !!e && typeof e.title === "string" && e.title.trim().length > 0
        && e.m >= 1 && e.m <= 12 && e.d >= 1 && e.d <= 31;
}

function normalize(e) {
    return {
        id: String(e.id || makeId()),
        y: Math.floor(e.y) || 0,
        m: Math.floor(e.m),
        d: Math.floor(e.d),
        title: e.title.trim().substring(0, MAX_TITLE),
        yearly: e.yearly === true
    };
}

function parse(json) {
    try {
        var data = JSON.parse(json || "[]");
        if (!Array.isArray(data)) {
            return [];
        }
        return data.filter(isValid).map(normalize);
    } catch (err) {
        return [];
    }
}

function serialize(list) {
    return JSON.stringify(list);
}

function makeId() {
    return Date.now().toString(36) + Math.floor(Math.random() * 1679616).toString(36);
}

// Returns a new list with the event added. Empty titles are ignored.
function add(list, ev) {
    if (!isValid(ev)) {
        return list;
    }
    var out = list.slice();
    out.push(normalize(ev));
    return out;
}

function remove(list, id) {
    return list.filter(function (e) { return e.id !== id; });
}

function matches(ev, year, month, day) {
    return ev.m === month && ev.d === day && (ev.yearly || ev.y === year);
}

function forDate(list, year, month, day) {
    return list.filter(function (e) { return matches(e, year, month, day); });
}

// First day from the given date on (today included) that has any entry.
// lookup(y, m, d) must return { official: [], special: [], personal: [] }.
function nextUp(startY, startM, startD, daysAhead, lookup) {
    for (var i = 0; i <= daysAhead; ++i) {
        var date = new Date(startY, startM - 1, startD + i);
        var info = lookup(date.getFullYear(), date.getMonth() + 1, date.getDate());
        var title = info.personal.length > 0 ? info.personal[0].title
            : (info.official.length > 0 ? info.official[0]
            : (info.special.length > 0 ? info.special[0] : ""));
        if (title !== "") {
            return { year: date.getFullYear(), month: date.getMonth() + 1, day: date.getDate(), title: title, daysAway: i };
        }
    }
    return null;
}

export { parse, serialize, add, remove, forDate, nextUp };
