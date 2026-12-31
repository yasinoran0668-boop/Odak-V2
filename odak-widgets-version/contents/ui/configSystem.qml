import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property int cfg_sysmonPollMs
    property alias cfg_sysmonSamples: samplesSlider.value
    property int cfg_sysmonColumns
    property alias cfg_sysmonShowGrid: gridBox.checked
    property alias cfg_sysmonShowFill: fillBox.checked
    property alias cfg_sysmonShowScale: scaleBox.checked
    property alias cfg_sysmonShowCpu: cpuBox.checked
    property alias cfg_sysmonShowGpu: gpuBox.checked
    property alias cfg_sysmonShowMem: memBox.checked
    property alias cfg_sysmonShowNet: netBox.checked
    property alias cfg_sysmonShowDisk: diskBox.checked

    Kirigami.FormLayout {
        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Güncelleme & Grafik")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Yenileme Hızı:")
            readonly property var items: [
                { text: "0.5 saniye (Çok Hızlı)", val: 500 },
                { text: "1 saniye (Önerilen)", val: 1000 },
                { text: "2 saniye (Dengeli)", val: 2000 },
                { text: "5 saniye (Düşük Yük)", val: 5000 }
            ]
            model: items
            textRole: "text"
            currentIndex: {
                for (var i = 0; i < items.length; i++) if (items[i].val === cfg_sysmonPollMs) return i;
                return 1;
            }
            onActivated: cfg_sysmonPollMs = items[currentIndex].val
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Grafik Veri Noktası:")
            spacing: 8
            QQC2.Slider {
                id: samplesSlider
                from: 20
                to: 80
                stepSize: 5
                Layout.preferredWidth: 180
            }
            QQC2.Label {
                text: Math.round(samplesSlider.value)
            }
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Sütun Sayısı:")
            readonly property var cols: [
                { text: "Otomatik (Kart Genişliğine Göre)", val: 0 },
                { text: "2 Sütun", val: 2 },
                { text: "3 Sütun", val: 3 },
                { text: "4 Sütun", val: 4 }
            ]
            model: cols
            textRole: "text"
            currentIndex: {
                for (var i = 0; i < cols.length; i++) if (cols[i].val === cfg_sysmonColumns) return i;
                return 0;
            }
            onActivated: cfg_sysmonColumns = cols[currentIndex].val
        }

        QQC2.CheckBox {
            id: gridBox
            Kirigami.FormData.label: i18n("Izgara Çizgileri:")
        }

        QQC2.CheckBox {
            id: fillBox
            Kirigami.FormData.label: i18n("Grafik Altı Dolgu:")
        }

        QQC2.CheckBox {
            id: scaleBox
            Kirigami.FormData.label: i18n("Min / Maks Ölçek Etiketleri:")
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Gösterilecek Sensör Grupları")
        }

        QQC2.CheckBox {
            id: cpuBox
            Kirigami.FormData.label: i18n("CPU (Kullanım, Sıcaklık, Frekans):")
        }

        QQC2.CheckBox {
            id: gpuBox
            Kirigami.FormData.label: i18n("GPU (Kullanım, Sıcaklık, Frekans):")
        }

        QQC2.CheckBox {
            id: memBox
            Kirigami.FormData.label: i18n("Bellek (RAM & Takas):")
        }

        QQC2.CheckBox {
            id: netBox
            Kirigami.FormData.label: i18n("Ağ (İndirme, Yükleme, Toplam):")
        }

        QQC2.CheckBox {
            id: diskBox
            Kirigami.FormData.label: i18n("Disk Kullanımı (/):")
        }
    }
}
