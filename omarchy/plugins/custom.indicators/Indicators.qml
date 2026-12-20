import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "omarchy.indicators"

  readonly property var defaultIndicatorEntries: [ "ScreenRecording", "RemoteSession", "NightLight", "Dnd", "StayAwake", "LidKeepAwake" ]
  readonly property var indicatorEntries: indicatorEntriesFromSettings(settings)
  property var activeIndicatorIds: []
  property var indicatorActiveStates: ({})
  property string ipcTarget: "omarchy.indicators"
  property var service: null
  property bool stateReporter: false
  readonly property string indicatorSlice: {
    var value = String(setting("slice", "all"))
    return value === "active" || value === "inactive" ? value : "all"
  }
  readonly property bool showActiveSlice: indicatorSlice !== "inactive"
  readonly property bool showInactiveSlice: indicatorSlice !== "active"
  readonly property bool alwaysShowIndicators: setting("alwaysShow", false) === true
  readonly property bool revealInactiveIndicators: indicatorSlice === "inactive"
    || (showInactiveSlice && alwaysShowIndicators)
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
  // The active block sits against the widget's fixed edge, and everything that
  // grows the widget (revealed inactive icons, newly active ones) goes on its
  // far side, so the icons already showing keep their click targets. A
  // centered widget grows both ways and keeps the end-fixed arrangement.
  readonly property bool fixedAtStart: fixedEdge === "start"

  signal refreshRequested()

  ListModel { id: activeIndicatorModel }

  // The inactive indicators in the order they show. Facing the other way, the
  // widget mirrors them along with its blocks, so they read outward from the
  // active block as they do from the other side. Turned around by moves, so no
  // indicator is built again.
  ListModel { id: inactiveIndicatorModel }
  property string inactiveIndicatorJson: ""
  property bool inactiveIndicatorsMirrored: false

  function entryId(entry) {
    if (typeof entry === "string") return entry
    if (Util.isPlainObject(entry)) {
      var id = entry["id"]
      if (id !== undefined && id !== null && String(id) !== "") return String(id)
    }
    return ""
  }

  function entrySettings(entry) {
    if (!Util.isPlainObject(entry)) return {}
    var copy = {}
    for (var key in entry) {
      if (key === "id") continue
      copy[key] = entry[key]
    }
    return copy
  }

  function indicatorEntriesFromSettings(settings) {
    var source = defaultIndicatorEntries
    if (settings.items && typeof settings.items.length === "number" && settings.items.length > 0) source = settings.items
    else if (settings.indicators && typeof settings.indicators.length === "number" && settings.indicators.length > 0) source = settings.indicators

    var result = []
    for (var i = 0; i < source.length; i++) {
      var item = source[i]
      if (typeof item !== "string" && item !== null && typeof item === "object") {
        try {
          item = JSON.parse(JSON.stringify(item))
        } catch (error) {
        }
      }
      var id = entryId(item)
      if (id !== "") result.push(item)
    }
    return result
  }

  function hasIndicatorId(id) {
    for (var i = 0; i < indicatorEntries.length; i++) {
      if (entryId(indicatorEntries[i]) === id) return true
    }
    return false
  }

  function entryForId(id) {
    for (var i = 0; i < indicatorEntries.length; i++) {
      var entry = indicatorEntries[i]
      if (entryId(entry) === id) return entry
    }

    return { id: id }
  }

  function activeModelIndex(id) {
    for (var i = 0; i < activeIndicatorModel.count; i++) {
      if (activeIndicatorModel.get(i).activeId === id) return i
    }
    return -1
  }

  function copyActiveStates() {
    var states = {}
    for (var id in indicatorActiveStates) {
      if (indicatorActiveStates[id] === true) states[id] = true
    }
    return states
  }

  function orderedActiveIds(states, preferredOrder) {
    var ids = []

    for (var i = 0; i < preferredOrder.length; i++) {
      var id = preferredOrder[i]
      if (ids.indexOf(id) === -1 && hasIndicatorId(id) && states[id] === true) ids.push(id)
    }

    for (var j = 0; j < indicatorEntries.length; j++) {
      var entryIdValue = entryId(indicatorEntries[j])
      if (ids.indexOf(entryIdValue) === -1 && states[entryIdValue] === true) ids.push(entryIdValue)
    }

    return ids
  }

  function syncActiveIndicatorModel() {
    for (var i = activeIndicatorModel.count - 1; i >= 0; i--) {
      if (activeIndicatorIds.indexOf(activeIndicatorModel.get(i).activeId) === -1)
        activeIndicatorModel.remove(i)
    }

    for (var j = 0; j < activeIndicatorIds.length; j++) {
      var id = activeIndicatorIds[j]
      var index = activeModelIndex(id)
      if (index === -1) activeIndicatorModel.insert(j, { activeId: id })
      else if (index !== j) activeIndicatorModel.move(index, j, 1)
    }
  }

  function setIndicatorActive(entry, active) {
    var id = entryId(entry)
    if (id === "") return

    if (root.service && typeof root.service.setIndicatorActive === "function") {
      root.service.setIndicatorActive(id, active)
      syncStateSnapshot()
      return
    }

    // Probes run on every refresh, so most calls repeat what we already know.
    // Only a real transition needs to move the icon and wake the other side.
    var wasActive = indicatorActiveStates[id] === true
    if (wasActive === (active === true)) {
      syncActiveIndicatorOrder()
      return
    }

    var states = copyActiveStates()
    if (active) states[id] = true
    else delete states[id]

    indicatorActiveStates = states

    var ids = orderedActiveIds(states, activeIndicatorIds)
    // Newcomers go on the side of the active block away from the fixed edge.
    // The other side would shove everything already showing sideways.
    if (active && ids.indexOf(id) === -1 && hasIndicatorId(id)) {
      if (fixedAtStart) ids.push(id)
      else ids.unshift(id)
    }
    activeIndicatorIds = ids
    syncActiveIndicatorModel()

  }

  function syncActiveIndicatorOrder() {
    activeIndicatorIds = orderedActiveIds(indicatorActiveStates, activeIndicatorIds)
    syncActiveIndicatorModel()
  }

  function syncStateSnapshot() {
    if (root.service && root.service.activeStates) {
      var states = {}
      for (var id in root.service.activeStates)
        states[id] = root.service.activeStates[id] === true
      indicatorActiveStates = states
    }
    syncActiveIndicatorOrder()
  }

  function hasSharedState(id) {
    return root.service && typeof root.service.hasState === "function"
      ? root.service.hasState(id)
      : Object.prototype.hasOwnProperty.call(indicatorActiveStates, id)
  }

  function sharedState(id) {
    return root.service && typeof root.service.isActive === "function"
      ? root.service.isActive(id)
      : indicatorActiveStates[id] === true
  }

  function syncInactiveIndicatorModel() {
    var json = JSON.stringify(indicatorEntries)
    if (json !== inactiveIndicatorJson) {
      inactiveIndicatorJson = json
      inactiveIndicatorModel.clear()
      inactiveIndicatorsMirrored = false
      for (var i = 0; i < indicatorEntries.length; i++)
        inactiveIndicatorModel.append({ entryJson: JSON.stringify(indicatorEntries[i]) })
    }
    if (inactiveIndicatorsMirrored === fixedAtStart) return
    for (var j = 1; j < inactiveIndicatorModel.count; j++) inactiveIndicatorModel.move(j, 0, 1)
    inactiveIndicatorsMirrored = fixedAtStart
  }

  function refresh() { root.refreshRequested() }

  function refreshAll() {
    if (root.service && typeof root.service.refreshAll === "function")
      root.service.refreshAll()
    else
      root.broadcast("refresh")
  }

  onIndicatorEntriesChanged: {
    syncActiveIndicatorOrder()
    syncInactiveIndicatorModel()
  }
  onFixedAtStartChanged: syncInactiveIndicatorModel()

  // Only the tree for the current orientation exists (see orientationLoader
  // below); its wrapper keeps the stock sizing expressions, so the root's
  // implicit size still follows the blocks synchronously rather than waiting
  // on a positioner's polish.
  implicitWidth: orientationLoader.item ? orientationLoader.item.implicitWidth : 0
  implicitHeight: orientationLoader.item ? orientationLoader.item.implicitHeight : 0

  ShellIpc {
    target: root.ipcTarget
    enabled: root.ipcTarget !== "" && root.stateReporter

    function refresh(): void {
      root.refreshAll()
    }
  }

  Connections {
    target: root.service
    ignoreUnknownSignals: true
    function onActiveStatesChanged() { root.syncStateSnapshot() }
    function onRefreshRequested() {
      if (root.stateReporter) root.refresh()
    }
  }

  Component.onCompleted: {
    syncInactiveIndicatorModel()
    root.refreshRequested()
  }

  // Instantiating both orientation trees and toggling `visible` doubled every
  // indicator per bar (and every process an indicator spawns, once per
  // monitor). Load only the tree that matches the bar orientation instead.
  Loader {
    id: orientationLoader
    sourceComponent: root.vertical ? verticalIndicatorsTree : horizontalIndicatorsTree
  }

  // The two blocks are placed by hand rather than by a Row or Column: a
  // Column cannot reverse its order, and the inactive area has to go on
  // whichever side is away from the fixed edge.
  Component {
    id: horizontalIndicatorsTree

    Item {
      implicitWidth: (root.showActiveSlice ? activeHorizontalBlock.implicitWidth : 0) + inactiveHorizontalArea.implicitWidth
      implicitHeight: Math.max(root.showActiveSlice ? activeHorizontalBlock.implicitHeight : 0, inactiveHorizontalArea.implicitHeight)
      width: implicitWidth
      height: implicitHeight

      Item {
        id: inactiveHorizontalArea

        x: root.showActiveSlice ? (root.fixedAtStart ? activeHorizontalBlock.width : 0) : 0
        implicitWidth: root.revealInactiveIndicators ? inactiveHorizontalBlock.implicitWidth : 0
        implicitHeight: Math.max(inactiveHorizontalBlock.implicitHeight, root.barSize)
        width: implicitWidth
        height: implicitHeight
        clip: true

        IndicatorBlock {
          id: inactiveHorizontalBlock
          anchors.verticalCenter: parent.verticalCenter
          indicatorsModule: root
          indicatorModel: inactiveIndicatorModel
          indicatorBlock: "inactive"
          horizontal: true
          reportActiveState: root.stateReporter
        }
      }

      ActiveIndicatorBlock {
        id: activeHorizontalBlock
        visible: root.showActiveSlice
        x: root.showActiveSlice ? (root.fixedAtStart ? 0 : inactiveHorizontalArea.width) : 0
        indicatorsModule: root
        indicatorModel: activeIndicatorModel
        horizontal: true
        reportActiveState: false
      }
    }
  }

  Component {
    id: verticalIndicatorsTree

    Item {
      implicitWidth: Math.max(root.showActiveSlice ? activeVerticalBlock.implicitWidth : 0, inactiveVerticalArea.implicitWidth)
      implicitHeight: (root.showActiveSlice ? activeVerticalBlock.implicitHeight : 0) + inactiveVerticalArea.implicitHeight
      width: implicitWidth
      height: implicitHeight

      Item {
        id: inactiveVerticalArea

        y: root.showActiveSlice ? (root.fixedAtStart ? activeVerticalBlock.height : 0) : 0
        implicitWidth: Math.max(inactiveVerticalBlock.implicitWidth, root.barSize)
        implicitHeight: root.revealInactiveIndicators ? inactiveVerticalBlock.implicitHeight : 0
        width: implicitWidth
        height: implicitHeight
        clip: true

        IndicatorBlock {
          id: inactiveVerticalBlock
          anchors.horizontalCenter: parent.horizontalCenter
          indicatorsModule: root
          indicatorModel: inactiveIndicatorModel
          indicatorBlock: "inactive"
          horizontal: false
          reportActiveState: root.stateReporter
        }
      }

      ActiveIndicatorBlock {
        id: activeVerticalBlock
        visible: root.showActiveSlice
        y: root.showActiveSlice ? (root.fixedAtStart ? 0 : inactiveVerticalArea.height) : 0
        indicatorsModule: root
        indicatorModel: activeIndicatorModel
        horizontal: false
        reportActiveState: false
      }
    }
  }

  component ActiveIndicatorBlock: Item {
    id: activeIndicatorBlockRoot

    property var indicatorModel: null
    property var indicatorsModule: null
    property bool horizontal: true
    property bool reportActiveState: false

    implicitWidth: blockLoader.item ? blockLoader.item.implicitWidth : 0
    implicitHeight: blockLoader.item ? blockLoader.item.implicitHeight : 0
    width: implicitWidth
    height: implicitHeight

    Loader {
      id: blockLoader

      anchors.centerIn: parent
      sourceComponent: activeIndicatorBlockRoot.horizontal ? horizontalActiveIndicatorBlock : verticalActiveIndicatorBlock
    }

    Component {
      id: horizontalActiveIndicatorBlock

      Row {
        spacing: 0

        Repeater {
          model: activeIndicatorBlockRoot.indicatorModel

          IndicatorLoader {
            required property string activeId
            indicatorsModule: activeIndicatorBlockRoot.indicatorsModule
            entry: activeIndicatorBlockRoot.indicatorsModule.entryForId(activeId)
            indicatorBlock: "active"
            reportActiveState: activeIndicatorBlockRoot.reportActiveState
          }
        }
      }
    }

    Component {
      id: verticalActiveIndicatorBlock

      Column {
        spacing: 0

        Repeater {
          model: activeIndicatorBlockRoot.indicatorModel

          IndicatorLoader {
            required property string activeId
            indicatorsModule: activeIndicatorBlockRoot.indicatorsModule
            entry: activeIndicatorBlockRoot.indicatorsModule.entryForId(activeId)
            indicatorBlock: "active"
            reportActiveState: activeIndicatorBlockRoot.reportActiveState
          }
        }
      }
    }
  }

  component IndicatorBlock: Item {
    id: indicatorBlockRoot

    property var indicatorModel: null
    property var indicatorsModule: null
    property string indicatorBlock: "active"
    property bool horizontal: true
    property bool reportActiveState: false

    implicitWidth: blockLoader.item ? blockLoader.item.implicitWidth : 0
    implicitHeight: blockLoader.item ? blockLoader.item.implicitHeight : 0
    width: implicitWidth
    height: implicitHeight

    Loader {
      id: blockLoader

      anchors.centerIn: parent
      sourceComponent: indicatorBlockRoot.horizontal ? horizontalIndicatorBlock : verticalIndicatorBlock
    }

    Component {
      id: horizontalIndicatorBlock

      Row {
        spacing: 0

        Repeater {
          model: indicatorBlockRoot.indicatorModel

          IndicatorLoader {
            required property string entryJson
            indicatorsModule: indicatorBlockRoot.indicatorsModule
            entry: JSON.parse(entryJson)
            indicatorBlock: indicatorBlockRoot.indicatorBlock
            reportActiveState: indicatorBlockRoot.reportActiveState
          }
        }
      }
    }

    Component {
      id: verticalIndicatorBlock

      Column {
        spacing: 0

        Repeater {
          model: indicatorBlockRoot.indicatorModel

          IndicatorLoader {
            required property string entryJson
            indicatorsModule: indicatorBlockRoot.indicatorsModule
            entry: JSON.parse(entryJson)
            indicatorBlock: indicatorBlockRoot.indicatorBlock
            reportActiveState: indicatorBlockRoot.reportActiveState
          }
        }
      }
    }
  }

  component IndicatorLoader: Item {
    id: indicatorSlot

    required property var entry
    property var indicatorsModule: null
    required property string indicatorBlock
    property bool reportActiveState: false
    property bool activeStateObserved: false
    readonly property string indicatorId: root.entryId(entry)
    readonly property var indicatorSettings: root.entrySettings(entry)
    readonly property var barRef: root.bar

    implicitWidth: indicatorSource.item && indicatorSource.item.visible ? indicatorSource.item.implicitWidth : 0
    implicitHeight: indicatorSource.item && indicatorSource.item.visible ? indicatorSource.item.implicitHeight : 0
    width: implicitWidth
    height: implicitHeight
    onEntryChanged: {
      activeStateObserved = false
      injectProps()
      syncActiveState()
    }
    onIndicatorBlockChanged: injectProps()
    onIndicatorSettingsChanged: injectProps()
    onIndicatorsModuleChanged: {
      injectProps()
      syncActiveState()
    }
    // The reporter is claimed asynchronously, after these slots are loaded, so
    // reportActiveState can flip to true later. The child only starts polling
    // and reporting once injectProps hands it the new stateReporter value;
    // syncing alone would leave it silent and the active icons empty.
    onReportActiveStateChanged: {
      injectProps()
      syncActiveState()
    }
    onBarRefChanged: injectProps()

    Loader {
      id: indicatorSource

      anchors.fill: parent
      source: indicatorSlot.indicatorId ? Qt.resolvedUrl("indicators/" + indicatorSlot.indicatorId + ".qml") : ""
      onLoaded: {
        indicatorSlot.injectProps()
        indicatorSlot.syncActiveState()
      }
      onStatusChanged: if (status === Loader.Error) console.warn("Indicator loader error", indicatorSlot.indicatorId, source)
    }

    Connections {
      target: indicatorSource.item
      ignoreUnknownSignals: true
      function onActiveChanged() { indicatorSlot.syncActiveState() }
    }

    Connections {
      target: indicatorSlot.indicatorsModule ? indicatorSlot.indicatorsModule.service : null
      ignoreUnknownSignals: true
      function onActiveStatesChanged() { indicatorSlot.injectProps() }
    }

    function injectProps() {
      var target = indicatorSource.item
      if (!target) return
      if ("bar" in target) target.bar = root.bar
      if ("moduleName" in target) target.moduleName = indicatorId
      if ("settings" in target) target.settings = indicatorSettings
      if ("indicatorBlock" in target) target.indicatorBlock = indicatorBlock
      if ("indicatorHost" in target) target.indicatorHost = root
      if ("activeOverride" in target) target.activeOverride = indicatorBlock === "active" ? true : null
      if ("stateReporter" in target) target.stateReporter = reportActiveState
      if ("activeOverride" in target && indicatorBlock !== "active" && root.hasSharedState(indicatorId))
        target.activeOverride = root.sharedState(indicatorId)
    }

    function syncActiveState() {
      if (!reportActiveState || !indicatorsModule || !indicatorsModule.setIndicatorActive) return

      var active = !!indicatorSource.item && indicatorSource.item.active === true
      if (indicatorBlock === "active") {
        if (active) activeStateObserved = true
        else if (!activeStateObserved) return
      }

      indicatorsModule.setIndicatorActive(entry, active)
    }
  }
}
