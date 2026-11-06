import QtQuick

// Shared indicator state and refresh bus for the center and popup tray.
QtObject {
  id: root

  property var activeStates: ({})

  signal refreshRequested()

  function hasState(id) {
    return Object.prototype.hasOwnProperty.call(activeStates, String(id || ""))
  }

  function isActive(id) {
    return activeStates[String(id || "")] === true
  }

  function setIndicatorActive(id, active) {
    var key = String(id || "")
    if (key === "") return
    var next = {}
    for (var existing in activeStates) next[existing] = activeStates[existing] === true
    var value = active === true
    if (hasState(key) && next[key] === value) return
    next[key] = value
    activeStates = next
  }

  function refreshAll() {
    refreshRequested()
  }
}
