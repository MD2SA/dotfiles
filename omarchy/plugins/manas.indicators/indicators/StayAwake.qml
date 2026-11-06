import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Ui

BarIndicator {
  id: root

  property bool stayAwake: false
  property bool operationPending: false
  property bool previousStayAwake: false

  active: stayAwake
  // A mug without a saucer, which drew a line under the cup.
  activeText: ""
  inactiveText: ""
  useActiveColor: true
  activeColor: Color.accent
  activeTooltipText: I18n.t("bar.allowIdleLock")
  inactiveTooltipText: I18n.t("bar.stayAwake")

  function refresh() {
    if (!operationPending && !statusProbe.running) statusProbe.running = true
  }

  function toggle() {
    if (actionProc.running) return
    previousStayAwake = stayAwake
    stayAwake = !stayAwake
    operationPending = true
    if (root.indicatorHost && root.indicatorHost.setIndicatorActive)
      root.indicatorHost.setIndicatorActive({ id: "StayAwake" }, root.stayAwake)
    actionProc.running = true
  }

  onBarChanged: refresh()
  Component.onCompleted: refresh()
  onPressed: function() { root.toggle() }

  Process {
    id: statusProbe
    command: ["omarchy-shell", "idle", "status"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          var status = JSON.parse(text)
          if (!root.operationPending) root.stayAwake = status.stayAwake === true
        } catch (error) {
        }
      }
    }
  }

  Process {
    id: actionProc
    command: ["omarchy-shell", "idle", "toggle"]
    onExited: function(exitCode, exitStatus) {
      root.operationPending = false
      if (exitCode !== 0 || exitStatus !== 0) {
        root.stayAwake = root.previousStayAwake
        if (root.indicatorHost && root.indicatorHost.setIndicatorActive)
          root.indicatorHost.setIndicatorActive({ id: "StayAwake" }, root.previousStayAwake)
      }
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
    running: true
    repeat: true
    onTriggered: root.refresh()
  }

  Connections {
    target: root.indicatorHost
    ignoreUnknownSignals: true
    function onRefreshRequested() { root.refresh() }
  }
}
