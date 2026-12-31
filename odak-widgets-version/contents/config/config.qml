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
        name: i18n("Yedekleme (JSON)")
        icon: "document-save"
        source: "configBackup.qml"
    }
}
