.pragma library

function safeHex(raw) {
    var t = String(raw || "").trim();
    if (/^#([0-9A-Fa-f]{3}|[0-9A-Fa-f]{6})$/.test(t)) return t;
    return "#00E599";
}

function hexToRgb(hex) {
    var clean = safeHex(hex).replace("#", "");
    if (clean.length === 3) {
        clean = clean[0] + clean[0] + clean[1] + clean[1] + clean[2] + clean[2];
    }
    var num = parseInt(clean, 16);
    return {
        r: (num >> 16) & 255,
        g: (num >> 8) & 255,
        b: num & 255
    };
}

function rgba(hex, alpha) {
    var c = hexToRgb(hex);
    var a = Math.max(0, Math.min(1, Number(alpha)));
    return Qt.rgba(c.r / 255.0, c.g / 255.0, c.b / 255.0, a);
}

function contrastText(hex) {
    var c = hexToRgb(hex);
    var lum = (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) / 255.0;
    return lum > 0.55 ? "#0A0A0A" : "#FFFFFF";
}

function buildPalette(mode, accentInput, opacityInput) {
    var accent = safeHex(accentInput);
    var alpha = Math.max(0.35, Math.min(1.0, Number(opacityInput) || 0.90));
    var isLight = (mode === "system");
    var isOcean = (mode === "ocean");

    if (isLight) {
        return {
            mode: "system",
            isLight: true,
            isOcean: false,
            accent: accent,
            onAccent: contrastText(accent),
            cardBg: Qt.rgba(0.98, 0.98, 0.99, alpha),
            subCardBg: Qt.rgba(0.94, 0.95, 0.97, Math.min(1, alpha + 0.04)),
            cardBorder: Qt.rgba(0.06, 0.09, 0.16, 0.14),
            buttonBg: Qt.rgba(0.06, 0.09, 0.16, 0.08),
            buttonHover: Qt.rgba(0.06, 0.09, 0.16, 0.15),
            rowAlt: Qt.rgba(0.06, 0.09, 0.16, 0.06),
            textPrimary: "#0F172A",
            textSecondary: "#334155",
            textMuted: "#64748B",
            dangerBg: "#DC2626",
            onDanger: "#FFFFFF",
            flipBg: "#1E293B",
            flipText: "#F8FAFC"
        };
    }

    if (isOcean) {
        return {
            mode: "ocean",
            isLight: false,
            isOcean: true,
            accent: accent,
            onAccent: contrastText(accent),
            cardBg: Qt.rgba(0.043, 0.075, 0.188, alpha),
            subCardBg: Qt.rgba(0.08, 0.13, 0.28, 0.72),
            cardBorder: Qt.rgba(0.55, 0.70, 1.0, 0.20),
            buttonBg: Qt.rgba(0.70, 0.80, 1.0, 0.10),
            buttonHover: Qt.rgba(0.70, 0.80, 1.0, 0.18),
            rowAlt: Qt.rgba(0.70, 0.80, 1.0, 0.08),
            textPrimary: "#EAF1FF",
            textSecondary: "#A9B8D6",
            textMuted: "#6F82A8",
            dangerBg: "#CC3333",
            onDanger: "#FFFFFF",
            flipBg: "#101E44",
            flipText: "#EAF1FF"
        };
    }

    // Obsidian (default Odak palette)
    return {
        mode: "obsidian",
        isLight: false,
        isOcean: false,
        accent: accent,
        onAccent: contrastText(accent),
        cardBg: Qt.rgba(0.032, 0.032, 0.04, alpha),
        subCardBg: Qt.rgba(0.065, 0.065, 0.078, 0.92),
        cardBorder: Qt.rgba(1, 1, 1, 0.10),
        buttonBg: Qt.rgba(0.12, 0.12, 0.135, 0.86),
        buttonHover: Qt.rgba(0.20, 0.20, 0.22, 0.95),
        rowAlt: Qt.rgba(1, 1, 1, 0.055),
        textPrimary: "#EDEDED",
        textSecondary: "#A1A1AA",
        textMuted: "#71717A",
        dangerBg: "#CC3333",
        onDanger: "#FFFFFF",
        flipBg: "#1E1E24",
        flipText: "#FFFFFF"
    };
}

var ACCENT_PRESETS = [
    { name: "Zümrüt", hex: "#00E599" },
    { name: "Camgöbeği", hex: "#50E3C2" },
    { name: "Mavi", hex: "#0070F3" },
    { name: "Mor", hex: "#7928CA" },
    { name: "Kehribar", hex: "#F5A623" },
    { name: "Kızıl", hex: "#FF0080" },
    { name: "Beyaz", hex: "#FFFFFF" }
];

var NOTE_COLORS = [
    "#1F2937",
    "#3F2A14",
    "#14352A",
    "#1A2A4A",
    "#3B1F3A",
    "#3B1C1C"
];

// Subtle time-of-day ambient glow matching Odak Web atmospheric lighting
function atmosphericTintColor(hour, isLight) {
    var h = Number(hour);
    if (isLight) {
        if (h >= 5 && h < 9) return Qt.rgba(0.98, 0.72, 0.25, 0.08);
        if (h >= 17 && h < 20) return Qt.rgba(0.96, 0.45, 0.22, 0.08);
        if (h >= 20 || h < 5) return Qt.rgba(0.25, 0.35, 0.65, 0.08);
        return Qt.rgba(0.20, 0.65, 0.85, 0.05);
    }
    if (h >= 5 && h < 9) return Qt.rgba(0.96, 0.62, 0.16, 0.09);   // Sabah altın
    if (h >= 9 && h < 17) return Qt.rgba(0.08, 0.72, 0.65, 0.05);  // Gündüz berrak
    if (h >= 17 && h < 20) return Qt.rgba(0.96, 0.40, 0.18, 0.10); // Gün batımı kehribar
    return Qt.rgba(0.22, 0.32, 0.72, 0.10);                        // Gece derin lacivert
}

