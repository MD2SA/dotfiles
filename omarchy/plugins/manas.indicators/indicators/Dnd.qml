import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarIndicator {
  id: root

  property bool doNotDisturb: false
  property bool operationPending: false
  property bool previousDnd: false
  property bool stateReporter: false

  active: doNotDisturb
  activeText: "󰂛"
  inactiveText: "󰂛"
  useActiveColor: true
  activeColor: Commons.Color.accent
  activeTooltipText: I18n.t("bar.allowNotifications")
  inactiveTooltipText: I18n.t("bar.silenceNotifications")

  function refresh() {
    if (stateReporter && !operationPending && !statusProbe.running) statusProbe.running = true
  }

  onBarChanged: refresh()
  onStateReporterChanged: if (stateReporter) refresh()
  Component.onCompleted: refresh()

  onPressed: function() {
    root.toggle()
  }

  function toggle() {
    if (actionProc.running) return
    previousDnd = root.effectiveActive
    doNotDisturb = !previousDnd
    operationPending = true
    if (root.indicatorHost && root.indicatorHost.setIndicatorActive)
      root.indicatorHost.setIndicatorActive({ id: "Dnd" }, root.doNotDisturb)
    actionProc.command = ["omarchy-shell", "notifications", "setDnd", root.doNotDisturb ? "on" : "off"]
    actionProc.running = true
  }

  Process {
    id: statusProbe
    command: ["omarchy-shell", "notifications", "dndState"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        if (!root.operationPending) root.doNotDisturb = String(text).trim() === "on"
      }
    }
  }

  Process {
    id: actionProc
    command: []
    onExited: function(exitCode, exitStatus) {
      root.operationPending = false
      if (exitCode !== 0 || exitStatus !== 0) {
        root.doNotDisturb = root.previousDnd
        if (root.indicatorHost && root.indicatorHost.setIndicatorActive)
          root.indicatorHost.setIndicatorActive({ id: "Dnd" }, root.previousDnd)
      }
      if (root.indicatorHost && typeof root.indicatorHost.refreshAll === "function")
        root.indicatorHost.refreshAll()
      refreshTimer.restart()
    }
  }

  Timer {
    id: refreshTimer
    interval: 250
    repeat: false
    onTriggered: root.refresh()
  }

  Timer {
    interval: 3000
    running: root.stateReporter
    repeat: true
    onTriggered: root.refresh()
  }

  Connections {
    target: root.indicatorHost
    ignoreUnknownSignals: true
    function onRefreshRequested() { root.refresh() }
  }
}
