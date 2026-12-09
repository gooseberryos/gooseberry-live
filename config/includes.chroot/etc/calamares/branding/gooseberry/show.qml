/* Gooseberry OS installer slideshow: three slides while the files copy. */
import QtQuick 2.0;
import calamares.slideshow 1.0;

Presentation
{
    id: presentation

    function nextSlide() {
        presentation.goToNextSlide();
    }

    Timer {
        id: advanceTimer
        interval: 8000
        running: presentation.activatedInCalamares
        repeat: true
        onTriggered: nextSlide()
    }

    Slide {
        Rectangle {
            anchors.fill: parent
            color: "#0f1316"
            Column {
                anchors.centerIn: parent
                spacing: 18
                Image {
                    source: "logo.png"
                    width: 96; height: 96
                    anchors.horizontalCenter: parent.horizontalCenter
                }
                Text {
                    text: "Welcome to Gooseberry OS"
                    color: "#f4f6f7"; font.pixelSize: 26; font.bold: true
                    anchors.horizontalCenter: parent.horizontalCenter
                }
                Text {
                    text: "A light, modern desktop on Debian 13."
                    color: "#b4bcc2"; font.pixelSize: 16
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }
    }

    Slide {
        Rectangle {
            anchors.fill: parent
            color: "#0f1316"
            Column {
                anchors.centerIn: parent
                spacing: 14
                width: parent.width * 0.7
                Text {
                    text: "Everything from the overview"
                    color: "#f4f6f7"; font.pixelSize: 24; font.bold: true
                    anchors.horizontalCenter: parent.horizontalCenter
                }
                Text {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                    text: "Press Super, or swipe up with three fingers: your windows, your desktops and search. Super + A shows all apps."
                    color: "#b4bcc2"; font.pixelSize: 16
                }
            }
        }
    }

    Slide {
        Rectangle {
            anchors.fill: parent
            color: "#0f1316"
            Column {
                anchors.centerIn: parent
                spacing: 14
                width: parent.width * 0.7
                Text {
                    text: "Small to start, yours to grow"
                    color: "#f4f6f7"; font.pixelSize: 24; font.bold: true
                    anchors.horizontalCenter: parent.horizontalCenter
                }
                Text {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                    text: "Add printing, Bluetooth, office apps, codecs or Flatpak in a click from Optional Features. Updates come from Debian."
                    color: "#b4bcc2"; font.pixelSize: 16
                }
            }
        }
    }
}
