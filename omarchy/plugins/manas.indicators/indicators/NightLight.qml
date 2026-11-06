import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarIndicator {
  id: root

  property bool nightlightEnabled: false
  property bool operationPending: false
  property bool previousEnabled: false
  property bool stateReporter: false

  active: nightlightEnabled
  activeText: "󰔎"
  inactiveText: "󰔎"
  useActiveColor: true
  activeColor: Commons.Color.accent
  activeTooltipText: I18n.t("bar.dayLight")
  inactiveTooltipText: I18n.t("bar.nightLight")

  function refresh() {
    if (stateReporter && !operationPending && !statusProbe.running) statusProbe.running = true
  }

  function toggle() {
    if (actionProc.running) return
    previousEnabled = root.effectiveActive
    nightlightEnabled = !previousEnabled
    operationPending = true
    if (root.indicatorHost && root.indicatorHost.setIndicatorActive)
      root.indicatorHost.setIndicatorActive({ id: "NightLight" }, root.nightlightEnabled)
    actionProc.command = ["omarchy-shell", "nightlight", root.nightlightEnabled ? "enable" : "disable"]
    actionProc.running = true
  }

  onBarChanged: refresh()
  onStateReporterChanged: if (stateReporter) refresh()
  Component.onCompleted: refresh()
  onPressed: function() { root.toggle() }

  Process {
    id: statusProbe
    command: ["omarchy-shell", "nightlight", "status"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          var status = JSON.parse(text)
          if (!root.operationPending) root.nightlightEnabled = status.enabled === true
        } catch (error) {
        }
      }
    }
  }

  Process {
    id: actionProc
    command: []
    onExited: function(exitCode, exitStatus) {
      root.operationPending = false
      if (exitCode !== 0 || exitStatus !== 0) {
        root.nightlightEnabled = root.previousEnabled
        if (root.indicatorHost && root.indicatorHost.setIndicatorActive)
          root.indicatorHost.setIndicatorActive({ id: "NightLight" }, root.previousEnabled)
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
