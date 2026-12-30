import QtQuick 2.6
import MeFish 1.0

// Exact port of Project-AmiiGo's TourOverlay (N9 /usr/share/swipe-tutorial):
// Welcome -> Origins -> Interactive 3-screen flick walkthrough (touches pass through!) -> Gestures -> End.
Item {
    id: tour

    property var theme
    property real topInset: 0
    property real bottomInset: 0
    property int currentPage: 0
    property bool showing: false

    signal goToPage(int page)
    signal finished()

    // Steps: 0=WELCOME, 1=ORIGINS, 2=HOME (interactive!), 3=GESTURES, 4=END
    property int step: 0
    property var visited: ({})
    readonly property bool allVisited: !!visited[0] && !!visited[1] && !!visited[2]
    readonly property bool passThrough: step === 2

    function start() {
        step = 0;
        visited = {};
        showing = true;
    }

    function finish() {
        MeFishConfig.tourDone = true;
        showing = false;
        finished();
    }

    function onPageChanged(p) {
        if (!showing || step !== 2) return;
        var next = {};
        for (var k in visited) next[k] = visited[k];
        next[p] = true;
        visited = next;
    }

    function nextStep(s) {
        step = s;
        if (s === 2) {
            visited = { 0: true };
            goToPage(0);
        }
    }

    visible: opacity > 0.005
    opacity: showing ? 1.0 : 0.0
    Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
    z: 80

    // Background dimming: solid black for intro/outro; N9 tutorial dimming overlay during interactive step
    Rectangle {
        anchors.fill: parent
        color: tour.passThrough ? "#A6000000" : "#000000"
    }

    Image {
        anchors.fill: parent
        visible: tour.passThrough
        source: theme ? theme.art("n9_tutorial_dim") : ""
        fillMode: Image.Stretch
    }

    // Swallow touches ONLY when not in interactive 3-screen step
    MouseArea {
        anchors.fill: parent
        enabled: !tour.passThrough
        onClicked: {}
    }

    // Top-right corner link ("Skip the tour" / "Start again", #1080DD)
    Text {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: tour.topInset + (theme ? theme.ipx(18) : 40)
        anchors.rightMargin: theme ? theme.ipx(26) : 58
        text: tour.step === 4 ? "Start again" : "Skip the tour"
        color: "#1080DD"
        font.family: theme ? theme.fontRegular : "sans-serif"
        font.pixelSize: theme ? theme.tpx(24, false) : 54
        z: 10
        MouseArea {
            anchors.fill: parent
            anchors.margins: -(theme ? theme.px(14) : 30)
            onClicked: {
                if (tour.step === 4) tour.nextStep(0);
                else tour.finish();
            }
        }
    }

    // Reusable N9 blue accent tutorial button (334x64 N9 px)
    Component {
        id: tutBtnComp
        Item {
            property string label: ""
            signal clicked()
            width: theme ? theme.ipx(334) : 750
            height: theme ? theme.ipx(64) : 144
            Image {
                anchors.fill: parent
                source: theme ? theme.art(bma.pressed ? "n9_tutorial_button_pressed" : "n9_tutorial_button") : ""
                fillMode: Image.Stretch
                smooth: true
            }
            Text {
                anchors.centerIn: parent
                text: parent.label
                color: "#FFFFFF"
                font.family: theme ? theme.fontBold : "sans-serif"
                font.bold: true
                font.pixelSize: theme ? theme.tpx(24, false) : 54
            }
            MouseArea {
                id: bma
                anchors.fill: parent
                onClicked: parent.clicked()
            }
        }
    }

    // STEP 0: WELCOME
    Item {
        anchors.fill: parent
        visible: tour.step === 0

        Text {
            anchors.centerIn: parent
            width: parent.width - (theme ? theme.ipx(80) : 180)
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: "To get started, here's a quick look around your Harmattan Home."
            color: "#FFFFFF"
            font.family: theme ? theme.fontLight : "sans-serif"
            font.pixelSize: theme ? theme.tpx(40, false) : 90
        }

        Loader {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: tour.bottomInset + (theme ? theme.ipx(72) : 162)
            sourceComponent: tutBtnComp
            onLoaded: {
                item.label = "Start the tour";
                item.clicked.connect(function() { tour.nextStep(1); });
            }
        }
    }

    // STEP 1: ORIGINS
    Item {
        anchors.fill: parent
        visible: tour.step === 1

        Column {
            anchors.centerIn: parent
            width: parent.width - (theme ? theme.ipx(80) : 180)
            spacing: theme ? theme.ipx(28) : 64

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: "The Nokia N9, 2011"
                color: "#8C8C8C"
                font.family: theme ? theme.fontBold : "sans-serif"
                font.bold: true
                font.pixelSize: theme ? theme.tpx(24, false) : 54
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: "Harmattan Home is the N9's home screen, rebuilt for Sailfish OS."
                color: "#FFFFFF"
                font.family: theme ? theme.fontLight : "sans-serif"
                font.pixelSize: theme ? theme.tpx(38, false) : 85
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: "Its layouts, colours, fonts, artwork and motion come from the N9's own firmware: MeeGo 1.2 Harmattan, paired with Sailfish OS live Wayland windows."
                color: "#C8C8C8"
                font.family: theme ? theme.fontRegular : "sans-serif"
                font.pixelSize: theme ? theme.tpx(22, false) : 50
            }
        }

        Loader {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: tour.bottomInset + (theme ? theme.ipx(72) : 162)
            sourceComponent: tutBtnComp
            onLoaded: {
                item.label = "Continue";
                item.clicked.connect(function() { tour.nextStep(2); });
            }
        }
    }

    // STEP 2: INTERACTIVE 3-SCREEN FLICK WALKTHROUGH (touches pass through to SwipeHome!)
    Column {
        visible: tour.step === 2
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: theme ? theme.ipx(40) : 90
        anchors.rightMargin: theme ? theme.ipx(40) : 90
        anchors.bottom: parent.bottom
        anchors.bottomMargin: tour.bottomInset + (theme ? theme.ipx(60) : 135)
        spacing: theme ? theme.ipx(32) : 72

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: {
                if (tour.currentPage === 2) return "This is where you can check your latest news, weather and notifications in one place.";
                if (tour.currentPage === 1) return "This view shows open apps so you can switch or close them quickly.";
                return "Harmattan Home has 3 home screens. You'll find all your apps on this one.";
            }
            color: "#FFFFFF"
            font.family: theme ? theme.fontRegular : "sans-serif"
            font.pixelSize: theme ? theme.tpx(24, false) : 54
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: tour.allVisited ? "That's all three." : "Flick left or right to visit your other home screens."
            color: "#FFFFFF"
            font.family: theme ? theme.fontLight : "sans-serif"
            font.pixelSize: theme ? theme.tpx(38, false) : 85
        }

        Loader {
            visible: tour.allVisited
            anchors.horizontalCenter: parent.horizontalCenter
            sourceComponent: tutBtnComp
            onLoaded: {
                item.label = "Continue";
                item.clicked.connect(function() { tour.nextStep(3); });
            }
        }
    }

    // STEP 3: GESTURES
    Item {
        anchors.fill: parent
        visible: tour.step === 3

        Column {
            anchors.centerIn: parent
            width: parent.width - (theme ? theme.ipx(80) : 180)
            spacing: theme ? theme.ipx(20) : 45

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: "A few more things"
                color: "#FFFFFF"
                font.family: theme ? theme.fontLight : "sans-serif"
                font.pixelSize: theme ? theme.tpx(40, false) : 90
            }

            Repeater {
                model: [
                    { t: "Pull down", d: "from the top of any Home view to search your apps and the web." },
                    { t: "Tap status bar", d: "at the top to open Status & connections, or swipe up from the bottom edge and hold for Quick Launch." },
                    { t: "Hold", d: "Today for Feeds and Settings. Hold Applications or Overview to rearrange or close apps." }
                ]
                delegate: Column {
                    width: parent.width
                    spacing: theme ? theme.ipx(4) : 9
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData.t
                        color: "#FFFFFF"
                        font.family: theme ? theme.fontBold : "sans-serif"
                        font.bold: true
                        font.pixelSize: theme ? theme.tpx(24, false) : 54
                    }
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: modelData.d
                        color: "#C8C8C8"
                        font.family: theme ? theme.fontRegular : "sans-serif"
                        font.pixelSize: theme ? theme.tpx(22, false) : 50
                    }
                }
            }
        }

        Loader {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: tour.bottomInset + (theme ? theme.ipx(72) : 162)
            sourceComponent: tutBtnComp
            onLoaded: {
                item.label = "Continue";
                item.clicked.connect(function() { tour.nextStep(4); });
            }
        }
    }

    // STEP 4: END
    Item {
        anchors.fill: parent
        visible: tour.step === 4

        Column {
            anchors.centerIn: parent
            width: parent.width - (theme ? theme.ipx(80) : 180)
            spacing: theme ? theme.ipx(32) : 72

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: "That's it"
                color: "#FFFFFF"
                font.family: theme ? theme.fontLight : "sans-serif"
                font.pixelSize: theme ? theme.tpx(40, false) : 90
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: "Hold Today to open Home settings anytime — enable Sailfish Lipstick System Home mode, customize sizes, icons, wallpaper, weather and feeds."
                color: "#C8C8C8"
                font.family: theme ? theme.fontRegular : "sans-serif"
                font.pixelSize: theme ? theme.tpx(22, false) : 50
            }
        }

        Loader {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: tour.bottomInset + (theme ? theme.ipx(72) : 162)
            sourceComponent: tutBtnComp
            onLoaded: {
                item.label = "End the tour";
                item.clicked.connect(function() { tour.finish(); });
            }
        }
    }
}
