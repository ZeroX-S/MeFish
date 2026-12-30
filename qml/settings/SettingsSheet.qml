import QtQuick 2.6
import MeFish 1.0
import "../components"
import "../components/N9Strings.js" as S

// Full Nokia N9 duicontrolpanel-styled Settings & Customize Sheets (Project-AmiiGo SettingsActivity.kt).
// Supports:
//  - panelMode == "" -> Main Home Settings list (System Home, Appearance, Status bar, Applications, Overview, Today, Feed, About)
//  - panelMode == "launcher" / "switcher" / "events" / "feed" -> Direct panel Customize sheet
Item {
    id: root

    property var theme
    property real topInset: 0
    property real bottomInset: 0
    property bool isOpen: false
    property bool standaloneApp: false
    property string panelMode: ""   // "", "launcher", "switcher", "events", "feed"
    property string subPage: ""     // "", "system", "appearance", "statusbar", "apps", "overview", "today", "feed", "about", "hidden", "rename", "wallpaper", "backups"
    property string toastText: ""

    signal closed()
    signal takeTourRequested()
    signal desktopSwitched(bool toHarmattan)

    N9Haptics { id: sheetHaptics }

    Timer {
        id: standaloneQuitTimer
        interval: 140
        repeat: false
        onTriggered: Qt.quit()
    }

    function performDesktopSwitch(enableHarmattan) {
        if (!MeFishSystem.lipstickHookInstalled) {
            root.showToast(MeFishConfig.isZh ? "请先执行一次 devel-su mefish-ctl enable" : "Run devel-su mefish-ctl enable first");
            return;
        }
        sheetHaptics.tick();
        if (MeFishSystem.lipstickEnabled === enableHarmattan) {
            if (root.standaloneApp) standaloneQuitTimer.restart();
            else root.close();
            return;
        }
        MeFishSystem.setLipstickEnabledSync(enableHarmattan);
        root.desktopSwitched(enableHarmattan);
        root.showToast(enableHarmattan
            ? (MeFishConfig.isZh ? "已切换至 MeFish Harmattan 桌面" : "Switched to MeFish Harmattan Home")
            : (MeFishConfig.isZh ? "已切换至标准 Sailfish OS 桌面" : "Switched to Standard Sailfish OS Home"));
        if (root.standaloneApp) {
            standaloneQuitTimer.restart();
        } else if (!enableHarmattan) {
            root.close();
        }
    }

    function openMain(initialSub) {
        panelMode = "";
        subPage = initialSub || "";
        isOpen = true;
        MeFishSystem.refreshNow();
    }

    function openPanel(panel) {
        panelMode = panel || "";
        subPage = "";
        isOpen = true;
        MeFishSystem.refreshNow();
    }

    function close() {
        isOpen = false;
        Qt.inputMethod.hide();
        closed();
    }

    function showToast(msg) {
        toastText = msg;
        toastTimer.restart();
    }

    function u(v) { return theme ? theme.px(v) : v * 2.25 }
    function iu(v) { return Math.round(u(v)) }
    function tu(v) { return Math.max(10, Math.round(u(v))) }

    readonly property string activeView: {
        if (subPage !== "") return subPage;
        if (panelMode === "launcher") return "panel_launcher";
        if (panelMode === "switcher") return "overview";
        if (panelMode === "events") return "today";
        if (panelMode === "feed") return "feed";
        return "main";
    }

    readonly property string headerTitle: {
        var z = MeFishConfig.isZh;
        if (activeView === "main") return S.t(z, "home_settings");
        if (activeView === "panel_launcher") return z ? "个性化应用网格" : "Customize Applications";
        if (activeView === "system") return S.t(z, "sec_system_title");
        if (activeView === "appearance") return S.t(z, "sec_appearance_title");
        if (activeView === "statusbar") return S.t(z, "sec_statusbar_title");
        if (activeView === "apps") return S.t(z, "sec_apps_title");
        if (activeView === "overview") return S.t(z, "sec_overview_title");
        if (activeView === "today") return S.t(z, "sec_today_title");
        if (activeView === "feed") return S.t(z, "sec_feed_title");
        if (activeView === "about") return S.t(z, "sec_about_title");
        if (activeView === "hidden") return z ? "隐藏应用" : "Hidden apps";
        if (activeView === "rename") return z ? "重命名应用" : "Rename apps";
        if (activeView === "wallpaper") return z ? "选择壁纸" : "Choose wallpaper";
        if (activeView === "backups") return z ? "恢复备份" : "Restore backup";
        return S.t(z, "home_settings");
    }

    Connections {
        target: MeFishWeather
        onCitySearchDone: root.showToast(message)
    }
    Connections {
        target: MeFishFeed
        onSourceAddDone: root.showToast(message)
    }

    property real animP: isOpen ? 1.0 : 0.0
    Behavior on animP { NumberAnimation { duration: 245; easing.type: Easing.OutCubic } }

    visible: animP > 0.005
    opacity: animP
    z: 28

    Rectangle {
        anchors.fill: parent
        color: "#000000"
        MouseArea { anchors.fill: parent; onClicked: {} }
    }

    // Top view header bar (MSheet 72 N9 px header strip with back/title)
    BorderImage {
        id: headerBar
        anchors.top: parent.top
        anchors.topMargin: root.topInset
        anchors.left: parent.left
        anchors.right: parent.right
        height: root.iu(72)
        source: theme ? theme.art("n9_view_header") : ""
        border { left: 16; top: 16; right: 16; bottom: 16 }
        z: 10

        Row {
            anchors.fill: parent
            anchors.leftMargin: root.iu(16)
            anchors.rightMargin: root.iu(16)
            spacing: root.iu(12)

            // Back button when inside a subpage
            Item {
                visible: root.subPage !== ""
                width: root.iu(44)
                height: parent.height
                Text {
                    anchors.centerIn: parent
                    text: "\u2039"
                    color: backMa.pressed ? "#4591FF" : "#FFFFFF"
                    font.family: theme ? theme.fontLight : "sans-serif"
                    font.pixelSize: root.tu(44)
                }
                MouseArea {
                    id: backMa
                    anchors.fill: parent
                    onClicked: {
                        Qt.inputMethod.hide();
                        root.subPage = "";
                    }
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - (root.subPage !== "" ? root.iu(64) : root.iu(12))
                text: root.headerTitle
                color: "#FFFFFF"
                font.family: theme ? theme.fontLight : "sans-serif"
                font.pixelSize: root.tu(30)
                elide: Text.ElideRight
            }
        }
    }

    // Main scrollable settings content
    Flickable {
        id: scroll
        anchors.top: headerBar.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        clip: true
        contentWidth: width
        contentHeight: contentCol.implicitHeight + root.iu(150) + root.bottomInset

        onVisibleChanged: if (visible) contentY = 0
        Connections {
            target: root
            onActiveViewChanged: scroll.contentY = 0
        }

        Column {
            id: contentCol
            x: root.iu(16)
            y: root.iu(16)
            width: scroll.width - root.iu(32)
            spacing: root.iu(4)

            // =========================================================================
            // MAIN LIST
            // =========================================================================
            Column {
                visible: root.activeView === "main"
                width: parent.width
                spacing: 0

                // Direct One-Tap Desktop Environment Switcher (Standard Sailfish OS <-> MeFish Harmattan)
                Rectangle {
                    width: contentCol.width
                    height: switchCardCol.implicitHeight + root.iu(28)
                    radius: root.u(10)
                    color: "#14171C"
                    border.width: 1
                    border.color: MeFishSystem.lipstickEnabled ? "#4448A622" : "#444591FF"

                    Column {
                        id: switchCardCol
                        x: root.iu(14)
                        y: root.iu(14)
                        width: parent.width - root.iu(28)
                        spacing: root.iu(10)

                        Row {
                            width: parent.width
                            spacing: root.iu(8)

                            Rectangle {
                                width: root.iu(10)
                                height: width
                                radius: width * 0.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: MeFishSystem.lipstickEnabled ? "#48A622" : "#4591FF"
                            }

                            Text {
                                width: parent.width - root.iu(20)
                                text: MeFishSystem.lipstickEnabled
                                    ? (MeFishConfig.isZh ? "当前桌面：MeFish Harmattan 桌面" : "Current: MeFish Harmattan Home")
                                    : (MeFishConfig.isZh ? "当前桌面：标准 Sailfish OS 桌面" : "Current: Standard Sailfish OS Home")
                                color: "#FFFFFF"
                                font.family: theme ? theme.fontBold : "sans-serif"
                                font.bold: true
                                font.pixelSize: root.tu(22)
                                elide: Text.ElideRight
                            }
                        }

                        Text {
                            width: parent.width
                            text: MeFishSystem.lipstickHookInstalled
                                ? (MeFishConfig.isZh
                                    ? "一键在原生 Sailfish OS 桌面与 Nokia N9 Harmattan 桌面间无缝直切"
                                    : "Switch seamlessly between Standard Sailfish OS Home and MeFish Harmattan Home")
                                : (MeFishConfig.isZh
                                    ? "请先执行一次 devel-su mefish-ctl enable 挂载无损壳层"
                                    : "Run 'devel-su mefish-ctl enable' once first")
                            color: "#B8BEC8"
                            font.family: theme ? theme.fontLight : "sans-serif"
                            font.pixelSize: root.tu(16)
                            wrapMode: Text.WordWrap
                        }

                        Row {
                            width: parent.width
                            height: root.iu(46)
                            spacing: root.iu(8)

                            // Button 1: Standard Sailfish OS Desktop
                            Rectangle {
                                width: (parent.width - parent.spacing) * 0.5
                                height: parent.height
                                radius: root.u(8)
                                readonly property bool isCur: !MeFishSystem.lipstickEnabled
                                color: isCur ? "#4591FF" : (sfosBtnMa.pressed ? "#343942" : "#252930")
                                border.width: 1
                                border.color: isCur ? "#70B0FF" : "#3A3F48"

                                Text {
                                    anchors.centerIn: parent
                                    width: parent.width - root.iu(12)
                                    horizontalAlignment: Text.AlignHCenter
                                    text: (MeFishConfig.isZh ? "标准 SFOS 桌面" : "Standard SFOS") + (parent.isCur ? "  \u2713" : "")
                                    color: "#FFFFFF"
                                    font.family: parent.isCur ? (theme ? theme.fontBold : "sans-serif") : (theme ? theme.fontRegular : "sans-serif")
                                    font.bold: parent.isCur
                                    font.pixelSize: root.tu(17)
                                    elide: Text.ElideRight
                                }

                                MouseArea {
                                    id: sfosBtnMa
                                    anchors.fill: parent
                                    onClicked: root.performDesktopSwitch(false)
                                }
                            }

                            // Button 2: MeFish Harmattan Desktop
                            Rectangle {
                                width: (parent.width - parent.spacing) * 0.5
                                height: parent.height
                                radius: root.u(8)
                                readonly property bool isCur: MeFishSystem.lipstickEnabled
                                color: isCur ? "#3B8E1E" : (mefishBtnMa.pressed ? "#343942" : "#252930")
                                border.width: 1
                                border.color: isCur ? "#6AD044" : "#3A3F48"

                                Text {
                                    anchors.centerIn: parent
                                    width: parent.width - root.iu(12)
                                    horizontalAlignment: Text.AlignHCenter
                                    text: (MeFishConfig.isZh ? "MeFish 桌面" : "MeFish Home") + (parent.isCur ? "  \u2713" : "")
                                    color: "#FFFFFF"
                                    font.family: parent.isCur ? (theme ? theme.fontBold : "sans-serif") : (theme ? theme.fontRegular : "sans-serif")
                                    font.bold: parent.isCur
                                    font.pixelSize: root.tu(17)
                                    elide: Text.ElideRight
                                }

                                MouseArea {
                                    id: mefishBtnMa
                                    anchors.fill: parent
                                    onClicked: root.performDesktopSwitch(true)
                                }
                            }
                        }
                    }
                }

                Item { width: 1; height: root.iu(10) }

                Repeater {
                    model: [
                        { id: "system", title: S.t(MeFishConfig.isZh, "sec_system_title"), icon: "n9_settings_passcode",
                          sub: MeFishSystem.lipstickEnabled ? S.t(MeFishConfig.isZh, "sec_system_active") : S.t(MeFishConfig.isZh, "sec_system_standalone") },
                        { id: "appearance", title: S.t(MeFishConfig.isZh, "sec_appearance_title"), icon: "n9_settings_personalize",
                          sub: S.t(MeFishConfig.isZh, "sec_appearance_sub") },
                        { id: "statusbar", title: S.t(MeFishConfig.isZh, "sec_statusbar_title"), icon: "n9_settings_battery",
                          sub: MeFishConfig.systemStatusBar ? S.t(MeFishConfig.isZh, "sec_statusbar_sfos") : S.t(MeFishConfig.isZh, "sec_statusbar_n9") },
                        { id: "apps", title: S.t(MeFishConfig.isZh, "sec_apps_title"), icon: "n9_settings_applications",
                          sub: MeFishApps.hiddenCount === 0 ? S.t(MeFishConfig.isZh, "sec_apps_sub") : S.t(MeFishConfig.isZh, "sec_apps_hidden", MeFishApps.hiddenCount) },
                        { id: "overview", title: S.t(MeFishConfig.isZh, "sec_overview_title"), icon: "n9_settings_overview",
                          sub: S.t(MeFishConfig.isZh, "sec_overview_sub") },
                        { id: "today", title: S.t(MeFishConfig.isZh, "sec_today_title"), icon: "n9_settings_time_date",
                          sub: MeFishConfig.weatherMode === "off" ? S.t(MeFishConfig.isZh, "sec_today_sub_off") : S.t(MeFishConfig.isZh, "sec_today_sub_wx", MeFishConfig.weatherCity) },
                        { id: "feed", title: S.t(MeFishConfig.isZh, "sec_feed_title"), icon: "n9_settings_notification",
                          sub: MeFishFeed.sources.length === 0 ? S.t(MeFishConfig.isZh, "sec_feed_sub_empty") : S.t(MeFishConfig.isZh, "sec_feed_sub_count", MeFishFeed.sources.length) },
                        { id: "about", title: S.t(MeFishConfig.isZh, "sec_about_title"), icon: "n9_settings_description",
                          sub: S.t(MeFishConfig.isZh, "sec_about_sub", MeFishConfig.version) }
                    ]
                    delegate: Item {
                        width: contentCol.width
                        height: root.iu(84)
                        Rectangle {
                            anchors.fill: parent
                            anchors.leftMargin: -root.iu(16)
                            anchors.rightMargin: -root.iu(16)
                            color: secMa.pressed ? "#1AFFFFFF" : "transparent"
                        }
                        Image {
                            id: secIcon
                            x: 0
                            anchors.verticalCenter: parent.verticalCenter
                            width: root.iu(60)
                            height: width
                            source: theme ? theme.art(modelData.icon) : ""
                            smooth: true
                        }
                        Column {
                            anchors.left: secIcon.right
                            anchors.leftMargin: root.iu(16)
                            anchors.right: drillImg.left
                            anchors.rightMargin: root.iu(8)
                            anchors.verticalCenter: parent.verticalCenter
                            Text {
                                width: parent.width
                                text: modelData.title
                                color: "#FFFFFF"
                                font.family: theme ? theme.fontBold : "sans-serif"
                                font.bold: true
                                font.pixelSize: root.tu(25)
                                elide: Text.ElideRight
                            }
                            Text {
                                width: parent.width
                                text: modelData.sub
                                color: "#C8C8C8"
                                font.family: theme ? theme.fontLight : "sans-serif"
                                font.pixelSize: root.tu(20)
                                elide: Text.ElideRight
                            }
                        }
                        Image {
                            id: drillImg
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: root.iu(30)
                            height: width
                            source: theme ? theme.art("n9_drilldown") : ""
                            smooth: true
                        }
                        MouseArea {
                            id: secMa
                            anchors.fill: parent
                            onClicked: {
                                root.subPage = modelData.id;
                            }
                        }
                    }
                }
            }

            // =========================================================================
            // HARMATTAN SYSTEM SHELL (MODULAR INDEPENDENT SWITCHES!)
            // =========================================================================
            Column {
                visible: root.activeView === "system"
                width: parent.width
                spacing: root.iu(10)

                // Master switch: Harmattan Home
                Item {
                    width: parent.width
                    height: root.iu(84)
                    Column {
                        anchors.left: parent.left
                        anchors.right: lipSw.left
                        anchors.rightMargin: root.iu(12)
                        anchors.verticalCenter: parent.verticalCenter
                        Text {
                            text: S.t(MeFishConfig.isZh, "mod_home")
                            color: "#FFFFFF"
                            font.family: theme ? theme.fontBold : "sans-serif"
                            font.bold: true
                            font.pixelSize: root.tu(24)
                        }
                        Text {
                            width: parent.width
                            text: MeFishSystem.lipstickHookInstalled
                                ? S.t(MeFishConfig.isZh, "mod_home_sub")
                                : (MeFishConfig.isZh ? "请先以 root 执行 mefish-ctl enable 挂载无损壳层" : "Run 'devel-su mefish-ctl enable' once first")
                            color: "#C8C8C8"
                            font.family: theme ? theme.fontLight : "sans-serif"
                            font.pixelSize: root.tu(17)
                            wrapMode: Text.WordWrap
                        }
                    }
                    N9Switch {
                        id: lipSw
                        theme: root.theme
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: MeFishSystem.lipstickEnabled
                        onToggled: {
                            if (!MeFishSystem.lipstickHookInstalled) {
                                checked = false;
                                root.showToast(MeFishConfig.isZh ? "请先执行 devel-su mefish-ctl enable" : "Run devel-su mefish-ctl enable first");
                                return;
                            }
                            MeFishSystem.setLipstickEnabledSync(value);
                            root.showToast(value
                                ? (MeFishConfig.isZh ? "已启用 Harmattan 系统桌面" : "Harmattan Shell enabled")
                                : (MeFishConfig.isZh ? "已切回原生 Jolla 桌面" : "Switched back to Jolla Home"));
                            if (root.standaloneApp) standaloneQuitTimer.restart();
                        }
                    }
                }

                Rectangle { width: parent.width; height: 1; color: "#2A2A2A" }

                // Module 1: 1:1 Swipe transitions & hide white bottom bars
                Item {
                    width: parent.width; height: root.iu(82)
                    opacity: MeFishSystem.lipstickEnabled ? 1.0 : 0.55
                    Column {
                        anchors.left: parent.left; anchors.right: swSwipe.left; anchors.rightMargin: root.iu(12); anchors.verticalCenter: parent.verticalCenter
                        Text { text: S.t(MeFishConfig.isZh, "mod_swipe"); color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(23) }
                        Text { width: parent.width; text: S.t(MeFishConfig.isZh, "mod_swipe_sub"); color: "#B8B8B8"; font.family: theme ? theme.fontLight : "sans-serif"; font.pixelSize: root.tu(17); wrapMode: Text.WordWrap }
                    }
                    N9Switch { id: swSwipe; theme: root.theme; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; checked: MeFishSystem.shellSwipe; onToggled: MeFishSystem.shellSwipe = value }
                }

                // Module 2: Harmattan sysuid Status Indicator Menu
                Item {
                    width: parent.width; height: root.iu(82)
                    opacity: MeFishSystem.lipstickEnabled ? 1.0 : 0.55
                    Column {
                        anchors.left: parent.left; anchors.right: swTm.left; anchors.rightMargin: root.iu(12); anchors.verticalCenter: parent.verticalCenter
                        Text { text: S.t(MeFishConfig.isZh, "mod_topmenu"); color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(23) }
                        Text { width: parent.width; text: S.t(MeFishConfig.isZh, "mod_topmenu_sub"); color: "#B8B8B8"; font.family: theme ? theme.fontLight : "sans-serif"; font.pixelSize: root.tu(17); wrapMode: Text.WordWrap }
                    }
                    N9Switch { id: swTm; theme: root.theme; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; checked: MeFishSystem.shellTopMenu; onToggled: MeFishSystem.shellTopMenu = value }
                }

                // Module 3: Harmattan MBanner popups
                Item {
                    width: parent.width; height: root.iu(82)
                    opacity: MeFishSystem.lipstickEnabled ? 1.0 : 0.55
                    Column {
                        anchors.left: parent.left; anchors.right: swBn.left; anchors.rightMargin: root.iu(12); anchors.verticalCenter: parent.verticalCenter
                        Text { text: S.t(MeFishConfig.isZh, "mod_banners"); color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(23) }
                        Text { width: parent.width; text: S.t(MeFishConfig.isZh, "mod_banners_sub"); color: "#B8B8B8"; font.family: theme ? theme.fontLight : "sans-serif"; font.pixelSize: root.tu(17); wrapMode: Text.WordWrap }
                    }
                    N9Switch { id: swBn; theme: root.theme; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; checked: MeFishSystem.shellBanners; onToggled: MeFishSystem.shellBanners = value }
                }

                // Module 4: Harmattan Volume & Power Menu
                Item {
                    width: parent.width; height: root.iu(82)
                    opacity: MeFishSystem.lipstickEnabled ? 1.0 : 0.55
                    Column {
                        anchors.left: parent.left; anchors.right: swVol.left; anchors.rightMargin: root.iu(12); anchors.verticalCenter: parent.verticalCenter
                        Text { text: S.t(MeFishConfig.isZh, "mod_volume"); color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(23) }
                        Text { width: parent.width; text: S.t(MeFishConfig.isZh, "mod_volume_sub"); color: "#B8B8B8"; font.family: theme ? theme.fontLight : "sans-serif"; font.pixelSize: root.tu(17); wrapMode: Text.WordWrap }
                    }
                    N9Switch { id: swVol; theme: root.theme; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; checked: MeFishSystem.shellVolume; onToggled: MeFishSystem.shellVolume = value }
                }

                // Module 5: Harmattan Lock Screen
                Item {
                    width: parent.width; height: root.iu(86)
                    opacity: MeFishSystem.lipstickEnabled ? 1.0 : 0.55
                    Column {
                        anchors.left: parent.left; anchors.right: swLk.left; anchors.rightMargin: root.iu(12); anchors.verticalCenter: parent.verticalCenter
                        Text { text: S.t(MeFishConfig.isZh, "mod_lockscreen"); color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(23) }
                        Text { width: parent.width; text: S.t(MeFishConfig.isZh, "mod_lockscreen_sub"); color: "#B8B8B8"; font.family: theme ? theme.fontLight : "sans-serif"; font.pixelSize: root.tu(17); wrapMode: Text.WordWrap }
                    }
                    N9Switch { id: swLk; theme: root.theme; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; checked: MeFishSystem.shellLockScreen; onToggled: MeFishSystem.shellLockScreen = value }
                }

                // Module 6: Harmattan Swipe-Up-and-Hold Quick Launch Bar (Dock)
                Item {
                    width: parent.width; height: root.iu(86)
                    opacity: MeFishSystem.lipstickEnabled ? 1.0 : 0.55
                    Column {
                        anchors.left: parent.left; anchors.right: swDk.left; anchors.rightMargin: root.iu(12); anchors.verticalCenter: parent.verticalCenter
                        Text { text: S.t(MeFishConfig.isZh, "mod_dock"); color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(23) }
                        Text { width: parent.width; text: S.t(MeFishConfig.isZh, "mod_dock_sub"); color: "#B8B8B8"; font.family: theme ? theme.fontLight : "sans-serif"; font.pixelSize: root.tu(17); wrapMode: Text.WordWrap }
                    }
                    N9Switch { id: swDk; theme: root.theme; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; checked: MeFishSystem.shellDock; onToggled: MeFishSystem.shellDock = value }
                }

                Rectangle { width: parent.width; height: 1; color: "#2A2A2A" }

                Item {
                    width: parent.width
                    height: root.iu(82)
                    Column {
                        anchors.left: parent.left
                        anchors.right: demoSw.left
                        anchors.rightMargin: root.iu(12)
                        anchors.verticalCenter: parent.verticalCenter
                        Text {
                            text: MeFishConfig.isZh ? "Nokia N9 演示模式" : "Nokia N9 Demo Mode"
                            color: "#FFFFFF"
                            font.family: theme ? theme.fontBold : "sans-serif"
                            font.bold: true
                            font.pixelSize: root.tu(23)
                        }
                        Text {
                            width: parent.width
                            text: MeFishConfig.isZh ? "展示 N9 原厂应用、赫尔辛基天气与示例动态" : "Showcase N9 default apps, Helsinki weather & sample feed"
                            color: "#C8C8C8"
                            font.family: theme ? theme.fontLight : "sans-serif"
                            font.pixelSize: root.tu(17)
                            wrapMode: Text.WordWrap
                        }
                    }
                    N9Switch {
                        id: demoSw
                        theme: root.theme
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: MeFishConfig.demoMode
                        onToggled: MeFishConfig.demoMode = value
                    }
                }

                N9Pill {
                    theme: root.theme
                    text: MeFishConfig.isZh ? "发送测试系统通知（验证横幅与今日）" : "Send test notification"
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: root.iu(380)
                    height: root.iu(48)
                    onClicked: {
                        MeFishSystem.sendTestNotification("Nokia N9 Harmattan",
                            MeFishConfig.isZh ? "来自 Harmattan 顶部通知横幅与今日视图的实时消息！" : "Welcome home to MeFish 2.0 on Sailfish OS!");
                        root.showToast(MeFishConfig.isZh ? "已发送测试通知" : "Test notification posted");
                    }
                }
            }

            // =========================================================================
            // APPEARANCE & PANEL_LAUNCHER
            // =========================================================================
            Column {
                visible: root.activeView === "appearance" || root.activeView === "panel_launcher"
                width: parent.width
                spacing: root.iu(10)

                // Language selector
                Column {
                    visible: root.activeView === "appearance"
                    width: parent.width
                    spacing: root.iu(8)

                    Text { text: MeFishConfig.isZh ? "界面语言 / Language" : "Language"; color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(24) }
                    Row {
                        width: parent.width; spacing: root.iu(8)
                        Repeater {
                            model: [
                                { id: "auto", label: MeFishConfig.isZh ? "跟随系统" : "System" },
                                { id: "zh", label: "中文" },
                                { id: "en", label: "English" }
                            ]
                            delegate: Rectangle {
                                width: (contentCol.width - root.iu(16)) / 3
                                height: root.iu(50); radius: root.u(8)
                                color: MeFishConfig.language === modelData.id ? "#224591FF" : "#181818"
                                border.color: MeFishConfig.language === modelData.id ? "#4591FF" : "#333333"
                                border.width: Math.max(1, root.u(1.5))
                                Text { anchors.centerIn: parent; text: modelData.label; color: "#FFFFFF"; font.family: theme ? theme.fontRegular : "sans-serif"; font.pixelSize: root.tu(19) }
                                MouseArea { anchors.fill: parent; onClicked: MeFishConfig.language = modelData.id }
                            }
                        }
                    }

                    Item {
                        width: parent.width; height: root.iu(72)
                        Column {
                            anchors.left: parent.left; anchors.right: hapSw.left; anchors.verticalCenter: parent.verticalCenter
                            Text { text: MeFishConfig.isZh ? "触觉震动反馈（ngfd）" : "Haptic feedback (ngfd)"; color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(24) }
                            Text { text: MeFishConfig.isZh ? "边缘返回、长按编辑与按钮微振" : "Tactile ticks on swipe, hold & controls"; color: "#C8C8C8"; font.family: theme ? theme.fontLight : "sans-serif"; font.pixelSize: root.tu(18) }
                        }
                        N9Switch {
                            id: hapSw; theme: root.theme; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                            checked: MeFishConfig.haptics
                            onToggled: MeFishConfig.haptics = value
                        }
                    }
                }

                // Scaling slider (0.8 .. 1.3)
                Text { text: (MeFishConfig.isZh ? "应用网格整体缩放（" : "Applications scaling (") + Math.round(MeFishConfig.appsScale * 100) + (MeFishConfig.isZh ? "%）" : "%)"); color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(24) }
                N9StepSlider {
                    theme: root.theme
                    width: parent.width
                    steps: 6
                    readonly property var vals: [0.8, 0.9, 1.0, 1.1, 1.2, 1.3]
                    currentIndex: {
                        for (var i = 0; i < vals.length; ++i) if (Math.abs(vals[i] - MeFishConfig.appsScale) < 0.02) return i;
                        return 2;
                    }
                    onPicked: MeFishConfig.appsScale = vals[index]
                }

                Text { text: (MeFishConfig.isZh ? "文字大小（" : "Text size (") + Math.round(MeFishConfig.textScale * 100) + (MeFishConfig.isZh ? "%）" : "%)"); color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(24) }
                N9StepSlider {
                    theme: root.theme
                    width: parent.width
                    steps: 7
                    readonly property var vals: [0.7, 0.8, 0.9, 1.0, 1.1, 1.2, 1.3]
                    currentIndex: {
                        for (var i = 0; i < vals.length; ++i) if (Math.abs(vals[i] - MeFishConfig.textScale) < 0.02) return i;
                        return 3;
                    }
                    onPicked: MeFishConfig.textScale = vals[index]
                }

                Text { text: (MeFishConfig.isZh ? "图标大小（" : "Icon size (") + Math.round(MeFishConfig.iconScale * 100) + (MeFishConfig.isZh ? "%）" : "%)"); color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(24) }
                N9StepSlider {
                    theme: root.theme
                    width: parent.width
                    steps: 7
                    readonly property var vals: [0.7, 0.8, 0.9, 1.0, 1.1, 1.2, 1.3]
                    currentIndex: {
                        for (var i = 0; i < vals.length; ++i) if (Math.abs(vals[i] - MeFishConfig.iconScale) < 0.02) return i;
                        return 3;
                    }
                    onPicked: MeFishConfig.iconScale = vals[index]
                }

                // Icon Style choices
                Item { width: 1; height: root.iu(8) }
                Text { text: MeFishConfig.isZh ? "图标风格" : "Icons"; color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(24) }
                Row {
                    width: parent.width
                    spacing: root.iu(10)
                    Repeater {
                        model: [
                            { id: "n9", label: MeFishConfig.isZh ? "Nokia N9 原生" : "N9", sample: "n9_app_telephony" },
                            { id: "app", label: MeFishConfig.isZh ? "Sailfish 图标" : "Sailfish icons", sample: "n9_app_settings" }
                        ]
                        delegate: Rectangle {
                            width: (contentCol.width - root.iu(10)) * 0.5
                            height: root.iu(94)
                            radius: root.u(8)
                            color: MeFishConfig.iconStyle === modelData.id ? "#224591FF" : "#181818"
                            border.color: MeFishConfig.iconStyle === modelData.id ? "#4591FF" : "#333333"
                            border.width: Math.max(1, root.u(1.5))
                            Column {
                                anchors.centerIn: parent
                                spacing: root.iu(6)
                                Image {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: root.iu(46); height: width
                                    source: theme ? theme.art(modelData.sample) : ""
                                    smooth: true
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.label
                                    color: "#FFFFFF"
                                    font.family: theme ? theme.fontRegular : "sans-serif"
                                    font.pixelSize: root.tu(18)
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: MeFishConfig.iconStyle = modelData.id
                            }
                        }
                    }
                }

                // 3x2 Icon Shape grid
                Item { width: 1; height: root.iu(8) }
                Text { text: MeFishConfig.isZh ? "图标形状" : "Icon shape"; color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(24) }
                Grid {
                    width: parent.width
                    columns: 3
                    spacing: root.iu(8)
                    Repeater {
                        model: [
                            { id: "n9", label: MeFishConfig.isZh ? "N9 方圆" : "N9" },
                            { id: "circle", label: MeFishConfig.isZh ? "圆形" : "Circle" },
                            { id: "rounded", label: MeFishConfig.isZh ? "圆角方形" : "Rounded" },
                            { id: "square", label: MeFishConfig.isZh ? "直角方形" : "Square" },
                            { id: "teardrop", label: MeFishConfig.isZh ? "水滴形" : "Teardrop" },
                            { id: "original", label: MeFishConfig.isZh ? "原始轮廓" : "Original" }
                        ]
                        delegate: Rectangle {
                            width: (contentCol.width - root.iu(16)) / 3
                            height: root.iu(56)
                            radius: root.u(8)
                            color: MeFishConfig.iconShape === modelData.id ? "#224591FF" : "#181818"
                            border.color: MeFishConfig.iconShape === modelData.id ? "#4591FF" : "#333333"
                            border.width: Math.max(1, root.u(1.5))
                            Text {
                                anchors.centerIn: parent
                                text: modelData.label
                                color: "#FFFFFF"
                                font.family: theme ? theme.fontRegular : "sans-serif"
                                font.pixelSize: root.tu(19)
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: MeFishConfig.iconShape = modelData.id
                            }
                        }
                    }
                }

                // Gestures (in full Appearance view)
                Item { visible: root.activeView === "appearance"; width: 1; height: root.iu(12) }
                Column {
                    visible: root.activeView === "appearance"
                    width: parent.width
                    spacing: root.iu(10)

                    Item {
                        width: parent.width; height: root.iu(72)
                        Column {
                            anchors.left: parent.left; anchors.right: dtsSw.left; anchors.verticalCenter: parent.verticalCenter
                            Text { text: MeFishConfig.isZh ? "双击空白处息屏" : "Double tap to sleep"; color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(24) }
                            Text { text: MeFishConfig.isZh ? "在桌面空白区域双击触发 MCE 锁屏" : "Empty home area or status bar (MCE)"; color: "#C8C8C8"; font.family: theme ? theme.fontLight : "sans-serif"; font.pixelSize: root.tu(18) }
                        }
                        N9Switch {
                            id: dtsSw; theme: root.theme; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                            checked: MeFishConfig.doubleTapSleep
                            onToggled: MeFishConfig.doubleTapSleep = value
                        }
                    }

                    Text { text: MeFishConfig.isZh ? "桌面下拉手势" : "Pull down"; color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(24) }
                    Row {
                        width: parent.width; spacing: root.iu(8)
                        Repeater {
                            model: [
                                { id: "search", label: MeFishConfig.isZh ? "全局搜索" : "Search" },
                                { id: "quick_settings", label: MeFishConfig.isZh ? "状态菜单" : "Top Menu" },
                                { id: "off", label: MeFishConfig.isZh ? "关闭" : "Off" }
                            ]
                            delegate: Rectangle {
                                width: (contentCol.width - root.iu(16)) / 3
                                height: root.iu(52)
                                radius: root.u(8)
                                color: MeFishConfig.pullDown === modelData.id ? "#224591FF" : "#181818"
                                border.color: MeFishConfig.pullDown === modelData.id ? "#4591FF" : "#333333"
                                border.width: Math.max(1, root.u(1.5))
                                Text { anchors.centerIn: parent; text: modelData.label; color: "#FFFFFF"; font.family: theme ? theme.fontRegular : "sans-serif"; font.pixelSize: root.tu(19) }
                                MouseArea { anchors.fill: parent; onClicked: MeFishConfig.pullDown = modelData.id }
                            }
                        }
                    }

                    Item {
                        width: parent.width; height: root.iu(72)
                        Column {
                            anchors.left: parent.left; anchors.right: sbSw.left; anchors.verticalCenter: parent.verticalCenter
                            Text { text: MeFishConfig.isZh ? "滚动位置指示条" : "Scroll bars"; color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(24) }
                            Text { text: MeFishConfig.isZh ? "滚动时在右侧显示 N9 细线滚动条" : "Show thin N9 position indicator"; color: "#C8C8C8"; font.family: theme ? theme.fontLight : "sans-serif"; font.pixelSize: root.tu(18) }
                        }
                        N9Switch {
                            id: sbSw; theme: root.theme; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                            checked: MeFishConfig.showScrollbars
                            onToggled: MeFishConfig.showScrollbars = value
                        }
                    }
                }

                // Applications controls also shown in Customize Applications sheet
                Item { visible: root.activeView === "panel_launcher"; width: 1; height: root.iu(10) }
                Column {
                    visible: root.activeView === "panel_launcher"
                    width: parent.width
                    spacing: root.iu(10)

                    N9Pill {
                        theme: root.theme; text: (MeFishConfig.isZh ? "隐藏应用（" : "Hidden apps (") + MeFishApps.hiddenCount + (MeFishConfig.isZh ? "）" : ")"); width: parent.width; height: root.iu(48)
                        onClicked: root.subPage = "hidden"
                    }
                    N9Pill {
                        theme: root.theme; text: (MeFishConfig.isZh ? "重命名应用（" : "Rename apps (") + MeFishApps.renamedCount + (MeFishConfig.isZh ? "）" : ")"); width: parent.width; height: root.iu(48)
                        onClicked: root.subPage = "rename"
                    }
                }
            }

            // =========================================================================
            // STATUS BAR
            // =========================================================================
            Column {
                visible: root.activeView === "statusbar"
                width: parent.width
                spacing: root.iu(12)

                Item {
                    width: parent.width; height: root.iu(76)
                    Text { anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; text: MeFishConfig.isZh ? "Nokia N9 状态栏" : "N9 status bar"; color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(25) }
                    N9Switch {
                        theme: root.theme; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        checked: !MeFishConfig.systemStatusBar
                        onToggled: MeFishConfig.systemStatusBar = !value
                    }
                }

                Column {
                    visible: !MeFishConfig.systemStatusBar
                    width: parent.width
                    spacing: root.iu(12)
                    Text { text: (MeFishConfig.isZh ? "状态栏大小（" : "Size (") + Math.round(MeFishConfig.statusBarScale * 100) + (MeFishConfig.isZh ? "%）" : "%)"); color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(24) }
                    N9StepSlider {
                        theme: root.theme; width: parent.width; steps: 6
                        readonly property var vals: [0.8, 0.9, 1.0, 1.1, 1.2, 1.3]
                        currentIndex: {
                            for (var i = 0; i < vals.length; ++i) if (Math.abs(vals[i] - MeFishConfig.statusBarScale) < 0.02) return i;
                            return 2;
                        }
                        onPicked: MeFishConfig.statusBarScale = vals[index]
                    }

                    Item {
                        width: parent.width; height: root.iu(76)
                        Column {
                            anchors.left: parent.left; anchors.right: opSw.left; anchors.verticalCenter: parent.verticalCenter
                            Text { text: MeFishConfig.isZh ? "显示运营商名称" : "Network name"; color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(24) }
                            Text { text: MeFishConfig.isZh ? "在信号格右侧显示当前网络名称" : "Next to cellular signal bars"; color: "#C8C8C8"; font.family: theme ? theme.fontLight : "sans-serif"; font.pixelSize: root.tu(18) }
                        }
                        N9Switch {
                            id: opSw; theme: root.theme; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                            checked: MeFishConfig.showOperator
                            onToggled: MeFishConfig.showOperator = value
                        }
                    }
                }
            }

            // =========================================================================
            // APPLICATIONS
            // =========================================================================
            Column {
                visible: root.activeView === "apps"
                width: parent.width
                spacing: root.iu(12)

                Text { text: MeFishConfig.isZh ? "应用通知角标" : "Notification badges"; color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(24) }
                Row {
                    width: parent.width; spacing: root.iu(8)
                    Repeater {
                        model: [
                            { id: "off", label: MeFishConfig.isZh ? "关闭" : "Off" },
                            { id: "dot", label: MeFishConfig.isZh ? "圆点" : "Dot" },
                            { id: "count", label: MeFishConfig.isZh ? "数字" : "Count" }
                        ]
                        delegate: Rectangle {
                            width: (contentCol.width - root.iu(16)) / 3
                            height: root.iu(52); radius: root.u(8)
                            color: MeFishConfig.badges === modelData.id ? "#224591FF" : "#181818"
                            border.color: MeFishConfig.badges === modelData.id ? "#4591FF" : "#333333"
                            border.width: Math.max(1, root.u(1.5))
                            Text { anchors.centerIn: parent; text: modelData.label; color: "#FFFFFF"; font.family: theme ? theme.fontRegular : "sans-serif"; font.pixelSize: root.tu(20) }
                            MouseArea { anchors.fill: parent; onClicked: MeFishConfig.badges = modelData.id }
                        }
                    }
                }

                Item {
                    width: parent.width; height: root.iu(80)
                    Column {
                        anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                        Text { text: MeFishConfig.isZh ? "隐藏应用" : "Hidden apps"; color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(25) }
                        Text { text: MeFishApps.hiddenCount === 0 ? (MeFishConfig.isZh ? "无 — 点击选择要隐藏的应用" : "None — tap to hide apps") : (MeFishConfig.isZh ? ("已隐藏 " + MeFishApps.hiddenCount + " 个应用") : (MeFishApps.hiddenCount + " hidden")); color: "#C8C8C8"; font.family: theme ? theme.fontLight : "sans-serif"; font.pixelSize: root.tu(20) }
                    }
                    Image { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: root.iu(30); height: width; source: theme ? theme.art("n9_drilldown") : "" }
                    MouseArea { anchors.fill: parent; onClicked: root.subPage = "hidden" }
                }

                Item {
                    width: parent.width; height: root.iu(80)
                    Column {
                        anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                        Text { text: MeFishConfig.isZh ? "重命名应用" : "Rename apps"; color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(25) }
                        Text { text: MeFishApps.renamedCount === 0 ? (MeFishConfig.isZh ? "点击任意应用自定义显示名称" : "Tap an app to give it your own name") : (MeFishConfig.isZh ? ("已重命名 " + MeFishApps.renamedCount + " 个应用") : (MeFishApps.renamedCount + " renamed")); color: "#C8C8C8"; font.family: theme ? theme.fontLight : "sans-serif"; font.pixelSize: root.tu(20) }
                    }
                    Image { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: root.iu(30); height: width; source: theme ? theme.art("n9_drilldown") : "" }
                    MouseArea { anchors.fill: parent; onClicked: root.subPage = "rename" }
                }
            }

            // =========================================================================
            // OVERVIEW (SWITCHER)
            // =========================================================================
            Column {
                visible: root.activeView === "overview"
                width: parent.width
                spacing: root.iu(14)

                Text { text: MeFishConfig.isZh ? "双列大卡片上限" : "Large tiles up to"; color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(24) }
                Text { text: MeFishConfig.isZh ? "超出该数量时自动切换为三列紧凑多任务视图。" : "More open apps switch automatically to 3-column overview."; color: "#8C8C8C"; font.family: theme ? theme.fontLight : "sans-serif"; font.pixelSize: root.tu(18); wrapMode: Text.WordWrap; width: parent.width }
                Row {
                    width: parent.width; spacing: root.iu(6)
                    Repeater {
                        model: [4, 6, 8, 10, 12]
                        delegate: Rectangle {
                            width: (contentCol.width - root.iu(24)) / 5
                            height: root.iu(52); radius: root.u(8)
                            color: MeFishConfig.switcherLargeMax === modelData ? "#224591FF" : "#181818"
                            border.color: MeFishConfig.switcherLargeMax === modelData ? "#4591FF" : "#333333"
                            border.width: Math.max(1, root.u(1.5))
                            Text { anchors.centerIn: parent; text: String(modelData); color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(20) }
                            MouseArea { anchors.fill: parent; onClicked: MeFishConfig.switcherLargeMax = modelData }
                        }
                    }
                }

                Item {
                    width: parent.width; height: root.iu(80)
                    Column {
                        anchors.left: parent.left; anchors.right: lpSw.left; anchors.verticalCenter: parent.verticalCenter
                        Text { text: MeFishConfig.isZh ? "Wayland 实时画面预览" : "Live Wayland previews"; color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(24) }
                        Text { text: MeFishConfig.isZh ? "优先显示实时窗口，不可用时自动回退 SFOS 封面" : "Live app windows with automatic SFOS Cover fallback"; color: "#C8C8C8"; font.family: theme ? theme.fontLight : "sans-serif"; font.pixelSize: root.tu(18); wrapMode: Text.WordWrap; width: parent.width }
                    }
                    N9Switch {
                        id: lpSw; theme: root.theme; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        checked: MeFishConfig.livePreviews
                        onToggled: MeFishConfig.livePreviews = value
                    }
                }

                Text { text: MeFishConfig.isZh ? "多任务卡片模式" : "Card surface mode"; color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(24) }
                Row {
                    width: parent.width; spacing: root.iu(8)
                    Repeater {
                        model: [
                            { id: "auto", label: MeFishConfig.isZh ? "实时窗→封面" : "Window→Cover" },
                            { id: "cover", label: MeFishConfig.isZh ? "优先SFOS封面" : "SFOS Cover" },
                            { id: "window", label: MeFishConfig.isZh ? "仅完整窗口" : "Window only" }
                        ]
                        delegate: Rectangle {
                            width: (contentCol.width - root.iu(16)) / 3
                            height: root.iu(52); radius: root.u(8)
                            color: MeFishConfig.overviewMode === modelData.id ? "#224591FF" : "#181818"
                            border.color: MeFishConfig.overviewMode === modelData.id ? "#4591FF" : "#333333"
                            border.width: Math.max(1, root.u(1.5))
                            Text { anchors.centerIn: parent; text: modelData.label; color: "#FFFFFF"; font.family: theme ? theme.fontRegular : "sans-serif"; font.pixelSize: root.tu(18) }
                            MouseArea { anchors.fill: parent; onClicked: MeFishConfig.overviewMode = modelData.id }
                        }
                    }
                }

                Item {
                    width: parent.width; height: root.iu(76)
                    Column {
                        anchors.left: parent.left; anchors.right: hdrSw.left; anchors.verticalCenter: parent.verticalCenter
                        Text { text: MeFishConfig.isZh ? "卡片顶部应用标题栏" : "Card title header"; color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(23) }
                        Text { text: MeFishConfig.isZh ? "在实时画面顶部叠加半透明图标与应用名" : "Translucent app icon & title strip over cards"; color: "#C8C8C8"; font.family: theme ? theme.fontLight : "sans-serif"; font.pixelSize: root.tu(17) }
                    }
                    N9Switch { id: hdrSw; theme: root.theme; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; checked: MeFishConfig.overviewHeaders; onToggled: MeFishConfig.overviewHeaders = value }
                }

                Item {
                    width: parent.width; height: root.iu(76)
                    Column {
                        anchors.left: parent.left; anchors.right: caSw.left; anchors.verticalCenter: parent.verticalCenter
                        Text { text: MeFishConfig.isZh ? "Sailfish 封面快捷动作按钮" : "Sailfish Cover Actions"; color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(23) }
                        Text { text: MeFishConfig.isZh ? "在支持的应用卡片底部显示播放/新建等快捷按钮" : "Quick action pills (Play/Pause, New Tab, etc.)"; color: "#C8C8C8"; font.family: theme ? theme.fontLight : "sans-serif"; font.pixelSize: root.tu(17) }
                    }
                    N9Switch { id: caSw; theme: root.theme; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; checked: MeFishConfig.overviewCoverActions; onToggled: MeFishConfig.overviewCoverActions = value }
                }
            }

            // =========================================================================
            // TODAY (SIZE, WEATHER, WALLPAPER, ONGOING)
            // =========================================================================
            Column {
                visible: root.activeView === "today"
                width: parent.width
                spacing: root.iu(12)

                Text { text: (MeFishConfig.isZh ? "今日视图缩放（" : "Today scaling (") + Math.round(MeFishConfig.todayScale * 100) + (MeFishConfig.isZh ? "%）" : "%)"); color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(24) }
                N9StepSlider {
                    theme: root.theme; width: parent.width; steps: 6
                    readonly property var vals: [0.8, 0.9, 1.0, 1.1, 1.2, 1.3]
                    currentIndex: {
                        for (var i = 0; i < vals.length; ++i) if (Math.abs(vals[i] - MeFishConfig.todayScale) < 0.02) return i;
                        return 2;
                    }
                    onPicked: MeFishConfig.todayScale = vals[index]
                }

                // Weather city search
                Item { width: 1; height: root.iu(8) }
                Text { text: MeFishConfig.isZh ? "天气（Open-Meteo）" : "Weather (Open-Meteo)"; color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(24) }
                Row {
                    width: parent.width; spacing: root.iu(8)
                    Rectangle {
                        width: parent.width - root.iu(124)
                        height: root.iu(52); radius: root.u(8)
                        color: "#1B1B1B"; border.color: "#444444"; border.width: 1
                        TextInput {
                            id: cityInput
                            anchors.fill: parent; anchors.margins: root.iu(10)
                            verticalAlignment: Text.AlignVCenter
                            color: "#FFFFFF"
                            font.family: theme ? theme.fontRegular : "sans-serif"
                            font.pixelSize: root.tu(22)
                            text: MeFishConfig.weatherCity
                            clip: true
                            Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: cityInput.text.length === 0; text: MeFishConfig.isZh ? "输入城市名（如 Beijing、上海）" : "City (e.g. Beijing, Helsinki)"; color: "#666666"; font.pixelSize: root.tu(20) }
                        }
                    }
                    N9Pill {
                        theme: root.theme; text: MeFishConfig.isZh ? "设置" : "Set"; width: root.iu(116); height: root.iu(52)
                        onClicked: { Qt.inputMethod.hide(); MeFishWeather.searchAndSetCity(cityInput.text); }
                    }
                }
                Row {
                    width: parent.width; spacing: root.iu(8)
                    N9Pill {
                        theme: root.theme; text: MeFishConfig.weatherFahrenheit ? (MeFishConfig.isZh ? "单位：\u00B0F" : "Unit: \u00B0F") : (MeFishConfig.isZh ? "单位：\u00B0C" : "Unit: \u00B0C")
                        width: (parent.width - root.iu(8)) * 0.5; height: root.iu(46)
                        onClicked: MeFishConfig.weatherFahrenheit = !MeFishConfig.weatherFahrenheit
                    }
                    N9Pill {
                        theme: root.theme; text: MeFishConfig.isZh ? "关闭天气" : "Turn weather off"
                        width: (parent.width - root.iu(8)) * 0.5; height: root.iu(46)
                        enabled: MeFishConfig.weatherMode !== "off"
                        onClicked: { MeFishWeather.setOff(); cityInput.text = ""; root.showToast(MeFishConfig.isZh ? "已关闭天气" : "Weather turned off"); }
                    }
                }

                // Wallpaper section
                Item { width: 1; height: root.iu(12) }
                Text { text: MeFishConfig.isZh ? "桌面与锁屏壁纸" : "Wallpaper"; color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(24) }
                Row {
                    width: parent.width; spacing: root.iu(8)
                    N9Pill {
                        theme: root.theme; text: MeFishConfig.hasWallpaper ? (MeFishConfig.isZh ? "更换壁纸" : "Change wallpaper") : (MeFishConfig.isZh ? "选择壁纸" : "Choose wallpaper")
                        width: MeFishConfig.hasWallpaper ? (parent.width - root.iu(8)) * 0.62 : parent.width; height: root.iu(48)
                        onClicked: root.subPage = "wallpaper"
                    }
                    N9Pill {
                        visible: MeFishConfig.hasWallpaper
                        theme: root.theme; text: MeFishConfig.isZh ? "移除" : "Remove"
                        width: (parent.width - root.iu(8)) * 0.38; height: root.iu(48)
                        onClicked: { MeFishConfig.removeWallpaper(); root.showToast(MeFishConfig.isZh ? "已移除自定义壁纸" : "Wallpaper removed"); }
                    }
                }

                Item {
                    width: parent.width; height: root.iu(72)
                    Column {
                        anchors.left: parent.left; anchors.right: npSw.left; anchors.verticalCenter: parent.verticalCenter
                        Text { text: MeFishConfig.isZh ? "正在播放音乐壁纸" : "Now Playing wallpaper"; color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(23) }
                        Text { text: MeFishConfig.isZh ? "自动显示专辑封面或歌手背景" : "Artist photo (Deezer) or album art via MPRIS"; color: "#C8C8C8"; font.family: theme ? theme.fontLight : "sans-serif"; font.pixelSize: root.tu(18) }
                    }
                    N9Switch { id: npSw; theme: root.theme; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; checked: MeFishConfig.wallpaperNowPlaying; onToggled: MeFishConfig.wallpaperNowPlaying = value }
                }

                Column {
                    visible: MeFishConfig.hasWallpaper || MeFishConfig.wallpaperNowPlaying
                    width: parent.width; spacing: root.iu(10)

                    Text { text: (MeFishConfig.isZh ? "壁纸暗度（" : "Darkness (") + Math.round(MeFishConfig.wallpaperDim * 100) + (MeFishConfig.isZh ? "%）" : "%)"); color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(22) }
                    N9StepSlider {
                        theme: root.theme; width: parent.width; steps: 5
                        readonly property var vals: [0.0, 0.2, 0.4, 0.6, 0.8]
                        currentIndex: Math.round(MeFishConfig.wallpaperDim / 0.2)
                        onPicked: MeFishConfig.wallpaperDim = vals[index]
                    }

                    Text { text: (MeFishConfig.isZh ? "背景模糊（" : "Blur (") + Math.round(MeFishConfig.wallpaperBlur * 100) + (MeFishConfig.isZh ? "%）" : "%)"); color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(22) }
                    N9StepSlider {
                        theme: root.theme; width: parent.width; steps: 5
                        readonly property var vals: [0.0, 0.25, 0.5, 0.75, 1.0]
                        currentIndex: Math.round(MeFishConfig.wallpaperBlur / 0.25)
                        onPicked: MeFishConfig.wallpaperBlur = vals[index]
                    }

                    Item {
                        width: parent.width; height: root.iu(66)
                        Text { anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; text: MeFishConfig.isZh ? "滑动视差" : "Parallax"; color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(23) }
                        N9Switch { theme: root.theme; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; checked: MeFishConfig.wallpaperParallax; onToggled: MeFishConfig.wallpaperParallax = value }
                    }

                    Item {
                        width: parent.width; height: root.iu(66)
                        Text { anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; text: MeFishConfig.isZh ? "顶部暗角渐变" : "Dark top"; color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(23) }
                        N9Switch { theme: root.theme; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; checked: MeFishConfig.wallpaperTopShade; onToggled: MeFishConfig.wallpaperTopShade = value }
                    }
                }

                Item {
                    width: parent.width; height: root.iu(72)
                    Column {
                        anchors.left: parent.left; anchors.right: ongSw.left; anchors.verticalCenter: parent.verticalCenter
                        Text { text: MeFishConfig.isZh ? "常驻系统通知" : "System notifications"; color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(23) }
                        Text { text: MeFishConfig.isZh ? "在今日视图中显示常驻状态通知" : "Show ongoing notifications in Today"; color: "#C8C8C8"; font.family: theme ? theme.fontLight : "sans-serif"; font.pixelSize: root.tu(18) }
                    }
                    N9Switch { id: ongSw; theme: root.theme; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; checked: MeFishConfig.showOngoing; onToggled: MeFishConfig.showOngoing = value }
                }
            }

            // =========================================================================
            // FEED SOURCES
            // =========================================================================
            Column {
                visible: root.activeView === "feed"
                width: parent.width
                spacing: root.iu(12)

                property string selectedKind: "website"

                Text { text: MeFishConfig.isZh ? "添加订阅源" : "Add a feed source"; color: "#FFFFFF"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(24) }
                Grid {
                    width: parent.width; columns: 3; spacing: root.iu(8)
                    Repeater {
                        model: [
                            { id: "website", label: "RSS / Web" },
                            { id: "bluesky", label: "Bluesky" },
                            { id: "mastodon", label: "Mastodon" },
                            { id: "youtube", label: "YouTube" },
                            { id: "reddit", label: "Reddit" },
                            { id: "tumblr", label: "Tumblr" }
                        ]
                        delegate: Rectangle {
                            width: (contentCol.width - root.iu(16)) / 3
                            height: root.iu(48); radius: root.u(8)
                            color: parent.parent.selectedKind === modelData.id ? "#224591FF" : "#181818"
                            border.color: parent.parent.selectedKind === modelData.id ? "#4591FF" : "#333333"
                            border.width: Math.max(1, root.u(1.5))
                            Text { anchors.centerIn: parent; text: modelData.label; color: "#FFFFFF"; font.family: theme ? theme.fontRegular : "sans-serif"; font.pixelSize: root.tu(18) }
                            MouseArea { anchors.fill: parent; onClicked: parent.parent.parent.selectedKind = modelData.id }
                        }
                    }
                }

                Row {
                    width: parent.width; spacing: root.iu(8)
                    Rectangle {
                        width: parent.width - root.iu(120)
                        height: root.iu(52); radius: root.u(8)
                        color: "#1B1B1B"; border.color: "#444444"; border.width: 1
                        TextInput {
                            id: feedInput
                            anchors.fill: parent; anchors.margins: root.iu(10)
                            verticalAlignment: Text.AlignVCenter
                            color: "#FFFFFF"
                            font.family: theme ? theme.fontRegular : "sans-serif"
                            font.pixelSize: root.tu(20)
                            clip: true
                            Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: feedInput.text.length === 0; text: MeFishConfig.isZh ? "输入网址、账号或 r/subreddit" : "URL, handle, or r/subreddit"; color: "#666666"; font.pixelSize: root.tu(19) }
                        }
                    }
                    N9Pill {
                        theme: root.theme; text: MeFishConfig.isZh ? "添加" : "Add"; width: root.iu(112); height: root.iu(52)
                        onClicked: {
                            Qt.inputMethod.hide();
                            if (feedInput.text.trim().length > 0) {
                                root.showToast(MeFishConfig.isZh ? "正在解析订阅源..." : "Looking up feed...");
                                MeFishFeed.addSource(parent.parent.selectedKind, feedInput.text.trim());
                                feedInput.text = "";
                            }
                        }
                    }
                }

                Item { visible: MeFishFeed.sources.length > 0; width: 1; height: root.iu(10) }
                Text { visible: MeFishFeed.sources.length > 0; text: MeFishConfig.isZh ? "当前订阅源（点击移除）" : "Active sources (tap to remove)"; color: "#8C8C8C"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(20) }

                Repeater {
                    model: MeFishFeed.sources
                    delegate: Item {
                        width: contentCol.width; height: root.iu(72)
                        Column {
                            anchors.left: parent.left; anchors.right: rmLbl.left; anchors.verticalCenter: parent.verticalCenter
                            Text { width: parent.width; text: modelData.title; color: "#FFFFFF"; font.family: theme ? theme.fontRegular : "sans-serif"; font.pixelSize: root.tu(22); elide: Text.ElideRight }
                            Text { width: parent.width; text: modelData.url; color: "#8C8C8C"; font.family: theme ? theme.fontLight : "sans-serif"; font.pixelSize: root.tu(16); elide: Text.ElideMiddle }
                        }
                        Text { id: rmLbl; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: MeFishConfig.isZh ? "移除" : "Remove"; color: "#E55353"; font.family: theme ? theme.fontBold : "sans-serif"; font.bold: true; font.pixelSize: root.tu(18) }
                        MouseArea { anchors.fill: parent; onClicked: { MeFishFeed.removeSource(modelData.url); root.showToast((MeFishConfig.isZh ? "已移除 " : "Removed ") + modelData.title); } }
                    }
                }
            }

            // =========================================================================
            // ABOUT (BACKUP, RESTORE, TOUR, RELEASE NOTES)
            // =========================================================================
            Column {
                visible: root.activeView === "about"
                width: parent.width
                spacing: root.iu(14)

                Row {
                    spacing: root.iu(20)
                    Image { width: root.iu(80); height: width; source: theme ? theme.art("n9_app_theme") : ""; smooth: true }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Text { text: "MeFish Harmattan Home"; color: "#FFFFFF"; font.family: theme ? theme.fontRegular : "sans-serif"; font.pixelSize: root.tu(28) }
                        Text { text: (MeFishConfig.isZh ? "版本 " : "Version ") + MeFishConfig.version + " (Sailfish OS)"; color: "#C8C8C8"; font.family: theme ? theme.fontLight : "sans-serif"; font.pixelSize: root.tu(22) }
                    }
                }

                N9Pill {
                    theme: root.theme; text: MeFishConfig.isZh ? "创建桌面备份" : "Create backup"; width: root.iu(340); height: root.iu(52); anchors.horizontalCenter: parent.horizontalCenter
                    onClicked: {
                        var p = MeFishConfig.createBackup();
                        root.showToast(p.length > 0 ? (MeFishConfig.isZh ? "备份已保存至 Documents/MeFish" : "Backup saved to Documents/MeFish") : (MeFishConfig.isZh ? "备份失败" : "Backup failed"));
                    }
                }
                N9Pill {
                    theme: root.theme; text: MeFishConfig.isZh ? "恢复桌面备份" : "Restore backup"; width: root.iu(340); height: root.iu(52); anchors.horizontalCenter: parent.horizontalCenter
                    onClicked: root.subPage = "backups"
                }
                N9Pill {
                    theme: root.theme; text: MeFishConfig.isZh ? "体验滑动手势向导" : "Take the tour"; width: root.iu(340); height: root.iu(52); anchors.horizontalCenter: parent.horizontalCenter
                    onClicked: { root.close(); root.takeTourRequested(); }
                }

                Item { width: 1; height: root.iu(14) }
                Text {
                    width: parent.width
                    text: MeFishConfig.isZh
                        ? "致敬 Nokia N9 MeeGo 1.2 Harmattan PR1.3 与 Ezorith/Project-AmiiGo。\n完整兼容 Sailfish 原生与 Android 应用，保留纯正 Blanco 视觉与 Swipe 手势。"
                        : "Inspired by Ezorith/Project-AmiiGo & Nokia N9 MeeGo 1.2 Harmattan PR1.3.\nNokia Pure fonts and Blanco artwork preserved for personal non-commercial use."
                    color: "#9A9A9A"
                    font.family: theme ? theme.fontLight : "sans-serif"
                    font.pixelSize: root.tu(19)
                    wrapMode: Text.WordWrap
                }
            }

            // =========================================================================
            // SUBPAGE: HIDDEN APPS
            // =========================================================================
            Grid {
                visible: root.activeView === "hidden"
                width: parent.width
                columns: 4
                spacing: root.iu(8)
                Repeater {
                    model: root.activeView === "hidden" ? MeFishApps.installedApps : []
                    delegate: Item {
                        width: (contentCol.width - root.iu(24)) / 4
                        height: root.iu(112)
                        opacity: modelData.hidden ? 0.35 : 1.0
                        Column {
                            anchors.centerIn: parent; width: parent.width; spacing: root.iu(6)
                            Image { anchors.horizontalCenter: parent.horizontalCenter; width: root.iu(68); height: width; source: modelData.iconUrl; smooth: true; asynchronous: true }
                            Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: modelData.label; color: "#FFFFFF"; font.family: theme ? theme.fontRegular : "sans-serif"; font.pixelSize: root.tu(16); elide: Text.ElideRight }
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: MeFishApps.setAppHidden(modelData.key, !modelData.hidden)
                        }
                    }
                }
            }

            // =========================================================================
            // SUBPAGE: RENAME APPS
            // =========================================================================
            Column {
                visible: root.activeView === "rename"
                width: parent.width
                spacing: root.iu(8)
                property string editKey: ""
                property string editOrig: ""

                Row {
                    visible: parent.editKey !== ""
                    width: parent.width; spacing: root.iu(8)
                    Rectangle {
                        width: parent.width - root.iu(190); height: root.iu(52); radius: root.u(8)
                        color: "#1B1B1B"; border.color: "#4591FF"; border.width: 1
                        TextInput {
                            id: renInput; anchors.fill: parent; anchors.margins: root.iu(10)
                            verticalAlignment: Text.AlignVCenter; color: "#FFFFFF"; font.pixelSize: root.tu(20); clip: true
                        }
                    }
                    N9Pill { theme: root.theme; text: MeFishConfig.isZh ? "保存" : "Save"; width: root.iu(86); height: root.iu(52); onClicked: { MeFishApps.setAppLabel(parent.parent.editKey, renInput.text); parent.parent.editKey = ""; Qt.inputMethod.hide(); } }
                    N9Pill { theme: root.theme; text: MeFishConfig.isZh ? "重置" : "Reset"; width: root.iu(88); height: root.iu(52); onClicked: { MeFishApps.setAppLabel(parent.parent.editKey, ""); parent.parent.editKey = ""; Qt.inputMethod.hide(); } }
                }

                Repeater {
                    model: root.activeView === "rename" ? MeFishApps.allApps : []
                    delegate: Item {
                        width: contentCol.width; height: root.iu(72)
                        Row {
                            anchors.fill: parent; spacing: root.iu(14)
                            Image { anchors.verticalCenter: parent.verticalCenter; width: root.iu(52); height: width; source: modelData.iconUrl; smooth: true; asynchronous: true }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                Text { text: modelData.label; color: "#FFFFFF"; font.family: theme ? theme.fontRegular : "sans-serif"; font.pixelSize: root.tu(22) }
                                Text { visible: modelData.label !== modelData.origLabel; text: (MeFishConfig.isZh ? "原名：" : "Original: ") + modelData.origLabel; color: "#8C8C8C"; font.pixelSize: root.tu(16) }
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                parent.parent.editKey = modelData.key;
                                parent.parent.editOrig = modelData.origLabel;
                                renInput.text = modelData.label;
                                renInput.forceActiveFocus();
                                scroll.contentY = 0;
                            }
                        }
                    }
                }
            }

            // =========================================================================
            // SUBPAGE: WALLPAPER GALLERY PICKER
            // =========================================================================
            Grid {
                visible: root.activeView === "wallpaper"
                width: parent.width
                columns: 3
                spacing: root.iu(8)
                Repeater {
                    model: root.activeView === "wallpaper" ? MeFishConfig.listGalleryImages() : []
                    delegate: Rectangle {
                        width: (contentCol.width - root.iu(16)) / 3
                        height: width * 1.5
                        radius: root.u(8)
                        color: "#181818"
                        clip: true
                        Image {
                            anchors.fill: parent
                            source: modelData.url
                            fillMode: Image.PreserveAspectCrop
                            sourceSize.width: 240
                            asynchronous: true
                            smooth: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (MeFishConfig.setWallpaperFromFile(modelData.path)) {
                                    root.showToast(MeFishConfig.isZh ? "已应用新壁纸" : "Wallpaper applied");
                                    root.subPage = "";
                                } else {
                                    root.showToast(MeFishConfig.isZh ? "无法加载该图片" : "Couldn't load image");
                                }
                            }
                        }
                    }
                }
            }

            // =========================================================================
            // SUBPAGE: RESTORE BACKUP PICKER
            // =========================================================================
            Column {
                visible: root.activeView === "backups"
                width: parent.width
                spacing: root.iu(8)
                property var bkList: root.activeView === "backups" ? MeFishConfig.listBackups() : []
                Text { visible: parent.bkList.length === 0; text: MeFishConfig.isZh ? "未在 Documents/MeFish 或 Downloads 中找到备份文件。" : "No backups found in Documents/MeFish or Downloads."; color: "#8C8C8C"; font.pixelSize: root.tu(20); wrapMode: Text.WordWrap; width: parent.width }
                Repeater {
                    model: parent.bkList
                    delegate: Item {
                        width: contentCol.width; height: root.iu(72)
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Text { text: modelData.name; color: "#FFFFFF"; font.pixelSize: root.tu(20) }
                            Text { text: modelData.date; color: "#8C8C8C"; font.pixelSize: root.tu(16) }
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                var ok = MeFishConfig.restoreBackup(modelData.path);
                                root.showToast(ok ? (MeFishConfig.isZh ? "已恢复桌面备份" : "Backup restored") : (MeFishConfig.isZh ? "无效的备份文件" : "Invalid backup file"));
                                if (ok) root.subPage = "";
                            }
                        }
                    }
                }
            }
        }
    }

    // Authentic N9 bottom navigation bar (back icon on subpages, close on root)
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: root.iu(58) + root.bottomInset
        color: "#F2060709"
        z: 30

        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1
            color: "#22FFFFFF"
        }

        N9Pill {
            theme: root.theme
            text: root.subPage !== ""
                ? (MeFishConfig.isZh ? "返回上一级" : "Back")
                : S.t(MeFishConfig.isZh, "done")
            width: root.iu(220)
            height: root.iu(40)
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.iu(9)
            onClicked: {
                if (root.subPage !== "") {
                    Qt.inputMethod.hide();
                    root.subPage = "";
                } else {
                    root.close();
                }
            }
        }
    }

    // Toast notification pill
    Rectangle {
        visible: root.toastText.length > 0
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.bottomInset + root.iu(96)
        width: Math.min(parent.width - root.iu(48), toastLbl.implicitWidth + root.iu(36))
        height: root.iu(48)
        radius: height * 0.5
        color: "#E6222222"
        border.color: "#4591FF"
        border.width: 1
        z: 90
        Text {
            id: toastLbl
            anchors.centerIn: parent
            text: root.toastText
            color: "#FFFFFF"
            font.family: theme ? theme.fontRegular : "sans-serif"
            font.pixelSize: root.tu(18)
        }
        Timer {
            id: toastTimer
            interval: 2600
            onTriggered: root.toastText = ""
        }
    }
}
