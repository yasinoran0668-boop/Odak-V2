import QtQuick
import QtQuick.Controls as QQC2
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

    Kirigami.FormLayout {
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

        QQC2.CheckBox {
            id: quoteBarBox
            Kirigami.FormData.label: i18n("Günün Sözü Çubuğu:")
        }

        QQC2.TextField {
            id: webUrlField
            Kirigami.FormData.label: i18n("Odak Web URL:")
            placeholderText: "https://..."
        }

        QQC2.TextField {
            id: bookUrlField
            Kirigami.FormData.label: i18n("Kitap Modülü URL:")
            placeholderText: "https://.../book/index.html"
        }
    }
}
