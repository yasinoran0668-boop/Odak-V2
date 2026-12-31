import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_cityName: cityField.text
    property double cfg_latitude
    property double cfg_longitude

    readonly property var presets: [
        { name: "İstanbul", lat: 41.0082, lon: 28.9784 },
        { name: "Ankara", lat: 39.9334, lon: 32.8597 },
        { name: "İzmir", lat: 38.4192, lon: 27.1287 },
        { name: "Bursa", lat: 40.1885, lon: 29.0610 },
        { name: "Antalya", lat: 36.8969, lon: 30.7133 },
        { name: "Konya", lat: 37.8746, lon: 32.4932 }
    ]

    Kirigami.FormLayout {
        QQC2.TextField {
            id: cityField
            Kirigami.FormData.label: i18n("Şehir Adı:")
            placeholderText: "İstanbul"
        }

        QQC2.TextField {
            Kirigami.FormData.label: i18n("Enlem (Latitude):")
            text: String(cfg_latitude)
            onTextEdited: {
                var v = parseFloat(text.replace(",", "."));
                if (!isNaN(v)) cfg_latitude = v;
            }
        }

        QQC2.TextField {
            Kirigami.FormData.label: i18n("Boylam (Longitude):")
            text: String(cfg_longitude)
            onTextEdited: {
                var v = parseFloat(text.replace(",", "."));
                if (!isNaN(v)) cfg_longitude = v;
            }
        }

        Flow {
            Kirigami.FormData.label: i18n("Hızlı Şehirler:")
            spacing: 6
            Layout.maximumWidth: 320

            Repeater {
                model: presets
                delegate: QQC2.Button {
                    required property var modelData
                    text: modelData.name
                    onClicked: {
                        cityField.text = modelData.name;
                        cfg_latitude = modelData.lat;
                        cfg_longitude = modelData.lon;
                    }
                }
            }
        }
    }
}
