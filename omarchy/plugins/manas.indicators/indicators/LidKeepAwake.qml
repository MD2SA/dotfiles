import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Indicator for the `lid-keep-awake` user service.
//
// The service holds a `handle-lid-switch` block inhibitor so closing the lid
// does not suspend the machine, which keeps herdr and opencode working.
BarIndicator {
  id: root

  readonly property string serviceName: "lid-keep-awake.service"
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

  property bool serviceActive: false
  property bool togglePending: false
  property bool toggleFailed: false
  property bool stateReporter: false

  active: serviceActive
  // Material Design Icons "sleep-off" (U+F04B3) — crossed-out Zzz, i.e. no sleep.
  activeText: "󰒳"
  inactiveText: "󰒳"
  useActiveColor: true
  activeColor: Commons.Color.accent
  activeTooltipText: "Keep running when the lid is closed: on"
  inactiveTooltipText: root.toggleFailed
    ? "Could not change the lid-close setting"
    : "Keep running when the lid is closed: off"

  function refresh() {
    if (root.stateReporter && !root.togglePending && !statusProbe.running) statusProbe.running = true
  }

  function toggle() {
    if (root.togglePending) return
    var enabling = !root.effectiveActive
    root.toggleFailed = false
    root.togglePending = true
    root.serviceActive = enabling
    if (root.indicatorHost && root.indicatorHost.setIndicatorActive)
      root.indicatorHost.setIndicatorActive({ id: "LidKeepAwake" }, enabling)
    serviceToggle.command = enabling
      ? ["systemctl", "--user", "enable", "--now", root.serviceName]
      : ["systemctl", "--user", "disable", "--now", root.serviceName]
    serviceToggle.running = true
  }

  onBarChanged: refresh()
  onStateReporterChanged: if (stateReporter) refresh()
  Component.onCompleted: refresh()
  onPressed: function(b) {
    if (b === Qt.RightButton) {
      if (root.indicatorHost && typeof root.indicatorHost.refreshAll === "function")
        root.indicatorHost.refreshAll()
    }
    else root.toggle()
  }

  Process {
    id: statusProbe
    command: ["systemctl", "--user", "is-active", root.serviceName]
    stdout: SplitParser {
      onRead: function(line) {
        if (!root.togglePending) root.serviceActive = String(line).trim() === "active"
      }
    }
  }

  Process {
    id: serviceToggle
    onExited: function(exitCode, exitStatus) {
      root.togglePending = false
      root.toggleFailed = exitCode !== 0 || exitStatus !== 0
      if (root.toggleFailed) {
        root.serviceActive = !root.serviceActive
        if (root.indicatorHost && root.indicatorHost.setIndicatorActive)
          root.indicatorHost.setIndicatorActive({ id: "LidKeepAwake" }, root.serviceActive)
      }
      if (root.indicatorHost && typeof root.indicatorHost.refreshAll === "function")
        root.indicatorHost.refreshAll()
      refreshTimer.restart()
    }
  }

  // One immediate re-check after a toggle, then rely on the periodic poll.
  Timer {
    id: refreshTimer
    interval: 400
    repeat: false
    onTriggered: root.refresh()
  }

  Timer {
    interval: 3000
    running: root.stateReporter
    repeat: true
    onTriggered: root.refresh()
  }

  ShellIpc {
    target: "manas.lid-keep-awake"
    enabled: root.ipcOwner && root.stateReporter

    function refresh(): void { root.refresh() }
    function toggle(): void { root.toggle() }
    function enable(): void { if (!root.effectiveActive) root.toggle() }
    function disable(): void { if (root.effectiveActive) root.toggle() }
  }

  Connections {
    target: root.indicatorHost
    ignoreUnknownSignals: true
    function onRefreshRequested() { root.refresh() }
  }
}
