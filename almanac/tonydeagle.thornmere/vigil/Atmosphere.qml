import QtQuick

// One phase per drop, with a longer fall and a separate sideways drift for snow.
Item {
  id: air
  property string condition: "none"
  property bool dark: true
  readonly property bool rain: condition === "rain"
  readonly property bool snow: condition === "snow"
  readonly property bool haze: condition === "cloud" || condition === "mist"
  // Small pictures need flakes of at least a pixel or two to show at all.
  readonly property real unit: Math.max(1.05, width / 1600)
  clip: true
  Repeater {
    model: air.visible && air.width > 0 && (air.rain || air.snow) ? Math.max(48, Math.round(air.width / (air.rain ? 10 : 15))) : 0
    Rectangle {
      id: flake
      required property int index
      readonly property real depth: .42 + (index * 37 % 83) / 100
      readonly property real start: (index * .618034) % 1
      property real phase: 0
      readonly property real t: (phase + index*.317) % 1
      color: air.dark ? "#fff1d7" : "#392f21"
      width: Math.max(.7, air.unit * depth * (air.rain ? .64 : 1.85))
      height: air.rain ? 16 * air.unit * depth : width
      radius: width / 2
      rotation: air.rain ? 14 : 0
      opacity: (air.rain ? .31 : .65) * depth * Math.min(1,t*8,(1-t)*6)
      x: (air.width * (start + .2 - t*.105) + (air.snow ? 12*air.unit*Math.sin(t*10+index) : 0)) % air.width
      y: t * (air.height+height) - height
      NumberAnimation on phase {
        running: air.visible
        loops: Animation.Infinite
        from: 0; to: 1
        duration: Math.round((air.rain ? 840 : 13300) / flake.depth)
      }
    }
  }
  Repeater {
    model: air.visible && air.haze ? 3 : 0
    Canvas {
      id: veil
      required property int index
      width: air.width * .9
      height: air.height * (air.condition === "mist" ? .14 : .26)
      canvasSize: Qt.size(512,64)
      y: air.height * ((air.condition === "mist" ? .45 : .14) + index*.054)
      opacity: air.condition === "mist" ? .19 : .10
      // Paint a soft bank once. Only its position changes during playback.
      onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        ctx.scale(8,1)
        const gradient = ctx.createRadialGradient(32,32,0,32,32,32)
        gradient.addColorStop(0,air.dark ? "#fff2d9" : "#2e251b")
        gradient.addColorStop(1,"transparent")
        ctx.fillStyle = gradient
        ctx.fillRect(0,0,64,64)
      }
      SequentialAnimation on x {
        running: air.visible
        loops: Animation.Infinite
        NumberAnimation { from: air.width * (-.55+veil.index*.31); to: air.width * (.06+veil.index*.22); duration: 21500+veil.index*5300 }
        NumberAnimation { to: air.width * (-.55+veil.index*.31); duration: 24600+veil.index*5300 }
      }
    }
  }
}
