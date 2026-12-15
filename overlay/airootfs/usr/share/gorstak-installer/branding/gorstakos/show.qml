import QtQuick 2.0;
import calamares.slideshow 1.0;

Presentation {
    id: presentation

    Slide {
        Rectangle { anchors.fill: parent; color: "#1b2636" }
        Column {
            anchors.centerIn: parent
            spacing: 16
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Installing GorstakOS"
                color: "white"; font.pixelSize: 30; font.bold: true
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                horizontalAlignment: Text.AlignHCenter
                text: "This takes a few minutes.\n\nAfter the first boot, GorstakOS sets up the best packages for your CPU\nand the right graphics driver, then keeps itself up to date automatically."
                color: "#c9d4df"; font.pixelSize: 16
            }
        }
    }

    function onActivate() { }
    function onLeave() { }
}
