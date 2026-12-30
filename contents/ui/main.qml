import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore

PlasmoidItem {
    id: root

    preferredRepresentation: fullRepresentation
    Plasmoid.title: "PolyStrata Monitor"
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    property var telemetry: null
    property string connectionState: "CONNECTING"
    property string lastError: ""
    property bool requestPending: false
    property var decodeHistory: []
    property var prefillHistory: []
    property var observedRequestIds: []
    property real lastDecodeRate: NaN
    property real lastPrefillRate: NaN

    readonly property string endpoint: Plasmoid.configuration.endpoint || "http://127.0.0.1:8084/v1/telemetry"
    readonly property int refreshInterval: Math.max(500, Number(Plasmoid.configuration.refreshInterval || 1500))
    readonly property string backgroundColor: Plasmoid.configuration.backgroundColor || "#101820"
    readonly property real backgroundOpacity: Math.max(0, Math.min(100, Number(Plasmoid.configuration.backgroundOpacity || 0)))
    readonly property color headingColor: Plasmoid.configuration.headingColor || "#F1F5F8"
    readonly property color textColor: Plasmoid.configuration.textColor || "#D4DEE5"
    readonly property color mutedColor: Plasmoid.configuration.mutedColor || "#91A1AD"
    readonly property color accentColor: Plasmoid.configuration.accentColor || "#25C99A"
    readonly property color cachedColor: Plasmoid.configuration.cachedColor || "#28B98B"
    readonly property color readColor: Plasmoid.configuration.readColor || "#E1A84B"
    readonly property color answerColor: Plasmoid.configuration.answerColor || "#63A7F2"

    readonly property var recentRequests: telemetry && telemetry.recent ? telemetry.recent : []
    readonly property var latestRequest: recentRequests.length > 0 ? recentRequests[0] : null
    readonly property var primaryDevice: telemetry && telemetry.devices && telemetry.devices.length > 0 ? telemetry.devices[0] : null
    readonly property var contextInfo: makeContextInfo()

    function alphaColor(value, alpha) {
        var c = value
        if (c === null || c === undefined || c.r === undefined) c = Qt.color(String(value))
        if (!c || c.r === undefined) return Qt.rgba(0, 0, 0, 0)
        return Qt.rgba(c.r, c.g, c.b, Math.max(0, Math.min(1, alpha)))
    }

    function fmtInt(value) {
        if (value === null || value === undefined || !isFinite(Number(value))) return "—"
        return Math.round(Number(value)).toLocaleString(Qt.locale(), "f", 0)
    }

    function fmtTokens(value) {
        if (value === null || value === undefined || !isFinite(Number(value))) return "—"
        var n = Number(value)
        if (n >= 1000000) return (n / 1000000).toFixed(2) + "M"
        if (n >= 1000) return (n / 1000).toFixed(1) + "k"
        return fmtInt(n)
    }

    function fmtRate(value) {
        if (value === null || value === undefined || !isFinite(Number(value))) return "—"
        return Number(value).toFixed(1) + " t/s"
    }

    function fmtGiB(bytes, decimals) {
        if (bytes === null || bytes === undefined || !isFinite(Number(bytes))) return "—"
        return (Number(bytes) / 1073741824).toFixed(decimals === undefined ? 1 : decimals) + " GiB"
    }

    function percent(a, b) {
        if (!b || !isFinite(Number(a)) || !isFinite(Number(b))) return 0
        return Math.max(0, Math.min(100, Number(a) / Number(b) * 100))
    }

    function rateForRequest(request, kind) {
        if (!request) return NaN
        if (kind === "decode") {
            var decodeMs = Number(request.decode_ms || 0)
            var outputTokens = Number(request.output_tokens || 0)
            return decodeMs > 0 ? outputTokens * 1000 / decodeMs : NaN
        }
        var promptMs = Number(request.prompt_ms || 0)
        var promptTokens = Number(request.prompt_tokens || 0)
        var reusedTokens = Number(request.reused || 0)
        var readTokens = Math.max(0, promptTokens - reusedTokens)
        return promptMs > 0 ? readTokens * 1000 / promptMs : NaN
    }

    function liveOrRecentRate(kind) {
        if (telemetry && telemetry.work && Number(telemetry.work.active || 0) > 0 && telemetry.rates) {
            var live = kind === "decode" ? telemetry.rates.answer_tok_s : telemetry.rates.prefill_tok_s
            if (live !== null && live !== undefined && isFinite(Number(live))) return Number(live)
        }
        return kind === "decode" ? lastDecodeRate : lastPrefillRate
    }

    function rateLabel(kind) {
        if (telemetry && telemetry.work && Number(telemetry.work.active || 0) > 0) {
            var live = telemetry.rates ? (kind === "decode" ? telemetry.rates.answer_tok_s : telemetry.rates.prefill_tok_s) : null
            if (live !== null && live !== undefined && isFinite(Number(live))) return kind === "decode" ? "Decode now" : "Prefill now"
        }
        return kind === "decode" ? "Decode · last request" : "Prefill · last request"
    }

    function rangeFor(kind) {
        var values = []
        for (var i = 0; i < recentRequests.length; ++i) {
            var v = rateForRequest(recentRequests[i], kind)
            if (isFinite(v) && v >= 0) values.push(v)
        }
        if (values.length === 0) return "min — · max —"
        var lo = Math.min.apply(null, values)
        var hi = Math.max.apply(null, values)
        return "min " + lo.toFixed(1) + " · max " + hi.toFixed(1)
    }

    function recentAverage(kind) {
        var tokens = 0
        var milliseconds = 0
        for (var i = 0; i < recentRequests.length; ++i) {
            var r = recentRequests[i]
            if (kind === "decode") {
                var out = Number(r.output_tokens || 0)
                var dms = Number(r.decode_ms || 0)
                if (dms > 0) { tokens += out; milliseconds += dms }
            } else {
                var read = Math.max(0, Number(r.prompt_tokens || 0) - Number(r.reused || 0))
                var pms = Number(r.prompt_ms || 0)
                if (pms > 0) { tokens += read; milliseconds += pms }
            }
        }
        return milliseconds > 0 ? tokens * 1000 / milliseconds : NaN
    }

    function promptReusePercent() {
        var prompt = 0
        var reused = 0
        for (var i = 0; i < recentRequests.length; ++i) {
            prompt += Number(recentRequests[i].prompt_tokens || 0)
            reused += Number(recentRequests[i].reused || 0)
        }
        return prompt > 0 ? reused * 100 / prompt : NaN
    }

    function makeContextInfo() {
        if (!latestRequest || !telemetry || !telemetry.model) {
            return { available: false, cached: 0, read: 0, answer: 0, free: 0, used: 0, total: Number(telemetry && telemetry.model ? telemetry.model.context : 0), pct: 0 }
        }
        var total = Number(telemetry.model.context || 0)
        var prompt = Math.max(0, Number(latestRequest.prompt_tokens || 0))
        var cached = Math.min(prompt, Math.max(0, Number(latestRequest.reused || 0)))
        var read = Math.max(0, prompt - cached)
        var answer = Math.max(0, Number(latestRequest.output_tokens || 0))
        var used = Math.min(total, cached + read + answer)
        return {
            available: total > 0,
            cached: cached,
            read: read,
            answer: answer,
            free: Math.max(0, total - used),
            used: used,
            total: total,
            pct: total > 0 ? used * 100 / total : 0
        }
    }

    function sinceText(timestamp) {
        if (!timestamp || !isFinite(Number(timestamp))) return "—"
        var date = new Date(Number(timestamp) * 1000)
        var elapsed = Math.max(0, Math.floor(Date.now() / 1000 - Number(timestamp)))
        var days = Math.floor(elapsed / 86400)
        var hours = Math.floor((elapsed % 86400) / 3600)
        var clock = Qt.formatTime(date, "hh:mm")
        return clock + " · " + (days > 0 ? days + "d " : "") + hours + "h ago"
    }

    function updateFromJson(data) {
        telemetry = data
        connectionState = data.instance && data.instance.state ? String(data.instance.state).toUpperCase() : "ONLINE"
        lastError = ""

        var requests = data.recent || []
        if (requests.length > 0) {
            lastDecodeRate = rateForRequest(requests[0], "decode")
            lastPrefillRate = rateForRequest(requests[0], "prefill")
        }

        var ids = observedRequestIds.slice(0)
        var dec = decodeHistory.slice(0)
        var pre = prefillHistory.slice(0)
        var chronological = requests.slice(0).reverse()
        for (var i = 0; i < chronological.length; ++i) {
            var r = chronological[i]
            var id = String(r.id || (String(r.time || "") + "-" + i))
            if (ids.indexOf(id) !== -1) continue
            ids.push(id)
            var d = rateForRequest(r, "decode")
            var p = rateForRequest(r, "prefill")
            if (isFinite(d)) dec.push(d)
            if (isFinite(p)) pre.push(p)
        }

        if (data.work && Number(data.work.active || 0) > 0 && data.rates) {
            var liveDecode = data.rates.answer_tok_s
            var livePrefill = data.rates.prefill_tok_s
            if (liveDecode !== null && liveDecode !== undefined && isFinite(Number(liveDecode))) dec.push(Number(liveDecode))
            if (livePrefill !== null && livePrefill !== undefined && isFinite(Number(livePrefill))) pre.push(Number(livePrefill))
        }

        while (ids.length > 120) ids.shift()
        while (dec.length > 60) dec.shift()
        while (pre.length > 60) pre.shift()
        observedRequestIds = ids
        decodeHistory = dec
        prefillHistory = pre
    }

    function poll() {
        if (requestPending) return
        requestPending = true
        var xhr = new XMLHttpRequest()
        xhr.open("GET", endpoint)
        xhr.setRequestHeader("Accept", "application/json")
        xhr.timeout = Math.max(2500, refreshInterval * 2)
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            requestPending = false
            if (xhr.status >= 200 && xhr.status < 300) {
                try {
                    updateFromJson(JSON.parse(xhr.responseText))
                } catch (e) {
                    connectionState = "INVALID DATA"
                    lastError = String(e)
                }
            } else {
                connectionState = "OFFLINE"
                lastError = xhr.status ? "HTTP " + xhr.status : "Connection failed"
            }
        }
        xhr.ontimeout = function() {
            requestPending = false
            connectionState = "TIMEOUT"
            lastError = "Telemetry request timed out"
        }
        xhr.onerror = function() {
            requestPending = false
            connectionState = "OFFLINE"
            lastError = "Cannot reach " + endpoint
        }
        xhr.send()
    }

    function drawSpark(canvas, values, stroke) {
        var ctx = canvas.getContext("2d")
        ctx.clearRect(0, 0, canvas.width, canvas.height)
        if (!values || values.length < 2 || canvas.width <= 0 || canvas.height <= 0) return
        var minV = Math.min.apply(null, values)
        var maxV = Math.max.apply(null, values)
        var span = Math.max(0.001, maxV - minV)
        var points = []
        for (var i = 0; i < values.length; ++i) {
            points.push({
                x: i * canvas.width / (values.length - 1),
                y: canvas.height - 3 - ((values[i] - minV) / span) * (canvas.height - 8)
            })
        }
        ctx.beginPath()
        ctx.moveTo(points[0].x, canvas.height)
        for (var j = 0; j < points.length; ++j) ctx.lineTo(points[j].x, points[j].y)
        ctx.lineTo(points[points.length - 1].x, canvas.height)
        ctx.closePath()
        ctx.fillStyle = root.alphaColor(stroke, 0.14)
        ctx.fill()
        ctx.beginPath()
        for (var k = 0; k < points.length; ++k) {
            if (k === 0) ctx.moveTo(points[k].x, points[k].y)
            else ctx.lineTo(points[k].x, points[k].y)
        }
        ctx.strokeStyle = stroke
        ctx.lineWidth = 1.8
        ctx.lineJoin = "round"
        ctx.lineCap = "round"
        ctx.stroke()
    }

    function drawGauge(canvas) {
        var ctx = canvas.getContext("2d")
        ctx.clearRect(0, 0, canvas.width, canvas.height)
        var cx = canvas.width / 2
        var cy = canvas.height / 2
        var radius = Math.min(canvas.width, canvas.height) * 0.405
        var start = Math.PI * 0.75
        var sweep = Math.PI * 1.5
        var info = contextInfo
        ctx.lineWidth = 9
        ctx.lineCap = "round"
        ctx.beginPath()
        ctx.arc(cx, cy, radius, start, start + sweep, false)
        ctx.strokeStyle = root.alphaColor(root.mutedColor, 0.24)
        ctx.stroke()
        if (!info.available || info.total <= 0) return
        var pieces = [
            { value: info.cached, color: root.cachedColor },
            { value: info.read, color: root.readColor },
            { value: info.answer, color: root.answerColor }
        ]
        var rawUsed = pieces[0].value + pieces[1].value + pieces[2].value
        var scale = rawUsed > info.total && rawUsed > 0 ? info.total / rawUsed : 1
        var offset = 0
        for (var i = 0; i < pieces.length; ++i) {
            var part = Math.max(0, Math.min(1, pieces[i].value * scale / info.total))
            if (part > 0.001) {
                ctx.beginPath()
                ctx.arc(cx, cy, radius, start + sweep * offset, start + sweep * (offset + part), false)
                ctx.strokeStyle = pieces[i].color
                ctx.stroke()
            }
            offset += part
        }
    }

    Timer {
        interval: root.refreshInterval
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.poll()
    }

    compactRepresentation: Item {
        Layout.minimumWidth: 190
        Layout.minimumHeight: 38
        Layout.preferredWidth: 230
        Layout.preferredHeight: 40
        RowLayout {
            anchors.fill: parent
            spacing: 8
            Rectangle {
                width: 8; height: 8; radius: 4
                color: root.connectionState === "READY" ? root.accentColor : "#D99D42"
            }
            ColumnLayout {
                spacing: 0
                Text { text: "PolyStrata"; color: root.headingColor; font.bold: true; font.pixelSize: 12 }
                Text {
                    text: root.telemetry && root.telemetry.model ? root.telemetry.model.id : root.connectionState
                    color: root.mutedColor; font.pixelSize: 9; elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }
            Item { Layout.fillWidth: true }
            Text { text: root.fmtRate(root.liveOrRecentRate("decode")); color: root.accentColor; font.bold: true; font.pixelSize: 12 }
        }
    }

    fullRepresentation: Item {
        Layout.minimumWidth: 370
        Layout.minimumHeight: 650
        Layout.preferredWidth: 430
        Layout.preferredHeight: 820

        Rectangle {
            anchors.fill: parent
            radius: 16
            color: root.alphaColor(root.backgroundColor, root.backgroundOpacity / 100)
            border.width: root.backgroundOpacity > 0 ? 1 : 0
            border.color: root.alphaColor(root.textColor, Math.min(0.18, root.backgroundOpacity / 500))
        }

        Connections {
            target: root
            function onDecodeHistoryChanged() { decodeSpark.requestPaint() }
            function onPrefillHistoryChanged() { prefillSpark.requestPaint() }
            function onTelemetryChanged() { contextGauge.requestPaint() }
        }

        Flickable {
            id: flick
            anchors.fill: parent
            anchors.margins: 9
            clip: true
            contentWidth: width
            contentHeight: body.implicitHeight + 10
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: body
                width: flick.width
                spacing: 10

                Rectangle {
                    Layout.fillWidth: true
                    radius: 12
                    color: root.alphaColor(root.backgroundColor, root.backgroundOpacity / 100 * 0.72)
                    border.width: root.backgroundOpacity > 0 ? 1 : 0
                    border.color: root.alphaColor(root.textColor, Math.min(0.12, root.backgroundOpacity / 650))
                    implicitHeight: headerLayout.implicitHeight + 22
                    RowLayout {
                        id: headerLayout
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10
                        ColumnLayout {
                            spacing: 2
                            Text { text: "PolyStrata Monitor"; color: root.headingColor; font.pixelSize: 17; font.bold: true }
                            Text {
                                text: root.telemetry && root.telemetry.model ? root.telemetry.model.id + " · " + root.fmtTokens(root.telemetry.model.context) + " context" : root.endpoint
                                color: root.mutedColor; font.pixelSize: 10; elide: Text.ElideMiddle
                                Layout.fillWidth: true
                            }
                        }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            radius: 9
                            color: root.alphaColor(root.connectionState === "READY" ? root.accentColor : "#D99D42", 0.16)
                            border.color: root.alphaColor(root.connectionState === "READY" ? root.accentColor : "#D99D42", 0.42)
                            border.width: 1
                            implicitWidth: statusText.implicitWidth + 18
                            implicitHeight: 25
                            Text {
                                id: statusText
                                anchors.centerIn: parent
                                text: root.connectionState
                                color: root.connectionState === "READY" ? root.accentColor : "#E6B45E"
                                font.pixelSize: 10
                                font.bold: true
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 12
                    color: root.alphaColor(root.backgroundColor, root.backgroundOpacity / 100 * 0.62)
                    border.width: root.backgroundOpacity > 0 ? 1 : 0
                    border.color: root.alphaColor(root.textColor, Math.min(0.12, root.backgroundOpacity / 650))
                    implicitHeight: speedLayout.implicitHeight + 24
                    ColumnLayout {
                        id: speedLayout
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 9
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "SPEED"; color: root.headingColor; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1.2 }
                            Item { Layout.fillWidth: true }
                            Text { text: "RECENT REQUESTS"; color: root.mutedColor; font.pixelSize: 9 }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 13
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 3
                                Text { text: root.rateLabel("decode"); color: root.mutedColor; font.pixelSize: 10 }
                                Text { text: root.fmtRate(root.liveOrRecentRate("decode")); color: root.accentColor; font.pixelSize: 24; font.bold: true }
                                Canvas {
                                    id: decodeSpark
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 34
                                    onPaint: root.drawSpark(this, root.decodeHistory, root.accentColor)
                                }
                                Text { text: root.rangeFor("decode"); color: root.mutedColor; font.pixelSize: 9 }
                            }
                            Rectangle { Layout.fillHeight: true; width: 1; color: root.alphaColor(root.mutedColor, 0.22) }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 3
                                Text { text: root.rateLabel("prefill"); color: root.mutedColor; font.pixelSize: 10 }
                                Text { text: root.fmtRate(root.liveOrRecentRate("prefill")); color: root.textColor; font.pixelSize: 24; font.bold: true }
                                Canvas {
                                    id: prefillSpark
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 34
                                    onPaint: root.drawSpark(this, root.prefillHistory, root.textColor)
                                }
                                Text { text: root.rangeFor("prefill"); color: root.mutedColor; font.pixelSize: 9 }
                            }
                        }
                        Text {
                            visible: root.recentRequests.length === 0
                            text: root.lastError || "Waiting for the first completed request"
                            color: root.mutedColor; font.pixelSize: 10
                        }
                    }
                }

                Rectangle {
                    visible: Plasmoid.configuration.showContext
                    Layout.fillWidth: true
                    radius: 12
                    color: root.alphaColor(root.backgroundColor, root.backgroundOpacity / 100 * 0.62)
                    border.width: root.backgroundOpacity > 0 ? 1 : 0
                    border.color: root.alphaColor(root.textColor, Math.min(0.12, root.backgroundOpacity / 650))
                    implicitHeight: contextLayout.implicitHeight + 24
                    ColumnLayout {
                        id: contextLayout
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 9
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "CONTEXT FILL"; color: root.headingColor; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1.2 }
                            Item { Layout.fillWidth: true }
                            Text { text: "LAST REQUEST"; color: root.mutedColor; font.pixelSize: 9 }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 16
                            Item {
                                Layout.preferredWidth: 128
                                Layout.preferredHeight: 128
                                Canvas { id: contextGauge; anchors.fill: parent; onPaint: root.drawGauge(this) }
                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 1
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: root.contextInfo.available ? Math.round(root.contextInfo.pct) + "%" : "—"
                                        color: root.textColor; font.pixelSize: 24; font.bold: true
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: root.contextInfo.available ? root.fmtTokens(root.contextInfo.used) + " / " + root.fmtTokens(root.contextInfo.total) : "No data"
                                        color: root.mutedColor; font.pixelSize: 9
                                    }
                                }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 7
                                Repeater {
                                    model: [
                                        { label: "Cached", value: root.contextInfo.cached, color: root.cachedColor },
                                        { label: "Reading", value: root.contextInfo.read, color: root.readColor },
                                        { label: "Answer", value: root.contextInfo.answer, color: root.answerColor },
                                        { label: "Free", value: root.contextInfo.free, color: root.mutedColor }
                                    ]
                                    delegate: RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 7
                                        Rectangle { width: 8; height: 8; radius: 2; color: modelData.color }
                                        Text { text: modelData.label; color: root.textColor; font.pixelSize: 11; Layout.fillWidth: true }
                                        Text { text: root.contextInfo.available ? root.fmtTokens(modelData.value) : "—"; color: root.mutedColor; font.pixelSize: 10; horizontalAlignment: Text.AlignRight }
                                    }
                                }
                            }
                        }
                        Text {
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            text: "Estimated from the last completed request. Live Cached / Reading / Answer occupancy is not included in the supplied telemetry response."
                            color: root.mutedColor; font.pixelSize: 9
                        }
                    }
                }

                Rectangle {
                    visible: Plasmoid.configuration.showHardware
                    Layout.fillWidth: true
                    radius: 12
                    color: root.alphaColor(root.backgroundColor, root.backgroundOpacity / 100 * 0.62)
                    border.width: root.backgroundOpacity > 0 ? 1 : 0
                    border.color: root.alphaColor(root.textColor, Math.min(0.12, root.backgroundOpacity / 650))
                    implicitHeight: hardwareLayout.implicitHeight + 24
                    ColumnLayout {
                        id: hardwareLayout
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "HARDWARE"; color: root.headingColor; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1.2 }
                            Item { Layout.fillWidth: true }
                            Text { text: root.primaryDevice ? root.primaryDevice.name : "No GPU data"; color: root.mutedColor; font.pixelSize: 9; elide: Text.ElideRight; Layout.maximumWidth: 190 }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 5
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "GPU VRAM"; color: root.textColor; font.pixelSize: 11; Layout.fillWidth: true }
                                Text {
                                    text: root.primaryDevice ? root.fmtGiB(root.primaryDevice.mem_used) + " / " + root.fmtGiB(root.primaryDevice.mem_total) : "—"
                                    color: root.mutedColor; font.pixelSize: 10
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true; height: 6; radius: 3
                                color: root.alphaColor(root.mutedColor, 0.2)
                                Rectangle {
                                    height: parent.height; radius: 3
                                    width: parent.width * (root.primaryDevice ? root.percent(root.primaryDevice.mem_used, root.primaryDevice.mem_total) / 100 : 0)
                                    color: root.primaryDevice && root.percent(root.primaryDevice.mem_used, root.primaryDevice.mem_total) > 90 ? "#D99D42" : root.accentColor
                                }
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 5
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "System RAM"; color: root.textColor; font.pixelSize: 11; Layout.fillWidth: true }
                                Text {
                                    text: root.telemetry && root.telemetry.ram ? root.fmtGiB(root.telemetry.ram.used) + " / " + root.fmtGiB(root.telemetry.ram.total) : "—"
                                    color: root.mutedColor; font.pixelSize: 10
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true; height: 6; radius: 3
                                color: root.alphaColor(root.mutedColor, 0.2)
                                Rectangle {
                                    height: parent.height; radius: 3
                                    width: parent.width * (root.telemetry && root.telemetry.ram ? root.percent(root.telemetry.ram.used, root.telemetry.ram.total) / 100 : 0)
                                    color: root.accentColor
                                }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "System Swap"; color: root.textColor; font.pixelSize: 11; Layout.fillWidth: true }
                            Text { text: "Not exposed by telemetry API"; color: root.mutedColor; font.pixelSize: 9 }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "GPU temperature"; color: root.textColor; font.pixelSize: 11; Layout.fillWidth: true }
                            Text { text: root.primaryDevice && root.primaryDevice.temp !== undefined ? root.primaryDevice.temp + " °C" : "—"; color: root.mutedColor; font.pixelSize: 10 }
                        }
                        Rectangle {
                            Layout.fillWidth: true; height: 6; radius: 3
                            color: root.alphaColor(root.mutedColor, 0.2)
                            Rectangle {
                                height: parent.height; radius: 3
                                width: parent.width * (root.primaryDevice && root.primaryDevice.temp !== undefined ? root.percent(root.primaryDevice.temp, 100) / 100 : 0)
                                color: root.primaryDevice && Number(root.primaryDevice.temp) >= 80 ? "#D95E5E" : (root.primaryDevice && Number(root.primaryDevice.temp) >= 70 ? "#D99D42" : root.accentColor)
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "GPU utilization"; color: root.textColor; font.pixelSize: 11; Layout.fillWidth: true }
                            Text { text: root.primaryDevice && root.primaryDevice.util !== undefined ? root.primaryDevice.util + "%" : "—"; color: root.mutedColor; font.pixelSize: 10 }
                        }
                    }
                }

                Rectangle {
                    visible: Plasmoid.configuration.showTokenStats
                    Layout.fillWidth: true
                    radius: 12
                    color: root.alphaColor(root.backgroundColor, root.backgroundOpacity / 100 * 0.62)
                    border.width: root.backgroundOpacity > 0 ? 1 : 0
                    border.color: root.alphaColor(root.textColor, Math.min(0.12, root.backgroundOpacity / 650))
                    implicitHeight: tokensLayout.implicitHeight + 24
                    ColumnLayout {
                        id: tokensLayout
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8
                        Text { text: "TOKEN USAGE"; color: root.headingColor; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1.2 }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Repeater {
                                model: [
                                    { label: "PROMPT", value: root.telemetry && root.telemetry.totals ? root.fmtTokens(root.telemetry.totals.prompt_tokens) : "—" },
                                    { label: "OUTPUT", value: root.telemetry && root.telemetry.totals ? root.fmtTokens(root.telemetry.totals.output_tokens) : "—" },
                                    { label: "REQUESTS", value: root.telemetry && root.telemetry.totals ? root.fmtInt(root.telemetry.totals.requests) : "—" }
                                ]
                                delegate: Rectangle {
                                    Layout.fillWidth: true
                                    radius: 8
                                    color: root.alphaColor(root.backgroundColor, root.backgroundOpacity / 100 * 0.55)
                                    border.width: root.backgroundOpacity > 0 ? 1 : 0
                                    border.color: root.alphaColor(root.textColor, Math.min(0.1, root.backgroundOpacity / 800))
                                    implicitHeight: tokenTile.implicitHeight + 16
                                    ColumnLayout {
                                        id: tokenTile
                                        anchors.fill: parent
                                        anchors.margins: 8
                                        spacing: 3
                                        Text { text: modelData.label; color: root.mutedColor; font.pixelSize: 8; font.bold: true }
                                        Text { text: modelData.value; color: root.textColor; font.pixelSize: 17; font.bold: true }
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 12
                    color: root.alphaColor(root.backgroundColor, root.backgroundOpacity / 100 * 0.62)
                    border.width: root.backgroundOpacity > 0 ? 1 : 0
                    border.color: root.alphaColor(root.textColor, Math.min(0.12, root.backgroundOpacity / 650))
                    implicitHeight: modelLayout.implicitHeight + 24
                    ColumnLayout {
                        id: modelLayout
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8
                        Text { text: "MODEL"; color: root.headingColor; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1.2 }
                        Text {
                            text: root.telemetry && root.telemetry.model ? root.telemetry.model.id : "Waiting for model information"
                            color: root.textColor; font.pixelSize: 13; font.bold: true; wrapMode: Text.WrapAnywhere
                            Layout.fillWidth: true
                        }
                        Text {
                            text: root.telemetry && root.telemetry.model ? root.fmtTokens(root.telemetry.model.context) + " context window" : "—"
                            color: root.mutedColor; font.pixelSize: 10
                        }
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            columnSpacing: 10
                            rowSpacing: 7
                            Text { text: "Decode avg · recent"; color: root.mutedColor; font.pixelSize: 10 }
                            Text { text: root.fmtRate(root.recentAverage("decode")); color: root.textColor; font.pixelSize: 10; horizontalAlignment: Text.AlignRight; Layout.fillWidth: true }
                            Text { text: "Prefill avg · recent"; color: root.mutedColor; font.pixelSize: 10 }
                            Text { text: root.fmtRate(root.recentAverage("prefill")); color: root.textColor; font.pixelSize: 10; horizontalAlignment: Text.AlignRight; Layout.fillWidth: true }
                            Text { text: "Per request · average"; color: root.mutedColor; font.pixelSize: 10 }
                            Text {
                                text: root.telemetry && root.telemetry.totals && Number(root.telemetry.totals.requests) > 0
                                      ? root.fmtTokens(Number(root.telemetry.totals.prompt_tokens) / Number(root.telemetry.totals.requests)) + " in · " + root.fmtTokens(Number(root.telemetry.totals.output_tokens) / Number(root.telemetry.totals.requests)) + " out" : "—"
                                color: root.textColor; font.pixelSize: 10; horizontalAlignment: Text.AlignRight; Layout.fillWidth: true
                            }
                            Text { text: "Prompt reused · recent"; color: root.mutedColor; font.pixelSize: 10 }
                            Text { text: isFinite(root.promptReusePercent()) ? root.promptReusePercent().toFixed(1) + "%" : "—"; color: root.textColor; font.pixelSize: 10; horizontalAlignment: Text.AlignRight; Layout.fillWidth: true }
                            Text { text: "Since"; color: root.mutedColor; font.pixelSize: 10 }
                            Text { text: root.telemetry && root.telemetry.totals ? root.sinceText(root.telemetry.totals.since) : "—"; color: root.textColor; font.pixelSize: 10; horizontalAlignment: Text.AlignRight; Layout.fillWidth: true }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 3
                    Layout.rightMargin: 3
                    Text {
                        text: root.lastError ? root.lastError : "Updated " + (root.telemetry && root.telemetry.sampled_at ? Qt.formatTime(new Date(Number(root.telemetry.sampled_at) * 1000), "hh:mm:ss") : "—") + " · refresh " + (root.refreshInterval / 1000).toFixed(1) + " s"
                        color: root.mutedColor; font.pixelSize: 9; elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    Text { text: "PolyStrata API"; color: root.mutedColor; font.pixelSize: 9 }
                }
            }
        }
    }
}
