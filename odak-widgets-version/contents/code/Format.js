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

function addDaysToKey(keyStr, days) {
    var d = parseDate(keyStr) || new Date();
    d.setDate(d.getDate() + (Number(days) || 0));
    return dayKey(d);
}

function daysUntilDate(targetStr) {
    var target = parseDate(targetStr);
    if (!target) return 0;
    var now = new Date();
    var today = new Date(now.getFullYear(), now.getMonth(), now.getDate(), 0, 0, 0, 0);
    return Math.round((target.getTime() - today.getTime()) / 86400000);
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
    var target = parseDate(targetStr) || new Date(2027, 5, 20);
    var start = parseDate(startStr) || new Date(2026, 8, 1);
    var diff = target.getTime() - nowMs;
    var expired = diff <= 0;
    var d = 0, h = 0, m = 0, s = 0, cs = 0;
    if (!expired) {
        d = Math.floor(diff / 86400000);
        h = Math.floor((diff % 86400000) / 3600000);
        m = Math.floor((diff % 3600000) / 60000);
        s = Math.floor((diff % 60000) / 1000);
        cs = Math.floor((diff % 1000) / 10);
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
        centis: pad2(cs),
        ratio: ratio,
        percent: (ratio * 100).toFixed(3) + "%",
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

function weekdayShort(lang, idx) {
    var tr = ["Paz", "Pzt", "Sal", "Çar", "Per", "Cum", "Cmt"];
    var en = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
    var arr = lang === "en" ? en : tr;
    return arr[idx % 7] || "";
}

function weekdayShortMon(lang) {
    if (lang === "en") return ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];
    return ["Pzt", "Sal", "Çar", "Per", "Cum", "Cmt", "Paz"];
}

function monthShort(lang, idx) {
    var tr = ["Oca", "Şub", "Mar", "Nis", "May", "Haz", "Tem", "Ağu", "Eyl", "Eki", "Kas", "Ara"];
    var en = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
    var arr = lang === "en" ? en : tr;
    return arr[idx % 12] || "";
}

function monthFull(lang, idx) {
    var tr = ["Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran", "Temmuz", "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık"];
    var en = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
    var arr = lang === "en" ? en : tr;
    return arr[idx % 12] || "";
}

// Spaced repetition intervals matching Odak Web (1-3-7-14-30 days)
var REVIEW_INTERVALS = [1, 3, 7, 14, 30];

function nextReviewDate(stage) {
    var idx = Math.max(0, Math.min(REVIEW_INTERVALS.length - 1, Number(stage) || 0));
    return addDaysToKey(dayKey(new Date()), REVIEW_INTERVALS[idx]);
}

// Weather WMO code description
function weatherDesc(code, lang) {
    var c = Number(code);
    var isEn = lang === "en";
    if (c === 0) return { icon: "☀", label: isEn ? "Clear sky" : "Açık" };
    if (c === 1 || c === 2) return { icon: "⛅", label: isEn ? "Partly cloudy" : "Parçalı bulutlu" };
    if (c === 3) return { icon: "☁", label: isEn ? "Overcast" : "Bulutlu" };
    if (c === 45 || c === 48) return { icon: "🌫", label: isEn ? "Foggy" : "Sisli" };
    if (c >= 51 && c <= 57) return { icon: "🌦", label: isEn ? "Drizzle" : "Çiseleme" };
    if (c >= 61 && c <= 67) return { icon: "🌧", label: isEn ? "Rain" : "Yağmurlu" };
    if (c >= 71 && c <= 77) return { icon: "❄", label: isEn ? "Snow" : "Karlı" };
    if (c >= 80 && c <= 82) return { icon: "🌦", label: isEn ? "Showers" : "Sağanak" };
    if (c >= 95) return { icon: "⛈", label: isEn ? "Thunderstorm" : "Fırtına" };
    return { icon: "🌡", label: isEn ? "Unknown" : "Bilinmiyor" };
}

// Next prayer helper from cached Aladhan timings object
function computeNextPrayer(timings, lang) {
    if (!timings || typeof timings !== "object") return null;
    var order = [
        { key: "Fajr", tr: "İmsak", en: "Fajr" },
        { key: "Sunrise", tr: "Güneş", en: "Sunrise" },
        { key: "Dhuhr", tr: "Öğle", en: "Dhuhr" },
        { key: "Asr", tr: "İkindi", en: "Asr" },
        { key: "Maghrib", tr: "Akşam", en: "Maghrib" },
        { key: "Isha", tr: "Yatsı", en: "Isha" }
    ];
    var now = new Date();
    var nowMin = now.getHours() * 60 + now.getMinutes();
    var i;
    for (i = 0; i < order.length; i++) {
        var raw = String(timings[order[i].key] || "").slice(0, 5);
        var parts = raw.split(":");
        if (parts.length !== 2) continue;
        var pm = parseInt(parts[0], 10) * 60 + parseInt(parts[1], 10);
        if (pm > nowMin) {
            var diff = pm - nowMin;
            return {
                key: order[i].key,
                name: lang === "en" ? order[i].en : order[i].tr,
                time: raw,
                remain: Math.floor(diff / 60) + (lang === "en" ? "h " : " sa ") + (diff % 60) + (lang === "en" ? "m" : " dk")
            };
        }
    }
    // After Isha -> next day Fajr
    var fajr = String(timings.Fajr || "05:30").slice(0, 5);
    var fp = fajr.split(":");
    var fMin = parseInt(fp[0] || "5", 10) * 60 + parseInt(fp[1] || "30", 10);
    var wrap = (1440 - nowMin) + fMin;
    return {
        key: "Fajr",
        name: lang === "en" ? "Fajr" : "İmsak",
        time: fajr,
        remain: Math.floor(wrap / 60) + (lang === "en" ? "h " : " sa ") + (wrap % 60) + (lang === "en" ? "m" : " dk")
    };
}

var TR_STRINGS = {
    "COUNTDOWN": "GERİ SAYIM",
    "CLOCK": "SAAT",
    "STOPWATCH": "KRONOMETRE",
    "FOCUS": "ODAK",
    "CALENDAR": "TAKVİM",
    "NOTES": "NOTLAR",
    "DASHBOARD": "PANO",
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
    "ADD_SUBJECT": "Ders ekle",
    "LAST 7 DAYS": "SON 7 GÜN",
    "BY SUBJECT": "DERS DAĞILIMI",
    "ADD NOTE": "Not Ekle",
    "TITLE": "Başlık",
    "NOTE_BODY": "Notunu buraya yaz...",
    "SEARCH": "Ara...",
    "ARCHIVE": "Arşiv",
    "ACTIVE": "Aktif",
    "RESTORE": "Geri Al",
    "DELETE": "Sil",
    "PIN": "Sabitle",
    "DAY": "GÜN",
    "WEEK_NUM": "HAFTA",
    "TARGET_REACHED": "HEDEF TAMAMLANDI",
    "MULTI_GOALS": "ÇOKLU HEDEFLER",
    "ADD_GOAL": "Hedef Ekle",
    "GOAL_NAME": "Hedef adı (örn. TYT)",
    "ADD": "Ekle",
    "EVENTS": "ETKİNLİKLER",
    "ADD_EVENT": "Etkinlik ekle",
    "YEARLY": "Yıllık",
    "TODAY_SUMMARY": "BUGÜN ÖZETİ",
    "DAILY_INTENTION": "GÜNLÜK NİYET & ÖNCELİKLER",
    "FOCUS_PLACEHOLDER": "Bugünkü ana odağın...",
    "TASK_PLACEHOLDER": "Öncelik ekle...",
    "QUESTIONS": "SORU SAYACI",
    "SOLVED": "ÇÖZÜLEN SORU",
    "WEATHER": "HAVA DURUMU",
    "PRAYER": "EZAN VAKİTLERİ",
    "REFRESH": "Yenile",
    "NEXT_PRAYER": "Sıradaki",
    "CALC": "HESAP MAKİNESİ",
    "TOPICS": "KONU & ARALIKLI TEKRAR",
    "TOPIC_NAME": "Konu adı...",
    "REVIEW_DUE": "Tekrar zamanı",
    "REVIEWED": "Tekrarlandı",
    "WEEKLY_REPORT": "HAFTALIK RAPOR",
    "EXAMS": "DENEME NET TAKİBİ",
    "EXAM_NAME": "Deneme adı",
    "NET": "Net",
    "TARGET_NET": "Hedef Net",
    "SESSIONS": "Oturum",
    "ZEN": "ZEN",
    "BOOK": "KİTAP",
    "WEB": "WEB",
    "CLOSE": "Kapat",
    "NO_DATA": "Henüz kayıt yok",
    "NO_HOLIDAY": "Özel gün yok",
    "SYSMON": "SİSTEM MONİTÖRÜ",
    "MEDIA": "ORTAM DENETLEYİCİSİ",
    "AUDIO": "SES DÜZEYİ",
    "BRIGHTNESS": "PARLAKLIK & RENK",
    "KDECONNECT": "KDE CONNECT",
    "AMBIENT": "ORTAM SESLERİ",
    "MINDMAP": "ZİHİN HARİTASI",
    "CLIPBOARD": "PANO GEÇMİŞİ",
    "POWERNET": "GÜÇ, BT & AĞ",
    "MIXER": "SES MİKSERİ",
    "EXAMTIMER": "AŞAMALI DENEME",
    "HABITS": "ALIŞKANLIKLAR",
    "STREAMDECK": "KONTROL DECK"
};

function tr(lang, key) {
    if (lang === "en") {
        var EN = {
            "DAYS_UNIT": "days",
            "NOTE_BODY": "Write your note...",
            "WEEK_NUM": "WEEK",
            "TARGET_REACHED": "TARGET REACHED",
            "ADD_SUBJECT": "Add subject",
            "SEARCH": "Search...",
            "MULTI_GOALS": "MULTI COUNTDOWNS",
            "ADD_GOAL": "Add Goal",
            "GOAL_NAME": "Goal name",
            "ADD_EVENT": "Add event",
            "TODAY_SUMMARY": "TODAY SUMMARY",
            "DAILY_INTENTION": "DAILY INTENTION & PRIORITIES",
            "FOCUS_PLACEHOLDER": "Main focus today...",
            "TASK_PLACEHOLDER": "Add priority...",
            "QUESTIONS": "QUESTION COUNTER",
            "SOLVED": "SOLVED",
            "NEXT_PRAYER": "Next",
            "CALC": "CALCULATOR",
            "TOPICS": "TOPICS & SPACED REVIEW",
            "TOPIC_NAME": "Topic name...",
            "REVIEW_DUE": "Review due",
            "REVIEWED": "Reviewed",
            "WEEKLY_REPORT": "WEEKLY REPORT",
            "EXAMS": "MOCK EXAM NETS",
            "EXAM_NAME": "Exam name",
            "TARGET_NET": "Target Net",
            "NO_DATA": "No entries yet",
            "NO_HOLIDAY": "No special day",
            "ARCHIVE": "Archive",
            "ACTIVE": "Active",
            "RESTORE": "Restore",
            "YEARLY": "Yearly",
            "SYSMON": "SYSTEM MONITOR",
            "MEDIA": "MEDIA",
            "AUDIO": "AUDIO VOLUME",
            "BRIGHTNESS": "BRIGHTNESS & COLOR",
            "KDECONNECT": "KDE CONNECT",
            "AMBIENT": "AMBIENT SOUNDS",
            "MINDMAP": "MIND MAP",
            "CLIPBOARD": "CLIPBOARD",
            "POWERNET": "POWER, BT & NET",
            "MIXER": "SOUND MIXER",
            "EXAMTIMER": "EXAM STAGES",
            "HABITS": "HABITS",
            "STREAMDECK": "CONTROL DECK",
            "BOOK": "BOOK"
        };
        return EN[key] || key;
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

// Lightweight FSRS-inspired spaced repetition scheduler (1: Again, 2: Hard, 3: Good, 4: Easy)
function computeFsrsNext(card, rating) {
    var r = Math.max(1, Math.min(4, Number(rating) || 3));
    var reps = Number(card && card.reps) || 0;
    var lapses = Number(card && card.lapses) || 0;
    var stability = Math.max(0.5, Number(card && card.stability) || (Math.pow(2.2, Number(card && card.stage) || 0)));
    var difficulty = Math.max(1.0, Math.min(10.0, Number(card && card.difficulty) || 5.0));

    difficulty = Math.max(1.0, Math.min(10.0, difficulty + (3 - r) * 0.65));

    var nextDays = 1;
    var nextStage = Number(card && card.stage) || 0;
    if (r === 1) {
        lapses += 1;
        reps = 0;
        stability = Math.max(0.5, stability * 0.45);
        nextDays = 0; // Review again today
        nextStage = 0;
    } else {
        reps += 1;
        var factor = r === 2 ? 1.25 : (r === 3 ? 2.15 : 2.95);
        var diffBonus = Math.max(0.75, 1.35 - (difficulty * 0.05));
        if (reps === 1) {
            nextDays = r === 2 ? 1 : (r === 3 ? 2 : 4);
            stability = nextDays;
        } else {
            stability = Math.min(180, Math.max(1, stability * factor * diffBonus));
            nextDays = Math.max(1, Math.round(stability));
        }
        nextStage = Math.min(4, nextStage + (r >= 3 ? 1 : 0));
    }

    return {
        stage: nextStage,
        stability: Math.round(stability * 100) / 100,
        difficulty: Math.round(difficulty * 100) / 100,
        reps: reps,
        lapses: lapses,
        intervalDays: nextDays,
        nextReview: addDaysToKey(dayKey(new Date()), nextDays)
    };
}

// 52-week GitHub-style focus contribution heatmap
function buildYearHeatmap(dailyMap, weeksCount) {
    var weeks = Math.max(12, Math.min(53, Number(weeksCount) || 52));
    var map = (dailyMap && typeof dailyMap === "object") ? dailyMap : {};
    var today = new Date();
    today = new Date(today.getFullYear(), today.getMonth(), today.getDate(), 0, 0, 0, 0);
    // Align grid start to Monday (weeks - 1) weeks ago
    var dowMon = (today.getDay() + 6) % 7;
    var endSunday = new Date(today.getTime() + (6 - dowMon) * 86400000);
    var totalCells = weeks * 7;
    var startDate = new Date(endSunday.getTime() - (totalCells - 1) * 86400000);

    var cols = [];
    var activeDays = 0;
    var w, row;
    for (w = 0; w < weeks; w++) {
        var col = [];
        for (row = 0; row < 7; row++) {
            var d = new Date(startDate.getTime() + (w * 7 + row) * 86400000);
            var isFuture = d.getTime() > today.getTime();
            var k = dayKey(d);
            var sec = (!isFuture && map[k]) ? (Number(map[k].workSeconds) || 0) : 0;
            var lvl = 0;
            if (sec >= 14400) lvl = 4;      // 4h+
            else if (sec >= 7200) lvl = 3;  // 2h+
            else if (sec >= 3600) lvl = 2;  // 1h+
            else if (sec >= 300) lvl = 1;   // 5m+
            if (lvl > 0) activeDays++;
            col.push({ date: k, sec: sec, level: lvl, future: isFuture });
        }
        cols.push(col);
    }
    return { weeks: cols, activeDays: activeDays };
}

function buildMarkdownReport(dailyMap, subjectMap, questionMap, examsList, lang) {
    var isEn = lang === "en";
    var today = new Date();
    var lines = [];
    lines.push(isEn ? "# Odak HUD Weekly Study Report" : "# Odak HUD Haftalık Çalışma Raporu");
    lines.push((isEn ? "Generated: " : "Tarih: ") + dayKey(today));
    lines.push("");
    lines.push(isEn ? "## Last 7 Days" : "## Son 7 Gün");
    var totSec = 0;
    var totQ = 0;
    var subjTotals = {};
    for (var i = 6; i >= 0; i--) {
        var d = new Date(today.getFullYear(), today.getMonth(), today.getDate() - i);
        var k = dayKey(d);
        var sec = (dailyMap && dailyMap[k]) ? (Number(dailyMap[k].workSeconds) || 0) : 0;
        var q = (questionMap && Number(questionMap[k])) || 0;
        totSec += sec;
        totQ += q;
        lines.push("- **" + k + "**: " + formatDurationShort(sec, lang) + " | " + q + (isEn ? " questions" : " soru"));
        var daySub = subjectMap && subjectMap[k];
        if (daySub) {
            for (var s in daySub) {
                subjTotals[s] = (subjTotals[s] || 0) + (Number(daySub[s]) || 0);
            }
        }
    }
    lines.push("");
    lines.push((isEn ? "**Weekly Total:** " : "**Haftalık Toplam:** ") + formatDurationShort(totSec, lang) + " · " + totQ + (isEn ? " questions" : " soru"));
    lines.push("");
    lines.push(isEn ? "## Subject Breakdown" : "## Ders Dağılımı");
    for (var sn in subjTotals) {
        if (subjTotals[sn] > 0) lines.push("- " + sn + ": " + formatDurationShort(subjTotals[sn], lang));
    }
    if (examsList && examsList.length > 0) {
        lines.push("");
        lines.push(isEn ? "## Recent Mock Exams" : "## Son Deneme Sınavları");
        for (var j = 0; j < Math.min(8, examsList.length); j++) {
            var ex = examsList[j];
            lines.push("- " + (ex.date || "") + " — **" + (ex.name || "") + "**: " + ex.net + " net");
        }
    }
    return lines.join("\n");
}

function buildCsvReport(dailyMap, questionMap) {
    var lines = ["date,work_minutes,break_minutes,sessions,questions"];
    var keys = {};
    var k;
    if (dailyMap) for (k in dailyMap) keys[k] = true;
    if (questionMap) for (k in questionMap) keys[k] = true;
    var sorted = Object.keys(keys).sort();
    for (var i = 0; i < sorted.length; i++) {
        var dk = sorted[i];
        var d = (dailyMap && dailyMap[dk]) || {};
        var wm = Math.round((Number(d.workSeconds) || 0) / 60);
        var bm = Math.round((Number(d.breakSeconds) || 0) / 60);
        var sess = Number(d.sessions) || 0;
        var q = (questionMap && Number(questionMap[dk])) || 0;
        lines.push(dk + "," + wm + "," + bm + "," + sess + "," + q);
    }
    return lines.join("\n");
}
