import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import "../code/Theme.js" as Theme

KCM.SimpleKCM {
    property string cfg_themeMode
    property string cfg_accentColor
    property alias cfg_cardOpacity: opacitySlider.value
    property string cfg_digitStyle
    property string cfg_menuPosition
    property string cfg_menuItemsJson
    property alias cfg_atmosphericTint: atmosBox.checked
    property alias cfg_uiFontScale: fontScaleSlider.value
    property alias cfg_quoteFontSize: quoteFontSlider.value
    property alias cfg_autoDayNightTheme: autoThemeBox.checked
    property alias cfg_autoDayStartHour: dayHourSpin.value
    property alias cfg_autoNightStartHour: nightHourSpin.value
    property string cfg_autoDayThemePreset
    property string cfg_autoNightThemePreset
    property string cfg_ambientGlowMode
    property string cfg_ambientGlowColor
    property alias cfg_ambientGlowIntensity: glowIntensitySlider.value
    property alias cfg_ambientGlowBreathing: glowBreathingBox.checked

    readonly property var menuMeta: [
        { id: "countdown",  label: "Geri Sayım",          core: true },
        { id: "clock",      label: "Saat",                core: true },
        { id: "stopwatch",  label: "Kronometre",          core: true },
        { id: "focus",      label: "Odak",                core: true },
        { id: "calendar",   label: "Takvim",              core: true },
        { id: "notes",      label: "Notlar",              core: true },
        { id: "book",       label: "Kitap (Yanlış Sorular)", core: false },
        { id: "mindmap",    label: "Zihin Haritası",      core: false },
        { id: "dashboard",  label: "Pano",                core: true },
        { id: "progress",   label: "İlerleme",            core: true },
        { id: "streamdeck", label: "Kontrol Deck",        core: false },
        { id: "sysmon",     label: "Sistem Monitörü",     core: false },
        { id: "powernet",   label: "Güç, BT & Ağ",        core: false },
        { id: "brightness", label: "Parlaklık & Renk",    core: false },
        { id: "audio",      label: "Ses Düzeyi",          core: false },
        { id: "media",      label: "Ortam Denetleyicisi", core: false },
        { id: "mixer",      label: "Ses Mikseri",         core: false },
        { id: "clipboard",  label: "Pano Geçmişi",        core: false },
        { id: "kdeconnect", label: "KDE Connect",         core: false },
        { id: "examtimer",  label: "Aşamalı Deneme",      core: false },
        { id: "habits",     label: "Alışkanlıklar",       core: false },
        { id: "questions",  label: "Soru Sayacı",         core: false },
        { id: "calculator", label: "Hesap Makinesi",      core: false },
        { id: "weather",    label: "Hava Durumu",         core: false },
        { id: "prayer",     label: "Ezan Vakitleri",      core: false },
        { id: "today",      label: "Bugün Özeti",         core: false },
        { id: "goals",      label: "Çoklu Hedefler",      core: false },
        { id: "intentions", label: "Günlük Niyet",        core: false },
        { id: "topics",     label: "Konular & Tekrar",    core: false },
        { id: "ambient",    label: "Ortam Sesleri",       core: false }
    ]

    function metaForMenu(id) {
        for (var i = 0; i < menuMeta.length; i++) {
            if (menuMeta[i].id === id) return menuMeta[i];
        }
        return null;
    }

    function normalizedMenuList() {
        var raw = [];
        try {
            raw = JSON.parse(String(cfg_menuItemsJson || "[]"));
        } catch (e) { raw = []; }
        var out = [];
        var seen = {};
        var i;
        if (Array.isArray(raw)) {
            for (i = 0; i < raw.length; i++) {
                var item = raw[i];
                if (!item || !item.id || seen[item.id] || !metaForMenu(item.id)) continue;
                seen[item.id] = true;
                out.push({ id: String(item.id), visible: item.visible !== false });
            }
        }
        for (i = 0; i < menuMeta.length; i++) {
            if (!seen[menuMeta[i].id]) {
                out.push({ id: menuMeta[i].id, visible: true });
            }
        }
        return out;
    }

    function writeMenuList(list) {
        cfg_menuItemsJson = JSON.stringify(list);
    }

    function cfgVisibleCount() {
        var list = normalizedMenuList();
        var n = 0;
        for (var i = 0; i < list.length; i++) if (list[i].visible) n++;
        return n;
    }

    function toggleMenuItem(id, checked) {
        var list = normalizedMenuList();
        var visCount = 0;
        var i;
        for (i = 0; i < list.length; i++) if (list[i].visible) visCount++;
        if (!checked && visCount <= 1) return;
        for (i = 0; i < list.length; i++) {
            if (list[i].id === id) list[i].visible = Boolean(checked);
        }
        writeMenuList(list);
    }

    function moveMenuItem(id, delta) {
        var list = normalizedMenuList();
        var idx = -1;
        for (var i = 0; i < list.length; i++) {
            if (list[i].id === id) { idx = i; break; }
        }
        if (idx < 0) return;
        var target = Math.max(0, Math.min(list.length - 1, idx + delta));
        if (target === idx) return;
        var moved = list.splice(idx, 1)[0];
        list.splice(target, 0, moved);
        writeMenuList(list);
    }

    function moveMenuFront(id) {
        var list = normalizedMenuList();
        var idx = -1;
        for (var i = 0; i < list.length; i++) {
            if (list[i].id === id) { idx = i; break; }
        }
        if (idx <= 0) return;
        var moved = list.splice(idx, 1)[0];
        list.unshift(moved);
        writeMenuList(list);
    }

    function applyMenuPreset(mode) {
        var next = [];
        var i;
        if (mode === "core8") {
            for (i = 0; i < menuMeta.length; i++) next.push({ id: menuMeta[i].id, visible: menuMeta[i].core });
        } else if (mode === "system") {
            var sysSet = { dashboard: 1, focus: 1, clock: 1, streamdeck: 1, sysmon: 1, powernet: 1, brightness: 1, audio: 1, media: 1, clipboard: 1, kdeconnect: 1, calculator: 1 };
            for (i = 0; i < menuMeta.length; i++) next.push({ id: menuMeta[i].id, visible: Boolean(sysSet[menuMeta[i].id]) });
        } else if (mode === "study") {
            var stSet = { countdown: 1, clock: 1, stopwatch: 1, focus: 1, calendar: 1, notes: 1, book: 1, mindmap: 1, dashboard: 1, progress: 1, examtimer: 1, habits: 1, questions: 1, calculator: 1, goals: 1, intentions: 1, topics: 1, mixer: 1 };
            for (i = 0; i < menuMeta.length; i++) next.push({ id: menuMeta[i].id, visible: Boolean(stSet[menuMeta[i].id]) });
        } else {
            for (i = 0; i < menuMeta.length; i++) next.push({ id: menuMeta[i].id, visible: true });
        }
        writeMenuList(next);
    }

    function selectTheme(themeId) {
        cfg_themeMode = themeId;
        cfg_accentColor = Theme.defaultAccentForTheme(themeId);
    }

    Kirigami.FormLayout {
        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Tema & Renkler")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Tema:")
            model: Theme.THEME_PRESETS
            textRole: "name"
            currentIndex: {
                for (var i = 0; i < Theme.THEME_PRESETS.length; i++) {
                    if (Theme.THEME_PRESETS[i].id === cfg_themeMode) return i;
                }
                return 0;
            }
            onActivated: selectTheme(Theme.THEME_PRESETS[currentIndex].id)
        }

        Flow {
            Kirigami.FormData.label: i18n("Renk Paletleri:")
            Layout.fillWidth: true
            spacing: 8

            Repeater {
                model: Theme.THEME_PRESETS
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool selected: cfg_themeMode === modelData.id
                    width: Math.max(138, themeTitle.implicitWidth + 16)
                    height: 50
                    radius: 8
                    color: selected ? Qt.rgba(0.15, 0.55, 0.45, 0.16) : Qt.rgba(0.5, 0.5, 0.5, 0.08)
                    border.width: selected ? 2 : 1
                    border.color: selected ? modelData.accent : Qt.rgba(0.5, 0.5, 0.5, 0.25)

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 4

                        RowLayout {
                            spacing: 4
                            Repeater {
                                model: modelData.swatches
                                delegate: Rectangle {
                                    required property string modelData
                                    width: 14
                                    height: 14
                                    radius: 4
                                    color: modelData
                                    border.width: 1
                                    border.color: Qt.rgba(1, 1, 1, 0.22)
                                }
                            }
                            Item { Layout.fillWidth: true }
                        }

                        QQC2.Label {
                            id: themeTitle
                            text: modelData.name
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            font.bold: selected
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: selectTheme(modelData.id)
                    }
                }
            }
        }

        QQC2.TextField {
            Kirigami.FormData.label: i18n("Vurgu Rengi (Hex):")
            text: cfg_accentColor
            placeholderText: "#00E599"
            onTextEdited: cfg_accentColor = text
        }

        Flow {
            Kirigami.FormData.label: i18n("Hızlı Renkler:")
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: Theme.ACCENT_PRESETS
                delegate: Rectangle {
                    required property var modelData
                    width: 22
                    height: 22
                    radius: 11
                    color: modelData.hex
                    border.width: cfg_accentColor.toUpperCase() === modelData.hex.toUpperCase() ? 2 : 1
                    border.color: cfg_accentColor.toUpperCase() === modelData.hex.toUpperCase() ? "#FFFFFF" : "#444444"
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: cfg_accentColor = modelData.hex
                    }
                }
            }
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Opaklık:")
            spacing: 8
            QQC2.Slider {
                id: opacitySlider
                from: 0.40
                to: 1.00
                stepSize: 0.02
                Layout.preferredWidth: 180
            }
            QQC2.Label {
                text: Math.round(opacitySlider.value * 100) + "%"
            }
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("RGB Çerçeve Işığı (Ambient Glow)")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Çerçeve Işığı Modu:")
            readonly property var modes: [
                { text: "Kapalı", val: "off" },
                { text: "Tema Rengiyle Eşit", val: "theme" },
                { text: "Özel Renk", val: "custom" }
            ]
            model: modes
            textRole: "text"
            currentIndex: {
                for (var i = 0; i < modes.length; i++) if (modes[i].val === cfg_ambientGlowMode) return i;
                return 0;
            }
            onActivated: cfg_ambientGlowMode = modes[currentIndex].val
        }

        QQC2.CheckBox {
            id: glowBreathingBox
            visible: cfg_ambientGlowMode !== "off"
            Kirigami.FormData.label: i18n("Nefes Efektli Parlama:")
            text: i18n("Kenar ışığı yumuşak şekilde nabız gibi parlasın")
        }

        QQC2.TextField {
            visible: cfg_ambientGlowMode === "custom"
            Kirigami.FormData.label: i18n("Işık Rengi (Hex):")
            text: cfg_ambientGlowColor
            placeholderText: "#38BDF8"
            onTextEdited: cfg_ambientGlowColor = text
        }

        Flow {
            visible: cfg_ambientGlowMode === "custom"
            Kirigami.FormData.label: i18n("Hızlı Işık Renkleri:")
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: Theme.AMBIENT_GLOW_SWATCHES
                delegate: Rectangle {
                    required property string modelData
                    width: 22
                    height: 22
                    radius: 11
                    color: modelData
                    border.width: cfg_ambientGlowColor.toUpperCase() === modelData.toUpperCase() ? 2 : 1
                    border.color: cfg_ambientGlowColor.toUpperCase() === modelData.toUpperCase() ? "#FFFFFF" : "#444444"
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: cfg_ambientGlowColor = modelData
                    }
                }
            }
        }

        RowLayout {
            visible: cfg_ambientGlowMode !== "off"
            Kirigami.FormData.label: i18n("Işık Yoğunluğu:")
            spacing: 8
            QQC2.Slider {
                id: glowIntensitySlider
                from: 0.15
                to: 1.00
                stepSize: 0.05
                Layout.preferredWidth: 180
            }
            QQC2.Label {
                text: Math.round(glowIntensitySlider.value * 100) + "%"
            }
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Yazı Boyutu & Düzen")
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Yazı Boyutu Ölçeği:")
            spacing: 8
            QQC2.Slider {
                id: fontScaleSlider
                from: 0.85
                to: 1.40
                stepSize: 0.05
                Layout.preferredWidth: 180
            }
            QQC2.Label {
                text: Math.round(fontScaleSlider.value * 100) + "%"
            }
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Motivasyon Sözü Boyutu:")
            spacing: 8
            QQC2.Slider {
                id: quoteFontSlider
                from: 12
                to: 32
                stepSize: 1
                Layout.preferredWidth: 180
            }
            QQC2.Label {
                text: Math.round(quoteFontSlider.value) + "px"
            }
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Rakam Stili:")
            model: ["Flip Saat", "Sade Rakam"]
            currentIndex: cfg_digitStyle === "plain" ? 1 : 0
            onActivated: cfg_digitStyle = (currentIndex === 1 ? "plain" : "flip")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Menü Konumu:")
            readonly property var positions: [
                { text: "Üst", val: "top" },
                { text: "Alt", val: "bottom" },
                { text: "Sol", val: "left" },
                { text: "Sağ", val: "right" }
            ]
            model: positions
            textRole: "text"
            currentIndex: {
                for (var i = 0; i < positions.length; i++) {
                    if (positions[i].val === cfg_menuPosition) return i;
                }
                return 0;
            }
            onActivated: cfg_menuPosition = positions[currentIndex].val
        }

        QQC2.CheckBox {
            id: atmosBox
            Kirigami.FormData.label: i18n("Atmosferik Işıklandırma:")
        }

        QQC2.CheckBox {
            id: autoThemeBox
            Kirigami.FormData.label: i18n("Zamana Göre Otomatik Tema:")
            text: i18n("Gündüz açık, akşam otomatik koyu temaya geç")
        }

        RowLayout {
            visible: autoThemeBox.checked
            Kirigami.FormData.label: i18n("Gündüz / Gece Saatleri:")
            spacing: 8
            QQC2.Label { text: i18n("Gündüz:") }
            QQC2.SpinBox { id: dayHourSpin; from: 4; to: 12 }
            QQC2.Label { text: i18n("Gece:") }
            QQC2.SpinBox { id: nightHourSpin; from: 16; to: 23 }
        }

        RowLayout {
            visible: autoThemeBox.checked
            Kirigami.FormData.label: i18n("Otomatik Temalar:")
            spacing: 8
            QQC2.ComboBox {
                model: Theme.THEME_PRESETS
                textRole: "name"
                currentIndex: {
                    for (var i = 0; i < Theme.THEME_PRESETS.length; i++) if (Theme.THEME_PRESETS[i].id === cfg_autoDayThemePreset) return i;
                    return 6;
                }
                onActivated: cfg_autoDayThemePreset = Theme.THEME_PRESETS[currentIndex].id
            }
            QQC2.Label { text: "→" }
            QQC2.ComboBox {
                model: Theme.THEME_PRESETS
                textRole: "name"
                currentIndex: {
                    for (var i = 0; i < Theme.THEME_PRESETS.length; i++) if (Theme.THEME_PRESETS[i].id === cfg_autoNightThemePreset) return i;
                    return 0;
                }
                onActivated: cfg_autoNightThemePreset = Theme.THEME_PRESETS[currentIndex].id
            }
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Menü Öğeleri & Sıralama")
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Hızlı Paket:")
            spacing: 6
            QQC2.Button { text: i18n("Hepsi (" + menuMeta.length + ")"); onClicked: applyMenuPreset("all") }
            QQC2.Button { text: i18n("Ana 8 Sekme"); onClicked: applyMenuPreset("core8") }
            QQC2.Button { text: i18n("Çalışma"); onClicked: applyMenuPreset("study") }
            QQC2.Button { text: i18n("Sistem"); onClicked: applyMenuPreset("system") }
        }

        Rectangle {
            Kirigami.FormData.label: i18n("Menü Listesi:")
            Layout.fillWidth: true
            Layout.preferredHeight: 260
            radius: 6
            color: Qt.rgba(0.5, 0.5, 0.5, 0.06)
            border.width: 1
            border.color: Qt.rgba(0.5, 0.5, 0.5, 0.22)

            QQC2.ScrollView {
                anchors.fill: parent
                anchors.margins: 6
                clip: true
                contentWidth: availableWidth
                QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                ColumnLayout {
                    width: Math.max(200, parent.width)
                    spacing: 4

                    Repeater {
                        model: normalizedMenuList()
                        delegate: RowLayout {
                            id: cfgMenuRow
                            required property int index
                            required property var modelData
                            readonly property var meta: metaForMenu(modelData.id)

                            Layout.fillWidth: true
                            spacing: 6

                            QQC2.Label {
                                text: "#" + (cfgMenuRow.index + 1)
                                font.family: "monospace"
                                opacity: 0.65
                                Layout.preferredWidth: 26
                            }

                            QQC2.CheckBox {
                                checked: Boolean(cfgMenuRow.modelData.visible)
                                enabled: !(Boolean(cfgMenuRow.modelData.visible) && cfgVisibleCount() <= 1)
                                text: (cfgMenuRow.meta ? cfgMenuRow.meta.label : cfgMenuRow.modelData.id)
                                    + (cfgMenuRow.meta && !cfgMenuRow.meta.core ? "  [Çıkartma]" : "")
                                Layout.fillWidth: true
                                onToggled: toggleMenuItem(cfgMenuRow.modelData.id, checked)
                            }

                            QQC2.ToolButton {
                                text: "⇤"
                                enabled: cfgMenuRow.index > 0
                                QQC2.ToolTip.visible: hovered
                                QQC2.ToolTip.text: i18n("En Başa Al")
                                onClicked: moveMenuFront(cfgMenuRow.modelData.id)
                            }
                            QQC2.ToolButton {
                                text: "↑"
                                enabled: cfgMenuRow.index > 0
                                QQC2.ToolTip.visible: hovered
                                QQC2.ToolTip.text: i18n("Öne Al")
                                onClicked: moveMenuItem(cfgMenuRow.modelData.id, -1)
                            }
                            QQC2.ToolButton {
                                text: "↓"
                                enabled: cfgMenuRow.index < menuMeta.length - 1
                                QQC2.ToolTip.visible: hovered
                                QQC2.ToolTip.text: i18n("Geriye Al")
                                onClicked: moveMenuItem(cfgMenuRow.modelData.id, 1)
                            }
                        }
                    }
                }
            }
        }
    }
}
