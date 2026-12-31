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
    property alias cfg_pomodoroNotify: pomoNotifyBox.checked
    property alias cfg_prayerNotifyEnabled: prayerNotifyBox.checked
    property alias cfg_dailyGoalHours: dailyGoalSpin.value
    property alias cfg_weeklyGoalHours: weeklyGoalSpin.value
    property alias cfg_dailyQuestionGoal: qGoalSpin.value
    property double cfg_examTargetNet
    property alias cfg_autoDndOnFocus: autoDndBox.checked
    property alias cfg_autoFocusSound: autoSoundBox.checked
    property alias cfg_autoBreakDimEnabled: breakDimBox.checked
    property alias cfg_autoBreakDimPct: breakDimSpin.value

    Kirigami.FormLayout {
        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Pomodoro Zamanlayıcısı")
        }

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

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Çalışma & Sınav Hedefleri")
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

        QQC2.SpinBox {
            id: qGoalSpin
            Kirigami.FormData.label: i18n("Günlük Soru Hedefi:")
            from: 10
            to: 1000
            stepSize: 10
        }

        QQC2.TextField {
            Kirigami.FormData.label: i18n("Deneme Hedef Net:")
            text: String(cfg_examTargetNet)
            placeholderText: "80"
            onTextEdited: {
                var v = parseFloat(text.replace(",", "."));
                if (!isNaN(v) && v >= 0 && v <= 200) cfg_examTargetNet = v;
            }
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Bildirimler")
        }

        QQC2.CheckBox {
            id: pomoNotifyBox
            Kirigami.FormData.label: i18n("Pomodoro Bitiş Bildirimi (Toast):")
        }

        QQC2.CheckBox {
            id: prayerNotifyBox
            Kirigami.FormData.label: i18n("Ezan Vaktine 5 dk Kala Uyarı:")
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Akıllı Odak Otomasyonu (Plasma)")
        }

        QQC2.CheckBox {
            id: autoDndBox
            Kirigami.FormData.label: i18n("Rahatsız Etme (DND):")
            text: i18n("Çalışma başlayınca DND aç, mola/durunca kapat")
        }

        QQC2.CheckBox {
            id: autoSoundBox
            Kirigami.FormData.label: i18n("Sistem Bildirim Sesi:")
            text: i18n("Pomodoro / aşama geçişinde sesli uyarı çal")
        }

        QQC2.CheckBox {
            id: breakDimBox
            Kirigami.FormData.label: i18n("Mola Parlaklığı:")
            text: i18n("Mola süresince ekran parlaklığını yumuşat")
        }

        QQC2.SpinBox {
            id: breakDimSpin
            visible: breakDimBox.checked
            Kirigami.FormData.label: i18n("Mola Parlaklık Düzeyi (%):")
            from: 10
            to: 80
            stepSize: 5
        }
    }
}
