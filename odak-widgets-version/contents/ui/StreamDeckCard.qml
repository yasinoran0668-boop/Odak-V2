import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import "../code/Theme.js" as Theme
import "../code/Format.js" as Format

Item {
    id: deckCard
    required property var hud

    property bool editMode: false
    property string editingKeyId: ""
    property string pressedKeyId: ""

    readonly property var profiles: (hud.streamDeckProfiles && typeof hud.streamDeckProfiles.length === "number")
        ? hud.streamDeckProfiles : []
    readonly property var activeProfile: {
        var pid = String(hud.activeDeckProfileId || "");
        for (var i = 0; i < profiles.length; i++) {
            if (String(profiles[i].id) === pid) return profiles[i];
        }
        return profiles.length > 0 ? profiles[0] : null;
    }
    readonly property var activeKeys: (activeProfile && Array.isArray(activeProfile.keys)) ? activeProfile.keys : []
    readonly property var editingKeyObj: {
        if (!editingKeyId) return null;
        for (var i = 0; i < activeKeys.length; i++) {
            if (String(activeKeys[i].id) === editingKeyId) return activeKeys[i];
        }
        return null;
    }

    readonly property var actionCatalog: [
        { id: "focus_toggle",   tr: "Odak: Başlat / Geç",       en: "Focus: Start / Switch" },
        { id: "focus_pause",    tr: "Odak: Duraklat",           en: "Focus: Pause" },
        { id: "zen_mode",       tr: "Zen Odak Modu",            en: "Zen Focus Mode" },
        { id: "cmd_palette",    tr: "Komut Paleti (Ctrl+K)",    en: "Command Palette (Ctrl+K)" },
        { id: "daily_note",     tr: "Günlük Notu Aç",           en: "Open Daily Note" },
        { id: "capture_screen", tr: "Ekran Görüntüsü → Not",    en: "Screenshot → Note" },
        { id: "dnd_toggle",     tr: "KDE Rahatsız Etme (DND)",  en: "KDE Do Not Disturb" },
        { id: "night_light",    tr: "KDE Gece Işığı Geçişi",    en: "KDE Night Light Toggle" },
        { id: "ambient_cycle",  tr: "Çerçeve Işığı Modu Değiş", en: "Cycle RGB Frame Glow" },
        { id: "media_playpause",tr: "Medya: Oynat / Duraklat",  en: "Media: Play / Pause" },
        { id: "media_next",     tr: "Medya: Sonraki Parça",     en: "Media: Next Track" },
        { id: "media_prev",     tr: "Medya: Önceki Parça",      en: "Media: Previous Track" },
        { id: "vol_mute",       tr: "Sesi Sustur / Aç",         en: "Toggle Audio Mute" },
        { id: "amb_rain",       tr: "Ortam: Yağmur Aç/Kapat",   en: "Ambient: Rain Toggle" },
        { id: "amb_cafe",       tr: "Ortam: Kafe Aç/Kapat",     en: "Ambient: Cafe Toggle" },
        { id: "amb_fireplace",  tr: "Ortam: Şömine Aç/Kapat",   en: "Ambient: Fireplace Toggle" },
        { id: "amb_brown",      tr: "Ortam: Brown Noise",       en: "Ambient: Brown Noise" },
        { id: "amb_stop",       tr: "Ortam Seslerini Sustur",   en: "Stop Ambient Sounds" },
        { id: "sw_toggle",      tr: "Kronometre Başlat/Dur",    en: "Stopwatch Toggle" },
        { id: "tab_calculator", tr: "Sekme: Hesap Makinesi",    en: "Tab: Calculator" },
        { id: "tab_mindmap",    tr: "Sekme: Zihin Haritası",    en: "Tab: Mind Map" },
        { id: "tab_notes",      tr: "Sekme: Notlar",            en: "Tab: Notes" },
        { id: "tab_progress",   tr: "Sekme: İlerleme",          en: "Tab: Progress" },
        { id: "launch_sysmon",  tr: "KDE Sistem Monitörü Aç",   en: "Open Plasma System Monitor" },
        { id: "launch_theme",   tr: "KDE Görünüm Ayarları",     en: "Open KDE Appearance" },
        { id: "lock_screen",    tr: "Oturumu Kilitle",          en: "Lock Screen" },
        { id: "custom_cmd",     tr: "Özel Komut / Uygulama",    en: "Custom Command / App" },
        { id: "open_url",       tr: "Web Adresi Aç (URL)",      en: "Open Web URL" }
    ]

    readonly property var iconChoices: ["▶", "⏸", "☽", "🔕", "📷", "📝", "⌘", "✨", "🎵", "⏭", "🔇", "🌧", "☕", "🔥", "🌊", "🧮", "🧠", "🖥", "🔒", "⚡", "🚀", "⏱"]
    readonly property var colorChoices: ["#1ED760", "#38BDF8", "#D4AF37", "#FB923C", "#A855F7", "#EC4899", "#00E599", "#EF4444", "#93C5FD", "#64748B"]

    function openKeyEditor(k) {
        if (!k) return;
        editingKeyId = String(k.id || "");
        editLabelField.text = String(k.label || "");
        editSubField.text = String(k.sub || "");
        editParamField.text = String(k.param || "");
    }

    function commitKeyPatch(patch) {
        if (!activeProfile || !editingKeyId) return;
        hud.updateDeckKey(activeProfile.id, editingKeyId, patch);
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        // Header + profile strip + edit toggle
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: hud.tr("STREAMDECK")
                color: hud.palette.textMuted
                font.pixelSize: hud.fs(12)
                font.bold: true
                font.letterSpacing: 1.1
            }

            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: 26
                clip: true
                contentWidth: profRow.implicitWidth
                contentHeight: 26
                flickableDirection: Flickable.HorizontalFlick

                Row {
                    id: profRow
                    spacing: 4
                    height: 26

                    Repeater {
                        model: deckCard.profiles
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool sel: deckCard.activeProfile && String(deckCard.activeProfile.id) === String(modelData.id)
                            height: 24
                            width: pTxt.implicitWidth + 14
                            radius: 6
                            color: sel ? Theme.rgba(hud.palette.accent, 0.20) : hud.palette.buttonBg
                            border.width: 1
                            border.color: sel ? hud.palette.accent : hud.palette.cardBorder

                            Text {
                                id: pTxt
                                anchors.centerIn: parent
                                text: String(modelData.name || "Deck")
                                color: sel ? hud.palette.accent : hud.palette.textSecondary
                                font.pixelSize: hud.fs(10)
                                font.bold: sel
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    deckCard.editingKeyId = "";
                                    hud.selectDeckProfile(modelData.id);
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                height: 24
                width: editBtnTxt.implicitWidth + 14
                radius: 6
                color: deckCard.editMode ? hud.palette.accent : hud.palette.buttonBg
                border.width: 1
                border.color: deckCard.editMode ? hud.palette.accent : hud.palette.cardBorder

                Text {
                    id: editBtnTxt
                    anchors.centerIn: parent
                    text: deckCard.editMode
                        ? (hud.uiLang === "en" ? "Done" : "Bitti")
                        : (hud.uiLang === "en" ? "Edit" : "Düzenle")
                    color: deckCard.editMode ? hud.palette.onAccent : hud.palette.textSecondary
                    font.pixelSize: hud.fs(10)
                    font.bold: true
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        deckCard.editMode = !deckCard.editMode;
                        if (!deckCard.editMode) deckCard.editingKeyId = "";
                    }
                }
            }
        }

        // Edit toolbar (add key / reset profile)
        RowLayout {
            visible: deckCard.editMode
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: hud.uiLang === "en" ? "Tap a key to edit its command:" : "Düzenlemek için bir tuşa tıkla:"
                color: hud.palette.textMuted
                font.pixelSize: hud.fs(10)
                Layout.fillWidth: true
                elide: Text.ElideRight
            }

            Rectangle {
                height: 22
                width: addKeyTxt.implicitWidth + 12
                radius: 5
                color: Theme.rgba(hud.palette.accent, 0.16)
                border.width: 1
                border.color: hud.palette.accent
                Text {
                    id: addKeyTxt
                    anchors.centerIn: parent
                    text: hud.uiLang === "en" ? "+ Key" : "+ Tuş"
                    color: hud.palette.accent
                    font.pixelSize: hud.fs(10)
                    font.bold: true
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (deckCard.activeProfile) {
                            var newId = hud.addDeckKey(deckCard.activeProfile.id);
                            if (newId) {
                                deckCard.editingKeyId = newId;
                                Qt.callLater(function() { deckCard.openKeyEditor(deckCard.editingKeyObj); });
                            }
                        }
                    }
                }
            }

            Rectangle {
                height: 22
                width: rstTxt.implicitWidth + 12
                radius: 5
                color: hud.palette.buttonBg
                border.width: 1
                border.color: hud.palette.cardBorder
                Text {
                    id: rstTxt
                    anchors.centerIn: parent
                    text: hud.uiLang === "en" ? "Reset" : "Sıfırla"
                    color: hud.palette.textSecondary
                    font.pixelSize: hud.fs(10)
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        deckCard.editingKeyId = "";
                        hud.resetStreamDeckProfiles();
                    }
                }
            }
        }

        // Macro Keys Grid
        QQC2.ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: availableWidth
            QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

            GridLayout {
                id: keyGrid
                width: Math.max(180, parent.width)
                columns: width >= 540 ? 4 : (width >= 300 ? 4 : 2)
                columnSpacing: 7
                rowSpacing: 7

                Repeater {
                    model: deckCard.activeKeys
                    delegate: Rectangle {
                        id: keyTile
                        required property var modelData
                        readonly property string keyCol: Theme.safeHex(modelData.color || hud.palette.accent)
                        readonly property bool isEditingThis: deckCard.editMode && deckCard.editingKeyId === String(modelData.id)
                        readonly property bool isPressed: deckCard.pressedKeyId === String(modelData.id)

                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.max(58, Math.min(84, Math.round(deckCard.height * 0.24)))
                        radius: Math.max(6, Math.min(12, Number(hud.palette.cardRadius || 12) - 4))
                        color: isPressed || keyMouse.pressed
                            ? Theme.rgba(keyCol, 0.34)
                            : (keyMouse.containsMouse || isEditingThis ? Theme.rgba(keyCol, 0.20) : hud.palette.rowAlt)
                        border.width: isEditingThis ? 2 : 1
                        border.color: isEditingThis ? "#FFFFFF" : Theme.rgba(keyCol, keyMouse.containsMouse ? 0.72 : 0.36)
                        scale: keyMouse.pressed ? 0.96 : 1.0

                        Behavior on scale { NumberAnimation { duration: 90 } }

                        // Top colored accent strip
                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            height: 2
                            radius: 1
                            color: keyCol
                            opacity: 0.85
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 7
                            spacing: 2

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: String(modelData.icon || "⚡")
                                    font.pixelSize: hud.fs(15)
                                }
                                Item { Layout.fillWidth: true }
                                Rectangle {
                                    width: 6
                                    height: 6
                                    radius: 3
                                    color: keyCol
                                }
                            }

                            Text {
                                text: String(modelData.label || "")
                                color: hud.palette.textPrimary
                                font.pixelSize: hud.fs(11)
                                font.bold: true
                                font.family: hud.palette.fontMono ? "monospace" : undefined
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Text {
                                visible: String(modelData.sub || "").length > 0
                                text: String(modelData.sub || "")
                                color: hud.palette.textMuted
                                font.pixelSize: hud.fs(9)
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        MouseArea {
                            id: keyMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (deckCard.editMode) {
                                    deckCard.openKeyEditor(modelData);
                                } else {
                                    deckCard.pressedKeyId = String(modelData.id);
                                    pressClearTimer.restart();
                                    hud.dispatchDeckAction(modelData);
                                }
                            }
                        }
                    }
                }
            }
        }

        // Inline Key Editor Panel when editMode && editingKeyObj != null
        Rectangle {
            visible: deckCard.editMode && deckCard.editingKeyObj !== null
            Layout.fillWidth: true
            implicitHeight: editorCol.implicitHeight + 16
            radius: 9
            color: hud.palette.subCardBg
            border.width: 1
            border.color: hud.palette.accent

            ColumnLayout {
                id: editorCol
                anchors.fill: parent
                anchors.margins: 8
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    QQC2.TextField {
                        id: editLabelField
                        Layout.fillWidth: true
                        placeholderText: hud.uiLang === "en" ? "Label" : "Tuş adı"
                        color: hud.palette.textPrimary
                        font.pixelSize: hud.fs(11)
                        background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                        onTextEdited: deckCard.commitKeyPatch({ label: text })
                    }

                    QQC2.TextField {
                        id: editSubField
                        Layout.preferredWidth: 110
                        placeholderText: hud.uiLang === "en" ? "Sublabel" : "Alt başlık"
                        color: hud.palette.textPrimary
                        font.pixelSize: hud.fs(11)
                        background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.cardBorder }
                        onTextEdited: deckCard.commitKeyPatch({ sub: text })
                    }

                    Rectangle {
                        visible: deckCard.activeKeys.length > 1
                        width: 26
                        height: 26
                        radius: 6
                        color: Theme.rgba(hud.palette.dangerBg, 0.20)
                        border.width: 1
                        border.color: hud.palette.dangerBg
                        Text { anchors.centerIn: parent; text: "🗑"; font.pixelSize: hud.fs(11) }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (deckCard.activeProfile && deckCard.editingKeyId) {
                                    var kid = deckCard.editingKeyId;
                                    deckCard.editingKeyId = "";
                                    hud.deleteDeckKey(deckCard.activeProfile.id, kid);
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    QQC2.ComboBox {
                        id: actionCombo
                        Layout.fillWidth: true
                        model: deckCard.actionCatalog
                        textRole: hud.uiLang === "en" ? "en" : "tr"
                        currentIndex: {
                            var curAct = deckCard.editingKeyObj ? String(deckCard.editingKeyObj.action || "") : "";
                            for (var i = 0; i < deckCard.actionCatalog.length; i++) {
                                if (deckCard.actionCatalog[i].id === curAct) return i;
                            }
                            return 0;
                        }
                        onActivated: deckCard.commitKeyPatch({ action: deckCard.actionCatalog[currentIndex].id })
                    }

                    QQC2.TextField {
                        id: editParamField
                        visible: deckCard.editingKeyObj && (String(deckCard.editingKeyObj.action) === "custom_cmd" || String(deckCard.editingKeyObj.action) === "open_url")
                        Layout.fillWidth: true
                        placeholderText: (deckCard.editingKeyObj && String(deckCard.editingKeyObj.action) === "open_url")
                            ? "https://..."
                            : "konsole, dolphin, kate..."
                        color: hud.palette.textPrimary
                        font.pixelSize: hud.fs(11)
                        font.family: "monospace"
                        background: Rectangle { radius: 6; color: hud.palette.rowAlt; border.width: 1; border.color: hud.palette.accent }
                        onTextEdited: deckCard.commitKeyPatch({ param: text })
                    }
                }

                // Icon + Color swatches
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Flickable {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 24
                        clip: true
                        contentWidth: iconRow.implicitWidth
                        contentHeight: 24
                        Row {
                            id: iconRow
                            spacing: 3
                            Repeater {
                                model: deckCard.iconChoices
                                delegate: Rectangle {
                                    required property string modelData
                                    readonly property bool sel: deckCard.editingKeyObj && String(deckCard.editingKeyObj.icon) === modelData
                                    width: 22
                                    height: 22
                                    radius: 5
                                    color: sel ? Theme.rgba(hud.palette.accent, 0.28) : hud.palette.buttonBg
                                    border.width: sel ? 1 : 0
                                    border.color: hud.palette.accent
                                    Text { anchors.centerIn: parent; text: modelData; font.pixelSize: 12 }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: deckCard.commitKeyPatch({ icon: modelData })
                                    }
                                }
                            }
                        }
                    }

                    Row {
                        spacing: 3
                        Repeater {
                            model: deckCard.colorChoices
                            delegate: Rectangle {
                                required property string modelData
                                readonly property bool sel: deckCard.editingKeyObj && String(deckCard.editingKeyObj.color || "").toUpperCase() === modelData.toUpperCase()
                                width: 16
                                height: 16
                                radius: 8
                                color: modelData
                                border.width: sel ? 2 : 1
                                border.color: sel ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.25)
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: deckCard.commitKeyPatch({ color: modelData })
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Timer {
        id: pressClearTimer
        interval: 160
        repeat: false
        onTriggered: deckCard.pressedKeyId = ""
    }
}
