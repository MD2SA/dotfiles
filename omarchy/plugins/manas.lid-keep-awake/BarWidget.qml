import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

// Coffee-cup bar toggle for the `lid-keep-awake` user service.
//
// The service holds a `handle-lid-switch` block inhibitor so closing the lid
// does not suspend the machine, which keeps herdr and opencode working. This
// widget reflects the service state and enables/starts or disables/stops it.
BarWidget {
  id: root
  moduleName: "manas.lid-keep-awake"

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
  // Material Design Icons "sleep-off" (U+F04B3) — crossed-out Zzz, i.e. no sleep.
  readonly property string glyph: "󰒳"

  property bool serviceActive: false
  property bool togglePending: false
  property bool toggleFailed: false

  function refresh() {
    if (!statusProbe.running) statusProbe.running = true
  }

  function toggle() {
    if (serviceToggle.running) return
    var enabling = !root.serviceActive
    root.toggleFailed = false
    root.togglePending = true
    root.serviceActive = enabling
    serviceToggle.command = enabling
      ? ["systemctl", "--user", "enable", "--now", root.serviceName]
      : ["systemctl", "--user", "disable", "--now", root.serviceName]
    serviceToggle.running = true
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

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
    running: true
    repeat: true
    onTriggered: root.refresh()
  }

  Component.onCompleted: root.refresh()

  ShellIpc {
    target: "manas.lid-keep-awake"
    enabled: root.ipcOwner

    function refresh(): void { root.broadcast("refresh") }
    function toggle(): void { root.toggle() }
    function enable(): void { if (!root.serviceActive) root.toggle() }
    function disable(): void { if (root.serviceActive) root.toggle() }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.glyph
    active: root.serviceActive
    interactive: !root.togglePending
    useActiveColor: true
    dimmed: !root.serviceActive
    tooltipText: root.toggleFailed
      ? "Não foi possível alterar a suspensão ao fechar a tampa"
      : root.serviceActive
        ? "Não suspender ao fechar a tampa: ativado"
        : "Não suspender ao fechar a tampa: desativado"
    onPressed: function(b) {
      if (b === Qt.RightButton) root.refresh()
      else root.toggle()
    }
  }
}
