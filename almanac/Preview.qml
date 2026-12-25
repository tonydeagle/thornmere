import QtQuick
import Quickshell
import "tonydeagle.thornmere/vigil"
ShellRoot {
  FloatingWindow {
    implicitWidth: 1032
    implicitHeight: 432
    color: "black"
    Stage {
      id: shot
      anchors.centerIn: parent; width: 1032; height: 432
      onFailed: Qt.exit(1)
    }
    Timer {
      interval: 3600
      running: true
      onTriggered: shot.grabToImage(function(result) {
        result.saveToFile(Quickshell.env("THORNMERE_SNAPSHOT"))
        Qt.quit()
      })
    }
  }
}
