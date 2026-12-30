import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.FormLayout {
    Controls.Slider {
        id: opacitySlider
        Kirigami.FormData.label: i18n("Background opacity:")
        from: 0
        to: 100
        stepSize: 1
        value: plasmoid.configuration.backgroundOpacity
        onMoved: plasmoid.configuration.backgroundOpacity = Math.round(value)
    }
    Controls.Label {
        Kirigami.FormData.label: i18n("Opacity value:")
        text: Math.round(opacitySlider.value) + "%"
    }

    Controls.Label {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        color: Kirigami.Theme.disabledTextColor
        text: i18n("0% means fully transparent. Each color below accepts a hexadecimal value such as #EAF2F6.")
    }

    RowLayout {
        Kirigami.FormData.label: i18n("Background:")
        Controls.TextField {
            Layout.fillWidth: true
            text: plasmoid.configuration.backgroundColor
            onEditingFinished: plasmoid.configuration.backgroundColor = text.trim()
        }
        Rectangle {
            width: 28; height: 28; radius: 5
            color: plasmoid.configuration.backgroundColor
            border.color: Kirigami.Theme.disabledTextColor
        }
    }

    RowLayout {
        Kirigami.FormData.label: i18n("Headings:")
        Controls.TextField {
            Layout.fillWidth: true
            text: plasmoid.configuration.headingColor
            onEditingFinished: plasmoid.configuration.headingColor = text.trim()
        }
        Rectangle {
            width: 28; height: 28; radius: 5
            color: plasmoid.configuration.headingColor
            border.color: Kirigami.Theme.disabledTextColor
        }
    }

    RowLayout {
        Kirigami.FormData.label: i18n("Main text / values:")
        Controls.TextField {
            Layout.fillWidth: true
            text: plasmoid.configuration.textColor
            onEditingFinished: plasmoid.configuration.textColor = text.trim()
        }
        Rectangle {
            width: 28; height: 28; radius: 5
            color: plasmoid.configuration.textColor
            border.color: Kirigami.Theme.disabledTextColor
        }
    }

    RowLayout {
        Kirigami.FormData.label: i18n("Secondary text:")
        Controls.TextField {
            Layout.fillWidth: true
            text: plasmoid.configuration.mutedColor
            onEditingFinished: plasmoid.configuration.mutedColor = text.trim()
        }
        Rectangle {
            width: 28; height: 28; radius: 5
            color: plasmoid.configuration.mutedColor
            border.color: Kirigami.Theme.disabledTextColor
        }
    }

    RowLayout {
        Kirigami.FormData.label: i18n("Accent:")
        Controls.TextField {
            Layout.fillWidth: true
            text: plasmoid.configuration.accentColor
            onEditingFinished: plasmoid.configuration.accentColor = text.trim()
        }
        Rectangle {
            width: 28; height: 28; radius: 5
            color: plasmoid.configuration.accentColor
            border.color: Kirigami.Theme.disabledTextColor
        }
    }

    RowLayout {
        Kirigami.FormData.label: i18n("Cached segment:")
        Controls.TextField {
            Layout.fillWidth: true
            text: plasmoid.configuration.cachedColor
            onEditingFinished: plasmoid.configuration.cachedColor = text.trim()
        }
        Rectangle {
            width: 28; height: 28; radius: 5
            color: plasmoid.configuration.cachedColor
            border.color: Kirigami.Theme.disabledTextColor
        }
    }

    RowLayout {
        Kirigami.FormData.label: i18n("Reading segment:")
        Controls.TextField {
            Layout.fillWidth: true
            text: plasmoid.configuration.readColor
            onEditingFinished: plasmoid.configuration.readColor = text.trim()
        }
        Rectangle {
            width: 28; height: 28; radius: 5
            color: plasmoid.configuration.readColor
            border.color: Kirigami.Theme.disabledTextColor
        }
    }

    RowLayout {
        Kirigami.FormData.label: i18n("Answer segment:")
        Controls.TextField {
            Layout.fillWidth: true
            text: plasmoid.configuration.answerColor
            onEditingFinished: plasmoid.configuration.answerColor = text.trim()
        }
        Rectangle {
            width: 28; height: 28; radius: 5
            color: plasmoid.configuration.answerColor
            border.color: Kirigami.Theme.disabledTextColor
        }
    }
}
