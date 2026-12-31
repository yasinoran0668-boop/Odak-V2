import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_pomodoroEnabled: pomoBox.checked
    property alias cfg_pomodoroWorkMin: workSpin.value
    property alias cfg_pomodoroBreakMin: breakSpin.value
    property alias cfg_pomodoroLongBreakMin: longSpin.value
    property alias cfg_pomodoroSessionsPerSet: setSpin.value
    property alias cfg_dailyGoalHours: dailyGoalSpin.value
    property alias cfg_weeklyGoalHours: weeklyGoalSpin.value

    Kirigami.FormLayout {
        QQC2.CheckBox {
            id: pomoBox
            Kirigami.FormData.label: i18n("Pomodoro Modu:")
        }

        QQC2.SpinBox {
            id: workSpin
            Kirigami.FormData.label: i18n("Çalışma Süresi (dk):")
            from: 1
            to: 180
        }

        QQC2.SpinBox {
            id: breakSpin
            Kirigami.FormData.label: i18n("Kısa Mola (dk):")
            from: 1
            to: 60
        }

        QQC2.SpinBox {
            id: longSpin
            Kirigami.FormData.label: i18n("Uzun Mola (dk):")
            from: 1
            to: 90
        }

        QQC2.SpinBox {
            id: setSpin
            Kirigami.FormData.label: i18n("Set Başına Oturum:")
            from: 2
            to: 12
        }

        QQC2.SpinBox {
            id: dailyGoalSpin
            Kirigami.FormData.label: i18n("Günlük Hedef (saat):")
            from: 1
            to: 24
        }

        QQC2.SpinBox {
            id: weeklyGoalSpin
            Kirigami.FormData.label: i18n("Haftalık Hedef (saat):")
            from: 1
            to: 168
        }
    }
}
