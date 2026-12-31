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
    property alias cfg_showMilliseconds: msBox.checked
    property alias cfg_atmosphericTint: atmosBox.checked
    property alias cfg_showProgress: progressBox.checked
    property alias cfg_calendarShowOfficial: calOffBox.checked
    property alias cfg_calendarShowSpecial: calSpecBox.checked
    property alias cfg_uiFontScale: fontScaleSlider.value
    property alias cfg_quoteFontSize: quoteFontSlider.value

    Kirigami.FormLayout {
        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Tema:")
            model: [
                { text: "Obsidian (Koyu)", val: "obsidian" },
                { text: "Ocean (Derin Mavi)", val: "ocean" },
                { text: "Açık (Sistem)", val: "system" }
            ]
            textRole: "text"
            currentIndex: cfg_themeMode === "ocean" ? 1 : cfg_themeMode === "system" ? 2 : 0
            onActivated: cfg_themeMode = model[currentIndex].val
        }

        QQC2.TextField {
            Kirigami.FormData.label: i18n("Vurgu Rengi (Hex):")
            text: cfg_accentColor
            placeholderText: "#00E599"
            onTextEdited: cfg_accentColor = text
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Hızlı Renkler:")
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
            id: msBox
            Kirigami.FormData.label: i18n("Geri Sayımda Salise Göster:")
        }

        QQC2.CheckBox {
            id: atmosBox
            Kirigami.FormData.label: i18n("Atmosferik Işıklandırma:")
        }

        QQC2.CheckBox {
            id: progressBox
            Kirigami.FormData.label: i18n("Geri Sayım İlerleme Çubuğu:")
        }

        QQC2.CheckBox {
            id: calOffBox
            Kirigami.FormData.label: i18n("Takvim: Resmi & Dini Tatiller:")
        }

        QQC2.CheckBox {
            id: calSpecBox
            Kirigami.FormData.label: i18n("Takvim: Özel Günler:")
        }
    }
}
