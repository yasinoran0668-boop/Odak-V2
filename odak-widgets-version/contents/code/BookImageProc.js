.pragma library

var ERROR_REASONS = [
    "İşlem Hatası",
    "Konu Eksiği",
    "Dikkat Dağınıklığı",
    "Yorum / Yeni Nesil",
    "Süre Yetmedi"
];

var SUBJECT_COLORS = [
    "#2563eb",
    "#7c3aed",
    "#059669",
    "#d97706",
    "#dc2626",
    "#0891b2",
    "#db2777"
];

var FILTER_MODES = [
    { id: "clean_marks", tr: "Süper Temiz (Gölge + Kalem)", en: "Super Clean (Shadow + Pen)" },
    { id: "bw",          tr: "Test Kitabı (S/B Net)",      en: "Test Book (Crisp B&W)" },
    { id: "color",       tr: "Renkli Temiz",               en: "Clean Color" },
    { id: "original",    tr: "Orijinal Fotoğraf",          en: "Original Photo" }
];

// Computes a smooth 28x28 local background luminance grid using the 82nd percentile
// per cell, then returns bilinearly interpolated local background luminance.
function buildBgGrid(data, w, h) {
    var gw = 28;
    var gh = 28;
    var grid = new Array(gw * gh);
    var cellW = w / gw;
    var cellH = h / gh;

    for (var gy = 0; gy < gh; gy++) {
        var y0 = Math.floor(gy * cellH);
        var y1 = Math.min(h, Math.ceil((gy + 1) * cellH));
        var stepY = Math.max(1, Math.floor((y1 - y0) / 8));
        for (var gx = 0; gx < gw; gx++) {
            var x0 = Math.floor(gx * cellW);
            var x1 = Math.min(w, Math.ceil((gx + 1) * cellW));
            var stepX = Math.max(1, Math.floor((x1 - x0) / 8));
            var samples = [];
            for (var y = y0; y < y1; y += stepY) {
                var rowOff = y * w;
                for (var x = x0; x < x1; x += stepX) {
                    var idx = (rowOff + x) * 4;
                    samples.push(0.299 * data[idx] + 0.587 * data[idx + 1] + 0.114 * data[idx + 2]);
                }
            }
            samples.sort(function(a, b) { return a - b; });
            var bg = samples.length > 0 ? samples[Math.floor(samples.length * 0.82)] : 220;
            if (!bg || bg < 90) bg = 90;
            grid[gy * gw + gx] = bg;
        }
    }
    return { gw: gw, gh: gh, grid: grid };
}

function sampleBg(bgObj, x, y, w, h) {
    var gw = bgObj.gw;
    var gh = bgObj.gh;
    var g = bgObj.grid;
    var fx = ((x + 0.5) / Math.max(1, w)) * gw - 0.5;
    var fy = ((y + 0.5) / Math.max(1, h)) * gh - 0.5;
    if (fx < 0) fx = 0;
    if (fy < 0) fy = 0;
    if (fx > gw - 1) fx = gw - 1;
    if (fy > gh - 1) fy = gh - 1;
    var x0 = Math.floor(fx);
    var y0 = Math.floor(fy);
    var x1 = Math.min(gw - 1, x0 + 1);
    var y1 = Math.min(gh - 1, y0 + 1);
    var tx = fx - x0;
    var ty = fy - y0;

    var v00 = g[y0 * gw + x0];
    var v10 = g[y0 * gw + x1];
    var v01 = g[y1 * gw + x0];
    var v11 = g[y1 * gw + x1];
    var top = v00 + (v10 - v00) * tx;
    var bot = v01 + (v11 - v01) * tx;
    return Math.max(85, top + (bot - top) * ty);
}

// Applies the paper cleaning filter in-place on an ImageData object (from CanvasRenderingContext2D.getImageData)
function applyPaperFilterToImageData(imgData, mode, strength, removeHighlighter) {
    if (!imgData || !imgData.data) return imgData;
    var m = mode || "clean_marks";
    if (m === "original") return imgData;

    var w = imgData.width;
    var h = imgData.height;
    var data = imgData.data;
    var s = (strength === undefined || strength === null) ? 65 : Number(strength);
    var rmHi = removeHighlighter !== false;

    var bgObj = buildBgGrid(data, w, h);
    var isCleanMarks = (m === "clean_marks");
    var whiteCut = isCleanMarks ? (232 - s * 1.05) : (242 - s * 0.72);
    var blackCut = Math.min(whiteCut - 30, (isCleanMarks ? 55 : 28) + s * 0.55);
    var span = Math.max(1, whiteCut - blackCut);

    for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
            var i = (y * w + x) * 4;
            var r = data[i];
            var g = data[i + 1];
            var b = data[i + 2];
            var bgLum = sampleBg(bgObj, x, y, w, h);
            var lum = 0.299 * r + 0.587 * g + 0.114 * b;
            var norm = (lum / bgLum) * 255;
            var maxc = Math.max(r, Math.max(g, b));
            var minc = Math.min(r, Math.min(g, b));
            var chroma = maxc - minc;

            if ((isCleanMarks || rmHi) && m !== "color") {
                if (chroma > 26 && norm > 95) {
                    data[i] = 255;
                    data[i + 1] = 255;
                    data[i + 2] = 255;
                    continue;
                }
            }

            if (m === "bw" || isCleanMarks) {
                var val;
                if (norm >= whiteCut) val = 255;
                else if (norm <= blackCut) val = 10;
                else val = Math.round(10 + ((norm - blackCut) / span) * 245);
                data[i] = val;
                data[i + 1] = val;
                data[i + 2] = val;
            } else if (m === "color") {
                if (norm >= whiteCut) {
                    data[i] = 255;
                    data[i + 1] = 255;
                    data[i + 2] = 255;
                } else {
                    var scale = Math.min(2.4, 255 / bgLum);
                    data[i] = Math.min(255, Math.round(r * scale * 0.94));
                    data[i + 1] = Math.min(255, Math.round(g * scale * 0.94));
                    data[i + 2] = Math.min(255, Math.round(b * scale * 0.94));
                }
            }
        }
    }
    return imgData;
}
