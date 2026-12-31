import QtQuick
import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
        name: i18n("Genel")
        icon: "configure"
        source: "configGeneral.qml"
    }
    ConfigCategory {
        name: i18n("Görünüm")
        icon: "preferences-desktop-theme"
        source: "configAppearance.qml"
    }
    ConfigCategory {
        name: i18n("Pomodoro ve Hedefler")
        icon: "appointment-soon"
        source: "configPomodoro.qml"
    }
    ConfigCategory {
        name: i18n("Konum (Hava & Ezan)")
        icon: "mark-location"
        source: "configLocation.qml"
    }
    ConfigCategory {
        name: i18n("Sistem Monitörü")
        icon: "utilities-system-monitor"
        source: "configSystem.qml"
    }
    ConfigCategory {
        name: i18n("Medya, Ses & Parlaklık")
        icon: "preferences-desktop-sound"
        source: "configMediaPower.qml"
    }
    ConfigCategory {
        name: i18n("Pano & Araçlar")
        icon: "view-grid"
        source: "configWidgets.qml"
    }
    ConfigCategory {
        name: i18n("Yedekleme (JSON)")
        icon: "document-save"
        source: "configBackup.qml"
    }
}
