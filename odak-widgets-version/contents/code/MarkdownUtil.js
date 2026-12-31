.pragma library

// Safe minimal Markdown -> Qt RichText subset (escapes raw HTML first so no XSS/injection).
function escapeHtml(raw) {
    return String(raw || "")
        .replace(/&/g, "&amp;")
        .replace(/</g, "&lt;")
        .replace(/>/g, "&gt;");
}

function extractWikilinks(raw) {
    var src = String(raw || "");
    var re = /\[\[([^\]\n]+)\]\]/g;
    var out = [];
    var seen = {};
    var m;
    while ((m = re.exec(src)) !== null) {
        var title = String(m[1] || "").split("|")[0].trim();
        if (title && !seen[title]) {
            seen[title] = true;
            out.push(title);
        }
    }
    return out;
}

function extractImages(raw) {
    var src = String(raw || "");
    var re = /!\[([^\]]*)\]\(([^)\n]+)\)/g;
    var out = [];
    var m;
    while ((m = re.exec(src)) !== null) {
        var url = String(m[2] || "").trim();
        if (url.indexOf("file://") === 0 || url.indexOf("/") === 0) {
            out.push({
                alt: String(m[1] || "").trim(),
                url: url.indexOf("/") === 0 ? ("file://" + url) : url
            });
        }
    }
    return out;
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
        // Image markdown placeholder badge inside rich text (actual image rendered below)
        ln = ln.replace(/!\[([^\]]*)\]\(([^)\n]+)\)/g, function(_, alt) {
            return "<span style='color:" + accent + ";'>🖼 [" + (alt || "Ekran Görüntüsü") + "]</span>";
        });
        // [[Wikilinks]] clickable links
        ln = ln.replace(/\[\[([^\]\n]+)\]\]/g, function(_, rawLink) {
            var parts = String(rawLink).split("|");
            var clean = parts[0].trim();
            var disp = (parts.length > 1 && parts[1].trim()) ? parts[1].trim() : clean;
            return "<a href='note:" + encodeURIComponent(clean) + "' style='color:" + accent + ";text-decoration:none;font-weight:bold;'>[[" + disp + "]]</a>";
        });
        // Inline formatting
        ln = ln.replace(/\*\*([^*]+)\*\*/g, "<b>$1</b>");
        ln = ln.replace(/\*([^*]+)\*/g, "<i>$1</i>");
        ln = ln.replace(/`([^`]+)`/g, "<code style='color:" + accent + ";'>$1</code>");
        // #tags
        ln = ln.replace(/(^|\s)(#[a-zA-Z0-9çğıöşüÇĞİÖŞÜ_-]+)/g, "$1<span style='color:" + accent + ";'>$2</span>");
        out.push(ln);
    }
    return out.join("<br/>");
}
