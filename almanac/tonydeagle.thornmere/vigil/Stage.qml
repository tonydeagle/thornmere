import QtQuick
import QtMultimedia
import Quickshell

Rectangle {
  id: stage
  color: "black"
  signal failed()
  property date now: new Date()
  readonly property int segment: Math.min(3, Math.floor(player.position/15000))
  readonly property real tick: player.position%15000
  Timer {
    interval: 1000
    running: true
    repeat: true
    onTriggered: stage.now = new Date()
  }
  MediaPlayer {
    id: player
    source: Qt.resolvedUrl("vigil.mp4")
    videoOutput: video
    loops: MediaPlayer.Infinite
    onErrorOccurred: function(error, message) { console.warn(message); stage.failed() }
    Component.onCompleted: play()
  }
  VideoOutput {
    id: video
    anchors.fill: parent
    fillMode: VideoOutput.PreserveAspectFit
  }
  Atmosphere {
    x: video.contentRect.x; y: video.contentRect.y
    width: video.contentRect.width; height: video.contentRect.height
    condition: Quickshell.env("THORNMERE_WEATHER") || "none"
  }
  // The clock drifts to a new patch of sky as the plate changes.
  Column {
    id: face
    readonly property real unit: video.contentRect.width/3440
    readonly property real centre: [.682,.362,.623,.294][stage.segment]
    x: video.contentRect.x+video.contentRect.width*centre-width/2
    y: video.contentRect.y+video.contentRect.height*[.25,.171,.182,.216][stage.segment]-height/2
    opacity: Math.min(1,Math.max(0,(stage.tick-900)/1500),Math.max(0,(13900-stage.tick)/1200))
    spacing: 6*unit
    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      textFormat: Text.PlainText
      text: stage.now.toLocaleTimeString(Qt.locale(),"HH:mm")
      color: "#F1E6CD"
      font.family: "Liberation Serif"
      font.pixelSize: Math.max(1,Math.round(132*face.unit))
      font.letterSpacing: 4*face.unit
    }
    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      textFormat: Text.PlainText
      text: stage.now.toLocaleDateString(Qt.locale(),"dddd  ·  d MMMM").toLocaleUpperCase()
      color: "#D6CAB2"
      font.family: "Liberation Serif"
      font.pixelSize: Math.max(1,Math.round(27*face.unit))
      font.letterSpacing: 6*face.unit
    }
  }
}
