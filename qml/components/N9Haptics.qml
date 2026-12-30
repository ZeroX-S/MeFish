import QtQuick 2.6
import MeFish 1.0

// Safe dynamic Nemo.Ngf / QtFeedback tactile feedback wrapper:
// Works in both Lipstick and standalone mode without failing if a plugin is absent.
Item {
    id: haptics

    property QtObject _ngfPull: null
    property QtObject _ngfPress: null
    property QtObject _ngfRelease: null

    Component.onCompleted: {
        try {
            _ngfPull = Qt.createQmlObject(
                'import QtQuick 2.6; import Nemo.Ngf 1.0; NonGraphicalFeedback { event: "pulldown_lock" }',
                haptics, "ngfPull");
            _ngfPress = Qt.createQmlObject(
                'import QtQuick 2.6; import Nemo.Ngf 1.0; NonGraphicalFeedback { event: "feedback_press_strong" }',
                haptics, "ngfPress");
            _ngfRelease = Qt.createQmlObject(
                'import QtQuick 2.6; import Nemo.Ngf 1.0; NonGraphicalFeedback { event: "feedback_release" }',
                haptics, "ngfRelease");
        } catch (e) {
            _ngfPull = null;
            _ngfPress = null;
            _ngfRelease = null;
        }
    }

    function press() {
        if (!MeFishConfig.haptics) return;
        if (_ngfPress) _ngfPress.play();
        else if (_ngfPull) _ngfPull.play();
    }

    function release() {
        if (!MeFishConfig.haptics) return;
        if (_ngfRelease) _ngfRelease.play();
    }

    function tick() {
        if (!MeFishConfig.haptics) return;
        if (_ngfPull) _ngfPull.play();
    }

    function hold() {
        if (!MeFishConfig.haptics) return;
        if (_ngfPull) _ngfPull.play();
    }
}
