.pragma library

function pad2(n) {
    var v = Math.floor(Math.abs(Number(n) || 0));
    return v < 10 ? "0" + v : String(v);
}

function dayKey(dateObj) {
    var d = dateObj || new Date();
    return d.getFullYear() + "-" + pad2(d.getMonth() + 1) + "-" + pad2(d.getDate());
}

function parseDate(raw) {
    var m = String(raw || "").trim().match(/^(\d{4})-(\d{2})-(\d{2})/);
    if (!m) return null;
    var d = new Date(parseInt(m[1], 10), parseInt(m[2], 10) - 1, parseInt(m[3], 10), 0, 0, 0, 0);
    return isNaN(d.getTime()) ? null : d;
}

function formatHms(ms) {
    var totalSec = Math.floor(Math.max(0, Number(ms) || 0) / 1000);
    var hrs = Math.floor(totalSec / 3600);
    var min = Math.floor((totalSec % 3600) / 60);
    var sec = totalSec % 60;
    return pad2(hrs) + ":" + pad2(min) + ":" + pad2(sec);
}

function formatSplit(ms) {
    var safe = Math.max(0, Number(ms) || 0);
    var totalSec = Math.floor(safe / 1000);
    var hrs = Math.floor(totalSec / 3600);
    var min = Math.floor((totalSec % 3600) / 60);
    var sec = totalSec % 60;
    var hd = Math.floor((safe % 1000) / 10);
    if (hrs > 0) return pad2(hrs) + ":" + pad2(min) + ":" + pad2(sec) + "." + pad2(hd);
    return pad2(min) + ":" + pad2(sec) + "." + pad2(hd);
}

function formatCountdownMs(ms) {
    var totalSec = Math.ceil(Math.max(0, Number(ms) || 0) / 1000);
    var min = Math.floor(totalSec / 60);
    var sec = totalSec % 60;
    return pad2(min) + ":" + pad2(sec);
}

function dayOfYear(dateObj) {
    var d = dateObj || new Date();
    var nowUtc = Date.UTC(d.getFullYear(), d.getMonth(), d.getDate());
    var startUtc = Date.UTC(d.getFullYear(), 0, 1);
    return Math.floor((nowUtc - startUtc) / 86400000) + 1;
}

function weekOfYear(dateObj) {
    var d = new Date(dateObj.getFullYear(), dateObj.getMonth(), dateObj.getDate());
    d.setHours(0, 0, 0, 0);
    d.setDate(d.getDate() + 3 - ((d.getDay() + 6) % 7));
    var week1 = new Date(d.getFullYear(), 0, 4);
    return 1 + Math.round(((d.getTime() - week1.getTime()) / 86400000 - 3 + ((week1.getDay() + 6) % 7)) / 7);
}

function computeCountdown(startStr, targetStr) {
    var nowMs = Date.now();
    var target = parseDate(targetStr) || new Date(2026, 9, 25);
    var start = parseDate(startStr) || new Date(2026, 0, 1);
    var diff = target.getTime() - nowMs;
    var expired = diff <= 0;
    var d = 0, h = 0, m = 0, s = 0;
    if (!expired) {
        d = Math.floor(diff / 86400000);
        h = Math.floor((diff % 86400000) / 3600000);
        m = Math.floor((diff % 3600000) / 60000);
        s = Math.floor((diff % 60000) / 1000);
    }
    var span = target.getTime() - start.getTime();
    var ratio = 0;
    if (expired) ratio = 1;
    else if (nowMs > start.getTime() && span > 0) ratio = Math.max(0, Math.min(1, (nowMs - start.getTime()) / span));
    return {
        days: pad2(d),
        hours: pad2(h),
        minutes: pad2(m),
        seconds: pad2(s),
        ratio: ratio,
        percent: (ratio * 100).toFixed(2) + "%",
        expired: expired
    };
}

function safeJsonParse(raw, fallback) {
    try {
        var parsed = JSON.parse(String(raw || ""));
        return parsed !== null && parsed !== undefined ? parsed : fallback;
    } catch (e) {
        return fallback;
    }
}

function addDailySeconds(rawLogs, key, kind, seconds, addSession) {
    var map = safeJsonParse(rawLogs, {});
    if (typeof map !== "object" || Array.isArray(map)) map = {};
    var cur = map[key] || { workSeconds: 0, breakSeconds: 0, sessions: 0 };
    if (kind === "work") cur.workSeconds = (Number(cur.workSeconds) || 0) + Math.max(0, seconds);
    else if (kind === "break") cur.breakSeconds = (Number(cur.breakSeconds) || 0) + Math.max(0, seconds);
    if (addSession) cur.sessions = (Number(cur.sessions) || 0) + 1;
    map[key] = cur;
    return JSON.stringify(map);
}

function addSubjectSeconds(rawLog, key, subject, seconds) {
    if (!subject || seconds <= 0) return rawLog || "{}";
    var map = safeJsonParse(rawLog, {});
    if (typeof map !== "object" || Array.isArray(map)) map = {};
    var day = map[key] || {};
    day[subject] = (Number(day[subject]) || 0) + seconds;
    map[key] = day;
    return JSON.stringify(map);
}

function computeStreak(map, minSeconds) {
    var threshold = minSeconds || 60;
    var streak = 0;
    var today = new Date();
    for (var i = 0; i < 365; i++) {
        var d = new Date(today.getFullYear(), today.getMonth(), today.getDate() - i);
        var k = dayKey(d);
        var entry = map[k];
        var sec = entry ? (Number(entry.workSeconds) || 0) : 0;
        if (sec >= threshold) {
            streak += 1;
        } else if (i === 0) {
            continue;
        } else {
            break;
        }
    }
    return streak;
}

function formatDurationShort(sec, lang) {
    var totalMin = Math.floor(Math.max(0, Number(sec) || 0) / 60);
    var h = Math.floor(totalMin / 60);
    var m = totalMin % 60;
    if (lang === "en") return h + "h " + m + "m";
    return h + " sa " + m + " dk";
}

function weekdayName(lang, idx) {
    var tr = ["Pazar", "Pazartesi", "Salı", "Çarşamba", "Perşembe", "Cuma", "Cumartesi"];
    var en = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
    var arr = lang === "en" ? en : tr;
    return arr[idx % 7] || "";
}

function monthShort(lang, idx) {
    var tr = ["Oca", "Şub", "Mar", "Nis", "May", "Haz", "Tem", "Ağu", "Eyl", "Eki", "Kas", "Ara"];
    var en = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
    var arr = lang === "en" ? en : tr;
    return arr[idx % 12] || "";
}

var TR_STRINGS = {
    "COUNTDOWN": "GERİ SAYIM",
    "CLOCK": "SAAT",
    "STOPWATCH": "KRONOMETRE",
    "FOCUS": "ODAK",
    "NOTES": "NOTLAR",
    "PROGRESS": "İLERLEME",
    "DAYS": "GÜN",
    "HOURS": "SAAT",
    "MINUTES": "DAKİKA",
    "SECONDS": "SANİYE",
    "START": "BAŞLAT",
    "PAUSE": "DURAKLAT",
    "RESUME": "DEVAM ET",
    "RESET": "SIFIRLA",
    "CONFIRM": "ONAYLA",
    "LAP": "TUR",
    "WORK": "ÇALIŞMA",
    "BREAK": "MOLA",
    "TOTAL": "TOPLAM",
    "FREE": "SERBEST",
    "POMODORO": "POMODORO",
    "START WORK": "ÇALIŞMAYA BAŞLA",
    "TAKE BREAK": "MOLA VER",
    "BACK TO WORK": "ÇALIŞMAYA DÖN",
    "SHORT BREAK": "KISA MOLA",
    "LONG BREAK": "UZUN MOLA",
    "READY": "HAZIR",
    "PAUSED": "DURAKLATILDI",
    "RUNNING": "ÇALIŞIYOR",
    "TODAY": "BUGÜN",
    "WEEK": "BU HAFTA",
    "STREAK": "SERİ",
    "DAYS_UNIT": "gün",
    "GOAL": "hedef",
    "SUBJECT": "DERS",
    "LAST 7 DAYS": "SON 7 GÜN",
    "BY SUBJECT": "DERS DAĞILIMI",
    "ADD NOTE": "Not Ekle",
    "TITLE": "Başlık",
    "NOTE_BODY": "Notunu buraya yaz...",
    "DELETE": "Sil",
    "PIN": "Sabitle",
    "DAY": "GÜN",
    "WEEK_NUM": "HAFTA",
    "TARGET_REACHED": "HEDEF TAMAMLANDI"
};

function tr(lang, key) {
    if (lang === "en") {
        if (key === "DAYS_UNIT") return "days";
        if (key === "NOTE_BODY") return "Write your note...";
        if (key === "WEEK_NUM") return "WEEK";
        if (key === "TARGET_REACHED") return "TARGET REACHED";
        return key;
    }
    return TR_STRINGS[key] || key;
}

var QUOTES_TR = [
    { text: "Zamanın tek sebebi her şeyin aynı anda olmamasıdır.", author: "Albert Einstein" },
    { text: "Büyük işler güçle değil, süreklilikle başarılır.", author: "Samuel Johnson" },
    { text: "Bugün attığın küçük bir adım, yarının büyük farkını yaratır.", author: "Odak" },
    { text: "Disiplin, istediğin şey ile en çok istediğin şey arasındaki seçimdir.", author: "Odak" },
    { text: "Odaklandığın şey büyür; dağıldığın şey kaybolur.", author: "Odak" },
    { text: "Başlamak için mükemmel anı bekleme, anı mükemmel kılmak için başla.", author: "Odak" }
];

var QUOTES_EN = [
    { text: "The only reason for time is so that everything does not happen at once.", author: "Albert Einstein" },
    { text: "Great works are performed not by strength, but by perseverance.", author: "Samuel Johnson" },
    { text: "Small daily steps create remarkable long-term results.", author: "Odak" },
    { text: "Discipline is choosing between what you want now and what you want most.", author: "Odak" }
];

function getQuote(lang, index) {
    var list = lang === "en" ? QUOTES_EN : QUOTES_TR;
    var i = Math.abs(Math.floor(index || 0)) % list.length;
    return list[i];
}
