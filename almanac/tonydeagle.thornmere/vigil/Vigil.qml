import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
  id: root
  readonly property bool manual: Quickshell.env("THORNMERE_PREVIEW") === "1"
  readonly property string helper: Quickshell.shellDir + "/../control.py"
  property bool armed: false
  Timer { running: true; interval: 420; onTriggered: root.armed = true }
  // Leave the system lock and power management entirely to Omarchy.
  Process {
    id: check
    stderr: SplitParser { onRead: data => console.warn(data) }
    command: ["/usr/bin/python3", "-B", root.helper, root.manual ? "preview-check" : "check"]
    onExited: function(code) { if(code !== 0) Qt.quit() }
  }
  Timer { running: true; repeat: true; interval: 5000; onTriggered: check.running = true }
  IpcHandler {
    target: "vigil"
    function dismiss(): string { Qt.callLater(Qt.quit); return "ok" }
  }
  Variants {
    model: Quickshell.screens
    PanelWindow {
      id: surface
      required property var modelData
      screen: modelData
      color: "black"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "thornmere-vigil"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      anchors { top: true; bottom: true; left: true; right: true }
      Stage {
        anchors.fill: parent
        focus: true
        Component.onCompleted: forceActiveFocus()
        onFailed: Qt.quit()
        Keys.onPressed: function(event) { event.accepted=true; Qt.quit() }
        MouseArea {
          anchors.fill: parent
          acceptedButtons: Qt.AllButtons
          cursorShape: Qt.BlankCursor
          hoverEnabled: true
          onPositionChanged: if(root.armed) Qt.quit()
          onPressed: Qt.quit()
          onWheel: Qt.quit()
        }
      }
    }
  }
}
