import QtQuick
import Quickshell
import Quickshell.Io
import "components"

ShellRoot {
    id: root

    // Paleta de Matugen
    property color cSurface:   "#0E0E0E"
    property color cTile:      "#1A1A1A"
    property color cLine:      "#2A2A2A"
    property color cText:      "#F2F2F2"
    property color cAccent:    "#D71921"
    property color cOnAccent: "#F2F2F2"
    property color cGrey:     "#8C8C8C"
    property color cSecondary: "#74779F"

    FileView {
        id: colorsFile
        path: Quickshell.env("HOME") + "/.config/quickshell/test/colors.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const c = JSON.parse(text())
                if (c.surface)                   root.cSurface   = c.surface
                if (c.surface_container)         root.cTile      = c.surface_container
                if (c.surface_container_highest) root.cLine      = c.surface_container_highest
                if (c.on_surface)                root.cText      = c.on_surface
                if (c.primary)                   root.cAccent    = c.primary
                if (c.on_primary) root.cOnAccent = c.on_primary
                if (c.outline)    root.cGrey     = c.outline
                if (c.secondary)                 root.cSecondary = c.secondary
            } catch (e) {
                console.log("colors.json invalido:", e)
            }
        }
    }

    SystemClock { id: clock; precision: SystemClock.Seconds }

   PanelWindow {
            anchors { top: true; left: true }
            margins { top: 60; left: 10 }
            implicitWidth: 250
            implicitHeight: 250
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            aboveWindows: false

            MaterialClock {
                anchors.fill: parent
                currentTime: clock.date
                faceColor: root.cTile          // Fondo oscuro (surface_container, como tus pills)
                borderColor: root.cLine        // Borde sutil para que no se pierda en fondos negros
                hourColor: root.cText          // Manecilla corta clara (on_surface)
                minuteColor: root.cAccent      // Manecilla larga con el acento (primary)
                secondColor: root.cAccent   // Punto de segundos (secondary)
            }
        }                                      // <-- Cierra el primer PanelWindow

        PanelWindow {                          // <-- Ahora sí está dentro de ShellRoot
            anchors { top: true; left: true }
            margins { top: 320; left: 5 }
            implicitWidth: 255
            implicitHeight: 230
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            aboveWindows: false

            MaterialWeather {
                anchors.fill: parent
                pebbleColor: root.cTile
                borderColor: root.cLine
                tempColor: root.cText
                moonColor: root.cSecondary
                cloudColor: root.cText
                sunColor: root.cAccent
        }
    }
    PanelWindow {
    anchors { bottom: true; left: true }
    margins { top: 530; left: 8 }
    implicitWidth: 280
    implicitHeight: 350
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    aboveWindows: false

    MaterialTimer {
    anchors.fill: parent
    surfaceColor: root.cSurface
    tileColor: root.cTile
    lineColor: root.cLine
    textColor: root.cText
    subTextColor: root.cGrey
    accentColor: root.cAccent
            accentTextColor: root.cOnAccent
        }
    } // <-- Cierra el PanelWindow de MaterialTimer

    PanelWindow {
            anchors { bottom: true; right: true }
            margins { top: 50; right: 10 }
            implicitWidth: 340
            implicitHeight: 710
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            aboveWindows: false

            MaterialDashboard {
                anchors.fill: parent
                surfaceColor: root.cSurface
                tileColor: root.cTile
                lineColor: root.cLine
                textColor: root.cText
                subTextColor: root.cGrey
                accentColor: root.cAccent
                accentTextColor: root.cOnAccent
            }
        }

        PanelWindow {
        id: phonePanel

        property bool showPhone: false

        anchors {
            bottom: true
        }

        margins {
            bottom: 3
        }

        // Alto total cuando está abierto: 392 del widget + 24 de margen/disparador
        implicitWidth: 232
        implicitHeight: showPhone ? 416 : 24
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        aboveWindows: false

        Timer {
            id: hidePhoneTimer
            interval: 450
            repeat: false
            onTriggered: {
                if (!phoneHoverArea.containsMouse && !bottomTriggerArea.containsMouse) {
                    phonePanel.showPhone = false
                }
            }
        }

        // Zona sensible discreta abajo al centro cuando está oculto
        Rectangle {
            id: bottomTrigger
            width: 100
            height: 5
            radius: 4
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            color: phonePanel.showPhone ? "transparent" : root.cAccent
            opacity: bottomTriggerArea.containsMouse ? 0.9 : 0.45

            MouseArea {
                id: bottomTriggerArea
                anchors.fill: parent
                hoverEnabled: true
                onEntered: {
                    hidePhoneTimer.stop()
                    phonePanel.showPhone = true
                }
                onExited: hidePhoneTimer.restart()
            }
        }

        // Contenedor deslizable del widget
        Item {
            id: phoneSlideBox
            width: 200
            height: 400
            anchors.horizontalCenter: parent.horizontalCenter
            y: phonePanel.showPhone ? 0 : (parent.height + 20)
            visible: y < parent.height

            Behavior on y {
                NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
            }

            MouseArea {
                id: phoneHoverArea
                anchors.fill: parent
                hoverEnabled: true
                propagateComposedEvents: true
                onEntered: {
                    hidePhoneTimer.stop()
                    phonePanel.showPhone = true
                }
                onExited: hidePhoneTimer.restart()
                onPressed: function(mouse) { mouse.accepted = false }
                onReleased: function(mouse) { mouse.accepted = false }
                onClicked: function(mouse) { mouse.accepted = false }
            }

            MaterialPhone {
                id: materialPhoneWidget
                anchors.fill: parent
                revealed: phonePanel.showPhone
                surfaceColor: root.cSurface
                tileColor: root.cTile
                lineColor: root.cLine
                textColor: root.cText
                subTextColor: root.cGrey
                accentColor: root.cAccent
                accentTextColor: root.cOnAccent
            }
        }
    }

//PanelWindow {
      //  id: matugenPalette
        //anchors { top: true; right: true }
        //margins { top: 35; right: 15  }
        //implicitWidth: paletteSelector.implicitWidth
        //implicitHeight: paletteSelector.implicitHeight
        //color: "transparent"
        //exclusionMode: ExclusionMode.Ignore
        //aboveWindows: false

        //MatugenPalette {
            //id: paletteSelector
            //anchors.centerIn: parent
            //bgColor: root.cSurface
            //tileColor: root.cTile
            //lineColor: root.cLine
            //textColor: root.cText
           //subTextColor: root.cGrey
           //accentColor: root.cAccent
            //accentTextColor: root.cOnAccent
        //}
    //}

    MaterialShot {
        id: materialShotModule
        surfaceColor: root.cSurface
        tileColor: root.cTile
        lineColor: root.cLine
        textColor: root.cText
        subTextColor: root.cGrey
        accentColor: root.cAccent
        accentTextColor: root.cOnAccent
        fontFamily: "Roboto"
    }

  Clip {
        id: clipModule
        surfaceColor: root.cSurface
        tileColor: root.cTile
        lineColor: root.cLine
        textColor: root.cText
        subTextColor: root.cGrey
        accentColor: root.cAccent
        accentTextColor: root.cOnAccent
        fontFamily: "Roboto"
    }

    PowerMenu {
        id: powerMenu
        surfaceColor: root.cSurface
        tileColor: root.cTile
        lineColor: root.cLine
        textColor: root.cText
        subTextColor: root.cGrey
        accentColor: root.cAccent
        accentTextColor: root.cOnAccent
    }

    LockPreview {
        id: lockPreview
        surfaceColor: root.cSurface
        tileColor: root.cTile
        lineColor: root.cLine
        textColor: root.cText
        subTextColor: root.cGrey
        accentColor: root.cAccent
        fontFamily: "Roboto"
    }

    LockScreen {
        id: lockScreen
        surfaceColor: root.cSurface
        tileColor: root.cTile
        lineColor: root.cLine
        textColor: root.cText
        subTextColor: root.cGrey
        accentColor: root.cAccent
        fontFamily: "Roboto"
        pamConfig: "hyprlock"
    }

NotificationCenter {
    id: notificationCenter
    surfaceColor: root.cSurface
    tileColor: root.cTile
    lineColor: root.cLine
    textColor: root.cText
    subTextColor: root.cGrey
    accentColor: root.cAccent
}

//TopBar {
//    id: topBar
//    notifCenter: notificationCenter
//    powerMenu: powerMenu
//    surfaceColor: root.cSurface
//    tileColor: root.cTile
//    lineColor: root.cLine
//    textColor: root.cText
//    subTextColor: root.cGrey
//    accentColor: root.cAccent
//}



}     // <-- Cierra ShellRoot

