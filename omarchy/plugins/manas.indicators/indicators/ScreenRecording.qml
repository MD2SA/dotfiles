import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Ui

BarIndicator {
  id: root

  property bool recording: false
  property bool stateReporter: false

  active: recording
  activeText: "󰻂"
  inactiveText: "󰻂"
  activeTooltipText: I18n.t("bar.stopRecording")
  inactiveTooltipText: I18n.t("bar.screenRecording")

  function refresh() {
    if (!root.stateReporter || !root.bar || statusProc.running) return
    statusProc.command = ["omarchy-capture-screenrecording", "--status"]
    statusProc.running = true
  }

  onBarChanged: refresh()
  onStateReporterChanged: if (stateReporter) refresh()
  Component.onCompleted: refresh()

  Timer {
    interval: 1200
    running: root.stateReporter
    repeat: true
    onTriggered: root.refresh()
  }

  Connections {
    target: root.indicatorHost
    ignoreUnknownSignals: true
    function onRefreshRequested() { root.refresh() }
  }

  Process {
    id: statusProc
    onExited: function(exitCode) {
      root.recording = exitCode === 0
    }
  }

  onPressed: function() {
    if (root.bar) {
      var wasRecording = root.effectiveActive
      if (wasRecording) {
        root.recording = false
        if (root.indicatorHost && root.indicatorHost.setIndicatorActive)
          root.indicatorHost.setIndicatorActive({ id: "ScreenRecording" }, false)
        root.bar.run("omarchy-capture-screenrecording --stop-recording")
      } else {
        root.bar.run("omarchy-menu toggle trigger.capture.screenrecord")
      }
    }
  }
}
