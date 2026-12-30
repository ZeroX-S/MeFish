import QtQuick 2.6
import MeFish 1.0
import "../components"
import "../components/N9Strings.js" as S

// Authentic Nokia N9 Harmattan Search (/usr/bin/search) upgraded with 100% vector
// hardware-antialiased Blanco header & N9TextField (zero bitmap 9-patch corner polygons!).
Item {
    id: overlay

    property var theme
    property real topMarginInset: 0
    property real bottomInset: 0
    property bool isOpen: false

    signal appSelected(string key)

    function open() {
        if (isOpen) return;
        isOpen = true;
        searchField.text = "";
        resultsModel = MeFishApps.searchApps("");
        searchField.forceActiveFocus();
    }

    function close() {
        if (!isOpen) return;
        isOpen = false;
        searchField.clearFocus();
        Qt.inputMethod.hide();
    }

    property var resultsModel: []
    property real headerDragY: 0
    property real animP: isOpen ? 1.0 : 0.0
    Behavior on animP {
        NumberAnimation { duration: isOpen ? 260 : 210; easing.type: Easing.OutQuint }
    }

    visible: animP > 0.005
    opacity: animP
    z: 25

    // Black backdrop swallowing touches
    Rectangle {
        anchors.fill: parent
        color: "#000000"
        MouseArea {
            anchors.fill: parent
            onClicked: overlay.close()
        }
    }

    Rectangle {
        id: sheet
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: overlay.topMarginInset
        anchors.bottomMargin: overlay.bottomInset
        transform: Translate {
            y: -(theme ? theme.px(96) : 216) * (1.0 - overlay.animP) + Math.min(0, overlay.headerDragY)
        }
        radius: theme ? theme.px(12) : 27
        color: "#E0E1E2"
        clip: true

        // Crisp vector Harmattan Blanco brushed light-grey header strip (72 N9 px)
        Rectangle {
            id: header
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: theme ? theme.ipx(72) : 162
            radius: sheet.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#D6D8DC" }
                GradientStop { position: 1.0; color: "#BFC3C9" }
            }

            // Square off bottom corners of header strip
            Rectangle {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: parent.radius
                color: "#BFC3C9"
            }

            Rectangle {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: "#999DA4"
            }

            // Swipe-up on Search header dismisses overlay smoothly
            MouseArea {
                anchors.fill: parent
                z: -1
                property real sy: 0
                onPressed: sy = mouse.y
                onPositionChanged: overlay.headerDragY = Math.min(0, mouse.y - sy)
                onReleased: {
                    if (overlay.headerDragY < -(theme ? theme.px(44) : 96)) {
                        overlay.headerDragY = 0;
                        overlay.close();
                    } else {
                        overlay.headerDragY = 0;
                    }
                }
                onCanceled: overlay.headerDragY = 0
            }

            // Smooth vector hardware-antialiased N9 Blanco text field
            N9TextField {
                id: searchField
                theme: overlay.theme
                anchors.left: parent.left
                anchors.right: cancelBtn.left
                anchors.leftMargin: theme ? theme.ipx(12) : 27
                anchors.rightMargin: theme ? theme.ipx(8) : 18
                anchors.verticalCenter: parent.verticalCenter
                height: theme ? theme.ipx(50) : 112
                placeholderText: S.t(MeFishConfig.isZh, "search")
                rightIconSource: theme ? theme.art("n9_icon_search") : ""
                fontSizeN9: 23
                onTextChanged: overlay.resultsModel = MeFishApps.searchApps(text)
                onAccepted: {
                    if (overlay.resultsModel.length > 0) {
                        var k = overlay.resultsModel[0].key;
                        overlay.close();
                        overlay.appSelected(k);
                    } else if (text.trim().length > 0) {
                        var q = text.trim();
                        overlay.close();
                        MeFishApps.launchWebSearch(q);
                    }
                }
                onEscapePressed: overlay.close()
            }

            // Close button
            Item {
                id: cancelBtn
                anchors.right: parent.right
                anchors.rightMargin: theme ? theme.ipx(10) : 22
                anchors.verticalCenter: parent.verticalCenter
                width: theme ? theme.ipx(72) : 162
                height: theme ? theme.ipx(50) : 112

                Text {
                    anchors.centerIn: parent
                    text: S.t(MeFishConfig.isZh, "close")
                    color: cancelMa.pressed ? "#1080DD" : "#282828"
                    font.family: theme ? theme.fontBold : "sans-serif"
                    font.bold: true
                    font.pixelSize: theme ? theme.tpx(20, false) : 45
                }

                MouseArea {
                    id: cancelMa
                    anchors.fill: parent
                    onClicked: overlay.close()
                }
            }
        }

        // Scrollable results list
        Flickable {
            anchors.top: header.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            clip: true
            contentWidth: width
            contentHeight: resCol.implicitHeight + (theme ? theme.ipx(24) : 54)

            Column {
                id: resCol
                width: parent.width

                Repeater {
                    model: overlay.resultsModel
                    delegate: Item {
                        width: resCol.width
                        height: theme ? theme.ipx(88) : 198

                        Rectangle {
                            anchors.fill: parent
                            color: rowMa.pressed ? "#1A000000" : "transparent"
                        }

                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.left: rIcon.right
                            anchors.leftMargin: theme ? theme.ipx(16) : 36
                            anchors.right: parent.right
                            height: 1
                            color: "#14000000"
                        }

                        Image {
                            id: rIcon
                            x: theme ? theme.ipx(16) : 36
                            anchors.verticalCenter: parent.verticalCenter
                            width: theme ? theme.ipx(64) : 144
                            height: width
                            source: modelData.iconUrl || ""
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            asynchronous: true
                        }

                        Column {
                            anchors.left: rIcon.right
                            anchors.leftMargin: theme ? theme.ipx(16) : 36
                            anchors.right: parent.right
                            anchors.rightMargin: theme ? theme.ipx(16) : 36
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                width: parent.width
                                text: modelData.label || ""
                                color: "#222326"
                                font.family: theme ? theme.fontRegular : "sans-serif"
                                font.pixelSize: theme ? theme.tpx(25, false) : 56
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }

                            Text {
                                width: parent.width
                                text: S.t(MeFishConfig.isZh, "application_sub")
                                color: "#585A5E"
                                font.family: theme ? theme.fontLight : "sans-serif"
                                font.pixelSize: theme ? theme.tpx(19, false) : 43
                            }
                        }

                        MouseArea {
                            id: rowMa
                            anchors.fill: parent
                            onClicked: {
                                var k = modelData.key;
                                overlay.close();
                                overlay.appSelected(k);
                            }
                        }
                    }
                }

                // Bottom "Search web" row when query is non-empty
                Item {
                    visible: searchField.text.trim().length > 0
                    width: resCol.width
                    height: theme ? theme.ipx(88) : 198

                    Rectangle {
                        anchors.fill: parent
                        color: webMa.pressed ? "#1A000000" : "transparent"
                    }

                    Image {
                        id: wIcon
                        x: theme ? theme.ipx(16) : 36
                        anchors.verticalCenter: parent.verticalCenter
                        width: theme ? theme.ipx(64) : 144
                        height: width
                        source: theme ? theme.art("n9_app_browser") : ""
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }

                    Column {
                        anchors.left: wIcon.right
                        anchors.leftMargin: theme ? theme.ipx(16) : 36
                        anchors.right: parent.right
                        anchors.rightMargin: theme ? theme.ipx(16) : 36
                        anchors.verticalCenter: parent.verticalCenter

                        Text {
                            width: parent.width
                            text: S.t(MeFishConfig.isZh, "search_web_for", searchField.text.trim())
                            color: "#222326"
                            font.family: theme ? theme.fontRegular : "sans-serif"
                            font.pixelSize: theme ? theme.tpx(25, false) : 56
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }

                        Text {
                            width: parent.width
                            text: S.t(MeFishConfig.isZh, "web_sub")
                            color: "#585A5E"
                            font.family: theme ? theme.fontLight : "sans-serif"
                            font.pixelSize: theme ? theme.tpx(19, false) : 43
                        }
                    }

                    MouseArea {
                        id: webMa
                        anchors.fill: parent
                        onClicked: {
                            var q = searchField.text.trim();
                            overlay.close();
                            MeFishApps.launchWebSearch(q);
                        }
                    }
                }
            }
        }
    }
}
