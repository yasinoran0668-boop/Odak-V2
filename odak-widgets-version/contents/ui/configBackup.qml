import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: backupPage

    // Plasmoid config bindings (auto-loaded/saved on Apply/OK)
    property string cfg_notesJson
    property string cfg_goalsJson
    property string cfg_examsJson
    property string cfg_eventsJson
    property string cfg_intentionsJson
    property string cfg_questionLogJson
    property string cfg_topicsJson
    property string cfg_dailyLogsJson
    property string cfg_subjectLogJson
    property string cfg_subjectsJson
    property string cfg_dashboardLayoutJson
    property string cfg_dashboardProfilesJson

    property string statusText: ""
    property bool statusIsError: false

    function safeParse(raw, fallback) {
        try {
            var v = JSON.parse(raw || "");
            return v === null || v === undefined ? fallback : v;
        } catch (e) {
            return fallback;
        }
    }

    function exportBackup() {
        var payload = {
            version: "2.2.0",
            exportedAt: new Date().toISOString(),
            data: {
                notesJson: safeParse(cfg_notesJson, []),
                goalsJson: safeParse(cfg_goalsJson, []),
                examsJson: safeParse(cfg_examsJson, []),
                eventsJson: safeParse(cfg_eventsJson, []),
                intentionsJson: safeParse(cfg_intentionsJson, { date: "", focus: "", priorities: [] }),
                questionLogJson: safeParse(cfg_questionLogJson, {}),
                topicsJson: safeParse(cfg_topicsJson, []),
                dailyLogsJson: safeParse(cfg_dailyLogsJson, {}),
                subjectLogJson: safeParse(cfg_subjectLogJson, {}),
                subjectsJson: safeParse(cfg_subjectsJson, []),
                dashboardLayoutJson: safeParse(cfg_dashboardLayoutJson, []),
                dashboardProfilesJson: safeParse(cfg_dashboardProfilesJson, [])
            }
        };
        jsonArea.text = JSON.stringify(payload, null, 2);
        statusIsError = false;
        statusText = i18n("Yedek oluşturuldu (%1 karakter). Kopyalayıp güvenle saklayabilirsiniz.", jsonArea.text.length);
    }

    function copyAll() {
        if (!jsonArea.text.trim()) {
            statusIsError = true;
            statusText = i18n("Önce 'Yedek Oluştur' düğmesine basın veya JSON yapıştırın.");
            return;
        }
        jsonArea.selectAll();
        jsonArea.copy();
        statusIsError = false;
        statusText = i18n("Tüm JSON metni panoya kopyalandı.");
    }

    function restoreBackup() {
        var raw = jsonArea.text.trim();
        if (!raw) {
            statusIsError = true;
            statusText = i18n("Geri yüklemek için önce geçerli bir JSON yedeği yapıştırın.");
            return;
        }
        var parsed;
        try {
            parsed = JSON.parse(raw);
        } catch (e) {
            statusIsError = true;
            statusText = i18n("Geçersiz JSON formatı: %1", e.toString());
            return;
        }
        var d = (parsed && parsed.data && typeof parsed.data === "object") ? parsed.data : parsed;
        if (!d || typeof d !== "object") {
            statusIsError = true;
            statusText = i18n("JSON içinde geçerli yedek verisi bulunamadı.");
            return;
        }

        var restored = 0;
        function applyField(key, setter) {
            if (Object.prototype.hasOwnProperty.call(d, key) && d[key] !== undefined && d[key] !== null) {
                var val = typeof d[key] === "string" ? d[key] : JSON.stringify(d[key]);
                setter(val);
                restored += 1;
            }
        }

        applyField("notesJson", function(v) { cfg_notesJson = v; });
        applyField("goalsJson", function(v) { cfg_goalsJson = v; });
        applyField("examsJson", function(v) { cfg_examsJson = v; });
        applyField("eventsJson", function(v) { cfg_eventsJson = v; });
        applyField("intentionsJson", function(v) { cfg_intentionsJson = v; });
        applyField("questionLogJson", function(v) { cfg_questionLogJson = v; });
        applyField("topicsJson", function(v) { cfg_topicsJson = v; });
        applyField("dailyLogsJson", function(v) { cfg_dailyLogsJson = v; });
        applyField("subjectLogJson", function(v) { cfg_subjectLogJson = v; });
        applyField("subjectsJson", function(v) { cfg_subjectsJson = v; });
        applyField("dashboardLayoutJson", function(v) { cfg_dashboardLayoutJson = v; });
        applyField("dashboardProfilesJson", function(v) { cfg_dashboardProfilesJson = v; });

        if (restored === 0) {
            statusIsError = true;
            statusText = i18n("Eşleşen yedek alanı bulunamadı.");
            return;
        }
        statusIsError = false;
        statusText = i18n("%1 veri alanı hazırlandı. Kalıcı olması için aşağıdaki 'Uygula / Tamam' düğmesine basın.", restored);
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.largeSpacing

        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: i18n("Notlar, hedefler, deneme netleri, takvim etkinlikleri, günlük niyetler, soru sayıları, konular, çalışma kayıtları, ders listesi ve pano düzeni/profilleri tek bir JSON dosyası gibi dışa veya içe aktarılabilir.")
            opacity: 0.85
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            QQC2.Button {
                text: i18n("Yedek Oluştur")
                icon.name: "document-export"
                onClicked: backupPage.exportBackup()
            }

            QQC2.Button {
                text: i18n("Tümünü Seç / Kopyala")
                icon.name: "edit-copy"
                onClicked: backupPage.copyAll()
            }

            QQC2.Button {
                text: i18n("JSON'dan Geri Yükle")
                icon.name: "document-import"
                onClicked: backupPage.restoreBackup()
            }

            Item { Layout.fillWidth: true }
        }

        QQC2.Label {
            visible: backupPage.statusText.length > 0
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: backupPage.statusText
            font.bold: true
            color: backupPage.statusIsError ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.positiveTextColor
        }

        QQC2.ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 240

            QQC2.TextArea {
                id: jsonArea
                wrapMode: TextEdit.WrapAnywhere
                font.family: "monospace"
                font.pixelSize: 11
                placeholderText: i18n("Buraya 'Yedek Oluştur' ile dışa aktarın veya mevcut JSON yedeğini yapıştırıp 'JSON'dan Geri Yükle'ye basın.")
            }
        }
    }
}
