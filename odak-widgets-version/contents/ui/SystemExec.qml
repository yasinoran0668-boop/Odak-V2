import QtQuick

Item {
    id: execRoot
    visible: false

    property bool available: false
    property var _source: null

    signal finished(string command, string stdout, string stderr, int exitCode)

    readonly property string scriptPath: {
        var u = String(Qt.resolvedUrl("../code/odak-sys.py"));
        if (u.indexOf("file://") === 0) {
            return decodeURIComponent(u.slice(7));
        }
        return u;
    }

    readonly property string statsScriptPath: {
        var u = String(Qt.resolvedUrl("../code/odak-stats.sh"));
        if (u.indexOf("file://") === 0) {
            return decodeURIComponent(u.slice(7));
        }
        return u;
    }

    function shellQuote(arg) {
        return "'" + String(arg).split("'").join("'\\''") + "'";
    }

    function runSh(path) {
        if (!_source) return false;
        var cmd = "sh " + shellQuote(path || statsScriptPath);
        try {
            _source.connectSource(cmd);
            return true;
        } catch (e) {
            return false;
        }
    }

    function run(argsList) {
        if (!_source) return false;
        var parts = ["python3", shellQuote(scriptPath)];
        var list = argsList || [];
        for (var i = 0; i < list.length; i++) {
            parts.push(shellQuote(list[i]));
        }
        var cmd = parts.join(" ");
        try {
            _source.connectSource(cmd);
            return true;
        } catch (e) {
            return false;
        }
    }

    Component.onCompleted: {
        try {
            var obj = Qt.createQmlObject(
                'import QtQuick\n' +
                'import org.kde.plasma.plasma5support as Plasma5Support\n' +
                'Plasma5Support.DataSource {\n' +
                '    engine: "executable"\n' +
                '    connectedSources: []\n' +
                '    onNewData: function(sourceName, data) {\n' +
                '        execRoot.handleData(sourceName, data);\n' +
                '        disconnectSource(sourceName);\n' +
                '    }\n' +
                '}\n',
                execRoot,
                "odakSysDataSource"
            );
            _source = obj;
            available = true;
        } catch (e) {
            available = false;
        }
    }

    function handleData(sourceName, data) {
        var out = (data && data["stdout"]) ? String(data["stdout"]) : "";
        var err = (data && data["stderr"]) ? String(data["stderr"]) : "";
        var code = (data && data["exit code"] !== undefined) ? Number(data["exit code"]) : 0;
        finished(String(sourceName || ""), out, err, code);
    }
}
