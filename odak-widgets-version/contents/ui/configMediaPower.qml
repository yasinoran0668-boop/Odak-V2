import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property int cfg_mediaPollMs
    property alias cfg_mediaShowArt: artBox.checked
    property alias cfg_mediaShowExtraControls: extraCtrlBox.checked

    property int cfg_audioPollMs
    property alias cfg_audioBoostDefault: boostBox.checked
    property alias cfg_audioShowSources: micBox.checked
    property alias cfg_audioShowAppsTab: appsTabBox.checked

    property int cfg_powerPollMs
    property alias cfg_powerEnableDdcFallback: forceDdcBox.checked
    property int cfg_powerStep
    property alias cfg_powerSilentOsd: silentOsdBox.checked
    property alias cfg_powerShowNightLight: nlBox.checked
    property alias cfg_powerShowTheme: themeBox.checked
    property alias cfg_powerDarkScheme: darkField.text
    property alias cfg_powerLightScheme: lightField.text

    property int cfg_kdeConnectPollMs
    property alias cfg_kdeConnectShowBattery: kcBatBox.checked

    Kirigami.FormLayout {
        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Ortam Denetleyicisi (MPRIS)")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Yenileme Aralığı:")
            readonly property var items: [
                { text: "1 saniye", val: 1000 },
                { text: "2.5 saniye", val: 2500 },
                { text: "5 saniye", val: 5000 }
            ]
            model: items
            textRole: "text"
            currentIndex: {
                for (var i = 0; i < items.length; i++) if (items[i].val === cfg_mediaPollMs) return i;
                return 1;
            }
            onActivated: cfg_mediaPollMs = items[currentIndex].val
        }

        QQC2.CheckBox {
            id: artBox
            Kirigami.FormData.label: i18n("Albüm Kapağını Göster:")
        }

        QQC2.CheckBox {
            id: extraCtrlBox
            Kirigami.FormData.label: i18n("Karıştır / Tekrarla Tuşları:")
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Ses Düzeyi (PipeWire / PulseAudio)")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Yenileme Aralığı:")
            readonly property var items: [
                { text: "1 saniye", val: 1000 },
                { text: "2.5 saniye", val: 2500 },
                { text: "5 saniye", val: 5000 }
            ]
            model: items
            textRole: "text"
            currentIndex: {
                for (var i = 0; i < items.length; i++) if (items[i].val === cfg_audioPollMs) return i;
                return 1;
            }
            onActivated: cfg_audioPollMs = items[currentIndex].val
        }

        QQC2.CheckBox {
            id: boostBox
            Kirigami.FormData.label: i18n("Varsayılan Maks. Ses %150:")
        }

        QQC2.CheckBox {
            id: micBox
            Kirigami.FormData.label: i18n("Mikrofonları Göster:")
        }

        QQC2.CheckBox {
            id: appsTabBox
            Kirigami.FormData.label: i18n("Uygulamalar Sekmesini Göster:")
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Parlaklık ve Renk (Çoklu Monitör)")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Yenileme Aralığı:")
            readonly property var items: [
                { text: "2 saniye", val: 2000 },
                { text: "4 saniye", val: 4000 },
                { text: "10 saniye", val: 10000 }
            ]
            model: items
            textRole: "text"
            currentIndex: {
                for (var i = 0; i < items.length; i++) if (items[i].val === cfg_powerPollMs) return i;
                return 1;
            }
            onActivated: cfg_powerPollMs = items[currentIndex].val
        }

        QQC2.CheckBox {
            id: forceDdcBox
            Kirigami.FormData.label: i18n("Eski DDC/CI Yedeği (ddcutil):")
        }

        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.72
            text: i18n("Kapalı tutun: KDE Plasma 6.2+ tüm monitörleri otomatik yönetir. Açık olursa harici monitörde açılıp kapanma veya çift kayıt (BOE vb.) oluşabilir.")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Parlaklık Adımı:")
            readonly property var steps: [
                { text: "%1 (Hassas)", val: 1 },
                { text: "%5 (Hızlı)", val: 5 },
                { text: "%10", val: 10 }
            ]
            model: steps
            textRole: "text"
            currentIndex: {
                for (var i = 0; i < steps.length; i++) if (steps[i].val === cfg_powerStep) return i;
                return 1;
            }
            onActivated: cfg_powerStep = steps[currentIndex].val
        }

        QQC2.CheckBox {
            id: silentOsdBox
            Kirigami.FormData.label: i18n("Sessiz Mod (Sistem OSD Gizle):")
        }

        QQC2.CheckBox {
            id: nlBox
            Kirigami.FormData.label: i18n("Gece Işığı Satırını Göster:")
        }

        QQC2.CheckBox {
            id: themeBox
            Kirigami.FormData.label: i18n("Tema (Koyu Kip) Satırını Göster:")
        }

        QQC2.TextField {
            id: darkField
            Kirigami.FormData.label: i18n("Koyu Renk Şeması:")
            placeholderText: "BreezeDark"
        }

        QQC2.TextField {
            id: lightField
            Kirigami.FormData.label: i18n("Açık Renk Şeması:")
            placeholderText: "BreezeLight"
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("KDE Connect")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Yenileme Aralığı:")
            readonly property var items: [
                { text: "5 saniye", val: 5000 },
                { text: "10 saniye", val: 10000 },
                { text: "30 saniye", val: 30000 }
            ]
            model: items
            textRole: "text"
            currentIndex: {
                for (var i = 0; i < items.length; i++) if (items[i].val === cfg_kdeConnectPollMs) return i;
                return 0;
            }
            onActivated: cfg_kdeConnectPollMs = items[currentIndex].val
        }

        QQC2.CheckBox {
            id: kcBatBox
            Kirigami.FormData.label: i18n("Pil Yüzdesini Göster:")
        }
    }
}
