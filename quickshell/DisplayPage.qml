import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Caelestia.Config
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    property var monitorList: []

    title: "Pantalla"

    function applyMode(mode) {
        Quickshell.execDetached(["sh", "-c", "\"$HOME/.local/bin/caelestia-display-mode\" " + mode]);
        refreshTimer.restart();
    }

    function openVisualConfig() {
        Quickshell.execDetached(["sh", "-c", "\"$HOME/.local/bin/nwg-displays\""]);
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        Process {
            id: monitorsProc

            running: true
            command: ["hyprctl", "-j", "monitors", "all"]
            stdout: StdioCollector {
                onStreamFinished: {
                    try {
                        const parsed = JSON.parse(text);
                        root.monitorList = Array.isArray(parsed) ? parsed : [];
                    } catch (e) {
                        root.monitorList = [];
                    }
                }
            }
        }

        Timer {
            id: refreshTimer

            interval: 800
            repeat: false
            onTriggered: {
                if (!monitorsProc.running)
                    monitorsProc.running = true;
            }
        }

        SectionHeader {
            first: true
            text: "Disposición visual (estilo Windows)"
        }

        RowButton {
            first: true
            last: true
            icon: "desktop_windows"
            trailingIcon: "open_in_new"
            text: "Abrir configuración visual de pantallas"
            subtext: "Arrastrar monitores, cambiar resolución, Hz, escala y rotación (nwg-displays)"
            onClicked: root.openVisualConfig()
        }

        SectionHeader {
            text: "Proyección rápida (Super + Shift + P)"
        }

        RowButton {
            first: true
            icon: "view_column"
            text: "Ampliar pantallas"
            subtext: "Escritorio extendido (modo seguro ≤60 Hz en HDMI ultrawide)"
            onClicked: root.applyMode("extend")
        }

        RowButton {
            icon: "flip_to_front"
            text: "Duplicar pantalla"
            subtext: "Mostrar lo mismo en ambas pantallas (1080p 60 Hz)"
            onClicked: root.applyMode("mirror")
        }

        RowButton {
            icon: "tv"
            text: "Solo pantalla externa"
            subtext: "Apagar pantalla principal/portátil y usar el monitor secundario"
            onClicked: root.applyMode("external")
        }

        RowButton {
            last: true
            icon: "laptop_chromebook"
            text: "Solo pantalla principal"
            subtext: "Desactivar salidas externas"
            onClicked: root.applyMode("internal")
        }

        SectionHeader {
            text: "Pantallas conectadas"
        }

        Repeater {
            model: root.monitorList

            RowButton {
                first: index === 0
                last: false
                icon: modelData.name.startsWith("eDP") ? "laptop_chromebook" : "monitor"
                text: modelData.name + " — " + (modelData.model || modelData.description || "")
                subtext: modelData.disabled
                    ? "Desactivada"
                    : (modelData.width + "x" + modelData.height + " @ " + Math.round(modelData.refreshRate) + " Hz  •  pos " + modelData.x + "x" + modelData.y + (modelData.mirrorOf && modelData.mirrorOf !== "none" ? "  •  espejo de " + modelData.mirrorOf : ""))
                onClicked: root.openVisualConfig()
            }
        }

        RowButton {
            first: root.monitorList.length === 0
            last: true
            icon: "refresh"
            text: "Actualizar lista de pantallas"
            onClicked: {
                if (!monitorsProc.running)
                    monitorsProc.running = true;
            }
        }
    }
}
