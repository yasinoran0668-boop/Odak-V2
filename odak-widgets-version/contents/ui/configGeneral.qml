import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Dialogs as Dialogs
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_customTitle: titleField.text
    property alias cfg_targetTimestamp: targetField.text
    property alias cfg_startTimestamp: startField.text
    property alias cfg_hourFormat24: format24Box.checked
    property alias cfg_showQuoteBar: quoteBarBox.checked
    property alias cfg_activeSubject: subjectField.text
    property alias cfg_webAppUrl: webUrlField.text
    property alias cfg_bookUrl: bookUrlField.text
    property string cfg_language
    property string cfg_quoteArchetype
    property int cfg_quoteIntervalMinutes
    property alias cfg_compactShowProgress: compactProgBox.checked
    property string cfg_compactExtraInfo
    property string cfg_compactWheelAction

    readonly property string defaultBookUrl: "https://ais-pre-jzl6u2nsumbwphhklaxjn4-435401433926.europe-west2.run.app/book/index.html"

    Dialogs.FileDialog {
        id: htmlPicker
        title: i18n("Kitap HTML Dosyasını Seç")
        nameFilters: [i18n("HTML Dosyaları (*.html *.htm)"), i18n("Tüm Dosyalar (*)")]
        onAccepted: {
            cfg_bookUrl = selectedFile.toString();
        }
    }

    Kirigami.FormLayout {
        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Kimlik & Hedef")
        }

        QQC2.TextField {
            id: titleField
            Kirigami.FormData.label: i18n("Başlık:")
            placeholderText: "YKS"
        }

        QQC2.TextField {
            id: targetField
            Kirigami.FormData.label: i18n("Hedef Tarihi (YYYY-AA-GG):")
            placeholderText: "2027-06-20"
        }

        QQC2.TextField {
            id: startField
            Kirigami.FormData.label: i18n("Başlangıç Tarihi (YYYY-AA-GG):")
            placeholderText: "2026-09-01"
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Dil:")
            model: ["Türkçe", "English"]
            currentIndex: cfg_language === "en" ? 1 : 0
            onActivated: cfg_language = (currentIndex === 1 ? "en" : "tr")
        }

        QQC2.TextField {
            id: subjectField
            Kirigami.FormData.label: i18n("Aktif Ders:")
            placeholderText: "Matematik"
        }

        QQC2.CheckBox {
            id: format24Box
            Kirigami.FormData.label: i18n("24 Saat Biçimi:")
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Motivasyon Sözleri")
        }

        QQC2.CheckBox {
            id: quoteBarBox
            Kirigami.FormData.label: i18n("Günün Sözü Çubuğu:")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Söz Kategorisi:")
            readonly property var items: [
                { text: "Uyarlanabilir (İlerlemeye Göre)", val: "adaptive" },
                { text: "Stoacı", val: "stoic" },
                { text: "Üretken / İnşa Eden", val: "builder" },
                { text: "Kozmik / Perspektif", val: "cosmic" },
                { text: "Yoğunluk / Disiplin", val: "intensity" },
                { text: "Tüm Türkçe Arşiv (500+)", val: "archive" }
            ]
            model: items
            textRole: "text"
            currentIndex: {
                for (var i = 0; i < items.length; i++) {
                    if (items[i].val === cfg_quoteArchetype) return i;
                }
                return 0;
            }
            onActivated: cfg_quoteArchetype = items[currentIndex].val
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Söz Yenileme Aralığı:")
            readonly property var intervals: [
                { text: "1 dakika", val: 1 },
                { text: "5 dakika", val: 5 },
                { text: "10 dakika", val: 10 },
                { text: "15 dakika", val: 15 },
                { text: "30 dakika", val: 30 },
                { text: "1 saat", val: 60 },
                { text: "3 saat", val: 180 },
                { text: "6 saat", val: 360 }
            ]
            model: intervals
            textRole: "text"
            currentIndex: {
                for (var i = 0; i < intervals.length; i++) {
                    if (intervals[i].val === cfg_quoteIntervalMinutes) return i;
                }
                return 4;
            }
            onActivated: cfg_quoteIntervalMinutes = intervals[currentIndex].val
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Web & Yerel HTML Kitap")
        }

        QQC2.TextField {
            id: webUrlField
            Kirigami.FormData.label: i18n("Odak Web URL:")
            Layout.preferredWidth: 380
            placeholderText: "https://..."
        }

        ColumnLayout {
            Kirigami.FormData.label: i18n("Harici Kitap HTML (Opsiyonel):")
            spacing: 6
            Layout.fillWidth: true

            QQC2.TextField {
                id: bookUrlField
                Layout.fillWidth: true
                Layout.preferredWidth: 380
                placeholderText: "file:///home/.../yanlis-sorular-kitabim.html"
            }

            RowLayout {
                spacing: 6

                QQC2.Button {
                    text: i18n("HTML Dosyası Seç…")
                    icon.name: "document-open"
                    onClicked: htmlPicker.open()
                }

                QQC2.Button {
                    text: i18n("Varsayılan")
                    icon.name: "edit-undo"
                    onClicked: cfg_bookUrl = defaultBookUrl
                }
            }

            QQC2.Label {
                text: i18n("KİTAP düğmesi artık doğrudan HUD içinde yerel bilgisayar depolamasıyla (~/.local/share/odak-hud/book) çalışır. Eski HTML yedeğini Kitap → Yönetim sekmesinden .json olarak içe aktarabilirsin. Bu alan yalnızca harici HTML bağlantısını yedek olarak saklar.")
                wrapMode: Text.WordWrap
                opacity: 0.72
                Layout.maximumWidth: 360
                font.pixelSize: 11
            }
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Panel Kapsülü (Üst / Alt Çubuk)")
        }

        QQC2.CheckBox {
            id: compactProgBox
            Kirigami.FormData.label: i18n("Pomodoro İlerleme Çizgisi:")
            text: i18n("Panel kapsülünün altında ince ilerleme şeridi göster")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Kapsülde Ek Bilgi:")
            readonly property var items: [
                { text: "Yok (Yalnızca Zaman / Sayaç)", val: "none" },
                { text: "Çalan Medya Parçası", val: "media" },
                { text: "İşlemci & RAM Özeti", val: "sys" }
            ]
            model: items
            textRole: "text"
            currentIndex: {
                for (var i = 0; i < items.length; i++) if (items[i].val === cfg_compactExtraInfo) return i;
                return 0;
            }
            onActivated: cfg_compactExtraInfo = items[currentIndex].val
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Tekerlek Kaydırma Eylemi:")
            readonly property var items: [
                { text: "Ses Düzeyini Ayarla", val: "volume" },
                { text: "Ekran Parlaklığını Ayarla", val: "brightness" },
                { text: "Devre Dışı", val: "none" }
            ]
            model: items
            textRole: "text"
            currentIndex: {
                for (var i = 0; i < items.length; i++) if (items[i].val === cfg_compactWheelAction) return i;
                return 0;
            }
            onActivated: cfg_compactWheelAction = items[currentIndex].val
        }
    }
}
