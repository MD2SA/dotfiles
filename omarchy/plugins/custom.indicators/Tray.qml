import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

// Center mode renders active indicators inline. Tray mode renders only the
// three-dot button; its popup lists inactive indicators for re-enabling them.
Panel {
  id: root
  moduleName: "custom.indicators"
  manageIpc: false
  property string fixedEdge: "center"

  readonly property string mode: String(setting("mode", "active"))
  readonly property bool activeMode: mode === "active"
  readonly property bool trayMode: mode === "tray"
  readonly property var indicatorService: bar && bar.shell && typeof bar.shell.serviceFor === "function"
    ? bar.shell.serviceFor("custom.indicators") : null
  property bool stateReporter: false
  property string stateReporterToken: ""
  readonly property bool ipcOwner: {
    var window = root.QsWindow.window
    var screen = window ? window.screen : null
    var screens = Quickshell.screens || []
    if (!screen || screens.length === 0) return false
    var firstName = String(screens[0].name || "")
    for (var i = 1; i < screens.length; i++) {
      var name = String(screens[i].name || "")
      if (name < firstName) firstName = name
    }
    return String(screen.name || "") === firstName
  }

  function settingsForSlice(slice) {
    var result = {}
    if (settings) {
      for (var key in settings) {
        if (key !== "mode") result[key] = settings[key]
      }
    }
    result.slice = slice
    return result
  }

  function claimStateReporter() {
    if (!activeMode || !indicatorService || typeof indicatorService.claimStateReporter !== "function") {
      releaseStateReporter()
      return
    }
    if (stateReporterToken === "")
      stateReporterToken = String(Date.now()) + ":" + String(Math.random())
    stateReporter = indicatorService.claimStateReporter(stateReporterToken)
  }

  function releaseStateReporter() {
    if (stateReporter && indicatorService && typeof indicatorService.releaseStateReporter === "function")
      indicatorService.releaseStateReporter(stateReporterToken)
    stateReporter = false
    stateReporterToken = ""
  }

  onBarChanged: Qt.callLater(root.claimStateReporter)
  onIndicatorServiceChanged: Qt.callLater(root.claimStateReporter)
  onActiveModeChanged: Qt.callLater(root.claimStateReporter)
  Component.onCompleted: Qt.callLater(root.claimStateReporter)
  Component.onDestruction: root.releaseStateReporter()

  implicitWidth: activeMode
    ? (inlineIndicators.item ? inlineIndicators.item.implicitWidth : 0)
    : trayButton.implicitWidth
  implicitHeight: activeMode
    ? (inlineIndicators.item ? inlineIndicators.item.implicitHeight : 0)
    : trayButton.implicitHeight

  Loader {
    id: inlineIndicators
    anchors.fill: parent
    active: root.activeMode
    sourceComponent: Indicators {
      bar: root.bar
      moduleName: root.moduleName
      settings: root.settingsForSlice("active")
      fixedEdge: root.fixedEdge
      ipcTarget: root.stateReporter ? "omarchy.indicators-active" : ""
      service: root.indicatorService
      stateReporter: root.stateReporter
    }
  }

  Timer {
    interval: 500
    repeat: true
    running: root.activeMode && !root.stateReporter && !!root.indicatorService
    onTriggered: root.claimStateReporter()
  }

  BarIconButton {
    id: trayButton
    anchors.fill: parent
    visible: root.trayMode
    bar: root.bar
    text: "󰇙"
    onPressed: function() { root.toggle() }
  }

  ShellIpc {
    target: "custom.indicators"
    enabled: root.trayMode && root.ipcOwner

    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.toggle() }
  }

  KeyboardPanel {
    id: panel
    anchorItem: trayButton
    owner: root
    bar: root.bar
    open: root.opened && root.trayMode
    contentWidth: panel.fittedContentWidth(Math.max(Style.space(48), (panel.loadedContent ? panel.loadedContent.implicitWidth : 0) + panel.padding * 2))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: Indicators {
      bar: root.bar
      moduleName: root.moduleName
      settings: root.settingsForSlice("inactive")
      fixedEdge: "center"
      ipcTarget: ""
      service: root.indicatorService
      stateReporter: false
    }
  }
}
