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
    property alias cfg_atmosphericTint: atmosBox.checked
    property alias cfg_uiFontScale: fontScaleSlider.value
    property alias cfg_quoteFontSize: quoteFontSlider.value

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
    }
}
