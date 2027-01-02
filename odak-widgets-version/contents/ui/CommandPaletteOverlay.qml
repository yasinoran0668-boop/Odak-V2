import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import "../code/Theme.js" as Theme

Rectangle {
    id: cmdPalette
    required property var hud

    anchors.fill: parent
    radius: 16
    color: Qt.rgba(0.015, 0.015, 0.024, 0.84)
    z: 98
    focus: visible

    property string query: ""
    property int selectedIndex: 0

    onVisibleChanged: {
        if (visible) {
            query = "";
            selectedIndex = 0;
            Qt.callLater(function() {
                cmdSearch.text = "";
                cmdSearch.forceActiveFocus();
            });
        }
    }

    readonly property var allCommands: {
        var isEn = hud.uiLang === "en";
        var out = [];
        var i;

        // 1. Pano / Dashboard Profiles
        var profs = (hud.dashboardProfiles && typeof hud.dashboardProfiles.length === "number") ? hud.dashboardProfiles : [];
        for (i = 0; i < profs.length; i++) {
            var p = profs[i];
            if (!p || !p.id) continue;
            out.push({
                cat: isEn ? "PROFILE" : "PROFİL",
                title: (isEn ? "Switch Profile: " : "Pano Profili: ") + String(p.name || ""),
                sub: isEn ? "Apply Pano layout" : "Pano düzenini uygula",
                kind: "profile",
                payload: String(p.id)
            });
        }

        // 2. Quick Actions & Templates
        out.push({
            cat: isEn ? "ACTION" : "EYLEM",
            title: isEn ? "Open Book (Local Mistake Book & Notes)" : "Kitabı Aç (Yerel Yanlış Sorular & Notlar)",
            sub: "~/.local/share/odak-hud/book",
            kind: "tab",
            payload: "book"
        });
        out.push({
            cat: isEn ? "ACTION" : "EYLEM",
            title: isEn ? "Open Daily Note (Today)" : "Bugünün Günlük Notunu Aç",
            sub: "Logseq · [[Wikilinks]]",
            kind: "action",
            payload: "dailyNote"
        });
        out.push({
            cat: isEn ? "ACTION" : "EYLEM",
            title: isEn ? "Capture Screenshot → Note (Spectacle)" : "Ekran Görüntüsü Al → Nota Ekle",
            sub: "Spectacle",
            kind: "action",
            payload: "captureScreen"
        });
        out.push({
            cat: isEn ? "TEMPLATE" : "ŞABLON",
            title: isEn ? "New Note Template: Study / Cornell" : "Not Şablonu: Ders Notu (Cornell)",
            sub: isEn ? "Insert structured headings" : "Hazır ders başlıkları oluştur",
            kind: "tpl",
            payload: "cornell"
        });
        out.push({
            cat: isEn ? "TEMPLATE" : "ŞABLON",
            title: isEn ? "New Note Template: Wrong Question" : "Not Şablonu: Yanlış Soru Analizi",
            sub: "#yanlış_soru",
            kind: "tpl",
            payload: "mistake"
        });
        out.push({
            cat: isEn ? "TEMPLATE" : "ŞABLON",
            title: isEn ? "New Note Template: Exam Analysis" : "Not Şablonu: Deneme Analizi",
            sub: "#deneme",
            kind: "tpl",
            payload: "exam"
        });
        out.push({
            cat: isEn ? "ACTION" : "EYLEM",
            title: isEn ? "Toggle Zen Focus Mode" : "Zen Odak Modunu Aç / Kapat",
            sub: "Z",
            kind: "action",
            payload: "zen"
        });
        out.push({
            cat: isEn ? "ACTION" : "EYLEM",
            title: isEn ? "Start / Pause Focus Timer" : "Odak Sayacını Başlat / Duraklat",
            sub: "Space",
            kind: "action",
            payload: "toggleFocus"
        });
        out.push({
            cat: isEn ? "ACTION" : "EYLEM",
            title: isEn ? "Customize Top/Side Menu" : "Menü Öğelerini Özelleştir",
            sub: isEn ? "Show, hide or reorder tabs" : "Sekme ve widget sırasını düzenle",
            kind: "action",
            payload: "menuEdit"
        });
        out.push({
            cat: isEn ? "THEME" : "TEMA",
            title: isEn ? "Cycle RGB Ambient Frame Glow" : "Çerçeve Işığı Modunu Değiştir (RGB)",
            sub: isEn ? "Off / Theme Sync / Custom" : "Kapalı / Tema Rengi / Özel",
            kind: "action",
            payload: "ambientCycle"
        });
        var presets = Theme.THEME_PRESETS || [];
        for (i = 0; i < presets.length; i++) {
            out.push({
                cat: isEn ? "THEME" : "TEMA",
                title: (isEn ? "Theme: " : "Tema: ") + String(presets[i].name || ""),
                sub: String(presets[i].accent || ""),
                kind: "theme",
                payload: String(presets[i].id || "")
            });
        }

        // 3. Calculator CAS & Conversion Quick Presets
        var calcPresets = [
            { t: "türev(x^3 + sin(x); x)", d: isEn ? "Derivative template" : "Türev hesaplama şablonu" },
            { t: "integral(x^2; 0; 3)",    d: isEn ? "Definite integral template" : "Belirli integral şablonu" },
            { t: "çöz(x^2 - 5x + 6 = 0; x)", d: isEn ? "Solve quadratic equation" : "Denklem çözme şablonu" },
            { t: "100 USD -> TL",          d: isEn ? "Currency conversion" : "Döviz çevirici" }
        ];
        for (i = 0; i < calcPresets.length; i++) {
            out.push({
                cat: isEn ? "CALC" : "HESAP",
                title: calcPresets[i].t,
                sub: calcPresets[i].d,
                kind: "calc",
                payload: calcPresets[i].t
            });
        }

        // 4. All Tabs & Standalone Widgets from menuCatalog
        var cat = (hud.menuCatalog && typeof hud.menuCatalog.length === "number") ? hud.menuCatalog : [];
        for (i = 0; i < cat.length; i++) {
            var m = cat[i];
            if (!m || !m.id) continue;
            out.push({
                cat: isEn ? "VIEW" : "SEKMELER",
                title: hud.tr(m.key),
                sub: String(m.id),
                kind: "tab",
                payload: String(m.id)
            });
        }

        return out;
    }

    readonly property var filteredCommands: {
        var q = String(query || "").trim().toLowerCase();
        if (!q) return allCommands.slice(0, 14);
        var out = [];
        for (var i = 0; i < allCommands.length; i++) {
            var item = allCommands[i];
            var hay = (item.cat + " " + item.title + " " + item.sub + " " + item.payload).toLowerCase();
            if (hay.indexOf(q) >= 0) {
                out.push(item);
                if (out.length >= 14) break;
            }
        }
        return out;
    }

    function executeItem(item) {
        if (!item) return;
        hud.commandPaletteOpen = false;
        if (item.kind === "tab") {
            hud.openTabById(item.payload);
        } else if (item.kind === "profile") {
            hud.applyDashboardProfileById(item.payload);
            hud.openTabById("dashboard");
        } else if (item.kind === "tpl") {
            hud.applyNoteTemplate(item.payload);
        } else if (item.kind === "calc") {
            hud.setCalcExpr(item.payload, true, true);
            hud.openTabById("calculator");
        } else if (item.kind === "theme") {
            hud.applyThemePreset(item.payload);
        } else if (item.kind === "action") {
            if (item.payload === "dailyNote") hud.openOrCreateDailyNote();
            else if (item.payload === "captureScreen") hud.captureNoteScreenshot(hud.activeNoteId);
            else if (item.payload === "zen") hud.zenOpen = !hud.zenOpen;
            else if (item.payload === "toggleFocus") hud.toggleFocus();
            else if (item.payload === "menuEdit") hud.menuCustomizerOpen = true;
            else if (item.payload === "ambientCycle") hud.cycleAmbientGlowMode();
        }
    }

    Keys.onEscapePressed: hud.commandPaletteOpen = false

    MouseArea {
        anchors.fill: parent
        onClicked: hud.commandPaletteOpen = false
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 44
        width: Math.min(540, parent.width - 36)
        height: Math.min(parent.height - 80, palCol.implicitHeight + 24)
        radius: 14
        color: hud.palette.cardBg
        border.width: 1
        border.color: hud.palette.accent

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: palCol
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "⌘K"
                    color: hud.palette.accent
                    font.pixelSize: hud.fs(12)
                    font.bold: true
                    font.family: "monospace"
                }

                QQC2.TextField {
                    id: cmdSearch
                    Layout.fillWidth: true
                    height: 34
                    placeholderText: hud.uiLang === "en"
                        ? "Jump to tab, profile, note template, or formula..."
                        : "Sekmeye, Pano profiline, şablona veya formüle atla..."
                    color: hud.palette.textPrimary
                    font.pixelSize: hud.fs(13)
                    background: Rectangle {
                        radius: 8
                        color: hud.palette.rowAlt
                        border.width: 1
                        border.color: hud.palette.accent
                    }
                    onTextChanged: {
                        cmdPalette.query = text;
                        cmdPalette.selectedIndex = 0;
                    }
                    onAccepted: {
                        var list = cmdPalette.filteredCommands;
                        if (list.length > 0) {
                            var idx = Math.max(0, Math.min(list.length - 1, cmdPalette.selectedIndex));
                            cmdPalette.executeItem(list[idx]);
                        }
                    }
                    Keys.onPressed: function(ev) {
                        var len = cmdPalette.filteredCommands.length;
                        if (ev.key === Qt.Key_Down && len > 0) {
                            cmdPalette.selectedIndex = (cmdPalette.selectedIndex + 1) % len;
                            ev.accepted = true;
                        } else if (ev.key === Qt.Key_Up && len > 0) {
                            cmdPalette.selectedIndex = (cmdPalette.selectedIndex - 1 + len) % len;
                            ev.accepted = true;
                        } else if (ev.key === Qt.Key_Escape) {
                            hud.commandPaletteOpen = false;
                            ev.accepted = true;
                        }
                    }
                }

                Rectangle {
                    width: 28; height: 28; radius: 7; color: hud.palette.buttonBg
                    Text { anchors.centerIn: parent; text: "×"; color: hud.palette.textSecondary; font.pixelSize: hud.fs(14) }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.commandPaletteOpen = false }
                }
            }

            ListView {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(310, Math.max(60, contentHeight))
                clip: true
                spacing: 4
                model: cmdPalette.filteredCommands
                currentIndex: cmdPalette.selectedIndex

                delegate: Rectangle {
                    required property int index
                    required property var modelData
                    readonly property bool sel: index === cmdPalette.selectedIndex
                    width: ListView.view.width
                    height: 38
                    radius: 8
                    color: sel || rowHover.containsMouse ? Theme.rgba(hud.palette.accent, 0.18) : hud.palette.rowAlt
                    border.width: 1
                    border.color: sel ? hud.palette.accent : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Rectangle {
                            height: 20
                            width: catTxt.implicitWidth + 10
                            radius: 5
                            color: Theme.rgba(hud.palette.accent, 0.14)
                            Text {
                                id: catTxt
                                anchors.centerIn: parent
                                text: modelData.cat
                                color: hud.palette.accent
                                font.pixelSize: hud.fs(9)
                                font.bold: true
                            }
                        }

                        Text {
                            text: modelData.title
                            color: hud.palette.textPrimary
                            font.pixelSize: hud.fs(12)
                            font.bold: sel
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }

                        Text {
                            text: modelData.sub
                            color: hud.palette.textMuted
                            font.pixelSize: hud.fs(10)
                            elide: Text.ElideRight
                            Layout.maximumWidth: 160
                        }
                    }

                    MouseArea {
                        id: rowHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: cmdPalette.selectedIndex = index
                        onClicked: cmdPalette.executeItem(modelData)
                    }
                }
            }
        }
    }
}
