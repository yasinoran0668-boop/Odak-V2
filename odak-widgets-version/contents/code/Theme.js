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

var THEME_PRESETS = [
    {
        id: "obsidian",
        name: "Obsidian (Koyu)",
        accent: "#00E599",
        swatches: ["#08080A", "#111114", "#1E1E22", "#00E599"]
    },
    {
        id: "liquid_glass",
        name: "Liquid Glass",
        accent: "#38BDF8",
        swatches: ["#060D1A", "#0F1D36", "#6366F1", "#38BDF8"]
    },
    {
        id: "kintsugi",
        name: "Kintsugi (Altın)",
        accent: "#D4AF37",
        swatches: ["#0D0C0A", "#191611", "#3D3118", "#D4AF37"]
    },
    {
        id: "forest",
        name: "Forest (Orman)",
        accent: "#1ED760",
        swatches: ["#04120E", "#09231B", "#064E3B", "#1ED760"]
    },
    {
        id: "pixel_retro",
        name: "Pixel Retro (CRT)",
        accent: "#4ADE80",
        swatches: ["#060B06", "#0B160C", "#14532D", "#4ADE80"]
    },
    {
        id: "afterimage",
        name: "Afterimage (Kızıl)",
        accent: "#FB923C",
        swatches: ["#11090B", "#1E1012", "#991B1B", "#FB923C"]
    },
    {
        id: "limnograph",
        name: "Limnograph (Izgara)",
        accent: "#93C5FD",
        swatches: ["#0B111C", "#131D30", "#1E293B", "#93C5FD"]
    },
    {
        id: "emerald",
        name: "Emerald Neo Focus",
        accent: "#00F08B",
        swatches: ["#061224", "#0B1C28", "#0B4F3F", "#00F08B"]
    },
    {
        id: "cyanblue",
        name: "Cyan-Blue Night",
        accent: "#00C8FF",
        swatches: ["#050C22", "#0A193B", "#0B3B9E", "#00C8FF"]
    },
    {
        id: "violet",
        name: "Violet-Indigo Study",
        accent: "#8B4DFF",
        swatches: ["#0B0718", "#171033", "#3D1D80", "#8B4DFF"]
    },
    {
        id: "amberteal",
        name: "Amber-Teal Balanced",
        accent: "#EE962E",
        swatches: ["#07181A", "#0B2C2E", "#0D5C5C", "#EE962E"]
    },
    {
        id: "ocean",
        name: "Ocean (Derin Mavi)",
        accent: "#38BDF8",
        swatches: ["#0B1330", "#142147", "#1D3566", "#38BDF8"]
    },
    {
        id: "system",
        name: "Açık (Sistem)",
        accent: "#0070F3",
        swatches: ["#F8FAFC", "#EFF3F8", "#E2E8F0", "#0070F3"]
    }
];

function defaultAccentForTheme(mode) {
    for (var i = 0; i < THEME_PRESETS.length; i++) {
        if (THEME_PRESETS[i].id === mode) return THEME_PRESETS[i].accent;
    }
    return "#00E599";
}

function buildPalette(mode, accentInput, opacityInput) {
    var accent = safeHex(accentInput);
    var alpha = Math.max(0.35, Math.min(1.0, Number(opacityInput) || 0.90));

    if (mode === "system") {
        return {
            mode: "system",
            isLight: true,
            isOcean: false,
            cardRadius: 16,
            fontMono: false,
            texture: "none",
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
            successBg: "#059669",
            warningBg: "#D97706",
            flipBg: "#1E293B",
            flipText: "#F8FAFC",
            zenBg: Qt.rgba(0.96, 0.97, 0.99, 0.98)
        };
    }

    if (mode === "liquid_glass") {
        return {
            mode: "liquid_glass",
            isLight: false,
            isOcean: true,
            cardRadius: 20,
            fontMono: false,
            texture: "prism",
            accent: accent,
            onAccent: contrastText(accent),
            cardBg: Qt.rgba(0.028, 0.050, 0.105, Math.min(alpha, 0.88)),
            subCardBg: Qt.rgba(0.060, 0.105, 0.210, 0.72),
            cardBorder: Qt.rgba(0.75, 0.90, 1.0, 0.24),
            buttonBg: Qt.rgba(0.55, 0.80, 1.0, 0.14),
            buttonHover: Qt.rgba(0.55, 0.80, 1.0, 0.24),
            rowAlt: Qt.rgba(0.70, 0.86, 1.0, 0.08),
            textPrimary: "#F0F8FF",
            textSecondary: "#B8D4F2",
            textMuted: "#7998BD",
            dangerBg: "#EF4444",
            onDanger: "#FFFFFF",
            successBg: "#10B981",
            warningBg: "#F59E0B",
            flipBg: "#10213D",
            flipText: "#F0F8FF",
            zenBg: Qt.rgba(0.020, 0.036, 0.082, 0.98)
        };
    }

    if (mode === "kintsugi") {
        return {
            mode: "kintsugi",
            isLight: false,
            isOcean: false,
            cardRadius: 14,
            fontMono: false,
            texture: "kintsugi",
            accent: accent,
            onAccent: contrastText(accent),
            cardBg: Qt.rgba(0.052, 0.046, 0.038, alpha),
            subCardBg: Qt.rgba(0.095, 0.084, 0.068, 0.90),
            cardBorder: rgba(accent, 0.34),
            buttonBg: Qt.rgba(0.26, 0.21, 0.12, 0.45),
            buttonHover: Qt.rgba(0.35, 0.28, 0.15, 0.62),
            rowAlt: rgba(accent, 0.09),
            textPrimary: "#F5EFE6",
            textSecondary: "#D4C6B0",
            textMuted: "#918370",
            dangerBg: "#DC2626",
            onDanger: "#FFFFFF",
            successBg: "#22C55E",
            warningBg: "#D4AF37",
            flipBg: "#1D1912",
            flipText: "#F5EFE6",
            zenBg: Qt.rgba(0.040, 0.035, 0.028, 0.98)
        };
    }

    if (mode === "forest") {
        return {
            mode: "forest",
            isLight: false,
            isOcean: false,
            cardRadius: 18,
            fontMono: false,
            texture: "none",
            accent: accent,
            onAccent: contrastText(accent),
            cardBg: Qt.rgba(0.018, 0.068, 0.048, alpha),
            subCardBg: Qt.rgba(0.036, 0.118, 0.084, 0.88),
            cardBorder: rgba(accent, 0.26),
            buttonBg: Qt.rgba(0.06, 0.34, 0.21, 0.40),
            buttonHover: Qt.rgba(0.08, 0.44, 0.27, 0.56),
            rowAlt: rgba(accent, 0.09),
            textPrimary: "#ECFDF5",
            textSecondary: "#A7F3D0",
            textMuted: "#64A386",
            dangerBg: "#EF4444",
            onDanger: "#FFFFFF",
            successBg: "#1ED760",
            warningBg: "#F59E0B",
            flipBg: "#0B2B1E",
            flipText: "#ECFDF5",
            zenBg: Qt.rgba(0.014, 0.052, 0.036, 0.98)
        };
    }

    if (mode === "pixel_retro") {
        return {
            mode: "pixel_retro",
            isLight: false,
            isOcean: false,
            cardRadius: 4,
            fontMono: true,
            texture: "scanline",
            accent: accent,
            onAccent: contrastText(accent),
            cardBg: Qt.rgba(0.022, 0.042, 0.024, Math.max(0.86, alpha)),
            subCardBg: Qt.rgba(0.042, 0.082, 0.046, 0.94),
            cardBorder: rgba(accent, 0.40),
            buttonBg: Qt.rgba(0.06, 0.26, 0.09, 0.55),
            buttonHover: Qt.rgba(0.10, 0.38, 0.14, 0.72),
            rowAlt: rgba(accent, 0.10),
            textPrimary: "#DCFCE7",
            textSecondary: "#86EFAC",
            textMuted: "#4D9B67",
            dangerBg: "#EF4444",
            onDanger: "#FFFFFF",
            successBg: "#22C55E",
            warningBg: "#EAB308",
            flipBg: "#0A1E0C",
            flipText: "#4ADE80",
            zenBg: Qt.rgba(0.016, 0.032, 0.018, 0.99)
        };
    }

    if (mode === "afterimage") {
        return {
            mode: "afterimage",
            isLight: false,
            isOcean: false,
            cardRadius: 16,
            fontMono: false,
            texture: "none",
            accent: accent,
            onAccent: contrastText(accent),
            cardBg: Qt.rgba(0.072, 0.032, 0.036, alpha),
            subCardBg: Qt.rgba(0.125, 0.056, 0.062, 0.90),
            cardBorder: rgba(accent, 0.28),
            buttonBg: Qt.rgba(0.45, 0.14, 0.10, 0.38),
            buttonHover: Qt.rgba(0.58, 0.19, 0.12, 0.54),
            rowAlt: rgba(accent, 0.09),
            textPrimary: "#FFF1EB",
            textSecondary: "#FECACA",
            textMuted: "#B07875",
            dangerBg: "#F43F5E",
            onDanger: "#FFFFFF",
            successBg: "#22C55E",
            warningBg: "#FB923C",
            flipBg: "#291214",
            flipText: "#FFF1EB",
            zenBg: Qt.rgba(0.054, 0.022, 0.026, 0.98)
        };
    }

    if (mode === "limnograph") {
        return {
            mode: "limnograph",
            isLight: false,
            isOcean: true,
            cardRadius: 8,
            fontMono: false,
            texture: "grid",
            accent: accent,
            onAccent: contrastText(accent),
            cardBg: Qt.rgba(0.042, 0.066, 0.110, alpha),
            subCardBg: Qt.rgba(0.072, 0.110, 0.180, 0.90),
            cardBorder: Qt.rgba(0.58, 0.72, 0.92, 0.26),
            buttonBg: Qt.rgba(0.24, 0.36, 0.58, 0.34),
            buttonHover: Qt.rgba(0.32, 0.48, 0.74, 0.50),
            rowAlt: Qt.rgba(0.58, 0.76, 1.0, 0.08),
            textPrimary: "#F1F5F9",
            textSecondary: "#CBD5E1",
            textMuted: "#7E94B2",
            dangerBg: "#EF4444",
            onDanger: "#FFFFFF",
            successBg: "#10B981",
            warningBg: "#F59E0B",
            flipBg: "#121E33",
            flipText: "#F1F5F9",
            zenBg: Qt.rgba(0.030, 0.048, 0.084, 0.98)
        };
    }

    if (mode === "emerald") {
        return {
            mode: "emerald",
            isLight: false,
            isOcean: false,
            cardRadius: 16,
            fontMono: false,
            texture: "none",
            accent: accent,
            onAccent: contrastText(accent),
            cardBg: Qt.rgba(0.024, 0.068, 0.135, alpha),
            subCardBg: Qt.rgba(0.043, 0.105, 0.155, 0.90),
            cardBorder: rgba(accent, 0.22),
            buttonBg: Qt.rgba(0.045, 0.30, 0.24, 0.42),
            buttonHover: Qt.rgba(0.055, 0.38, 0.30, 0.58),
            rowAlt: Qt.rgba(0.04, 0.26, 0.22, 0.26),
            textPrimary: "#ECFFF6",
            textSecondary: "#9ED4BE",
            textMuted: "#5C8D7B",
            dangerBg: "#EF4444",
            onDanger: "#FFFFFF",
            successBg: "#00B871",
            warningBg: "#F59E0B",
            flipBg: "#0C2229",
            flipText: "#ECFFF6",
            zenBg: Qt.rgba(0.020, 0.055, 0.110, 0.98)
        };
    }

    if (mode === "cyanblue") {
        return {
            mode: "cyanblue",
            isLight: false,
            isOcean: true,
            cardRadius: 16,
            fontMono: false,
            texture: "none",
            accent: accent,
            onAccent: contrastText(accent),
            cardBg: Qt.rgba(0.020, 0.047, 0.133, alpha),
            subCardBg: Qt.rgba(0.039, 0.098, 0.231, 0.88),
            cardBorder: rgba(accent, 0.24),
            buttonBg: Qt.rgba(0.045, 0.23, 0.62, 0.36),
            buttonHover: Qt.rgba(0.060, 0.31, 0.78, 0.52),
            rowAlt: Qt.rgba(0.06, 0.24, 0.58, 0.24),
            textPrimary: "#E8F5FF",
            textSecondary: "#9AC4F8",
            textMuted: "#5C82B8",
            dangerBg: "#EF4444",
            onDanger: "#FFFFFF",
            successBg: "#0EA5E9",
            warningBg: "#3B82F6",
            flipBg: "#0C214D",
            flipText: "#E8F5FF",
            zenBg: Qt.rgba(0.016, 0.038, 0.110, 0.98)
        };
    }

    if (mode === "violet") {
        return {
            mode: "violet",
            isLight: false,
            isOcean: false,
            cardRadius: 16,
            fontMono: false,
            texture: "none",
            accent: accent,
            onAccent: contrastText(accent),
            cardBg: Qt.rgba(0.043, 0.027, 0.094, alpha),
            subCardBg: Qt.rgba(0.090, 0.063, 0.200, 0.88),
            cardBorder: rgba(accent, 0.25),
            buttonBg: Qt.rgba(0.24, 0.11, 0.50, 0.40),
            buttonHover: Qt.rgba(0.32, 0.16, 0.65, 0.56),
            rowAlt: Qt.rgba(0.36, 0.18, 0.72, 0.20),
            textPrimary: "#F3EEFF",
            textSecondary: "#BEB0E8",
            textMuted: "#7C6CA8",
            dangerBg: "#F43F5E",
            onDanger: "#FFFFFF",
            successBg: "#8B5CF6",
            warningBg: "#A855F7",
            flipBg: "#1D1340",
            flipText: "#F3EEFF",
            zenBg: Qt.rgba(0.035, 0.022, 0.080, 0.98)
        };
    }

    if (mode === "amberteal") {
        return {
            mode: "amberteal",
            isLight: false,
            isOcean: false,
            cardRadius: 16,
            fontMono: false,
            texture: "none",
            accent: accent,
            onAccent: contrastText(accent),
            cardBg: Qt.rgba(0.027, 0.094, 0.102, alpha),
            subCardBg: Qt.rgba(0.043, 0.173, 0.180, 0.88),
            cardBorder: rgba(accent, 0.24),
            buttonBg: Qt.rgba(0.05, 0.36, 0.36, 0.44),
            buttonHover: Qt.rgba(0.07, 0.46, 0.46, 0.60),
            rowAlt: Qt.rgba(0.05, 0.35, 0.35, 0.24),
            textPrimary: "#EDF7F6",
            textSecondary: "#94C7C3",
            textMuted: "#5C8D8A",
            dangerBg: "#E11D48",
            onDanger: "#FFFFFF",
            successBg: "#14B8A6",
            warningBg: "#F59E0B",
            flipBg: "#0E3335",
            flipText: "#EDF7F6",
            zenBg: Qt.rgba(0.022, 0.078, 0.085, 0.98)
        };
    }

    if (mode === "ocean") {
        return {
            mode: "ocean",
            isLight: false,
            isOcean: true,
            cardRadius: 16,
            fontMono: false,
            texture: "none",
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
            successBg: "#10B981",
            warningBg: "#F59E0B",
            flipBg: "#101E44",
            flipText: "#EAF1FF",
            zenBg: Qt.rgba(0.032, 0.058, 0.150, 0.98)
        };
    }

    // Obsidian (default Odak palette)
    return {
        mode: "obsidian",
        isLight: false,
        isOcean: false,
        cardRadius: 16,
        fontMono: false,
        texture: "none",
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
        successBg: "#00C484",
        warningBg: "#F5A623",
        flipBg: "#1E1E24",
        flipText: "#FFFFFF",
        zenBg: Qt.rgba(0.02, 0.02, 0.028, 0.98)
    };
}

var ACCENT_PRESETS = [
    { name: "Zümrüt", hex: "#00E599" },
    { name: "Buz Mavisi", hex: "#38BDF8" },
    { name: "Kintsugi Altın", hex: "#D4AF37" },
    { name: "Orman Yeşili", hex: "#1ED760" },
    { name: "CRT Yeşili", hex: "#4ADE80" },
    { name: "Gün Batımı", hex: "#FB923C" },
    { name: "Mor", hex: "#8B4DFF" },
    { name: "Kızıl", hex: "#F43F5E" }
];

var AMBIENT_GLOW_SWATCHES = [
    "#38BDF8",
    "#1ED760",
    "#D4AF37",
    "#FB923C",
    "#A855F7",
    "#F43F5E",
    "#00E599",
    "#93C5FD"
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
