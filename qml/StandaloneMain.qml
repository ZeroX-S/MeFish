import QtQuick 2.6
import QtQuick.Window 2.2 as QtWin
import MeFish 1.0
import "components"
import "settings"

// Standalone Sailfish OS application (harbour-mefish / "MeFish 桌面"):
// Opens directly into the Nokia N9 Blanco MeFish Desktop Switcher & Control Center so the user can
// switch directly between Standard Sailfish OS Home and MeFish Harmattan Home in one tap from either desktop!
Item {
    id: appRoot
    width: QtWin.Screen.width > 0 ? QtWin.Screen.width : 1080
    height: QtWin.Screen.height > 0 ? QtWin.Screen.height : 2400

    N9Theme {
        id: appTheme
        screenWidth: appRoot.width
        screenHeight: appRoot.height
    }

    property bool previewDesktopMode: false

    HarmattanHome {
        id: previewHome
        anchors.fill: parent
        visible: appRoot.previewDesktopMode
        lipstickMode: false
        homeActive: appRoot.previewDesktopMode && Qt.application.state === Qt.ApplicationActive
        onRequestTopMenu: {
            appRoot.previewDesktopMode = false;
            controlSheet.openMain("");
        }
    }

    StatusBar {
        id: topStatus
        visible: !appRoot.previewDesktopMode && !MeFishConfig.systemStatusBar
        theme: appTheme
        active: Qt.application.state === Qt.ApplicationActive
        feedbackEnabled: false
        z: 40
        onOpenQuickSettings: {}
        onOpenNotifications: {}
    }

    SettingsSheet {
        id: controlSheet
        anchors.fill: parent
        visible: !appRoot.previewDesktopMode
        theme: appTheme
        standaloneApp: true
        isOpen: true
        topInset: topStatus.visible ? topStatus.height : Math.max(appTheme.ipx(36), MeFishConfig.cutoutSafeTop)
        bottomInset: Math.round(MeFishConfig.bottomCornerRadius * 0.35)
        onClosed: Qt.quit()
        onTakeTourRequested: {
            appRoot.previewDesktopMode = true;
        }
    }

    Connections {
        target: Qt.application
        onStateChanged: {
            if (Qt.application.state === Qt.ApplicationActive) {
                MeFishSystem.refreshNow();
            }
        }
    }

    Component.onCompleted: {
        MeFishSystem.refreshNow();
        if (typeof mefishDemoArg !== "undefined") {
            if (mefishDemoArg === 1) MeFishConfig.demoMode = true;
            else if (mefishDemoArg === -1) MeFishConfig.demoMode = false;
        }
        if (typeof mefishSettingsPanel !== "undefined" && mefishSettingsPanel.length > 0) {
            controlSheet.openPanel(mefishSettingsPanel);
        } else {
            controlSheet.openMain("");
        }
    }
}
