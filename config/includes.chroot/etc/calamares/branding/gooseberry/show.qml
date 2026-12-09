/* Gooseberry OS installer slideshow: five pictures (slide-N.png, made by
 * branding-src/make-slides.py) that fade one into the next while the
 * system is copied. Plain QtQuick only: no calamares.slideshow module,
 * which the Debian package does not provide. */
import QtQuick 2.0

Rectangle {
    id: root
    color: "#0f1316"
    property int current: 0
    property int count: 5

    /* slideshowAPI 2: Calamares calls these when the install page shows
     * and hides */
    function onActivate() { current = 0; timer.restart() }
    function onLeave() { timer.stop() }

    Timer {
        id: timer
        interval: 8000
        running: true
        repeat: true
        onTriggered: root.current = (root.current + 1) % root.count
    }

    Repeater {
        model: root.count
        Image {
            anchors.fill: parent
            source: "slide-" + (index + 1) + ".png"
            fillMode: Image.PreserveAspectFit
            smooth: true
            opacity: index === root.current ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 600; easing.type: Easing.InOutQuad } }
        }
    }

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 14
        spacing: 8
        Repeater {
            model: root.count
            Rectangle {
                width: index === root.current ? 22 : 8
                height: 8
                radius: 4
                color: index === root.current ? "#55a845" : "#3a4448"
                Behavior on width { NumberAnimation { duration: 300 } }
            }
        }
    }
}
