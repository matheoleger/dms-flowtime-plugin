import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Widgets
import qs.Modules.Plugins

PluginComponent {
    id: root

    property int breakDividerRatio: pluginData.breakDividerRatio || 5
    property bool autoStartBreaks: pluginData.autoStartBreaks ?? false
    property bool autoStartFlowtimes: pluginData.autoStartFlowtimes ?? false
    property bool autoSetDND: pluginData.autoSetDND ?? false
    property var last7DaysData: []
    property string currentDateKey: ""

    onPluginServiceChanged: {
        if (pluginService) {
            currentDateKey = formatDateKey(new Date());
            globalCompletedFlowtimes.set(pluginService.loadPluginData("dankFlowtimeTimer", "completedFlowtimes-" + currentDateKey, 0));
            loadLast7Days();
        }
    }

    Timer {
        id: dateCheckTimer
        interval: 60000
        repeat: true
        running: true
        onTriggered: {
            const newDateKey = formatDateKey(new Date());
            if (newDateKey !== root.currentDateKey) {
                root.currentDateKey = newDateKey;
                if (pluginService) {
                    globalCompletedFlowtimes.set(pluginService.loadPluginData("dankFlowtimeTimer", "completedFlowtimes-" + newDateKey, 0));
                    loadLast7Days();
                }
            }
        }
    }

    function formatDateKey(date) {
        const year = date.getFullYear();
        const month = (date.getMonth() + 1).toString().padStart(2, '0');
        const day = date.getDate().toString().padStart(2, '0');
        return year + "-" + month + "-" + day;
    }

    function loadLast7Days() {
        if (!pluginService)
            return;
        let data = [];
        const today = new Date();
        const todayKey = formatDateKey(today);

        for (let i = 6; i >= 0; i--) {
            const date = new Date(today);
            date.setDate(today.getDate() - i);
            const dateKey = formatDateKey(date);

            let count = 0;
            if (dateKey === todayKey) {
                count = globalCompletedFlowtimes.value;
            } else {
                count = pluginService.loadPluginData("dankFlowtimeTimer", "completedFlowtimes-" + dateKey, 0);
            }

            data.push({
                date: dateKey,
                count: count,
                dayLabel: i === 0 ? "Today" : ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][date.getDay()]
            });
        }

        last7DaysData = data;
        cleanupOldData();
    }

    function cleanupOldData() {
        if (!pluginService)
            return;
        const today = new Date();
        const cutoffDate = new Date(today);
        cutoffDate.setDate(today.getDate() - 7);

        for (let daysAgo = 8; daysAgo <= 30; daysAgo++) {
            const date = new Date(today);
            date.setDate(today.getDate() - daysAgo);
            const dateKey = formatDateKey(date);
            const key = "completedFlowtimes-" + dateKey;

            const value = pluginService.loadPluginData("dankFlowtimeTimer", key, null);
            if (value !== null) {
                pluginService.savePluginData("dankFlowtimeTimer", key, undefined);
            }
        }
    }

    PluginGlobalVar {
        id: globalRemainingSeconds
        varName: "remainingSeconds"
        defaultValue: 0
    }

    PluginGlobalVar {
        id: globalTotalSeconds
        varName: "totalSeconds"
        defaultValue: 0
    }

    PluginGlobalVar {
        id: globalIsRunning
        varName: "isRunning"
        defaultValue: false
    }

    PluginGlobalVar {
        id: globalTimerState
        varName: "timerState"
        defaultValue: "work"
    }

    PluginGlobalVar {
        id: globalCompletedFlowtimes
        varName: "completedFlowtimes"
        defaultValue: 0
    }

    PluginGlobalVar {
        id: globalTimerOwnerId
        varName: "timerOwnerId"
        defaultValue: ""
    }

    property string instanceId: Math.random().toString(36).substring(2)

    Timer {
        id: flowtimeTimer
        interval: 1000
        repeat: true
        running: globalIsRunning.value && globalTimerOwnerId.value === root.instanceId
        onTriggered: {
            if (globalTimerState.value === "work") {
                globalTotalSeconds.set(globalTotalSeconds.value + 1);
            } else {
                if (globalRemainingSeconds.value > 0) {
                    globalRemainingSeconds.set(globalRemainingSeconds.value - 1);
                } else {
                    root.timerComplete();
                }
            }
        }
    }

    function timerComplete() {
        globalIsRunning.set(false);

        if (globalTimerState.value === "work")
            return;

        // globalCompletedFlowtimes.set(globalCompletedFlowtimes.value + 1);
        // if (pluginService) {
        //     const dateKey = formatDateKey(new Date());
        //     pluginService.savePluginData("dankFlowtimeTimer", "completedFlowtimes-" + dateKey, globalCompletedFlowtimes.value);
        //     loadLast7Days();
        // }

        Quickshell.execDetached(["sh", "-c", "notify-send 'Break Complete' 'Ready for another flowtime?' -u normal"]);
        root.startWork(root.autoStartFlowtimes);

    // if (globalTimerState.value === "work") {
    //     globalCompletedFlowtimes.set(globalCompletedFlowtimes.value + 1);
    //     if (pluginService) {
    //         const dateKey = formatDateKey(new Date());
    //         pluginService.savePluginData("dankFlowtimeTimer", "completedFlowtimes-" + dateKey, globalCompletedFlowtimes.value);
    //         loadLast7Days();
    //     }

    //     Quickshell.execDetached(["sh", "-c", "notify-send 'Flowtime Complete' 'Time for a break!' -u normal"]);

    //     if (root.autoSetDND) {
    //         SessionData.setDoNotDisturb(false);
    //     }

    //     root.startBreak(root.autoStartBreaks);
    // } else {
    //     Quickshell.execDetached(["sh", "-c", "notify-send 'Break Complete' 'Ready for another flowtime?' -u normal"]);
    //     root.startWork(root.autoStartFlowtimes);
    // }
    }

    function startWork(autoStart) {
        globalTimerState.set("work");
        globalTotalSeconds.set(0);
        if (autoStart) {
            globalTimerOwnerId.set(root.instanceId);

            if (root.autoSetDND) {
                SessionData.setDoNotDisturb(true);
            }
        }
        globalIsRunning.set(autoStart ?? false);
    }

    function startBreak(autoStart) {
        if (globalTimerState.value === "work") {
            globalCompletedFlowtimes.set(globalCompletedFlowtimes.value + 1);
            if (pluginService) {
                const dateKey = formatDateKey(new Date());
                pluginService.savePluginData("dankFlowtimeTimer", "completedFlowtimes-" + dateKey, globalCompletedFlowtimes.value);
                loadLast7Days();
            }

            if (root.autoSetDND)
                SessionData.setDoNotDisturb(false);
        }
        globalTimerState.set("break");
        globalTotalSeconds.set(Math.floor(globalTotalSeconds.value / root.breakDividerRatio)); // WARNING: need to verify how it handle float value?
        globalRemainingSeconds.set(globalTotalSeconds.value);
        if (autoStart) {
            globalTimerOwnerId.set(root.instanceId);
        }
        globalIsRunning.set(autoStart ?? false);
    }

    function toggleTimer() {
        if (!globalIsRunning.value) {
            globalTimerOwnerId.set(root.instanceId);
        }
        globalIsRunning.set(!globalIsRunning.value);
        if (root.autoSetDND && globalTimerState.value === "work") {
            SessionData.setDoNotDisturb(globalIsRunning.value);
        }
    }

    function resetTimer() {
        globalIsRunning.set(false);
        if (root.autoSetDND && globalTimerState.value === "work") {
            SessionData.setDoNotDisturb(false);
        }
        globalRemainingSeconds.set(globalTotalSeconds.value);
    }

    function formatTime(seconds, isVertical = false) {
        const mins = Math.floor(seconds / 60);
        const secs = seconds % 60;
        return isVertical ? mins + "\n" + (secs < 10 ? "0" : "") + secs : mins + " : " + (secs < 10 ? "0" : "") + secs;
    }

    function getStateColor() {
        if (globalTimerState.value === "work")
            return Theme.primary;
        if (globalTimerState.value === "shortBreak")
            return Theme.info;
        return Theme.warning;
    }

    function getStateIcon() {
        if (globalTimerState.value === "work")
            return "laptop";
        return "coffee";
    }

    IpcHandler {
        function resetTimer(): string {
            root.resetTimer();
            return "POMDORO_TIME_RESET_SUCCESS";
        }

        function toggleTimer(): string {
            root.toggleTimer();
            return globalIsRunning.value ? "Timer is running" : "Timer is paused";
        }

        function startWork(): string {
            root.startWork(true);
            return "FLOWTIME_WORK_STARTED";
        }

        function startBreak(): string {
            root.startBreak(true);
            return "FLOWTIME_SHORT_BREAK_STARTED";
        }

        target: "flowtimeTimer"
    }

    Timer {
        id: initTimer
        interval: 100
        repeat: false
        running: true
        onTriggered: {
            if (globalRemainingSeconds.value === 0 && globalTotalSeconds.value === 0) {
                root.startWork(false);
            }
        }
    }

    horizontalBarPill: Component {
        Row {
            spacing: Theme.spacingXS

            DankIcon {
                name: root.getStateIcon()
                size: Theme.iconSize - 6
                color: root.getStateColor()
                anchors.verticalCenter: parent.verticalCenter
            }

            StyledText {
                text: {
                    if (globalTimerState.value === "work") {
                        root.formatTime(globalTotalSeconds.value, false);
                    } else {
                        root.formatTime(globalRemainingSeconds.value, false);
                    }
                }
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                color: Theme.surfaceVariantText
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    verticalBarPill: Component {
        Column {
            spacing: Theme.spacingXS

            DankIcon {
                name: root.getStateIcon()
                size: Theme.iconSize - 6
                color: root.getStateColor()
                anchors.horizontalCenter: parent.horizontalCenter
            }

            StyledText {
                text: {
                    if (globalTimerState.value === "work") {
                        root.formatTime(globalTotalSeconds.value, true);
                    } else {
                        root.formatTime(globalRemainingSeconds.value, true);
                    }
                }
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                color: Theme.surfaceVariantText
                anchors.horizontalCenter: parent.horizontalCenter
            }
        }
    }

    popoutContent: Component {
        PopoutComponent {
            id: popout

            headerText: "Flowtime Timer"
            detailsText: {
                if (globalTimerState.value === "work")
                    return "Focus session • " + globalCompletedFlowtimes.value + " completed";

                return "Break";
            }
            showCloseButton: true

            Column {
                id: popoutContentColumn
                width: parent.width
                spacing: Theme.spacingM

                Item {
                    width: parent.width
                    height: 180

                    Rectangle {
                        width: 180
                        height: 180
                        radius: 90
                        anchors.centerIn: parent
                        color: "transparent"
                        border.width: 8
                        border.color: Qt.rgba(root.getStateColor().r, root.getStateColor().g, root.getStateColor().b, 0.2)

                        Canvas {
                            id: progressCanvas
                            width: parent.width - 16
                            height: parent.height - 16
                            anchors.centerIn: parent

                            onPaint: {
                                var ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                ctx.lineWidth = 8;
                                ctx.strokeStyle = root.getStateColor();
                                ctx.beginPath();
                                const centerX = width / 2;
                                const centerY = height / 2;
                                const radius = (width - 8) / 2;

                                var progress = 0;

                                if (globalTimerState.value === "work") {
                                    progress = globalTotalSeconds.value / 3600;
                                } else {
                                    progress = globalRemainingSeconds.value / globalTotalSeconds.value;
                                }

                                const startAngle = -Math.PI / 2;
                                const endAngle = startAngle + (2 * Math.PI * progress);
                                ctx.arc(centerX, centerY, radius, startAngle, endAngle, false);
                                ctx.stroke();
                            }

                            Connections {
                                target: globalRemainingSeconds
                                function onValueChanged() {
                                    progressCanvas.requestPaint();
                                }
                            }

                            Connections {
                                target: globalTotalSeconds
                                function onValueChanged() {
                                    progressCanvas.requestPaint();
                                }
                            }
                        }

                        Column {
                            anchors.centerIn: parent
                            spacing: Theme.spacingXS

                            StyledText {
                                text: {
                                    if (globalTimerState.value === "work") {
                                        root.formatTime(globalTotalSeconds.value);
                                    } else {
                                        root.formatTime(globalRemainingSeconds.value);
                                    }
                                }
                                font.pixelSize: 36
                                font.weight: Font.Bold
                                color: root.getStateColor()
                                anchors.horizontalCenter: parent.horizontalCenter
                                horizontalAlignment: Text.AlignHCenter
                                width: 120
                            }

                            StyledText {
                                text: {
                                    if (globalTimerState.value === "work")
                                        return "Work";
                                    // if (globalTimerState.value === "shortBreak")
                                    //     return "Short Break";
                                    // return "Long Break";
                                    return "Break";
                                }
                                font.pixelSize: Theme.fontSizeMedium
                                color: Theme.surfaceVariantText
                                anchors.horizontalCenter: parent.horizontalCenter
                            }
                        }
                    }
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: Theme.spacingM

                    Rectangle {
                        width: 64
                        height: 64
                        radius: 32
                        color: playArea.containsMouse ? Qt.rgba(root.getStateColor().r, root.getStateColor().g, root.getStateColor().b, 0.2) : "transparent"

                        DankIcon {
                            anchors.centerIn: parent
                            name: globalIsRunning.value ? "pause" : "play_arrow"
                            size: 32
                            color: root.getStateColor()
                        }

                        MouseArea {
                            id: playArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleTimer()
                        }
                    }

                    Rectangle {
                        width: 64
                        height: 64
                        radius: 32
                        color: resetArea.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                        DankIcon {
                            anchors.centerIn: parent
                            name: "refresh"
                            size: 24
                            color: Theme.surfaceText
                        }

                        MouseArea {
                            id: resetArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.resetTimer()
                        }
                    }
                }

                Column {
                    width: parent.width
                    spacing: Theme.spacingS

                    StyledText {
                        text: "Quick Actions"
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                    }

                    Row {
                        id: quickActionsRow
                        width: parent.width
                        spacing: Theme.spacingS

                        property real buttonWidth: (width - spacing * 2) / 2

                        DankButton {
                            text: "Work"
                            iconName: "laptop"
                            width: quickActionsRow.buttonWidth
                            onClicked: root.startWork(false)
                        }

                        DankButton {
                            text: "Break"
                            iconName: "coffee"
                            width: quickActionsRow.buttonWidth
                            onClicked: root.startBreak(false)
                        }
                    }
                }

                StyledRect {
                    width: parent.width
                    height: statsColumn.implicitHeight + Theme.spacingM * 2
                    radius: Theme.cornerRadius
                    color: Theme.surfaceContainerHigh

                    Column {
                        id: statsColumn
                        anchors.fill: parent
                        anchors.margins: Theme.spacingM
                        spacing: Theme.spacingXS

                        Row {
                            spacing: Theme.spacingM

                            DankIcon {
                                name: "check_circle"
                                size: Theme.iconSize
                                color: Theme.primary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            StyledText {
                                text: globalCompletedFlowtimes.value + " flowtimes completed"
                                font.pixelSize: Theme.fontSizeMedium
                                color: Theme.surfaceText
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        // StyledText {
                        //     text: "Next long break after " + (4 - (globalCompletedFlowtimes.value % 4)) + " more"
                        //     font.pixelSize: Theme.fontSizeSmall
                        //     color: Theme.surfaceVariantText
                        //     leftPadding: Theme.iconSize + Theme.spacingM
                        // }
                    }
                }

                StyledRect {
                    width: parent.width
                    height: last7DaysColumn.implicitHeight + Theme.spacingM * 2
                    radius: Theme.cornerRadius
                    color: Theme.surfaceContainerHigh

                    Column {
                        id: last7DaysColumn
                        anchors.fill: parent
                        anchors.margins: Theme.spacingM
                        spacing: Theme.spacingS

                        StyledText {
                            text: "Last 7 Days"
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                        }

                        Row {
                            width: parent.width
                            spacing: Theme.spacingXS
                            height: 60

                            Repeater {
                                model: root.last7DaysData

                                Item {
                                    width: (parent.width - (parent.spacing * 6)) / 7
                                    height: parent.height

                                    Column {
                                        anchors.fill: parent
                                        spacing: Theme.spacingXS

                                        Item {
                                            width: parent.width
                                            height: 40

                                            Rectangle {
                                                width: parent.width
                                                height: 2
                                                anchors.bottom: parent.bottom
                                                radius: 1
                                                color: Qt.rgba(root.getStateColor().r, root.getStateColor().g, root.getStateColor().b, 0.2)
                                            }

                                            Rectangle {
                                                width: parent.width
                                                height: {
                                                    let maxCount = 1;
                                                    for (let i = 0; i < root.last7DaysData.length; i++) {
                                                        if (root.last7DaysData[i].count > maxCount) {
                                                            maxCount = root.last7DaysData[i].count;
                                                        }
                                                    }
                                                    const barHeight = (modelData.count / maxCount) * (parent.height - 2);
                                                    return Math.max(barHeight, modelData.count > 0 ? 4 : 0);
                                                }
                                                anchors.bottom: parent.bottom
                                                radius: 2
                                                color: modelData.dayLabel === "Today" ? root.getStateColor() : Qt.rgba(root.getStateColor().r, root.getStateColor().g, root.getStateColor().b, 0.6)

                                                StyledText {
                                                    text: modelData.count > 0 ? modelData.count : ""
                                                    font.pixelSize: Theme.fontSizeXSmall
                                                    color: Theme.surfaceText
                                                    anchors.centerIn: parent
                                                    visible: modelData.count > 0 && parent.height > 12
                                                }
                                            }
                                        }

                                        StyledText {
                                            text: modelData.dayLabel
                                            font.pixelSize: Theme.fontSizeXSmall
                                            color: modelData.dayLabel === "Today" ? Theme.surfaceText : Theme.surfaceVariantText
                                            horizontalAlignment: Text.AlignHCenter
                                            width: parent.width
                                            elide: Text.ElideRight
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
