import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Common
import Quickshell
import qs.Modules.Plugins
import qs.Widgets
import qs.DCommon.Widgets

PluginSettings {
    id: root
    pluginId: "clipboardPlus"
    property int currentTab: 0
    function reloadNestedSettings(item) {
        if (!item)
            return;
        if (item !== root && item.loadValue)
            item.loadValue();

        const children = item.children || [];
        for (let i = 0; i < children.length; i++)
            reloadNestedSettings(children[i]);

        const data = item.data || [];
        for (let i = 0; i < data.length; i++) {
            const child = data[i];
            if (child && children.indexOf(child) === -1)
                reloadNestedSettings(child);
        }
    }
    function refreshSettingsUi() {
        root.reloadNestedSettings(root);
        settingsTabBar.currentIndex = root.currentTab;
        Qt.callLater(() => settingsTabBar.updateIndicator());
    }
    Component.onCompleted: {
        tabOrderInitTimer.restart();
        Qt.callLater(() => root.refreshSettingsUi());
    }
    onVisibleChanged: {
        if (visible) {
            tabOrderInitTimer.restart();
            Qt.callLater(() => root.refreshSettingsUi());
        }
    }

    Timer {
        id: tabOrderInitTimer
        interval: 0
        repeat: false
        onTriggered: initTabOrderModel()
    }

    Connections {
        target: root.pluginService
        enabled: root.pluginService !== null

        function onPluginDataChanged(changedPluginId) {
            if (changedPluginId === root.pluginId) {
                tabOrderInitTimer.restart();
                Qt.callLater(() => root.refreshSettingsUi());
            }
        }
    }

    component CheckboxRow: Row {
        property alias checked: checkbox.checked
        property alias label: labelText.text
        spacing: Theme.spacingS
        height: 24

        Rectangle {
            id: checkbox
            property bool checked: false
            width: 20
            height: 20
            radius: 4
            color: checked ? Theme.primary : "transparent"
            border.color: checked ? Theme.primary : Theme.outlineButton
            border.width: 2
            anchors.verticalCenter: parent.verticalCenter

            DIcon {
                anchors.centerIn: parent
                name: "check"
                size: 12
                color: Theme.background
                visible: parent.checked
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: parent.checked = !parent.checked
            }
        }

        StyledText {
            id: labelText
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceText
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    component CompactMarginSetting: Item {
        id: compactSetting
        property string settingKey: ""
        property string label: ""
        property string description: ""
        property string leftIcon: ""
        property int defaultValue: 0
        property int minimum: 0
        property int maximum: 100

        implicitWidth: column.implicitWidth
        implicitHeight: column.implicitHeight

        function loadValue() {
            slider.value = root.loadValue(settingKey, defaultValue);
        }

        Column {
            id: column
            width: parent.width
            spacing: Theme.spacingXS

            StyledText {
                width: parent.width
                text: compactSetting.label
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Medium
                color: Theme.surfaceText
                wrapMode: Text.WordWrap
            }

            StyledText {
                width: parent.width
                text: compactSetting.description
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
                wrapMode: Text.WordWrap
                visible: text.length > 0
            }

            Row {
                width: parent.width
                spacing: Theme.spacingS

                DIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: compactSetting.leftIcon
                    size: 16
                    color: Theme.surfaceText
                }

                Slider {
                    id: slider
                    width: parent.width - valueText.width - Theme.spacingS * 2 - 16
                    from: compactSetting.minimum
                    to: compactSetting.maximum
                    stepSize: 1
                    value: compactSetting.defaultValue

                    onMoved: root.saveValue(compactSetting.settingKey, Math.round(value))
                    onValueChanged: valueText.text = Math.round(value) + "px"

                    background: Rectangle {
                        x: slider.leftPadding
                        y: slider.topPadding + slider.availableHeight / 2 - height / 2
                        width: slider.availableWidth
                        height: 6
                        radius: 3
                        color: Theme.surfaceContainerHighest

                        Rectangle {
                            width: slider.visualPosition * parent.width
                            height: parent.height
                            radius: parent.radius
                            color: Theme.primary
                        }
                    }

                    handle: Rectangle {
                        x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
                        y: slider.topPadding + slider.availableHeight / 2 - height / 2
                        width: 14
                        height: 14
                        radius: 7
                        color: Theme.primary
                        border.width: 2
                        border.color: Theme.surface
                    }
                }

                StyledText {
                    id: valueText
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44
                    horizontalAlignment: Text.AlignRight
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceText
                    text: Math.round(slider.value) + "px"
                }
            }
        }

        Component.onCompleted: loadValue()
    }

    ListModel {
        id: tabOrderModel
    }

    property bool tabOrderInitInProgress: false

    function defaultTabOrder() {
        return ["clipboard", "search", "category", "pinned", "todo", "emoji"];
    }

    function labelForTabKey(key) {
        switch (key) {
        case "clipboard":
            return "Clipboard";
        case "search":
            return "Search";
        case "category":
            return "Category";
        case "pinned":
            return "Pinned";
        case "todo":
            return "Todo";
        case "emoji":
            return "Emoji";
        default:
            return key;
        }
    }

    function initTabOrderModel() {
        tabOrderInitInProgress = true;
        tabOrderModel.clear();
        const defaultOrder = defaultTabOrder();
        const rawOrder = loadValue("tabOrder", "");
        const rawEnabled = loadValue("tabOrderEnabled", "");
        const parsedOrder = rawOrder ? rawOrder.split(/[,\s]+/).filter(Boolean) : [];
        const parsedEnabled = rawEnabled ? rawEnabled.split(/[,\s]+/).filter(Boolean) : [];
        const enabledSet = {};
        for (let i = 0; i < parsedEnabled.length; i++)
            enabledSet[parsedEnabled[i]] = true;
        const seen = {};
        const finalOrder = [];
        for (let i = 0; i < parsedOrder.length; i++) {
            const key = parsedOrder[i];
            if (defaultOrder.indexOf(key) === -1 || seen[key])
                continue;
            seen[key] = true;
            finalOrder.push(key);
        }
        for (let i = 0; i < defaultOrder.length; i++) {
            const key = defaultOrder[i];
            if (!seen[key])
                finalOrder.push(key);
        }
        for (let i = 0; i < finalOrder.length; i++) {
            const key = finalOrder[i];
            tabOrderModel.append({
                key: key,
                label: labelForTabKey(key),
                enabled: parsedEnabled.length === 0 ? true : !!enabledSet[key]
            });
        }
        Qt.callLater(() => {
            tabOrderInitInProgress = false;
        });
    }

    function saveTabOrderModel() {
        const order = [];
        const enabled = [];
        for (let i = 0; i < tabOrderModel.count; i++) {
            const item = tabOrderModel.get(i);
            order.push(item.key);
            if (item.enabled)
                enabled.push(item.key);
        }
        saveValue("tabOrder", order.join(","));
        saveValue("tabOrderEnabled", enabled.join(","));
    }

    function moveTabOrderItem(fromIndex, toIndex) {
        if (fromIndex === toIndex || fromIndex < 0 || toIndex < 0)
            return;
        if (fromIndex >= tabOrderModel.count || toIndex >= tabOrderModel.count)
            return;
        const items = [];
        for (let i = 0; i < tabOrderModel.count; i++) {
            const item = tabOrderModel.get(i);
            items.push({
                key: item.key,
                label: item.label,
                enabled: item.enabled
            });
        }
        const moved = items.splice(fromIndex, 1)[0];
        items.splice(toIndex, 0, moved);
        tabOrderModel.clear();
        for (let i = 0; i < items.length; i++) {
            tabOrderModel.append(items[i]);
        }
        if (!tabOrderInitInProgress) {
            saveTabOrderModel();
        }
    }

    StyledText {
        width: parent.width
        text: "ClipBoard+ Settings"
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Bold
        color: Theme.surfaceText
    }

    StyledText {
        width: parent.width
        text: "*In order to use IPC to call the plugin, this plugin needs to be added to the bar. You can hide the icon if you don't want to see it, but it needs to be there for the plugin to work.*"
        font.pixelSize: Theme.fontSizeSmall * 0.9
        opacity: 0.6
        wrapMode: Text.Wrap
    }

    StyledText {
        width: parent.width
        text: "Configure panel behavior and features"
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    Item {
        width: parent.width
        height: 45 + Theme.spacingM

        DTabBar {
            id: settingsTabBar
            width: Math.min(parent.width, 560)
            height: 45
            anchors.horizontalCenter: parent.horizontalCenter
            model: [
                {
                    "text": "Layout",
                    "icon": "crop_free"
                },
                {
                    "text": "Features",
                    "icon": "widgets"
                },
                {
                    "text": "Clipboard",
                    "icon": "content_paste"
                },
                {
                    "text": "Data",
                    "icon": "folder"
                }
            ]

            Component.onCompleted: Qt.callLater(updateIndicator)

            onTabClicked: index => {
                root.currentTab = index;
                currentIndex = index;
            }
        }
    }

    // ── Bar Widget options ──
    StyledRect {
        visible: root.currentTab === 0
        width: parent.width
        height: barColumn.implicitHeight + Theme.spacingL * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHigh

        Column {
            id: barColumn
            anchors.fill: parent
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            ToggleSetting {
                settingKey: "showBarWidget"
                label: "Show Bar Widget"
                description: "Display the ClipBoard+ icon in the bar"
                defaultValue: true
            }
        }
    }

    // ── Panel Options ──
    StyledRect {
        visible: root.currentTab === 0
        width: parent.width
        height: panelColumn.implicitHeight + Theme.spacingL * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHigh

        Column {
            id: panelColumn
            anchors.fill: parent
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            StyledText {
                text: "Panel Options"
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Medium
                color: Theme.surfaceText
            }

            ToggleSetting {
                id: fullscreenModeToggle
                settingKey: "fullscreenMode"
                label: "Fullscreen Mode"
                description: "Expand the clipboard panel to fill the entire screen"
                defaultValue: true
            }

            SliderSetting {
                settingKey: "panelWidth"
                label: "Panel Width"
                description: "Manual width for the panel when fullscreen mode is disabled"
                defaultValue: 1600
                minimum: 500
                maximum: 7680
                unit: "px"
                leftIcon: "width"
                visible: !fullscreenModeToggle.value
            }

            SliderSetting {
                settingKey: "panelHeight"
                label: "Panel Height"
                description: "Manual height for the panel when fullscreen mode is disabled"
                defaultValue: 800
                minimum: 320
                maximum: 4320
                unit: "px"
                leftIcon: "height"
                visible: !fullscreenModeToggle.value
            }

            RowLayout {
                width: parent.width
                spacing: Theme.spacingM

                CompactMarginSetting {
                    Layout.fillWidth: true
                    Layout.preferredWidth: (parent.width - Theme.spacingM) / 2
                    settingKey: "panelMarginLeft"
                    label: "Left Margin"
                    description: "Left side inset"
                    defaultValue: 0
                    minimum: 0
                    maximum: 800
                    leftIcon: "west"
                }

                CompactMarginSetting {
                    Layout.fillWidth: true
                    Layout.preferredWidth: (parent.width - Theme.spacingM) / 2
                    settingKey: "panelMarginRight"
                    label: "Right Margin"
                    description: "Right side inset"
                    defaultValue: 0
                    minimum: 0
                    maximum: 800
                    leftIcon: "east"
                }
            }

            RowLayout {
                width: parent.width
                spacing: Theme.spacingM

                CompactMarginSetting {
                    Layout.fillWidth: true
                    Layout.preferredWidth: (parent.width - Theme.spacingM) / 2
                    settingKey: "panelMarginTop"
                    label: "Top Margin"
                    description: "Top side inset"
                    defaultValue: 0
                    minimum: 0
                    maximum: 800
                    leftIcon: "north"
                }

                CompactMarginSetting {
                    Layout.fillWidth: true
                    Layout.preferredWidth: (parent.width - Theme.spacingM) / 2
                    settingKey: "panelMarginBottom"
                    label: "Bottom Margin"
                    description: "Bottom side inset"
                    defaultValue: 0
                    minimum: 0
                    maximum: 800
                    leftIcon: "south"
                }
            }

            ToggleSetting {
                settingKey: "showCloseButton"
                label: "Show Close Button"
                description: "Display an X button to close the panel"
                defaultValue: true
            }

            ToggleSetting {
                settingKey: "enableAnimations"
                label: "Enable Animations"
                description: "Animate panel open/close"
                defaultValue: true
            }

            ToggleSetting {
                settingKey: "closeOnOutsideClick"
                label: "Close On Outside Click"
                description: "Close panel when clicking outside the main container"
                defaultValue: true
            }

            ToggleSetting {
                settingKey: "showPanelSeparator"
                label: "Show Panel Separator"
                description: "Show the vertical separator between left component (pinned / todo) & note cards"
                defaultValue: true
            }

            ToggleSetting {
                id: hideBackgroundToggle
                settingKey: "hidePanelBackground"
                label: "Hide Panel Background"
                description: "Disable background dimming"
                defaultValue: false
            }

            Column {
                width: parent.width
                spacing: 2
                visible: !hideBackgroundToggle.value

                Row {
                    width: parent.width
                    height: 24
                    spacing: Theme.spacingM

                    StyledText {
                        text: "Background Opacity"
                        font.pixelSize: Theme.fontSizeSmall
                        width: 160
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    DSlider {
                        id: dimmingSlider
                        width: parent.width - 160 - Theme.spacingM - dimmingValue.width - Theme.spacingM
                        minimum: 0
                        maximum: 80
                        step: 5
                        showValue: false
                        anchors.verticalCenter: parent.verticalCenter

                        Binding {
                            target: dimmingSlider
                            property: "value"
                            value: loadValue("backgroundOpacity", 35)
                        }

                        onSliderValueChanged: () => {
                            backgroundOpacityDebounce.restart();
                        }
                    }

                    StyledText {
                        id: dimmingValue
                        text: Math.round(dimmingSlider.value) + "%"
                        font.pixelSize: Theme.fontSizeSmall
                        width: 50
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                StyledText {
                    text: "Controls the backdrop opacity"
                    font.pixelSize: Theme.fontSizeSmall * 0.9
                    opacity: 0.6
                    width: parent.width
                    wrapMode: Text.Wrap
                }
            }

            Timer {
                id: backgroundOpacityDebounce
                interval: 300
                repeat: false
                onTriggered: root.saveValue("backgroundOpacity", Math.round(dimmingSlider.value))
            }
        }
    }

    // ── Tab Navigation ──
    StyledRect {
        visible: root.currentTab === 0
        width: parent.width
        height: tabNavColumn.implicitHeight + Theme.spacingL * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHigh

        Column {
            id: tabNavColumn
            anchors.fill: parent
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            StyledText {
                text: "Tab Navigation"
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Medium
                color: Theme.surfaceText
            }

            ToggleSetting {
                settingKey: "enableTabNavigation"
                label: "Enable Tab Navigation"
                description: "Cycle focus between clipboard, search, categories, pinned, todo, and emoji"
                defaultValue: true
            }

            Column {
                width: parent.width
                spacing: Theme.spacingS

                StyledText {
                    text: "Tab Navigation Order"
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceText
                }

                StyledText {
                    text: "Enable/disable targets and reorder them. Use arrows to move."
                    font.pixelSize: Theme.fontSizeSmall * 0.9
                    opacity: 0.6
                    width: parent.width
                    wrapMode: Text.Wrap
                }

                ListView {
                    id: tabOrderList
                    width: parent.width
                    height: contentHeight
                    spacing: Theme.spacingS
                    interactive: false
                    model: tabOrderModel

                    delegate: RowLayout {
                        width: tabOrderList.width
                        height: 28
                        spacing: Theme.spacingS

                        // Capture index immediately — ListView recycles delegates
                        // and re-evaluates `index` after model mutations, so closures
                        // that close over `index` directly will see the wrong value
                        // for the last item (it gets -1 or the shifted position).
                        readonly property int delegateIndex: index

                        CheckboxRow {
                            id: rowCheck
                            checked: model.enabled
                            label: model.label
                            onCheckedChanged: {
                                tabOrderModel.setProperty(delegateIndex, "enabled", checked);
                                if (!root.tabOrderInitInProgress) {
                                    root.saveTabOrderModel();
                                }
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        DActionButton {
                            width: 26
                            height: 26
                            iconName: "keyboard_arrow_up"
                            backgroundColor: Theme.surfaceContainer
                            iconColor: Theme.surfaceText
                            enabled: delegateIndex > 0
                            onClicked: {
                                const i = delegateIndex;
                                root.moveTabOrderItem(i, i - 1);
                            }
                        }

                        DActionButton {
                            width: 26
                            height: 26
                            iconName: "keyboard_arrow_down"
                            backgroundColor: Theme.surfaceContainer
                            iconColor: Theme.surfaceText
                            enabled: delegateIndex < tabOrderModel.count - 1
                            onClicked: {
                                const i = delegateIndex;
                                root.moveTabOrderItem(i, i + 1);
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Panel Opacity ──
    StyledRect {
        visible: root.currentTab === 0
        width: parent.width
        height: opacityColumn.implicitHeight + Theme.spacingL * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHigh

        Column {
            id: opacityColumn
            anchors.fill: parent
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            StyledText {
                text: "Panel Opacity"
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Medium
                color: Theme.surfaceText
            }

            Timer {
                id: pinnedOpacityDebounce
                interval: 300
                repeat: false
                onTriggered: root.saveValue("panelOpacityPinned", Math.round(pinnedOpacitySlider.value))
            }

            Column {
                width: parent.width
                spacing: 2

                Row {
                    width: parent.width
                    height: 24
                    spacing: Theme.spacingM

                    StyledText {
                        text: "Pinned/ToDo Panel"
                        font.pixelSize: Theme.fontSizeSmall
                        width: 160
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    DSlider {
                        id: pinnedOpacitySlider
                        width: parent.width - 160 - Theme.spacingM - pinnedOpacityValue.width - Theme.spacingM
                        minimum: 20
                        maximum: 100
                        step: 5
                        showValue: false
                        anchors.verticalCenter: parent.verticalCenter

                        Binding {
                            target: pinnedOpacitySlider
                            property: "value"
                            value: loadValue("panelOpacityPinned", 100)
                        }

                        onSliderValueChanged: () => {
                            pinnedOpacityDebounce.restart();
                        }
                    }

                    StyledText {
                        id: pinnedOpacityValue
                        text: Math.round(pinnedOpacitySlider.value) + "%"
                        font.pixelSize: Theme.fontSizeSmall
                        width: 50
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            Timer {
                id: clipboardOpacityDebounce
                interval: 300
                repeat: false
                onTriggered: root.saveValue("panelOpacityClipboard", Math.round(clipboardOpacitySlider.value))
            }

            Column {
                width: parent.width
                spacing: 2

                Row {
                    width: parent.width
                    height: 24
                    spacing: Theme.spacingM

                    StyledText {
                        text: "Clipboard Panel"
                        font.pixelSize: Theme.fontSizeSmall
                        width: 160
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    DSlider {
                        id: clipboardOpacitySlider
                        width: parent.width - 160 - Theme.spacingM - clipboardOpacityValue.width - Theme.spacingM
                        minimum: 20
                        maximum: 100
                        step: 5
                        showValue: false
                        anchors.verticalCenter: parent.verticalCenter

                        Binding {
                            target: clipboardOpacitySlider
                            property: "value"
                            value: loadValue("panelOpacityClipboard", 100)
                        }

                        onSliderValueChanged: () => {
                            clipboardOpacityDebounce.restart();
                        }
                    }

                    StyledText {
                        id: clipboardOpacityValue
                        text: Math.round(clipboardOpacitySlider.value) + "%"
                        font.pixelSize: Theme.fontSizeSmall
                        width: 50
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }
    }

    // ── Feature Toggles ──
    StyledRect {
        visible: root.currentTab === 1
        width: parent.width
        height: featureColumn.implicitHeight + Theme.spacingL * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHigh

        Column {
            id: featureColumn
            anchors.fill: parent
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            StyledText {
                text: "Features"
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Medium
                color: Theme.surfaceText
            }

            ToggleSetting {
                settingKey: "pincardsEnabled"
                label: "Enable Pin Cards"
                description: "Show pinned items panel and allow pinning clipboard items"
                defaultValue: true
            }

            ToggleSetting {
                settingKey: "todoEnabled"
                label: "Enable ToDo"
                description: "Show the ToDo list in the pinned panel"
                defaultValue: true
            }

            ToggleSetting {
                settingKey: "emojiUnicodeEnabled"
                label: "Enable Emoji & Unicode"
                description: "Enable the emoji and unicode selector feature, including the IPC launcher"
                defaultValue: true
            }

            ToggleSetting {
                settingKey: "notecardsEnabled"
                label: "Enable Note Cards"
                description: "Show notecards panel for quick notes"
                defaultValue: true
            }

            SliderSetting {
                settingKey: "noteCardScale"
                label: "Note Card Scale"
                description: "Scale note cards up or down"
                defaultValue: 100
                minimum: 70
                maximum: 140
                unit: "%"
                leftIcon: "zoom_in"
            }
        }
    }

    StyledRect {
        visible: root.currentTab === 1
        width: parent.width
        height: emojiColumn.implicitHeight + Theme.spacingL * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHigh

        Column {
            id: emojiColumn
            anchors.fill: parent
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            StyledText {
                text: "Emoji & Unicode"
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Medium
                color: Theme.surfaceText
            }

            ToggleSetting {
                id: emojiStandaloneLayoutToggle
                settingKey: "emojiStandaloneLayoutOnIpc"
                label: "Separate Emoji Popout On IPC Call"
                description: "When opened through the emoji IPC, show a compact emoji-only layout popout instead of using the main panel"
                defaultValue: true
            }

            ToggleSetting {
                settingKey: "emojiShowInPanel"
                label: "Show Emoji In Main Panel"
                description: "Embed the emoji selector in the ClipboardPlus side panel. Turn this off if you only want the emoji IPC/popout behavior"
                defaultValue: true
            }

            ToggleSetting {
                settingKey: "emojiTrapTabNavigationOnIpc"
                label: "Trap Tab Navigation On Emoji IPC Call"
                description: "When opened specifically for emoji selection through the IPC, move Tab focus only between the search field and emoji list"
                defaultValue: true
            }

            ToggleSetting {
                settingKey: "emojiHideRecentsWhileSearching"
                label: "Hide Recents While Searching"
                description: "Hide the recent emoji row as soon as the emoji search field has text"
                defaultValue: true
            }

            SliderSetting {
                settingKey: "emojiPopupWidth"
                label: "Emoji Popup Width"
                description: "Preferred width for the standalone Windows-style emoji popup"
                defaultValue: 420
                minimum: 320
                maximum: 720
                unit: "px"
                leftIcon: "width"
                visible: emojiStandaloneLayoutToggle.value
            }

            SliderSetting {
                settingKey: "emojiPopupHeight"
                label: "Emoji Popup Height"
                description: "Preferred height for the standalone Windows-style emoji popup"
                defaultValue: 520
                minimum: 320
                maximum: 820
                unit: "px"
                leftIcon: "height"
                visible: emojiStandaloneLayoutToggle.value
            }

            SliderSetting {
                settingKey: "emojiTileSize"
                label: "Emoji Tile Size"
                description: "Adjust the size of emoji and symbol tiles in both embedded and standalone layouts"
                defaultValue: 38
                minimum: 28
                maximum: 64
                unit: "px"
                leftIcon: "grid_view"
            }

            SliderSetting {
                settingKey: "emojiTileGap"
                label: "Emoji Tile Spacing"
                description: "Adjust the spacing between emoji tiles"
                defaultValue: 6
                minimum: 2
                maximum: 16
                unit: "px"
                leftIcon: "space_dashboard"
            }
        }
    }

    // ── Pinned Data Limits ──
    StyledRect {
        visible: root.currentTab === 1
        width: parent.width
        height: limitsColumn.implicitHeight + Theme.spacingL * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHigh

        Column {
            id: limitsColumn
            anchors.fill: parent
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            StyledText {
                text: "Pinned Data Limits"
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Medium
                color: Theme.surfaceText
            }

            Timer {
                id: textLimitDebounce
                interval: 300
                repeat: false
                onTriggered: root.saveValue("maxPinnedTextMb", Math.round(textLimitSlider.value))
            }

            Column {
                width: parent.width
                spacing: 2

                Row {
                    width: parent.width
                    height: 24
                    spacing: Theme.spacingM

                    StyledText {
                        text: "Max Pinned Text Size"
                        font.pixelSize: Theme.fontSizeSmall
                        width: 160
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    DSlider {
                        id: textLimitSlider
                        width: parent.width - 160 - Theme.spacingM - textLimitValue.width - Theme.spacingM
                        minimum: 1
                        maximum: 10
                        step: 1
                        showValue: false
                        anchors.verticalCenter: parent.verticalCenter

                        Binding {
                            target: textLimitSlider
                            property: "value"
                            value: loadValue("maxPinnedTextMb", 1)
                        }

                        onSliderValueChanged: () => {
                            textLimitDebounce.restart();
                        }
                    }

                    StyledText {
                        id: textLimitValue
                        text: Math.round(textLimitSlider.value) + " MB"
                        font.pixelSize: Theme.fontSizeSmall
                        width: 60
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                StyledText {
                    text: "Limit for pinned text size"
                    font.pixelSize: Theme.fontSizeSmall * 0.9
                    opacity: 0.6
                    width: parent.width
                    wrapMode: Text.Wrap
                }
            }

            Timer {
                id: imageLimitDebounce
                interval: 300
                repeat: false
                onTriggered: root.saveValue("maxPinnedImageMb", Math.round(imageLimitSlider.value))
            }

            Column {
                width: parent.width
                spacing: 2

                Row {
                    width: parent.width
                    height: 24
                    spacing: Theme.spacingM

                    StyledText {
                        text: "Max Pinned Image Size"
                        font.pixelSize: Theme.fontSizeSmall
                        width: 160
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    DSlider {
                        id: imageLimitSlider
                        width: parent.width - 160 - Theme.spacingM - imageLimitValue.width - Theme.spacingM
                        minimum: 5
                        maximum: 100
                        step: 1
                        showValue: false
                        anchors.verticalCenter: parent.verticalCenter

                        Binding {
                            target: imageLimitSlider
                            property: "value"
                            value: loadValue("maxPinnedImageMb", 5)
                        }

                        onSliderValueChanged: () => {
                            imageLimitDebounce.restart();
                        }
                    }

                    StyledText {
                        id: imageLimitValue
                        text: Math.round(imageLimitSlider.value) + " MB"
                        font.pixelSize: Theme.fontSizeSmall
                        width: 60
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                StyledText {
                    text: "Limit for pinned image size & image preview in clipboard"
                    font.pixelSize: Theme.fontSizeSmall * 0.9
                    opacity: 0.6
                    width: parent.width
                    wrapMode: Text.Wrap
                }
            }
        }
    }

    // ── Auto-Paste ──
    StyledRect {
        visible: root.currentTab === 1
        width: parent.width
        height: autoPasteColumn.implicitHeight + Theme.spacingL * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHigh

        Column {
            id: autoPasteColumn
            anchors.fill: parent
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            StyledText {
                text: "Auto-Paste"
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Medium
                color: Theme.surfaceText
            }

            ToggleSetting {
                id: autoPasteToggle
                settingKey: "autoPasteOnClick"
                label: "Auto-Paste on Click"
                description: "Automatically paste after selecting with mouse"
                defaultValue: false
            }

            ToggleSetting {
                id: autoPasteRightClickToggle
                settingKey: "autoPasteOnRightClick"
                label: "Right-Click Only"
                description: "Use right-click for auto-paste"
                defaultValue: false
                visible: autoPasteToggle.value === true
            }

            ToggleSetting {
                id: autoPasteEnterToggle
                settingKey: "autoPasteOnEnterSelect"
                label: "Auto-Paste on Enter"
                description: "Auto-paste when selecting with Enter"
                defaultValue: false
            }

            ToggleSetting {
                settingKey: "resetSelectionAfterPasteClose"
                label: "Reset Clipboard Selection After Paste"
                description: "Only for clipboard items: after paste closes the panel, reopen with the first clipboard item selected. Does not affect pinned or todo."
                defaultValue: false
            }

            Timer {
                id: autoPasteDelayDebounce
                interval: 300
                repeat: false
                onTriggered: root.saveValue("autoPasteDelay", Math.round(autoPasteDelaySlider.value))
            }

            Column {
                width: parent.width
                spacing: 2
                visible: autoPasteToggle.value === true || autoPasteEnterToggle.value === true

                Row {
                    width: parent.width
                    height: 24
                    spacing: Theme.spacingM

                    StyledText {
                        text: "Paste Delay"
                        font.pixelSize: Theme.fontSizeSmall
                        width: 160
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    DSlider {
                        id: autoPasteDelaySlider
                        width: parent.width - 160 - Theme.spacingM - autoPasteDelayValue.width - Theme.spacingM
                        minimum: 100
                        maximum: 1000
                        step: 50
                        showValue: false
                        anchors.verticalCenter: parent.verticalCenter

                        Binding {
                            target: autoPasteDelaySlider
                            property: "value"
                            value: loadValue("autoPasteDelay", 300)
                        }

                        onSliderValueChanged: () => {
                            autoPasteDelayDebounce.restart();
                        }
                    }

                    StyledText {
                        id: autoPasteDelayValue
                        text: Math.round(autoPasteDelaySlider.value) + " ms"
                        font.pixelSize: Theme.fontSizeSmall
                        width: 60
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                StyledText {
                    text: "Delay before auto-paste runs"
                    font.pixelSize: Theme.fontSizeSmall * 0.9
                    opacity: 0.6
                    width: parent.width
                    wrapMode: Text.Wrap
                }
            }
        }
    }

    // ── Paths ──
    StyledRect {
        visible: root.currentTab === 2
        width: parent.width
        height: clipboardColumn.implicitHeight + Theme.spacingL * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHigh

        Column {
            id: clipboardColumn
            anchors.fill: parent
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            StyledText {
                text: "Clipboard"
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Medium
                color: Theme.surfaceText
            }

            ToggleSetting {
                settingKey: "useDmsClipboard"
                label: "Use Built-in DMS Clipboard"
                description: "Use `DMSService` for getting clipboard history and clipboard copy/paste instead of cliphist and wl-clipboard."
                defaultValue: true
            }

            ToggleSetting {
                settingKey: "listenClipboardWhileOpen"
                label: "Listen for clipboard when widget is opened"
                description: "Update clipboard list automatically while the panel is open"
                defaultValue: false
            }

            ToggleSetting {
                id: decodeToggle
                settingKey: "enableFullTextDecode"
                label: "Enable Full Text Decode"
                description: "Decode (show) full clipboard entries for cards (can increase CPU usage)"
                defaultValue: false
            }

            Column {
                width: parent.width
                spacing: 4
                visible: decodeToggle.value

                StyledText {
                    text: "Max Decoded Text Length"
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceText
                }

                Row {
                    width: parent.width
                    height: 24
                    spacing: Theme.spacingM

                    DSlider {
                        id: decodeLimitSlider
                        width: parent.width - 90
                        minimum: 100
                        maximum: 500
                        step: 10
                        showValue: false
                        anchors.verticalCenter: parent.verticalCenter

                        Binding {
                            target: decodeLimitSlider
                            property: "value"
                            value: loadValue("maxDecodedTextLength", 250)
                        }

                        onSliderValueChanged: decodeLimitDebounce.restart()
                    }

                    StyledText {
                        id: decodeLimitValue
                        text: Math.round(decodeLimitSlider.value) + " chars"
                        font.pixelSize: Theme.fontSizeSmall
                        width: 70
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Timer {
                    id: decodeLimitDebounce
                    interval: 200
                    repeat: false
                    onTriggered: root.saveValue("maxDecodedTextLength", Math.round(decodeLimitSlider.value))
                }
            }

            StyledText {
                visible: decodeToggle.value
                width: parent.width
                text: "Warning: Enabling this can cause increase in cpu usage, especially with large histories."
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.warning
                wrapMode: Text.WordWrap
            }
        }
    }

    // ── Paths ──
    StyledRect {
        visible: root.currentTab === 3
        width: parent.width
        height: pathsColumn.implicitHeight + Theme.spacingL * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHigh

        Column {
            id: pathsColumn
            anchors.fill: parent
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            StyledText {
                text: "Paths"
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Medium
                color: Theme.surfaceText
            }

            Column {
                width: parent.width
                spacing: 6

                StyledText {
                    text: "Base Data Path"
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceText
                }

                DTextField {
                    id: dataPathInput
                    width: parent.width
                    placeholderText: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/dms-clipboardPlus"
                    text: loadValue("dataBasePath", "")
                    onEditingFinished: root.saveValue("dataBasePath", text.trim())
                }

                StyledText {
                    text: "Leave empty to use the default path"
                    font.pixelSize: Theme.fontSizeSmall * 0.9
                    opacity: 0.6
                    width: parent.width
                    wrapMode: Text.Wrap
                }
            }

            Column {
                width: parent.width
                spacing: 6

                StyledText {
                    text: "Export Path (.txt)"
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceText
                }

                DTextField {
                    id: exportPathInput
                    width: parent.width
                    placeholderText: Quickshell.env("HOME") + "/Documents"
                    text: loadValue("exportPath", "")
                    onEditingFinished: root.saveValue("exportPath", text.trim())
                }

                StyledText {
                    text: "Leave empty to export to ~/Documents"
                    font.pixelSize: Theme.fontSizeSmall * 0.9
                    opacity: 0.6
                    width: parent.width
                    wrapMode: Text.Wrap
                }
            }
        }
    }
}
