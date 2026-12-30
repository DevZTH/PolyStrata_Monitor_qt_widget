import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.FormLayout {
    Controls.TextField {
        id: endpointField
        Kirigami.FormData.label: i18n("Telemetry URL:")
        Layout.fillWidth: true
        text: plasmoid.configuration.endpoint
        placeholderText: "http://127.0.0.1:8084/v1/telemetry"
        onEditingFinished: plasmoid.configuration.endpoint = text.trim()
    }

    Controls.SpinBox {
        id: refreshSpin
        Kirigami.FormData.label: i18n("Refresh interval (ms):")
        from: 500
        to: 10000
        stepSize: 250
        editable: true
        value: plasmoid.configuration.refreshInterval
        onValueModified: plasmoid.configuration.refreshInterval = value
    }

    Controls.CheckBox {
        text: i18n("Show context fill")
        checked: plasmoid.configuration.showContext
        onToggled: plasmoid.configuration.showContext = checked
    }

    Controls.CheckBox {
        text: i18n("Show token statistics")
        checked: plasmoid.configuration.showTokenStats
        onToggled: plasmoid.configuration.showTokenStats = checked
    }

    Controls.CheckBox {
        text: i18n("Show hardware information")
        checked: plasmoid.configuration.showHardware
        onToggled: plasmoid.configuration.showHardware = checked
    }

    Controls.Label {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        color: Kirigami.Theme.disabledTextColor
        text: i18n("The widget reads only the local PolyStrata telemetry endpoint. Swap usage is not part of the telemetry JSON and is therefore shown as unavailable.")
    }
}
