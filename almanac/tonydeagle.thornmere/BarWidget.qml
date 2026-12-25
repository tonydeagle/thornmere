import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import qs.Ui
import qs.Commons
import qs.Commons as Commons
import "file:///usr/share/omarchy/shell/plugins/panels/elsewhen/Sun.js" as Sun
import "Solar.js" as Model
import "Seasons.js" as Seasons
import "vigil" as Film

BarWidget {
  id: root
  moduleName: "tonydeagle.thornmere"
  property date now: new Date()
  property bool popupOpen: false
  property bool failed: false
  readonly property string localState: Quickshell.env("HOME") + "/.local/state/omarchy/"
  // Unknown until control.py has read them, and nothing changes before then.
  property var prefs: ({theme:"", saver:false, live:"", mode:"year", applied:"", weather:true, auto:true, event:0})
  property bool ready: false
  readonly property string edition: prefs.theme
  // With another theme the Almanac is a clock and a picture. It then never
  // touches the desktop's colours or wallpaper.
  readonly property bool member: edition === "thornmere" || edition === "thornmere-nocturne"
  readonly property bool evening: now.getHours() < 7 || now.getHours() >= 19
  readonly property bool night: member ? edition === "thornmere-nocturne" : located ? !sky.day : evening
  readonly property var locale: Qt.locale(Commons.I18n.formatLocale)
  // No default location. Until one is set, only the calendar season is followed.
  readonly property real latitude: degrees(setting("latitude",NaN))
  readonly property real longitude: degrees(setting("longitude",NaN))
  readonly property string coords: Seasons.coordinates(latitude, longitude)
  readonly property bool located: coords !== ""
  readonly property var sky: located ? Model.schedule(now, latitude, longitude, Sun.sunTimes) : Model.unplaced(member ? edition === "thornmere-nocturne" : evening)
  readonly property string place: located ? Model.clean(setting("place","")) : ""
  readonly property string phase: sky.day ? "thornmere" : "thornmere-nocturne"
  readonly property real progress: (now.getHours()*60+now.getMinutes())/1440
  readonly property string mode: Seasons.mode(prefs.mode)
  readonly property string calendar: Seasons.calendar(now, latitude)
  readonly property string season: mode === "year" ? calendar : mode
  readonly property bool live: prefs.weather && coords !== "" && prefs.live === coords
  readonly property bool fetchEnabled: live && !!bar
  property string report: "none"
  property string requested: ""
  property bool skyMenu: false
  property bool confirmLive: false
  property bool placeMenu: false
  property bool placeUnknown: false
  // The biggest city in this computer's timezone, offered but never assumed.
  property var suggestion: null
  readonly property string conditions: !prefs.weather ? "none" : live ? report : Seasons.seasonal(season)
  // An empty or mistyped setting is no location, not zero degrees.
  function degrees(value) { return typeof value === "number" ? value : NaN }
  // There is a widget on every screen. The first one acts for all of them.
  readonly property bool playing: saver.running
  function leader() { return peers()[0] || root }
  function peers() {
    const peers = bar && typeof bar.moduleWidgets === "function" ? bar.moduleWidgets(moduleName) : []
    return peers.length ? peers : [root]
  }
  function shareReport(kind) {
    for (const peer of peers()) {
      if (peer && peer.fetchEnabled && peer.coords === requested) peer.report = kind
    }
  }
  function fetchWeather() {
    if (!fetchEnabled) return
    const first = leader()
    if (first !== root) {
      if (first.fetchEnabled && first.coords === coords) report = first.report
      return
    }
    if (forecast.running) { forecast.again = true; return }
    requested = coords
    forecast.ask(["sky"], coords)
  }
  onFetchEnabledChanged: {
    report = "none"
    if (!fetchEnabled) { if (forecast) forecast.running = false }
    else Qt.callLater(fetchWeather)
  }
  Helper {
    id: forecast
    property bool again: false
    onFinished: function(code, text) {
      if (again) { again = false; Qt.callLater(root.fetchWeather); return }
      if (root.fetchEnabled && root.coords === root.requested) root.shareReport(Seasons.weather(text))
    }
  }
  Timer {
    running: root.fetchEnabled
    interval: 1800000
    repeat: true
    onTriggered: root.fetchWeather()
  }
  onPopupOpenChanged: {
    if (popupOpen) { if (!located) openPlace() }
    else { skyMenu = false; confirmLive = false; placeMenu = false; lookup.cancel() }
  }
  // Consent is for the coordinates that were on show.
  onCoordsChanged: confirmLive = false
  function art(choice) {
    return Qt.resolvedUrl("plates/" + Seasons.file(choice, night))
  }
  function openPlace() {
    placeUnknown = false
    placeMenu = true
    city.text = ""
    Qt.callLater(function() { city.forceActiveFocus() })
    if (!suggestion) lookup.search("")
  }
  // Written to this widget's own entry in shell.json, like Omarchy's clock.
  function savePlace(spot) {
    if (!bar || !bar.shell || typeof bar.shell.updateEntryInline !== "function") return
    const entry = {id: moduleName}
    for (const key in settings) if (!["id", "latitude", "longitude", "place"].includes(key)) entry[key] = settings[key]
    if (spot) Object.assign(entry, spot)
    settings = entry
    bar.shell.updateEntryInline(moduleName, entry)
    placeMenu = false
    lookup.cancel()
    if (prefs.live !== "" && (!spot || Seasons.coordinates(spot.latitude, spot.longitude) !== prefs.live)) change("leave")
  }
  Helper {
    id: lookup
    property string query: ""
    property string next: ""
    property bool stale: false
    function search(text) {
      if (running) { if (text !== "") next = text; return }
      query = text
      stale = false
      ask(["locate"], text)
    }
    // Forgetting a place or closing the card must not be undone by a late answer.
    function cancel() { stale = true; next = "" }
    onFinished: function(code, text) {
      const spot = Model.found(text), waiting = next
      next = ""
      if (query === "") root.suggestion = spot
      if (waiting !== "") Qt.callLater(function() { lookup.search(waiting) })
      else if (query === "" || stale) return
      else if (spot) root.savePlace(spot)
      else root.placeUnknown = true
    }
  }
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight
  function close() { popupOpen = false }
  function time(ms) {
    return ms === null ? "—" : new Date(ms).toLocaleTimeString(locale, "HH:mm")
  }
  function change(action) {
    if (!bar || !ready) return
    const job = {args: [action, phase, String(sky.at), calendar], input: action === "live" ? coords : ""}
    // A choice made during a theme change waits its turn. The next minute brings another tick.
    if (actionProcess.running) { if (action !== "tick" && actionProcess.queue.length < 8) actionProcess.queue.push(job) }
    else actionProcess.start(job)
  }
  function check() {
    now = new Date()
    if (ready && member && leader() === root && ((prefs.auto && prefs.event !== sky.at) || prefs.applied !== edition + "/" + season))
      change("tick")
  }
  function startSaver(manual) {
    close()
    const first = leader()
    if (first !== root) { first.startSaver(manual); return }
    if (!ready || !bar || saver.running) return
    if (!manual) launchGrace.restart()
    saver.ask([manual ? "preview" : "start", Style.reduceMotion ? "none" : conditions], "")
  }
  Helper {
    id: saved
    property bool again: false
    function reread() { if (!ask(["state"], "")) again = true }
    onFinished: function(code, text) {
      const read = Model.options(text)
      if (read) { root.prefs = read; root.ready = true }
      else root.failed = true
      if (again) { again = false; Qt.callLater(reread) }
    }
  }
  function reread() { saved.reread() }
  Component.onCompleted: reread()
  onMemberChanged: if (member) { minute.interval = 1200; minute.restart() }
  Watch { path: root.localState + "current/theme.name"; onChanged: saved.reread() }
  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }
  Timer {
    id: minute
    interval: 1200
    running: true
    onTriggered: {
      root.check()
      interval = 60050 - (Date.now() % 60000)
      restart()
    }
  }
  Helper {
    id: actionProcess
    property var queue: []
    function start(job) { root.failed = false; ask(job.args, job.input) }
    onFinished: function(code) {
      root.failed = code !== 0
      // Only widgets change the settings, so tell the ones on other screens.
      root.broadcast("reread")
      if (queue.length) { const job = queue.shift(); Qt.callLater(function() { actionProcess.start(job) }) }
    }
  }
  Timer { id: launchGrace; interval: 3000 }
  IdleMonitor {
    id: idle
    timeout: 600
    enabled: !!root.bar && root.ready && root.prefs.saver && !Style.reduceMotion
    respectInhibitors: true
    onIsIdleChanged: {
      if (isIdle && enabled && root.leader() === root) root.startSaver(false)
      else if (!isIdle && saver.running && !launchGrace.running) saver.running = false
    }
  }
  Helper { id: saver; onFinished: launchGrace.stop() }
  ShellIpc {
    target: root.bar ? "tonydeagle.thornmere" : ""
    function status(): string {
      return JSON.stringify({edition:root.edition, located:root.located, phase:root.phase, mode:root.mode, season:root.season,
        sky:root.conditions, automatic:root.member && root.prefs.auto, vigil:root.prefs.saver, playing:root.leader().playing, error:root.failed})
    }
    function preview(): string {root.startSaver(true); return "ok"}
    function toggle(): string {root.popupOpen=!root.popupOpen;return root.popupOpen?"open":"closed"}
  }
  WidgetButton {
    id: button
    bar: root.bar
    anchors.fill: parent
    text: !root.sky.next ? "◐" : (root.sky.next.day ? "☀" : "☾") + (root.vertical ? "" : " " + root.time(root.sky.next.at))
    tooltipText: root.sky.next ? Model.clean(strings.t("next").arg(strings.t(root.sky.next.day ? "dawn" : "dusk")).arg(root.time(root.sky.next.at))) : root.located ? "Thornmere" : strings.t("unplaced")
    onPressed: root.popupOpen = !root.popupOpen
  }
  // Unlike PopupCard, this takes the keyboard as it opens, for the city field.
  KeyboardPanel {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    focusTarget: root.placeMenu ? city : body
    contentWidth: fittedContentWidth(Style.space(434))
    contentHeight: fittedContentHeight(body.implicitHeight)
    Column {
      id: body
      width: parent.width
      Keys.onEscapePressed: root.close()
      spacing: Style.space(12)
      Item {
        width: parent.width
        height: Math.round(width*18/43)
        Image {
          anchors.fill: parent
          source: root.popupOpen ? root.art(root.season) : ""
          sourceSize.width: 850
          fillMode: Image.PreserveAspectCrop
          asynchronous: true
        }
        Film.Atmosphere {
          anchors.fill: parent
          dark: root.night
          condition: root.popupOpen && !Style.reduceMotion ? root.conditions : "none"
        }
        Column {
          x: parent.width*({spring:.64,summer:.49,autumn:.69,winter:.414,classic:.69,keep:.69}[root.season])-width/2
          y: parent.height*.23-height/2
          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            textFormat: Text.PlainText
            color: root.night ? "#F4E8D2" : "#15120E"
            text: root.time(root.now.getTime())
            font.family: "Liberation Serif"
            font.pixelSize: Style.space(41)
          }
          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            textFormat: Text.PlainText
            color: root.night ? "#E1D5BD" : "#19150D"
            text: root.place.toLocaleUpperCase()
            font.family: Style.font.family
            font.letterSpacing: Style.space(2)
            font.pixelSize: Style.font.caption
            width: Math.min(implicitWidth,body.width*.49)
            elide: Text.ElideRight
          }
        }
      }
      Column {
        width: parent.width
        spacing: Style.space(6)
        visible: root.placeMenu || !root.located
        Text {
          width: parent.width
          wrapMode: Text.WordWrap
          textFormat: Text.PlainText
          text: strings.t(root.placeUnknown ? "unknown" : "unplaced")
          color: Commons.Color.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }
        Row {
          width: parent.width
          spacing: Style.space(5)
          TextField {
            id: city
            width: parent.width - set.width - parent.spacing
            maximumLength: 80
            placeholderText: strings.t("city")
            onTextEdited: root.placeUnknown = false
            onAccepted: set.choose()
          }
          Button {
            id: set
            width: Style.space(130)
            height: city.height
            bordered: true
            horizontalPadding: Style.space(3)
            readonly property bool typed: city.text.trim() !== ""
            text: !typed && root.suggestion ? strings.t("use").arg(root.suggestion.place) : strings.t("set")
            enabled: typed || !!root.suggestion
            function choose() {
              if (typed) lookup.search(city.text.trim())
              else if (root.suggestion) root.savePlace(root.suggestion)
            }
            onClicked: choose()
          }
        }
        Button {
          visible: root.located
          width: parent.width
          text: strings.t("forget")
          bordered: true
          onClicked: root.savePlace(null)
        }
      }
      Item {
        width: parent.width
        height: Style.space(18)
        visible: root.located
        Text {
          textFormat: Text.PlainText
          text: strings.t("dawn") + "   " + root.time(root.sky.today.riseMs)
          color: Commons.Color.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }
        Text {
          anchors.right: parent.right
          textFormat: Text.PlainText
          text: strings.t("dusk") + "   " + root.time(root.sky.today.setMs)
          color: Commons.Color.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }
      }
      Rectangle {
        id: band
        height: Style.space(4)
        width: parent.width
        color: Qt.alpha(Commons.Color.foreground, .2)
        Repeater {
          model: Sun.litSpans(root.sky.today)
          Rectangle {
            required property var modelData
            height: band.height
            x: band.width*modelData.x0
            width: band.width*(modelData.x1-modelData.x0)
            color: "#DAC397"
          }
        }
        Rectangle {
          x: (parent.width-width)*root.progress
          anchors.verticalCenter: parent.verticalCenter
          width: Style.space(10); height: width; radius: width/2
          color: Commons.Color.foreground
          border.width: 1; border.color: Commons.Color.background
        }
      }
      Row {
        width: parent.width
        spacing: Style.space(5)
        visible: root.member
        Repeater {
          model: ["automatic","day","night"]
          Button {
            required property int index
            required property string modelData
            width: (body.width-2*Style.space(5))/3
            text: strings.t(modelData)
            selected: root.prefs.auto ? index===0 : index===(root.night?2:1)
            bordered: true
            onClicked: root.change(index===0 ? "auto" : modelData)
          }
        }
      }
      Row {
        width: parent.width
        spacing: Style.space(5)
        Repeater {
          model: ["spring", "summer", "autumn", "winter"]
          Column {
            id: plate
            required property string modelData
            width: (body.width - 3*Style.space(5))/4
            spacing: Style.space(4)
            Image {
              width: parent.width
              height: Math.round(width*18/43)
              sourceSize.width: 240
              source: root.popupOpen ? root.art(plate.modelData) : ""
              asynchronous: true
              fillMode: Image.PreserveAspectCrop
              opacity: root.season === plate.modelData || selectPlate.containsMouse ? 1 : .72
              MouseArea {
                id: selectPlate
                anchors.fill: parent
                hoverEnabled: true
                onClicked: root.change(plate.modelData)
              }
            }
            Button {
              width: parent.width
              horizontalPadding: Style.space(3)
              text: strings.t(plate.modelData)
              selected: root.mode === plate.modelData
              bordered: true
              onClicked: root.change(plate.modelData)
            }
          }
        }
      }
      Row {
        width: parent.width
        spacing: Style.space(5)
        Repeater {
          model: ["year", "classic", "weather"]
          Button {
            required property string modelData
            width: (body.width-2*Style.space(5))/3
            horizontalPadding: Style.space(3)
            text: modelData !== "weather" ? strings.t(modelData)
              : strings.t(root.live ? "liveLabel" : "weather").arg(strings.t(!root.prefs.weather ? "disabled" : root.conditions))
            selected: modelData === "weather" ? root.prefs.weather : root.mode === modelData
            bordered: true
            onClicked: {
              if (modelData === "weather") { root.skyMenu = !root.skyMenu; root.confirmLive = false }
              else root.change(modelData)
            }
          }
        }
      }
      Column {
        width: parent.width
        visible: root.skyMenu
        spacing: Style.space(6)
        Text {
          width: parent.width
          visible: root.confirmLive
          wrapMode: Text.WordWrap
          textFormat: Text.PlainText
          font.pixelSize: Style.font.body
          color: Commons.Color.foreground
          text: strings.t("consent").arg(root.coords)
        }
        Row {
          width: parent.width
          spacing: Style.space(5)
          Repeater {
            model: root.confirmLive ? ["cancel","allow"] : ["seasonal","still","live"]
            Button {
              required property string modelData
              width: (body.width-Style.space(5)*(root.confirmLive ? 1:2))/(root.confirmLive ? 2:3)
              text: strings.t(modelData)
              bordered: true
              selected: modelData === (root.live ? "live" : root.prefs.weather ? "seasonal" : "still")
              enabled: root.coords !== "" || (modelData !== "live" && modelData !== "allow")
              onClicked: {
                if (modelData === "live") { root.confirmLive = true; return }
                if (modelData !== "cancel") root.change(modelData === "allow" ? "live" : modelData)
                root.skyMenu = false
                root.confirmLive = false
              }
            }
          }
        }
      }
      Row {
        width: parent.width
        spacing: Style.space(5)
        Button {
          width: (body.width-2*Style.space(5))/3
          horizontalPadding: Style.space(3)
          text: strings.t(root.prefs.saver ? "saver" : "off")
          selected: root.prefs.saver
          bordered: true
          onClicked: root.change("saver")
        }
        Button {
          width: (body.width-2*Style.space(5))/3
          horizontalPadding: Style.space(3)
          text: strings.t("preview")
          bordered: true
          onClicked: root.startSaver(true)
        }
        Button {
          width: (body.width-2*Style.space(5))/3
          horizontalPadding: Style.space(3)
          text: strings.t("location")
          selected: root.placeMenu
          enabled: root.located
          bordered: true
          onClicked: { if (root.placeMenu) root.placeMenu = false; else root.openPlace() }
        }
      }
      Text {
        width: parent.width
        visible: root.ready && !root.member
        wrapMode: Text.WordWrap
        horizontalAlignment: Text.AlignHCenter
        textFormat: Text.PlainText
        text: strings.t("companion")
        color: Commons.Color.foreground
        opacity: .7
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
      }
      Text {
        visible: root.failed
        textFormat: Text.PlainText
        text: strings.t("problem")
        color: Commons.Color.urgent
        font.pixelSize: Style.font.body
      }
    }
  }
}
