// Turkish public holidays, religious festivals and special days.
//
// Fixed-date days repeat every year. The religious festivals follow the lunar calendar and move
// about 11 days earlier each year, so they are listed per year from the Diyanet calendar.
// To add a year: copy the 2027 block, change the dates, and extend RELIGIOUS_YEARS.

var RELIGIOUS_YEARS = [2026, 2027];

var fixedOfficial = [
    { m: 1, d: 1, tr: "Yılbaşı", en: "New Year's Day" },
    { m: 4, d: 23, tr: "Ulusal Egemenlik ve Çocuk Bayramı", en: "National Sovereignty and Children's Day" },
    { m: 5, d: 1, tr: "Emek ve Dayanışma Günü", en: "Labour and Solidarity Day" },
    { m: 5, d: 19, tr: "Atatürk'ü Anma, Gençlik ve Spor Bayramı", en: "Commemoration of Atatürk, Youth and Sports Day" },
    { m: 7, d: 15, tr: "Demokrasi ve Milli Birlik Günü", en: "Democracy and National Unity Day" },
    { m: 8, d: 30, tr: "Zafer Bayramı", en: "Victory Day" },
    { m: 10, d: 28, tr: "Cumhuriyet Bayramı arifesi (yarım gün)", en: "Republic Day eve (half day)" },
    { m: 10, d: 29, tr: "Cumhuriyet Bayramı", en: "Republic Day" }
];

var fixedSpecial = [
    { m: 2, d: 14, tr: "Sevgililer Günü", en: "Valentine's Day" },
    { m: 3, d: 8, tr: "Dünya Kadınlar Günü", en: "International Women's Day" },
    { m: 11, d: 10, tr: "Atatürk'ü Anma Günü", en: "Atatürk Commemoration Day" },
    { m: 11, d: 24, tr: "Öğretmenler Günü", en: "Teachers' Day" }
];

function fest(m, d, trName, enName) { return { m: m, d: d, tr: trName, en: enName }; }

var RAMADAN = { tr: "Ramazan Bayramı", en: "Eid al-Fitr" };
var SACRIFICE = { tr: "Kurban Bayramı", en: "Eid al-Adha" };

function eve(m, d, f) { return fest(m, d, f.tr + " arifesi (yarım gün)", f.en + " eve (half day)"); }
function day(m, d, n, f) { return fest(m, d, f.tr + " " + n + ". gün", f.en + " day " + n); }

// Source: Diyanet religious days calendar
var religious = {
    2026: [
        eve(3, 19, RAMADAN), day(3, 20, 1, RAMADAN), day(3, 21, 2, RAMADAN), day(3, 22, 3, RAMADAN),
        eve(5, 26, SACRIFICE), day(5, 27, 1, SACRIFICE), day(5, 28, 2, SACRIFICE), day(5, 29, 3, SACRIFICE), day(5, 30, 4, SACRIFICE)
    ],
    2027: [
        eve(3, 8, RAMADAN), day(3, 9, 1, RAMADAN), day(3, 10, 2, RAMADAN), day(3, 11, 3, RAMADAN),
        eve(5, 15, SACRIFICE), day(5, 16, 1, SACRIFICE), day(5, 17, 2, SACRIFICE), day(5, 18, 3, SACRIFICE), day(5, 19, 4, SACRIFICE)
    ]
};

// Day of the month of the n-th given weekday (0 = Sunday) in a month (month0 is 0-based)
function nthWeekday(year, month0, weekday, n) {
    var first = new Date(year, month0, 1).getDay();
    return 1 + ((weekday - first + 7) % 7) + (n - 1) * 7;
}

function pick(entry, lang) {
    return lang === "tr" ? entry.tr : entry.en;
}

// month is 1-12. Returns the names of public holidays and special days on that date.
function forDate(year, month, dayOfMonth, lang, showOfficial, showSpecial) {
    var official = [];
    var special = [];
    var i;

    if (showOfficial) {
        for (i = 0; i < fixedOfficial.length; ++i) {
            if (fixedOfficial[i].m === month && fixedOfficial[i].d === dayOfMonth) {
                official.push(pick(fixedOfficial[i], lang));
            }
        }
        var list = religious[year] || [];
        for (i = 0; i < list.length; ++i) {
            if (list[i].m === month && list[i].d === dayOfMonth) {
                official.push(pick(list[i], lang));
            }
        }
    }

    if (showSpecial) {
        for (i = 0; i < fixedSpecial.length; ++i) {
            if (fixedSpecial[i].m === month && fixedSpecial[i].d === dayOfMonth) {
                special.push(pick(fixedSpecial[i], lang));
            }
        }
        if (month === 5 && dayOfMonth === nthWeekday(year, 4, 0, 2)) {
            special.push(lang === "tr" ? "Anneler Günü" : "Mother's Day");
        }
        if (month === 6 && dayOfMonth === nthWeekday(year, 5, 0, 3)) {
            special.push(lang === "tr" ? "Babalar Günü" : "Father's Day");
        }
    }

    return { official: official, special: special };
}

export { forDate };
