import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_dashGapPx: gapSlider.value
    property alias cfg_calcShowHistory: calcHistBox.checked
    property alias cfg_calcUseQalculate: calcQalcBox.checked
    property string cfg_calcAngleUnit
    property string cfg_calcApproxMode
    property string cfg_calcFractionMode
    property alias cfg_questionsShowQuickButtons: qQuickBox.checked
    property alias cfg_notesDefaultPreview: notesPrevBox.checked
    property alias cfg_calendarShowOfficial: calOffBox.checked
    property alias cfg_calendarShowSpecial: calSpecBox.checked
    property alias cfg_showMilliseconds: msBox.checked
    property alias cfg_showProgress: progressBox.checked
    property int cfg_weatherRefreshMin

    Kirigami.FormLayout {
        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Pano Izgarası")
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Kartlar Arası Boşluk:")
            spacing: 8
            QQC2.Slider {
                id: gapSlider
                from: 4
                to: 16
                stepSize: 1
                Layout.preferredWidth: 180
            }
            QQC2.Label {
                text: Math.round(gapSlider.value) + "px"
            }
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Hesap Makinesi (libqalculate) & Soru Sayacı")
        }

        QQC2.CheckBox {
            id: calcQalcBox
            Kirigami.FormData.label: i18n("Gelişmiş Motor (qalc):")
            text: i18n("Sembolik türev/integral, denklem, birim, döviz ve kesir desteği")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Varsayılan Açı Birimi:")
            readonly property var items: [
                { text: "Derece (DER)", val: "degrees" },
                { text: "Radyan (RAD)", val: "radians" },
                { text: "Gradyan (GRAD)", val: "gradians" }
            ]
            model: items
            textRole: "text"
            currentIndex: {
                for (var i = 0; i < items.length; i++) if (items[i].val === cfg_calcAngleUnit) return i;
                return 0;
            }
            onActivated: cfg_calcAngleUnit = items[currentIndex].val
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Sonuç Yaklaşımı:")
            readonly property var items: [
                { text: "Otomatik (İkili)", val: "auto" },
                { text: "Tam (Sembolik / Köklü)", val: "exact" },
                { text: "Yaklaşık (Ondalık)", val: "approximate" },
                { text: "Tam + Ondalık (İkili)", val: "dual" }
            ]
            model: items
            textRole: "text"
            currentIndex: {
                for (var i = 0; i < items.length; i++) if (items[i].val === cfg_calcApproxMode) return i;
                return 0;
            }
            onActivated: cfg_calcApproxMode = items[currentIndex].val
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Kesir Modu:")
            readonly property var items: [
                { text: "Otomatik", val: "auto" },
                { text: "Tam Kesir (a/b)", val: "exact" },
                { text: "Basit Kesir", val: "on" },
                { text: "Bileşik / Tam Sayılı (1 + 1/3)", val: "mixed" },
                { text: "Kapalı (Ondalık)", val: "off" }
            ]
            model: items
            textRole: "text"
            currentIndex: {
                for (var i = 0; i < items.length; i++) if (items[i].val === cfg_calcFractionMode) return i;
                return 0;
            }
            onActivated: cfg_calcFractionMode = items[currentIndex].val
        }

        QQC2.CheckBox {
            id: calcHistBox
            Kirigami.FormData.label: i18n("Hesap Makinesi Geçmişini Göster:")
        }

        QQC2.CheckBox {
            id: qQuickBox
            Kirigami.FormData.label: i18n("Soru Sayacı Hızlı Butonları:")
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Geri Sayım, Takvim & Notlar")
        }

        QQC2.CheckBox {
            id: msBox
            Kirigami.FormData.label: i18n("Geri Sayımda Salise Göster:")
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

        QQC2.CheckBox {
            id: notesPrevBox
            Kirigami.FormData.label: i18n("Notları Markdown Önizlemede Aç:")
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Hava Durumu")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Otomatik Yenileme:")
            readonly property var items: [
                { text: "10 dakika", val: 10 },
                { text: "15 dakika", val: 15 },
                { text: "30 dakika", val: 30 },
                { text: "60 dakika", val: 60 }
            ]
            model: items
            textRole: "text"
            currentIndex: {
                for (var i = 0; i < items.length; i++) if (items[i].val === cfg_weatherRefreshMin) return i;
                return 1;
            }
            onActivated: cfg_weatherRefreshMin = items[currentIndex].val
        }
    }
}
