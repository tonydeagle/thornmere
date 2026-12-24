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
  readonly property string helper: Qt.resolvedUrl("control.py").toString().replace(/^file:\/\//, "")
  readonly property string edition: theme.text.trim()
  readonly property bool member: edition === "thornmere" || edition === "thornmere-nocturne"
  readonly property bool night: edition === "thornmere-nocturne"
  readonly property var prefs: Model.options(config.text)
  readonly property var locale: Qt.locale(Commons.I18n.formatLocale)
  // No default location. Until one is set, only the calendar season is followed.
  readonly property real latitude: degrees(setting("latitude",NaN))
  readonly property real longitude: degrees(setting("longitude",NaN))
  readonly property string coords: Seasons.coordinates(latitude, longitude)
  readonly property bool located: coords !== ""
  readonly property var sky: located ? Model.schedule(now, latitude, longitude, Sun.sunTimes) : Model.unplaced(night)
  readonly property string place: located ? Model.clean(setting("place","")) : ""
  readonly property string phase: sky.day ? "thornmere" : "thornmere-nocturne"
  readonly property real progress: (now.getHours()*60+now.getMinutes())/1440
  readonly property string mode: Seasons.mode(prefs.mode)
  readonly property string calendar: Seasons.calendar(now, latitude)
  readonly property string season: mode === "year" ? calendar : mode
  readonly property bool live: prefs.weather && coords !== "" && prefs.live === coords
  readonly property bool fetchEnabled: live && member && !!bar
  property string report: "none"
  property string requested: ""
  property bool skyMenu: false
  property bool confirmLive: false
  readonly property string conditions: !prefs.weather ? "none" : live ? report : Seasons.seasonal(season)
  // An empty or mistyped setting is no location, not zero degrees.
  function degrees(value) { return typeof value === "number" ? value : NaN }
  function weatherPeers() {
    const peers = bar && typeof bar.moduleWidgets === "function" ? bar.moduleWidgets(moduleName) : []
    return peers.length ? peers : [root]
  }
  function shareReport(kind) {
    for (const peer of weatherPeers()) {
      if (peer && peer.fetchEnabled && peer.coords === requested) peer.report = kind
    }
  }
  function fetchWeather() {
    if (!fetchEnabled || forecast.running) return
    const leader = weatherPeers()[0]
    if (leader && leader !== root) {
      if (leader.fetchEnabled && leader.coords === coords) report = leader.report
      return
    }
    requested = coords
    const pair = coords.split(",")
    forecast.command = ["/usr/bin/curl", "-q", "-fsS", "--max-time", "7", "--max-filesize", "32768",
      "https://api.open-meteo.com/v1/forecast?latitude=" + pair[0] + "&longitude=" + pair[1] + "&current=weather_code"]
    forecast.running = true
  }
  onFetchEnabledChanged: {
    report = "none"
    if (!fetchEnabled) { if (forecast) forecast.running = false }
    else Qt.callLater(fetchWeather)
  }
  Process {
    id: forecast
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: if (root.fetchEnabled && root.coords === root.requested) root.shareReport(Seasons.weather(text))
    }
    onExited: function(code) { if (code !== 0) root.shareReport("none") }
  }
  Timer {
    running: root.fetchEnabled
    interval: 1800000
    repeat: true
    onTriggered: root.fetchWeather()
  }
  onPopupOpenChanged: if (!popupOpen) { skyMenu = false; confirmLive = false }
  function art(choice) {
    const dir = (choice === "classic" || choice === "keep") ? "themes/" + edition + "/backgrounds/" : "backgrounds/" + edition + "/"
    return member ? "file://" + Quickshell.env("HOME") + "/.config/omarchy/" + dir + Seasons.file(choice, night) : ""
  }
  visible: member
  implicitWidth: member ? button.implicitWidth : 0
  implicitHeight: button.implicitHeight
  function close() { popupOpen = false }
  function time(ms) {
    return ms === null ? "—" : new Date(ms).toLocaleTimeString(locale, "HH:mm")
  }
  function change(action) {
    if (!bar || !member || actionProcess.running) return
    failed = false
    actionProcess.command = ["/usr/bin/python3", "-B", helper, action, phase, String(sky.at), calendar, coords]
    actionProcess.running = true
  }
  function check() {
    now = new Date()
    if (member && ((prefs.auto && prefs.event !== sky.at) || prefs.applied !== edition + "/" + season))
      change("tick")
  }
  function startSaver(manual) {
    if (!member || !bar || saver.running) return
    close()
    saver.command = ["/usr/bin/python3", "-B", helper, manual ? "preview" : "start", Style.reduceMotion ? "none" : conditions]
    if (!manual) launchGrace.restart()
    saver.running = true
  }
  onMemberChanged: {
    if (!member) close()
    if (member) minute.restart()
    else minute.stop()
  }
  WatchedFile { id: theme; path: root.localState + "current/theme.name" }
  WatchedFile { id: config; path: root.localState + "thornmere-almanac.json" }
  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }
  Timer {
    id: minute
    interval: 1200
    Component.onCompleted: if (root.member) start()
    onTriggered: {
      root.check()
      interval = 60050 - (Date.now() % 60000)
      if (root.member) restart()
    }
  }
  Process {
    id: actionProcess
    onExited: function(code) {
      root.failed = code !== 0
      theme.reread()
      config.reread()
    }
  }
  Timer { id: launchGrace; interval: 3000 }
  IdleMonitor {
    id: idle
    timeout: 600
    enabled: !!root.bar && root.member && root.prefs.saver && !Style.reduceMotion
    respectInhibitors: true
    onIsIdleChanged: {
      if (isIdle && enabled) root.startSaver(false)
      else if (!isIdle && saver.running && !launchGrace.running) saver.running = false
    }
  }
  Process { id: saver; onExited: launchGrace.stop() }
  ShellIpc {
    target: root.bar ? "tonydeagle.thornmere" : ""
    function status(): string {
      return JSON.stringify({edition:root.edition, located:root.located, place:root.place, sampledAt:root.now.toISOString(), local:root.time(root.now.getTime()),
        sunrise:root.time(root.sky.today.riseMs), sunset:root.time(root.sky.today.setMs),
        next:root.sky.next ? new Date(root.sky.next.at).toISOString() : null, phase:root.phase,
        mode:root.mode, season:root.season, sky:root.conditions, weather:root.prefs.weather, live:root.live,
        automatic:root.prefs.auto, vigil:root.prefs.saver, playing:saver.running, error:root.failed})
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
  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: fittedContentWidth(Style.space(434))
    contentHeight: fittedContentHeight(body.implicitHeight)
    Column {
      id: body
      width: parent.width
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
          cache: false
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
      Text {
        width: parent.width
        visible: !root.located
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
        text: strings.t("unplaced")
        color: Commons.Color.foreground
        font.family: Style.font.family
        font.pixelSize: Style.font.body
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
              enabled: !actionProcess.running && (modelData !== "live" || root.coords !== "")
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
          width: (body.width-Style.space(5))/2
          text: strings.t(root.prefs.saver ? "saver" : "off")
          selected: root.prefs.saver
          bordered: true
          onClicked: root.change("saver")
        }
        Button {
          width: (body.width-Style.space(5))/2
          text: strings.t("preview")
          bordered: true
          onClicked: root.startSaver(true)
        }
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
