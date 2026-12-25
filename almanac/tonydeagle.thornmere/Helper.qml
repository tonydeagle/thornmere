import QtQuick
import Quickshell.Io

// Runs control.py. Private values go in as a line on standard input, and the
// little it answers is capped here as well as there.
Process {
  id: helper
  property string answer: ""
  property string input: ""
  readonly property int limit: 4096
  property bool overflowed: false
  signal finished(int code, string text)

  function ask(args, text) {
    if (running) return false
    const script = Qt.resolvedUrl("control.py").toString().replace(/^file:\/\//, "")
    answer = ""
    overflowed = false
    input = text || ""
    command = ["/usr/bin/python3", "-I", "-S", "-B", decodeURIComponent(script)].concat(args)
    running = true
    return true
  }

  stdinEnabled: true
  onStarted: write(input + "\n")
  stdout: SplitParser {
    splitMarker: ""
    onRead: function(chunk) {
      if (helper.overflowed) return
      if (helper.answer.length + chunk.length <= helper.limit) { helper.answer += chunk; return }
      helper.overflowed = true
      helper.answer = ""
      helper.signal(15)
      helper.insist.start()
    }
  }
  property Timer insist: Timer { interval: 3000; onTriggered: helper.signal(9) }
  onExited: function(code, status) {
    insist.stop()
    const ok = code === 0 && status === 0 && !overflowed
    finished(ok ? 0 : code || 1, ok ? answer : "")
  }
  Component.onDestruction: if (running) signal(15)
}
