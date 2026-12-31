.pragma library

// Safe minimal Markdown -> Qt RichText subset (escapes raw HTML first so no XSS/injection).
function escapeHtml(raw) {
    return String(raw || "")
        .replace(/&/g, "&amp;")
        .replace(/</g, "&lt;")
        .replace(/>/g, "&gt;");
}

function toRichText(raw, accentHex) {
    var accent = String(accentHex || "#00E599");
    var lines = escapeHtml(raw).split(/\r?\n/);
    var out = [];
    for (var i = 0; i < lines.length; i++) {
        var ln = lines[i];
        // Headings
        if (ln.indexOf("### ") === 0) {
            ln = "<b style='color:" + accent + ";'>" + ln.slice(4) + "</b>";
        } else if (ln.indexOf("## ") === 0) {
            ln = "<b style='font-size:13pt;color:" + accent + ";'>" + ln.slice(3) + "</b>";
        } else if (ln.indexOf("# ") === 0) {
            ln = "<b style='font-size:15pt;color:" + accent + ";'>" + ln.slice(2) + "</b>";
        } else if (/^[-*]\s+/.test(ln)) {
            ln = "• " + ln.replace(/^[-*]\s+/, "");
        } else if (/^\[x\]\s+/i.test(ln)) {
            ln = "<span style='color:" + accent + ";'>☑</span> <s>" + ln.replace(/^\[x\]\s+/i, "") + "</s>";
        } else if (/^\[\s?\]\s+/.test(ln)) {
            ln = "☐ " + ln.replace(/^\[\s?\]\s+/, "");
        }
        // Inline formatting
        ln = ln.replace(/\*\*([^*]+)\*\*/g, "<b>$1</b>");
        ln = ln.replace(/\*([^*]+)\*/g, "<i>$1</i>");
        ln = ln.replace(/`([^`]+)`/g, "<code style='color:" + accent + ";'>$1</code>");
        out.push(ln);
    }
    return out.join("<br/>");
}
