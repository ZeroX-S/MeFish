import QtQuick 2.6
import MeFish 1.0
import "../qml/components"

// Authentic Nokia N9 MeeGo 1.2 Harmattan Blanco EventBanner / MBanner!
// Mounted inside /usr/share/lipstick-jolla-home-qt5/notifications/NotificationPreview.qml:
//  - Full-width edge-to-edge flush top pitch-black banner (#F5000000, zero floating card margins, zero Android green stripe)
//  - Punch-hole safe top band + left 48x48 N9 Blanco content/category icon + Nokia Pure Bold title & Light preview subtitle
//  - Smooth slide-down entrance from top edge, tap-to-invoke action, and swipe-up or swipe-sideways to dismiss.
Item {
    id: bannerRoot

    property Item hostWindow: null

    anchors.fill: parent

    N9Theme {
        id: bnTheme
        screenWidth: bannerRoot.width > 0 ? bannerRoot.width : 1080
        screenHeight: bannerRoot.height > 0 ? bannerRoot.height : 2400
    }
    N9Haptics { id: haptics }

    function iu(v) { return bnTheme.ipx(v) }
    function tu(v) { return bnTheme.tpx(v, false) }

    readonly property bool showing: !!(hostWindow && hostWindow.showNotification && hostWindow.state !== "" &&
                                       hostWindow.state !== "hidePopup" && hostWindow.state !== "hideBanner")
    readonly property string summary: hostWindow ? (hostWindow.summaryText || hostWindow.appNameText || "") : ""
    readonly property string body: hostWindow ? (hostWindow.bodyText || hostWindow.subText || "") : ""
    readonly property string appName: hostWindow ? (hostWindow.appNameText || "") : ""
    readonly property string rawIcon: hostWindow ? (hostWindow.appIconUrl || "") : ""

    // Map Sailfish notification icon/category to authentic Nokia N9 Blanco event glyph
    readonly property string resolvedIcon: {
        var low = (rawIcon + " " + appName).toLowerCase();
        if (low.indexOf("messag") >= 0 || low.indexOf("sms") >= 0) return bnTheme.art("n9_content_sms");
        if (low.indexOf("chat") >= 0 || low.indexOf("im") >= 0 || low.indexOf("qq") >= 0 || low.indexOf("wechat") >= 0) return bnTheme.art("n9_content_chat");
        if (low.indexOf("mail") >= 0 || low.indexOf("email") >= 0) return bnTheme.art("n9_content_email");
        if (low.indexOf("call") >= 0 || low.indexOf("phone") >= 0 || low.indexOf("voice") >= 0) return bnTheme.art("n9_content_call");
        if (low.indexOf("calendar") >= 0 || low.indexOf("alarm") >= 0) return bnTheme.art("n9_content_calendar");
        if (rawIcon.length === 0) return bnTheme.art("n9_info");
        if (rawIcon.indexOf("file://") === 0 || rawIcon.indexOf("image://") === 0) return rawIcon;
        if (rawIcon.indexOf("/") === 0) return "file://" + rawIcon;
        return "image://theme/" + rawIcon;
    }

    readonly property real topSafe: MeFishConfig.cutoutSafeTop > 0
        ? (MeFishConfig.cutoutSafeTop + iu(4))
        : Math.max(iu(12), Math.round(MeFishConfig.cornerRadius * 0.24))
    readonly property real sideSafe: Math.max(iu(16), Math.round(MeFishConfig.cornerRadius * 0.36))
    readonly property real contentH: Math.max(iu(68), textCol.implicitHeight + iu(24))
    readonly property real totalH: topSafe + contentH

    property real dragX: 0
    property real dragY: 0
    property bool dismissing: false
    property real enterOffset: showing ? 0 : -totalH
    Behavior on enterOffset { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }

    Timer {
        id: dismissExpireTimer
        interval: 210
        repeat: false
        onTriggered: {
            bannerRoot.dismissing = false;
            if (bannerRoot.hostWindow) bannerRoot.hostWindow.notificationExpired();
            bannerRoot.dragX = 0;
            bannerRoot.dragY = 0;
        }
    }

    onShowingChanged: {
        if (showing) {
            dismissExpireTimer.stop();
            dismissing = false;
            dragX = 0;
            dragY = 0;
        }
    }

    Item {
        id: strip
        x: bannerRoot.dragX
        y: bannerRoot.enterOffset + Math.min(0, bannerRoot.dragY)
        width: parent.width
        height: bannerRoot.totalH
        opacity: Math.max(0.0, 1.0 - Math.max(Math.abs(bannerRoot.dragX) / Math.max(1, bannerRoot.width * 0.85),
                                                Math.abs(Math.min(0, bannerRoot.dragY)) / Math.max(1, bannerRoot.totalH)))

        Behavior on x { enabled: !dragMa.pressed; NumberAnimation { duration: 210; easing.type: Easing.OutQuint } }
        Behavior on y { enabled: !dragMa.pressed; NumberAnimation { duration: 210; easing.type: Easing.OutQuint } }

        // Pure N9 Blanco flush pitch-black notification surface
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#FA000000" }
                GradientStop { position: 0.75; color: "#F2060708" }
                GradientStop { position: 1.0; color: "#EB0B0C0E" }
            }
        }

        // Crisp 1px Blanco bottom hairline
        Rectangle {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1
            color: "#29FFFFFF"
        }

        // Soft Harmattan gradient drop shadow underneath the banner
        Image {
            anchors.top: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: bannerRoot.iu(12)
            source: bnTheme.art("n9_gradient")
            fillMode: Image.Stretch
            opacity: 0.8
        }

        // Content band below camera cutout
        Item {
            y: bannerRoot.topSafe
            width: parent.width
            height: bannerRoot.contentH

            Image {
                id: evIcon
                x: bannerRoot.sideSafe
                anchors.verticalCenter: parent.verticalCenter
                width: bannerRoot.iu(44)
                height: width
                sourceSize.width: width
                sourceSize.height: width
                source: bannerRoot.resolvedIcon
                fillMode: Image.PreserveAspectFit
                smooth: true
            }

            Column {
                id: textCol
                anchors.left: evIcon.right
                anchors.leftMargin: bannerRoot.iu(14)
                anchors.right: parent.right
                anchors.rightMargin: bannerRoot.sideSafe
                anchors.verticalCenter: parent.verticalCenter
                spacing: bannerRoot.iu(2)

                Text {
                    visible: bannerRoot.summary.length > 0
                    width: parent.width
                    text: bannerRoot.summary
                    color: "#FFFFFF"
                    font.family: bnTheme.fontBold
                    font.bold: true
                    font.pixelSize: bannerRoot.tu(20)
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                Text {
                    visible: bannerRoot.body.length > 0
                    width: parent.width
                    text: bannerRoot.body
                    color: "#C4C4C4"
                    font.family: bnTheme.fontLight
                    font.pixelSize: bannerRoot.tu(18)
                    elide: Text.ElideRight
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                }
            }
        }

        MouseArea {
            id: dragMa
            anchors.fill: parent
            enabled: !bannerRoot.dismissing
            property real sx: 0
            property real sy: 0
            property real lx: 0
            property real ly: 0
            property double lms: 0
            property real vx: 0
            property real vy: 0
            property bool dragged: false

            onPressed: {
                var gp = mapToItem(bannerRoot, mouse.x, mouse.y);
                sx = gp.x; sy = gp.y;
                lx = gp.x; ly = gp.y;
                lms = Date.now();
                vx = 0; vy = 0;
                dragged = false;
            }
            onPositionChanged: {
                var gp = mapToItem(bannerRoot, mouse.x, mouse.y);
                var now = Date.now();
                var dt = Math.max(1, now - lms);
                vx = 0.6 * vx + 0.4 * ((gp.x - lx) / dt);
                vy = 0.6 * vy + 0.4 * ((gp.y - ly) / dt);
                lx = gp.x; ly = gp.y; lms = now;
                var dx = gp.x - sx;
                var dy = gp.y - sy;
                if (!dragged && (Math.abs(dx) > bannerRoot.iu(10) || Math.abs(dy) > bannerRoot.iu(10))) {
                    dragged = true;
                }
                if (dragged) {
                    bannerRoot.dragX = dx;
                    bannerRoot.dragY = Math.min(0, dy);
                }
            }
            onReleased: {
                var dismissSide = Math.abs(bannerRoot.dragX) > bannerRoot.width * 0.24 || (Math.abs(bannerRoot.dragX) > bannerRoot.iu(30) && Math.abs(vx) > 0.55);
                var dismissUp = bannerRoot.dragY < -bannerRoot.iu(24) || (bannerRoot.dragY < -bannerRoot.iu(10) && vy < -0.45);
                if (dismissSide || dismissUp) {
                    haptics.tick();
                    bannerRoot.dismissing = true;
                    if (dismissSide && !dismissUp) {
                        bannerRoot.dragX = bannerRoot.dragX >= 0 ? bannerRoot.width : -bannerRoot.width;
                    } else {
                        bannerRoot.dragY = -bannerRoot.totalH;
                    }
                    dismissExpireTimer.restart();
                    return;
                }
                if (!dragged) {
                    haptics.tick();
                    if (bannerRoot.hostWindow) {
                        if (bannerRoot.hostWindow.notification &&
                            bannerRoot.hostWindow._indexOfAction &&
                            bannerRoot.hostWindow._indexOfAction("default") >= 0) {
                            bannerRoot.hostWindow._triggerAction("default");
                        } else {
                            bannerRoot.hostWindow.notificationExpired();
                        }
                    }
                }
                bannerRoot.dragX = 0;
                bannerRoot.dragY = 0;
            }
            onCanceled: {
                bannerRoot.dragX = 0;
                bannerRoot.dragY = 0;
            }
        }
    }
}
