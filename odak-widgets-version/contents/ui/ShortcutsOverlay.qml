import QtQuick
import QtQuick.Layouts
import "../code/Theme.js" as Theme

Rectangle {
    id: overlay
    required property var hud

    anchors.fill: parent
    radius: 16
    color: Qt.rgba(0.015, 0.015, 0.022, 0.88)
    z: 95
    focus: visible

    Keys.onEscapePressed: hud.shortcutsOpen = false

    MouseArea {
        anchors.fill: parent
        onClicked: hud.shortcutsOpen = false
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(460, parent.width - 40)
        height: col.implicitHeight + 28
        radius: 14
        color: hud.palette.cardBg
        border.width: 1
        border.color: Theme.rgba(hud.palette.accent, 0.40)

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: col
            anchors.fill: parent
            anchors.margins: 16
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: hud.uiLang === "en" ? "KEYBOARD SHORTCUTS" : "KLAVYE KISAYOLLARI"
                    color: hud.palette.accent
                    font.pixelSize: hud.fs(13)
                    font.bold: true
                    font.letterSpacing: 1.4
                    Layout.fillWidth: true
                }
                Rectangle {
                    width: 26; height: 26; radius: 7
                    color: hud.palette.buttonBg
                    border.width: 1; border.color: hud.palette.cardBorder
                    Text { anchors.centerIn: parent; text: "×"; color: hud.palette.textPrimary; font.pixelSize: hud.fs(15) }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.shortcutsOpen = false }
                }
            }

            Repeater {
                model: [
                    { k: "Ctrl + K", d: hud.uiLang === "en" ? "Open Quick Command Palette" : "Hızlı Komut Paletini (Ara/Atla) aç" },
                    { k: "1 – 9", d: hud.uiLang === "en" ? "Switch between visible menu items" : "Görünür menü öğeleri arasında geçiş yap" },
                    { k: "Numpad / Enter", d: hud.uiLang === "en" ? "Type & evaluate in Calculator (0-9, +-*/, Del)" : "Hesap Makinesinde tuşla ve hesapla (0-9, +-*/, Del)" },
                    { k: "Z", d: hud.uiLang === "en" ? "Toggle Zen Focus mode" : "Zen Odak modunu aç/kapat" },
                    { k: "M / R (Zen)", d: hud.uiLang === "en" ? "Play/Pause media (M) or Reset timer (R) in Zen" : "Zen'de medyayı oynat/duraklat (M) veya sıfırla (R)" },
                    { k: "Space", d: hud.uiLang === "en" ? "Start / pause focus timer (Focus or Zen)" : "Odak sayacını başlat / duraklat (Odak veya Zen)" },
                    { k: "?", d: hud.uiLang === "en" ? "Show keyboard shortcuts" : "Kısayol rehberini aç/kapat" },
                    { k: "Esc", d: hud.uiLang === "en" ? "Close active overlay or Zen mode" : "Açık pencereyi, paleti veya Zen modunu kapat" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    height: 32
                    radius: 8
                    color: hud.palette.rowAlt
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        Text { text: modelData.d; color: hud.palette.textSecondary; font.pixelSize: hud.fs(12); Layout.fillWidth: true }
                        Rectangle {
                            height: 20
                            width: kLbl.implicitWidth + 14
                            radius: 5
                            color: hud.palette.buttonBg
                            border.width: 1
                            border.color: hud.palette.cardBorder
                            Text {
                                id: kLbl
                                anchors.centerIn: parent
                                text: modelData.k
                                color: hud.palette.accent
                                font.pixelSize: hud.fs(12)
                                font.bold: true
                                font.family: "monospace"
                            }
                        }
                    }
                }
            }
        }
    }
}
