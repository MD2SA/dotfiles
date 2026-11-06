import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Commons as Commons
import qs.Ui

BarIndicator {
  id: root

  property bool remoteActive: false
  property var peers: []
  property bool refreshPending: false
  property bool stateReporter: false

  active: remoteActive
  activeText: "󰢹"
  activeTooltipText: peers.length > 0 ? Commons.I18n.t("bar.remoteSessionFrom").arg(peers.join(", ")) : Commons.I18n.t("bar.remoteSession")
  useActiveColor: true
  activeColor: Commons.Color.urgent
  revealWhenInactive: false

  function refresh() {
    if (!root.stateReporter) return
    if (statusProbe.running) {
      refreshPending = true
      return
    }
    refreshPending = false
    statusProbe.running = true
  }

  function applyProbe(text) {
    var lines = String(text || "").split("\n")
    var nextPeers = []
    var active = false
    for (var i = 0; i < lines.length; i++) {
      var parts = lines[i].trim().split(/\s+/)
      if (parts[0] === "") continue
      active = true
      var peer = parts[1] || ""
      if (peer !== "" && nextPeers.indexOf(peer) === -1) nextPeers.push(peer)
    }
    root.peers = nextPeers
    root.remoteActive = active
  }

  onBarChanged: refresh()
  onStateReporterChanged: if (stateReporter) refresh()
  Component.onCompleted: refresh()

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (event && String(event.name) === "screencast") eventDebounce.restart()
    }
  }

  Timer {
    id: eventDebounce
    interval: 150
    repeat: false
    onTriggered: root.refresh()
  }

  Timer {
    interval: 2000
    repeat: true
    running: root.stateReporter && root.remoteActive
    onTriggered: root.refresh()
  }

  Process {
    id: statusProbe
    command: ["bash", (Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy") + "/shell/plugins/services/remote-session/probe.sh"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyProbe(text)
    }
    onExited: function() {
      if (root.refreshPending) Qt.callLater(root.refresh)
    }
  }

  Connections {
    target: root.indicatorHost
    ignoreUnknownSignals: true
    function onRefreshRequested() { root.refresh() }
  }
}
