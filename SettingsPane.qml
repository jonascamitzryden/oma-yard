import QtQuick
import QtQuick.Controls
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Item {
  id: root
  required property var host
  width: parent ? parent.width : 0
  height: parent ? parent.height : 0

  property var preferences: ({
    projectRoots: [],
    defaultProjectRoot: "",
    terminal: "system",
    showCreateTerminal: true,
    updates: { automatic: false, yard: true, runtimes: true, mailpit: true, laravelCli: true },
    ai: { enabled: false, provider: "" },
    share: { enabled: false }
  })
  property var terminalOptions: []
  property string defaultTerminal: "unknown"
  property var frontStatus: null
  property bool preferencesBusy: false
  property bool frontBusy: false
  property bool updatesBusy: false
  property string settingsError: ""
  property string frontNotice: ""
  property string updatesError: ""
  property string addPath: ""
  property var updateResult: null
  property var shareNames: []
  property var shares: []
  property string shareProject: ""
  property int shareMinutes: 15
  property bool shareReview: false
  property string shareRevokeId: ""
  property string shareNotice: ""
  property bool shareBusy: false
  property bool shareKeepNotice: false
  property string shareAction: ""
  property var footprint: null
  property string footprintNotice: ""
  property bool footprintBusy: false
  property bool footprintKeepNotice: false
  property string footprintAction: ""
  property bool removeReview: false
  property bool removeData: false
  property bool removeBusy: false

  readonly property var phrases: host && host.phrases ? host.phrases : null

  function sectionShown(key) {
    var q = host && host.query ? String(host.query).trim().toLowerCase() : ""
    if (q === "") return true
    if (!phrases) return false
    var title = phrases.t(key)
    if (!title || title === key) return false
    return title.toLowerCase().indexOf(q) >= 0
  }

  function anySectionShown() {
    return sectionShown("settings.updatesTitle")
        || sectionShown("settings.terminalTitle")
        || sectionShown("settings.projectsTitle")
        || sectionShown("settings.frontTitle")
        || sectionShown("settings.optionalTitle")
        || sectionShown("settings.shareTitle")
        || sectionShown("settings.removeTitle")
  }
  readonly property bool frontInstalled: frontStatus
      && (frontStatus.nginxConfig || frontStatus.nginx || frontStatus.dnsmasq || frontStatus.route || frontStatus.helper)
  readonly property bool frontReady: frontStatus
      && frontStatus.nginx && frontStatus.dnsmasq && frontStatus.route

  function yard() {
    return host ? host.yardProgram() : ""
  }

  function refresh() {
    if (host && host.previewMode) {
      applyPreview()
      return
    }
    if (!preferencesBusy) {
      preferencesBusy = true
      settingsProc.command = [yard(), "settings", "get"]
      settingsProc.running = true
    }
    if (!frontBusy) {
      frontBusy = true
      frontStatusProc.command = [yard(), "front", "status"]
      frontStatusProc.running = true
    }
    refreshTerminals()
    refreshShareList(false)
    loadFootprint()
  }

  function refreshTerminals() {
    if (!host || terminalOptionsProc.running) return
    terminalOptionsProc.command = [yard(), "terminal-options"]
    terminalOptionsProc.running = true
  }

  function applyTerminalOptions(raw) {
    var data
    try { data = JSON.parse(String(raw || "")) } catch (e) { data = null }
    terminalOptions = data && data.ok === true && Array.isArray(data.options) ? data.options : []
    defaultTerminal = data && data.ok === true && data.defaultTerminal
      ? String(data.defaultTerminal) : "unknown"
    if (data && data.ok === true && data.selected) {
      var next = {}
      for (var key in preferences) next[key] = preferences[key]
      next.terminal = String(data.selected)
      preferences = next
    }
  }

  function terminalLabel(id) {
    var key = "settings.terminal." + String(id || "")
    var label = phrases ? phrases.t(key) : ""
    return label && label !== key ? label : String(id || "")
  }

  function selectedTerminalAvailable() {
    for (var i = 0; i < terminalOptions.length; i++) {
      if (terminalOptions[i].id === preferences.terminal)
        return terminalOptions[i].available === true
    }
    return false
  }

  function refreshUpdates() {
    if (!host || updatesBusy) return
    if (host.updateCheckResult) {
      updateResult = host.updateCheckResult
      return
    }
    updatesBusy = true
    updatesProc.command = [yard(), "updates", "status"]
    updatesProc.running = true
  }

  function checkUpdatesNow() {
    if (!host || updatesBusy || host.busy) return
    updatesBusy = true
    updatesError = ""
    updatesProc.command = [yard(), "updates", "check", "--force"]
    updatesProc.running = true
  }

  function applyUpdates(raw) {
    updatesBusy = false
    var data
    try { data = JSON.parse(String(raw || "")) } catch (e) { data = null }
    if (!data || data.ok !== true || !data.result) {
      updatesError = phrases ? phrases.t("settings.updateCheckFailed") : ""
      return
    }
    updateResult = data.result
    updatesError = ""
  }

  function setUpdatePreference(key, value) {
    if (!host || preferencesBusy || host.busy) return
    runSettings(["settings", "updates-set", key, value ? "true" : "false"])
  }

  function updateStatusLabel(status) {
    var key = "settings.updateStatus." + String(status || "unknown")
    var text = phrases ? phrases.t(key) : ""
    return text && text !== key ? text : String(status || "")
  }

  function runSettings(args) {
    if (!host || preferencesBusy || host.busy) return
    preferencesBusy = true
    host.updateCheckResult = null
    settingsError = ""
    settingsProc.command = [yard()].concat(args)
    settingsProc.running = true
  }

  function applySettings(raw) {
    preferencesBusy = false
    var data
    try { data = JSON.parse(String(raw || "")) } catch (e) { data = null }
    if (!data || data.ok !== true || !data.settings || !Array.isArray(data.settings.projectRoots)) {
      settingsError = host ? host.plain(data && data.error || "") : ""
      if (settingsError === "") settingsError = phrases ? phrases.t("settings.readFailed") : ""
      return
    }
    preferences = {
      projectRoots: data.settings.projectRoots,
      defaultProjectRoot: String(data.settings.defaultProjectRoot || ""),
      terminal: String(data.settings.terminal || "system"),
      showCreateTerminal: data.settings.showCreateTerminal !== false,
      updates: data.settings.updates || { automatic: false, yard: true, runtimes: true, mailpit: true },
      ai: data.settings.ai || { enabled: false, provider: "" },
      share: data.settings.share || { enabled: false }
    }
    refreshTerminals()
    refreshUpdates()
  }

  function applyFrontStatus(raw) {
    frontBusy = false
    var data
    try { data = JSON.parse(String(raw || "")) } catch (e) { data = null }
    if (!data || data.ok !== true) {
      frontStatus = null
      frontNotice = phrases ? phrases.t("settings.frontStatusFailed") : ""
      return
    }
    frontStatus = {
      nginxConfig: data.nginxConfig === true,
      nginx: data.nginx === true,
      dnsmasq: data.dnsmasq === true,
      route: data.route === true,
      helper: data.helper === true
    }
  }

  function frontLabel() {
    if (!phrases) return ""
    if (!frontStatus) return phrases.t("settings.checking")
    if (frontReady) return phrases.t("settings.frontReady")
    if (frontInstalled) return phrases.t("settings.frontPartial")
    return phrases.t("settings.frontOff")
  }

  function setDefault(path) {
    runSettings(["settings", "root-default", path])
  }

  function removeRoot(path) {
    runSettings(["settings", "root-remove", path])
  }

  function addRoot() {
    if (!host || preferencesBusy || frontBusy || host.busy) return
    var path = host.cleanPath(addPath)
    if (path === "") {
      settingsError = phrases ? phrases.t("settings.invalidFolder") : ""
      return
    }
    runSettings(["settings", "root-add", path])
    if (preferencesBusy) addPath = ""
  }

  function browseRoot() {
    if (!host || preferencesBusy || frontBusy || host.busy) return
    pickProc.command = [yard(), "pick", phrases ? phrases.t("settings.pickFolder") : "Choose a folder"]
    pickProc.running = true
  }

  function applyPickedFolder(raw) {
    var data
    try { data = JSON.parse(String(raw || "")) } catch (e) { return }
    if (!data || data.ok !== true || data.cancelled === true) return
    var path = host ? host.cleanPath(data.path) : ""
    if (path === "") {
      settingsError = phrases ? phrases.t("settings.invalidFolder") : ""
      return
    }
    addPath = path
    addRoot()
  }

  function frontAction(action) {
    if (!host || frontBusy || preferencesBusy || host.busy) return
    frontBusy = true
    frontNotice = ""
    frontActionProc.command = [yard(), "front-terminal", action]
    frontActionProc.running = true
  }

  function applyFrontAction(raw) {
    frontBusy = false
    var data
    try { data = JSON.parse(String(raw || "")) } catch (e) { data = null }
    if (!data || data.ok !== true) {
      frontNotice = phrases ? phrases.t("settings.frontActionFailed") : ""
      return
    }
    frontNotice = phrases ? phrases.t("settings.frontTerminalOpened") : ""
  }

  function yardUpdateText() {
    if (!phrases) return ""
    if (!preferences.updates || preferences.updates.yard !== true)
      return phrases.t("settings.updateDisabled")
    if (!updateResult || !updateResult.yard) return phrases.t("settings.updateNotChecked")
    var result = updateResult.yard
    if (result.status === "unchecked") return phrases.t("settings.updateNotChecked")
    if (result.status === "available")
      return phrases.t("settings.yardUpdateAvailable").arg(result.current).arg(result.latest)
    if (result.status === "up-to-date")
      return phrases.t("settings.yardUpToDate").arg(result.current)
    if (result.status === "disabled") return phrases.t("settings.updateDisabled")
    return phrases.t("settings.updateUnavailable")
  }

  function mailpitUpdateText() {
    if (!phrases) return ""
    if (!preferences.updates || preferences.updates.mailpit !== true)
      return phrases.t("settings.updateDisabled")
    if (!updateResult || !updateResult.mailpit) return phrases.t("settings.updateNotChecked")
    var result = updateResult.mailpit
    if (result.status === "unchecked") return phrases.t("settings.updateNotChecked")
    if (result.status === "available")
      return phrases.t("settings.serviceUpdateAvailable").arg(result.current).arg(result.latest)
    if (result.status === "up-to-date")
      return phrases.t("settings.serviceUpToDate").arg(result.current)
    if (result.status === "not-installed") return phrases.t("settings.serviceNotInstalled")
    if (result.status === "disabled") return phrases.t("settings.updateDisabled")
    return phrases.t("settings.updateUnavailable")
  }

  function laravelCliUpdateText() {
    if (!phrases) return ""
    if (!preferences.updates || preferences.updates.laravelCli !== true)
      return phrases.t("settings.updateDisabled")
    if (!updateResult || !updateResult.laravelCli) return phrases.t("settings.updateNotChecked")
    var result = updateResult.laravelCli
    if (result.status === "unchecked") return phrases.t("settings.updateNotChecked")
    if (result.status === "available")
      return phrases.t("settings.cliUpdateAvailable").arg(result.current).arg(result.latest)
    if (result.status === "up-to-date")
      return phrases.t("settings.cliUpToDate").arg(result.current)
    if (result.status === "not-installed") return phrases.t("settings.cliNotInstalled")
    if (result.status === "disabled") return phrases.t("settings.updateDisabled")
    return phrases.t("settings.updateUnavailable")
  }

  function runtimeUpdateText(item) {
    if (!phrases || !item) return ""
    var nameKey = "lang." + item.id
    var name = phrases.t(nameKey)
    if (!name || name === nameKey) name = item.id
    if (item.status === "available")
      return phrases.t("settings.runtimeUpdateAvailable").arg(name).arg(item.current).arg(item.latest)
    if (item.status === "up-to-date")
      return phrases.t("settings.runtimeUpToDate").arg(name).arg(item.current)
    if (item.status === "not-installed")
      return phrases.t("settings.runtimeNotInstalled").arg(name)
    if (item.status === "unavailable")
      return phrases.t("settings.runtimeUnavailable").arg(name)
    return phrases.t("settings.updateDisabled")
  }

  function anyUpdateCategory() {
    var updates = preferences.updates || ({})
    return updates.yard === true || updates.runtimes === true || updates.mailpit === true || updates.laravelCli === true
  }

  function updateTimeText() {
    if (!phrases || !updateResult || !updateResult.checkedAtText) return ""
    return phrases.t("settings.lastChecked").arg(updateResult.checkedAtText)
  }

  function sharingOn() {
    return preferences.share && preferences.share.enabled === true
  }

  function safePath(value) {
    var text = String(value || "")
    if (!/^\/[^<>&\u0000-\u001f\u007f]+$/.test(text) || text.indexOf("..") >= 0) return ""
    return text
  }

  function projectNameOk(value) {
    var text = String(value || "")
    return /^[A-Za-z0-9][A-Za-z0-9._-]{0,80}$/.test(text) && text.indexOf("..") < 0
  }

  function syncShareNames() {
    var out = []
    var rows = host && Array.isArray(host.sites) ? host.sites : []
    for (var i = 0; i < rows.length && out.length < 80; i++) {
      var name = String(rows[i] && rows[i].name || "")
      if (!projectNameOk(name) || out.indexOf(name) >= 0) continue
      out.push(name)
    }
    shareNames = out
    if (!(host && host.previewMode === true) && shareProject !== "" && out.indexOf(shareProject) < 0) {
      shareProject = ""
      shareReview = false
    }
  }

  function shareWhen(epoch) {
    var date = new Date(epoch * 1000)
    try {
      return date.toLocaleString(Qt.locale(Commons.I18n.formatLocale), "yyyy-MM-dd HH:mm")
    } catch (e) {
      return ""
    }
  }

  function shareReviewUntil() {
    return shareWhen(Math.floor(Date.now() / 1000) + shareMinutes * 60)
  }

  function filterShares(rows) {
    var next = []
    if (!Array.isArray(rows)) return next
    for (var i = 0; i < rows.length && next.length < 40; i++) {
      var row = rows[i]
      var id = String(row && row.id || "")
      var site = String(row && row.site || "")
      var scope = String(row && row.scope || "")
      var exp = Number(row && row.expiresAt)
      if (!/^[0-9a-f]{8}$/.test(id) || !projectNameOk(site) || scope !== "name") continue
      if (!isFinite(exp) || exp < 1000000000 || exp > 10000000000) continue
      next.push({ id: id, site: site, expiresAt: exp })
    }
    return next
  }

  function refreshShareList(keepNotice) {
    if (!host || host.previewMode === true || shareBusy || shareProc.running) return
    shareBusy = true
    shareKeepNotice = keepNotice === true
    shareAction = "status"
    shareProc.command = [yard(), "share", "status"]
    shareProc.running = true
  }

  function applyShare(raw) {
    var action = shareAction
    shareBusy = false
    var data
    try { data = JSON.parse(String(raw || "")) } catch (e) { data = null }
    if (!data || data.ok !== true) {
      shareNotice = host ? host.plain(data && data.error || "") : ""
      if (shareNotice === "") shareNotice = phrases ? phrases.t("settings.shareFailed") : ""
      return
    }
    if (data.reachable !== false) {
      shares = []
      shareNotice = phrases ? phrases.t("settings.shareUnexpected") : ""
      return
    }
    if (action === "status") {
      if (!Array.isArray(data.shares)) {
        shareNotice = phrases ? phrases.t("settings.shareUnexpected") : ""
        shares = []
        return
      }
      shares = filterShares(data.shares)
      if (!shareKeepNotice) shareNotice = ""
      shareKeepNotice = false
      return
    }
    if (action === "create") {
      if (data.action !== "share-create" || data.scope !== "name" || !projectNameOk(data.site)) {
        shareNotice = phrases ? phrases.t("settings.shareUnexpected") : ""
        return
      }
      shareReview = false
      shareNotice = phrases ? phrases.t("settings.shareCreated") : ""
      refreshShareList(true)
      return
    }
    if (action === "revoke") {
      if (data.action !== "share-revoke" || !/^[0-9a-f]{8}$/.test(String(data.id || ""))) {
        shareNotice = phrases ? phrases.t("settings.shareUnexpected") : ""
        return
      }
      shareRevokeId = ""
      shareNotice = phrases ? phrases.t("settings.shareRevoked") : ""
      refreshShareList(true)
    }
  }

  function createShare() {
    if (!host || host.previewMode === true || shareBusy || preferencesBusy || host.busy) return
    if (!shareReview || !sharingOn() || !projectNameOk(shareProject)) return
    if (shareMinutes !== 15 && shareMinutes !== 60 && shareMinutes !== 240) return
    shareBusy = true
    shareAction = "create"
    shareNotice = ""
    shareProc.command = [yard(), "share", "create", shareProject, "--scope", "name", "--minutes", String(shareMinutes), "--yes"]
    shareProc.running = true
  }

  function revokeShare() {
    if (!host || host.previewMode === true || shareBusy || preferencesBusy || host.busy) return
    if (!/^[0-9a-f]{8}$/.test(shareRevokeId)) return
    shareBusy = true
    shareAction = "revoke"
    shareNotice = ""
    shareProc.command = [yard(), "share", "revoke", shareRevokeId]
    shareProc.running = true
  }

  function knownYardName(name) {
    return ["error.log", "updates.json", "ai-conversation.json", "ports", "shares.json",
            "dnsmasq.conf", "front-install.sh", "serve", "create", "nginx", "php", "services"].indexOf(name) >= 0
  }

  function loadFootprint() {
    if (!host || host.previewMode === true || footprintBusy || removeBusy || footprintProc.running) return
    footprintBusy = true
    footprintAction = "status"
    footprintProc.command = [yard(), "footprint"]
    footprintProc.running = true
  }

  function applyFootprint(raw) {
    var action = footprintAction
    footprintBusy = false
    removeBusy = false
    var data
    try { data = JSON.parse(String(raw || "")) } catch (e) { data = null }
    if (!data || data.ok !== true) {
      footprintNotice = host ? host.plain(data && data.error || "") : ""
      if (footprintNotice === "") footprintNotice = phrases ? phrases.t("settings.footprintFailed") : ""
      return
    }
    if (action === "remove") {
      if (data.projects !== "kept") {
        footprintNotice = phrases ? phrases.t("settings.removeUnexpected") : ""
        return
      }
      removeReview = false
      removeData = false
      footprintKeepNotice = true
      footprintNotice = data.deleteData === true
            ? (phrases ? phrases.t("settings.removeDoneData") : "")
            : (phrases ? phrases.t("settings.removeDone") : "")
      refresh()
      return
    }
    var files = []
    var rawFiles = Array.isArray(data.files) ? data.files : []
    for (var i = 0; i < rawFiles.length && files.length < 40; i++) {
      var name = String(rawFiles[i] && rawFiles[i].name || "")
      var kind = String(rawFiles[i] && rawFiles[i].kind || "")
      if (!knownYardName(name)) continue
      if (kind !== "file" && kind !== "directory") continue
      files.push({ name: name, kind: kind })
    }
    footprint = {
      config: safePath(data.config),
      configExists: data.configExists === true && safePath(data.config) !== "",
      state: safePath(data.state),
      stateExists: data.stateExists === true && safePath(data.state) !== "",
      files: files,
      serviceData: data.serviceData === true,
      projectsKept: data.projects === "kept"
    }
    if (!footprintKeepNotice) footprintNotice = ""
    footprintKeepNotice = false
  }

  function footprintLines() {
    if (!footprint || !phrases) return []
    var lines = []
    lines.push(footprint.projectsKept ? phrases.t("settings.footprintProjects") : phrases.t("settings.footprintUnexpected"))
    lines.push(footprint.configExists ? phrases.t("settings.footprintConfig").arg(footprint.config) : phrases.t("settings.footprintNoConfig"))
    lines.push(footprint.stateExists ? phrases.t("settings.footprintState").arg(footprint.state) : phrases.t("settings.footprintNoState"))
    if (footprint.files.length === 0) lines.push(phrases.t("settings.footprintNoFiles"))
    for (var i = 0; i < footprint.files.length; i++) {
      var kind = footprint.files[i].kind === "directory" ? phrases.t("settings.kindDirectory") : phrases.t("settings.kindFile")
      lines.push(phrases.t("settings.footprintFile").arg(footprint.files[i].name).arg(kind))
    }
    lines.push(footprint.serviceData ? phrases.t("settings.footprintData") : phrases.t("settings.footprintNoData"))
    lines.push(phrases.t("settings.footprintPlugin"))
    lines.push(phrases.t("settings.footprintFront"))
    return lines
  }

  function removeYard() {
    if (!host || host.previewMode === true || removeBusy || footprintBusy || preferencesBusy || host.busy) return
    if (!removeReview || !footprint || footprint.projectsKept !== true) return
    removeBusy = true
    footprintAction = "remove"
    footprintNotice = ""
    var args = [yard(), "remove-yard", "--yes"]
    if (removeData && footprint.serviceData === true) args.push("--delete-data")
    footprintProc.command = args
    footprintProc.running = true
  }

  function applyPreview() {
    preferences = {
      projectRoots: ["/home/demo/Projects"],
      defaultProjectRoot: "/home/demo/Projects",
      terminal: "system",
      showCreateTerminal: true,
      updates: { automatic: false, yard: true, runtimes: true, mailpit: true, laravelCli: true },
      ai: { enabled: false, provider: "" },
      share: { enabled: true }
    }
    shareMinutes = 15
    shareReview = true
    shareRevokeId = ""
    shareNotice = ""
    shares = [{ id: "abc12345", site: "vite-demo", expiresAt: 1893456000 }]
    shareProject = "vite-demo"
    footprint = {
      config: "/home/demo/.config/omarchy/yard.json",
      configExists: true,
      state: "/home/demo/.local/state/yard",
      stateExists: true,
      files: [{ name: "error.log", kind: "file" }, { name: "shares.json", kind: "file" }],
      serviceData: true,
      projectsKept: true
    }
    footprintNotice = ""
    removeReview = true
    removeData = false
    syncShareNames()
  }

  Component.onCompleted: {
    syncShareNames()
    refresh()
  }

  Connections {
    target: root.host
    function onUpdateCheckResultChanged() {
      if (!root.host || !root.host.updateCheckResult) return
      root.updateResult = root.host.updateCheckResult
      root.updatesBusy = false
      root.updatesError = ""
    }
    function onSitesChanged() {
      root.syncShareNames()
      if (root.host && root.host.previewMode === true && root.shareNames.indexOf("vite-demo") >= 0)
        root.shareProject = "vite-demo"
    }
  }

  Flickable {
    anchors.fill: parent
    contentWidth: width
    contentHeight: column.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    flickableDirection: Flickable.VerticalFlick
    interactive: contentHeight > height
    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

    Column {
      id: column
      width: parent.width
      spacing: Style.space(10)

      PlainText {
        width: parent.width
        wrapMode: Text.WordWrap
        text: root.phrases ? root.phrases.t("settings.intro") : ""
        color: Qt.darker(Commons.Color.popups.text, 1.25)
        font.pixelSize: Style.font.bodySmall
      }

      PlainText {
        visible: root.host && root.host.query && String(root.host.query).trim() !== "" && !root.anySectionShown()
        width: parent.width
        wrapMode: Text.WordWrap
        text: root.phrases ? root.phrases.t("nav.none") : ""
        color: Qt.darker(Commons.Color.popups.text, 1.35)
        font.pixelSize: Style.font.bodySmall
      }

      Rectangle {
        visible: root.sectionShown("settings.terminalTitle")
        width: parent.width
        radius: Style.cornerRadius
        color: Qt.alpha(Commons.Color.popups.text, 0.045)
        implicitHeight: terminalColumn.implicitHeight + Style.space(18)
        height: implicitHeight

        Column {
          id: terminalColumn
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: Style.space(9)
          spacing: Style.space(5)

          PlainText {
            text: root.phrases ? root.phrases.t("settings.terminalTitle") : ""
            font.pixelSize: Style.font.body
            font.bold: true
          }
          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("settings.terminalHelp") : ""
            color: Qt.darker(Commons.Color.popups.text, 1.25)
            font.pixelSize: Style.font.caption
          }
          PlainText {
            visible: root.defaultTerminal !== "unknown"
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases
              ? root.phrases.t("settings.terminalDetected").arg(root.terminalLabel(root.defaultTerminal))
              : ""
            color: Qt.darker(Commons.Color.popups.text, 1.3)
            font.pixelSize: Style.font.caption
          }
          Flow {
            width: parent.width
            spacing: Style.space(5)
            Repeater {
              model: root.terminalOptions
              delegate: Button {
                required property var modelData
                visible: modelData.available === true
                text: root.terminalLabel(modelData.id)
                bordered: false
                selected: modelData.id === root.preferences.terminal
                fontSize: Style.font.caption
                enabled: !root.preferencesBusy && root.host && !root.host.busy
                onClicked: root.runSettings(["settings", "terminal-set", modelData.id])
              }
            }
          }
          PlainText {
            visible: !root.selectedTerminalAvailable() && !root.preferencesBusy
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("settings.terminalUnavailable").arg(root.terminalLabel(root.preferences.terminal)) : ""
            color: Commons.Color.urgent
            font.pixelSize: Style.font.caption
          }
          Item {
            width: parent.width
            implicitHeight: createTerminalTitle.implicitHeight
            PlainText {
              id: createTerminalTitle
              width: parent.width - createTerminalBox.implicitWidth - Style.space(12)
              wrapMode: Text.WordWrap
              text: root.phrases ? root.phrases.t("settings.showCreateTerminal") : ""
              font.pixelSize: Style.font.bodySmall
            }
            CheckBox {
              id: createTerminalBox
              anchors.right: parent.right
              anchors.top: parent.top
              checked: root.preferences.showCreateTerminal !== false
              enabled: !root.preferencesBusy && root.host && !root.host.busy
              onClicked: root.runSettings(["settings", "create-terminal-set", checked ? "true" : "false"])
            }
          }
          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("settings.showCreateTerminalHelp") : ""
            color: Qt.darker(Commons.Color.popups.text, 1.25)
            font.pixelSize: Style.font.caption
          }
          PlainText {
            visible: terminalOptionsProc.running
            text: root.phrases ? root.phrases.t("settings.terminalChecking") : ""
            font.pixelSize: Style.font.caption
          }
        }
      }

      Rectangle {
        visible: root.sectionShown("settings.updatesTitle")
        width: parent.width
        radius: Style.cornerRadius
        color: Qt.alpha(Commons.Color.popups.text, 0.045)
        implicitHeight: updatesColumn.implicitHeight + Style.space(18)
        height: implicitHeight

        Column {
          id: updatesColumn
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: Style.space(9)
          spacing: Style.space(4)

          PlainText {
            text: root.phrases ? root.phrases.t("settings.updatesTitle") : ""
            font.pixelSize: Style.font.body
            font.bold: true
          }
          Item {
            width: parent.width
            implicitHeight: autoTitle.implicitHeight

            PlainText {
              id: autoTitle
              width: parent.width - autoBox.implicitWidth - Style.space(12)
              wrapMode: Text.WordWrap
              text: root.phrases ? root.phrases.t("settings.autoUpdateChecks") : ""
              font.pixelSize: Style.font.bodySmall
            }
            CheckBox {
              id: autoBox
              anchors.right: parent.right
              anchors.top: parent.top
              checked: root.preferences.updates && root.preferences.updates.automatic === true
              enabled: !root.preferencesBusy && !root.updatesBusy && root.host && !root.host.busy
              onClicked: root.setUpdatePreference("automatic", checked)
            }
          }
          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("settings.updateFrequency") : ""
            color: Qt.darker(Commons.Color.popups.text, 1.3)
            font.pixelSize: Style.font.caption
          }
          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("settings.updateCoverage") : ""
            color: Qt.darker(Commons.Color.popups.text, 1.3)
            font.pixelSize: Style.font.caption
          }
          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("settings.updateSources") : ""
            color: Qt.darker(Commons.Color.popups.text, 1.3)
            font.pixelSize: Style.font.caption
          }

          Item {
            width: parent.width
            implicitHeight: yardTitle.implicitHeight

            PlainText {
              id: yardTitle
              width: parent.width - yardBox.implicitWidth - Style.space(12)
              wrapMode: Text.WordWrap
              text: root.phrases ? root.phrases.t("settings.checkYard") : ""
              font.pixelSize: Style.font.bodySmall
            }
            CheckBox {
              id: yardBox
              anchors.right: parent.right
              anchors.top: parent.top
              checked: root.preferences.updates && root.preferences.updates.yard === true
              enabled: !root.preferencesBusy && !root.updatesBusy && root.host && !root.host.busy
              onClicked: root.setUpdatePreference("yard", checked)
            }
          }
          PlainText {
            width: parent.width
            text: root.yardUpdateText()
            wrapMode: Text.WordWrap
            color: root.updateResult && root.updateResult.yard
                   && root.updateResult.yard.status === "available"
                   ? Commons.Color.accent : Qt.darker(Commons.Color.popups.text, 1.2)
            font.pixelSize: Style.font.caption
          }
          PlainText {
            visible: root.updateResult && root.updateResult.yard
                     && root.preferences.updates && root.preferences.updates.yard === true
                     && root.updateResult.yard.status === "available"
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("settings.yardUpdateCommand") : ""
            font.pixelSize: Style.font.caption
          }

          Item {
            width: parent.width
            implicitHeight: runtimeTitle.implicitHeight

            PlainText {
              id: runtimeTitle
              width: parent.width - runtimeBox.implicitWidth - Style.space(12)
              wrapMode: Text.WordWrap
              text: root.phrases ? root.phrases.t("settings.checkRuntimes") : ""
              font.pixelSize: Style.font.bodySmall
            }
            CheckBox {
              id: runtimeBox
              anchors.right: parent.right
              anchors.top: parent.top
              checked: root.preferences.updates && root.preferences.updates.runtimes === true
              enabled: !root.preferencesBusy && !root.updatesBusy && root.host && !root.host.busy
              onClicked: root.setUpdatePreference("runtimes", checked)
            }
          }
          Repeater {
            model: root.preferences.updates && root.preferences.updates.runtimes === true
                   && root.updateResult && root.updateResult.runtimes ? root.updateResult.runtimes : []
            delegate: Row {
              required property var modelData
              width: updatesColumn.width
              spacing: Style.space(4)
              PlainText {
                width: parent.width - runtimeButton.implicitWidth - parent.spacing
                wrapMode: Text.WordWrap
                text: root.runtimeUpdateText(modelData)
                color: modelData.status === "available" ? Commons.Color.accent
                       : Qt.darker(Commons.Color.popups.text, 1.2)
                font.pixelSize: Style.font.caption
              }
              Button {
                id: runtimeButton
                visible: modelData.status === "available"
                text: root.phrases ? root.phrases.t("settings.openLang") : ""
                bordered: false
                fontSize: Style.font.caption
                enabled: !root.updatesBusy && root.host && !root.host.busy
                onClicked: root.host.openRuntimeTool(modelData.id)
              }
            }
          }

          Item {
            width: parent.width
            implicitHeight: mailTitle.implicitHeight

            PlainText {
              id: mailTitle
              width: parent.width - mailBox.implicitWidth - Style.space(12)
              wrapMode: Text.WordWrap
              text: root.phrases ? root.phrases.t("settings.checkMailpit") : ""
              font.pixelSize: Style.font.bodySmall
            }
            CheckBox {
              id: mailBox
              anchors.right: parent.right
              anchors.top: parent.top
              checked: root.preferences.updates && root.preferences.updates.mailpit === true
              enabled: !root.preferencesBusy && !root.updatesBusy && root.host && !root.host.busy
              onClicked: root.setUpdatePreference("mailpit", checked)
            }
          }
          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.mailpitUpdateText()
            color: root.updateResult && root.updateResult.mailpit
                   && root.updateResult.mailpit.status === "available"
                   ? Commons.Color.accent : Qt.darker(Commons.Color.popups.text, 1.2)
            font.pixelSize: Style.font.caption
          }
          PlainText {
            visible: root.updateResult && root.updateResult.mailpit
                     && root.updateResult.mailpit.status === "available"
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("settings.mailpitUpdateWarning") : ""
            color: Commons.Color.urgent
            font.pixelSize: Style.font.caption
          }

          Item {
            width: parent.width
            implicitHeight: cliTitle.implicitHeight
            PlainText {
              id: cliTitle
              width: parent.width - cliBox.implicitWidth - Style.space(12)
              wrapMode: Text.WordWrap
              text: root.phrases ? root.phrases.t("settings.checkLaravelCli") : ""
              font.pixelSize: Style.font.bodySmall
            }
            CheckBox {
              id: cliBox
              anchors.right: parent.right
              anchors.top: parent.top
              checked: root.preferences.updates && root.preferences.updates.laravelCli === true
              enabled: !root.preferencesBusy && !root.updatesBusy && root.host && !root.host.busy
              onClicked: root.setUpdatePreference("laravel-cli", checked)
            }
          }
          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.laravelCliUpdateText()
            color: root.updateResult && root.updateResult.laravelCli
                   && root.updateResult.laravelCli.status === "available"
                   ? Commons.Color.accent : Qt.darker(Commons.Color.popups.text, 1.2)
            font.pixelSize: Style.font.caption
          }

          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("settings.containerUpdatesManual") : ""
            color: Qt.darker(Commons.Color.popups.text, 1.3)
            font.pixelSize: Style.font.caption
          }
          Flow {
            width: parent.width
            spacing: Style.space(6)
            Button {
              text: root.phrases ? root.phrases.t("settings.checkNow") : ""
              bordered: false
              selected: true
              fontSize: Style.font.caption
              enabled: !root.updatesBusy && !root.preferencesBusy && root.host
                       && !root.host.busy && root.anyUpdateCategory()
              onClicked: root.checkUpdatesNow()
            }
            PlainText {
              visible: root.updatesBusy
              text: root.phrases ? root.phrases.t("settings.checkingUpdates") : ""
              font.pixelSize: Style.font.caption
            }
          }
          PlainText {
            visible: root.updateTimeText() !== ""
            width: parent.width
            text: root.updateTimeText()
            color: Qt.darker(Commons.Color.popups.text, 1.4)
            font.pixelSize: Style.font.caption
          }
          PlainText {
            visible: root.updatesError !== ""
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.updatesError
            color: Commons.Color.urgent
            font.pixelSize: Style.font.caption
          }
        }
      }

      Rectangle {
        visible: root.sectionShown("settings.projectsTitle")
        width: parent.width
        radius: Style.cornerRadius
        color: Qt.alpha(Commons.Color.popups.text, 0.045)
        implicitHeight: rootsColumn.implicitHeight + Style.space(18)
        height: implicitHeight

        Column {
          id: rootsColumn
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: Style.space(9)
          spacing: Style.space(6)

          PlainText {
            text: root.phrases ? root.phrases.t("settings.projectsTitle") : ""
            font.pixelSize: Style.font.body
            font.bold: true
          }
          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("settings.projectsHelp") : ""
            color: Qt.darker(Commons.Color.popups.text, 1.25)
            font.pixelSize: Style.font.caption
          }

          Repeater {
            model: root.preferences.projectRoots || []
            delegate: Column {
              required property string modelData
              width: rootsColumn.width
              spacing: Style.space(4)

              PlainText {
                width: parent.width
                text: modelData === root.preferences.defaultProjectRoot
                      ? modelData + " · " + (root.phrases ? root.phrases.t("settings.default") : "")
                      : modelData
                elide: Text.ElideMiddle
                font.pixelSize: Style.font.bodySmall
              }
              Flow {
                width: parent.width
                spacing: Style.space(4)
                Button {
                  visible: modelData !== root.preferences.defaultProjectRoot
                  text: root.phrases ? root.phrases.t("settings.makeDefault") : ""
                  bordered: false
                  fontSize: Style.font.caption
                  enabled: !root.preferencesBusy && !root.frontBusy && root.host && !root.host.busy
                  onClicked: root.setDefault(modelData)
                }
                Button {
                  visible: root.preferences.projectRoots.length > 1
                  text: root.phrases ? root.phrases.t("settings.removeFolder") : ""
                  bordered: false
                  fontSize: Style.font.caption
                  enabled: !root.preferencesBusy && !root.frontBusy && root.host && !root.host.busy
                  onClicked: root.removeRoot(modelData)
                }
              }
            }
          }

          Column {
            width: parent.width
            spacing: Style.space(4)
            TextField {
              id: rootField
              width: parent.width
              placeholderText: root.phrases ? root.phrases.t("settings.folderPath") : ""
              text: root.addPath
              onTextEdited: root.addPath = text
              onAccepted: root.addRoot()
              font.pixelSize: Style.font.bodySmall
              enabled: !root.preferencesBusy && !root.frontBusy && root.host && !root.host.busy
            }
            Flow {
              width: parent.width
              spacing: Style.space(4)
              Button {
                text: root.phrases ? root.phrases.t("settings.browse") : ""
                bordered: false
                fontSize: Style.font.caption
                enabled: !root.preferencesBusy && !root.frontBusy
                onClicked: root.browseRoot()
              }
              Button {
                text: root.phrases ? root.phrases.t("settings.addFolder") : ""
                bordered: false
                fontSize: Style.font.caption
                enabled: !root.preferencesBusy && !root.frontBusy && root.host && !root.host.busy
                         && root.addPath !== ""
                onClicked: root.addRoot()
              }
            }
          }

          PlainText {
            visible: root.settingsError !== ""
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.settingsError
            color: Commons.Color.urgent
            font.pixelSize: Style.font.caption
          }
        }
      }

      Rectangle {
        visible: root.sectionShown("settings.frontTitle")
        width: parent.width
        radius: Style.cornerRadius
        color: Qt.alpha(Commons.Color.popups.text, 0.045)
        implicitHeight: frontColumn.implicitHeight + Style.space(18)
        height: implicitHeight

        Column {
          id: frontColumn
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: Style.space(9)
          spacing: Style.space(5)

          PlainText {
            text: root.phrases ? root.phrases.t("settings.frontTitle") : ""
            font.pixelSize: Style.font.body
            font.bold: true
          }
          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.frontLabel()
            color: root.frontReady ? Commons.Color.accent
                                   : (root.frontInstalled ? Commons.Color.urgent : Commons.Color.popups.text)
            font.pixelSize: Style.font.bodySmall
          }
          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("settings.frontHelp") : ""
            color: Qt.darker(Commons.Color.popups.text, 1.25)
            font.pixelSize: Style.font.caption
          }
          Flow {
            width: parent.width
            spacing: Style.space(4)
            Button {
              text: root.phrases ? root.phrases.t("settings.installFront") : ""
              bordered: false
              fontSize: Style.font.caption
              enabled: !root.frontBusy && !root.preferencesBusy && root.host && !root.host.busy
              onClicked: root.frontAction("install")
            }
            Button {
              visible: root.frontInstalled
              text: root.phrases ? root.phrases.t("settings.disableFront") : ""
              bordered: false
              fontSize: Style.font.caption
              enabled: !root.frontBusy && !root.preferencesBusy && root.host && !root.host.busy
              onClicked: root.frontAction("down")
            }
            Button {
              visible: root.frontInstalled
              text: root.phrases ? root.phrases.t("settings.uninstallFront") : ""
              bordered: false
              fontSize: Style.font.caption
              enabled: !root.frontBusy && !root.preferencesBusy && root.host && !root.host.busy
              onClicked: root.frontAction("uninstall")
            }
            Button {
              text: root.phrases ? root.phrases.t("settings.refresh") : ""
              bordered: false
              fontSize: Style.font.caption
              enabled: !root.frontBusy
              onClicked: {
                root.frontBusy = true
                frontStatusProc.command = [root.yard(), "front", "status"]
                frontStatusProc.running = true
              }
            }
          }
          PlainText {
            visible: root.frontNotice !== ""
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.frontNotice
            font.pixelSize: Style.font.caption
          }
        }
      }

      Rectangle {
        visible: root.sectionShown("settings.optionalTitle")
        width: parent.width
        radius: Style.cornerRadius
        color: Qt.alpha(Commons.Color.popups.text, 0.045)
        implicitHeight: optionalColumn.implicitHeight + Style.space(18)
        height: implicitHeight

        Column {
          id: optionalColumn
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: Style.space(9)
          spacing: Style.space(5)

          PlainText {
            text: root.phrases ? root.phrases.t("settings.optionalTitle") : ""
            font.pixelSize: Style.font.body
            font.bold: true
          }
          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("settings.optionalHelp") : ""
            color: Qt.darker(Commons.Color.popups.text, 1.25)
            font.pixelSize: Style.font.caption
          }
          Flow {
            width: parent.width
            spacing: Style.space(4)
            Button {
              text: root.phrases ? root.phrases.t("settings.aiOff") : ""
              bordered: false
              selected: !(root.preferences.ai && root.preferences.ai.enabled === true)
              fontSize: Style.font.caption
              enabled: !root.preferencesBusy && root.host && !root.host.busy
              onClicked: root.runSettings(["settings", "ai-set", "off"])
            }
            Button {
              text: root.phrases ? root.phrases.t("settings.aiLocal") : ""
              bordered: false
              selected: root.preferences.ai && root.preferences.ai.enabled === true && root.preferences.ai.provider === "local"
              fontSize: Style.font.caption
              enabled: !root.preferencesBusy && root.host && !root.host.busy
              onClicked: root.runSettings(["settings", "ai-set", "local"])
            }
            Button {
              text: root.phrases ? root.phrases.t("settings.aiXai") : ""
              bordered: false
              selected: root.preferences.ai && root.preferences.ai.enabled === true && root.preferences.ai.provider === "xai"
              fontSize: Style.font.caption
              enabled: !root.preferencesBusy && root.host && !root.host.busy
              onClicked: root.runSettings(["settings", "ai-set", "xai"])
            }
          }
        }
      }

      Rectangle {
        visible: root.sectionShown("settings.shareTitle")
        width: parent.width
        radius: Style.cornerRadius
        color: Qt.alpha(Commons.Color.popups.text, 0.045)
        implicitHeight: shareColumn.implicitHeight + Style.space(18)
        height: implicitHeight

        Column {
          id: shareColumn
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: Style.space(9)
          spacing: Style.space(5)

          PlainText {
            text: root.phrases ? root.phrases.t("settings.shareTitle") : ""
            font.pixelSize: Style.font.body
            font.bold: true
          }
          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("settings.shareHelp") : ""
            color: Qt.darker(Commons.Color.popups.text, 1.25)
            font.pixelSize: Style.font.caption
          }
          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("settings.shareReachable") : ""
            font.pixelSize: Style.font.caption
          }
          Flow {
            width: parent.width
            spacing: Style.space(4)
            Button {
              text: root.phrases ? root.phrases.t("settings.shareOff") : ""
              bordered: false
              selected: !root.sharingOn()
              fontSize: Style.font.caption
              enabled: !root.preferencesBusy && !root.shareBusy && root.host && !root.host.busy
              onClicked: {
                root.shareReview = false
                root.runSettings(["settings", "share-set", "false"])
              }
            }
            Button {
              text: root.phrases ? root.phrases.t("settings.shareOn") : ""
              bordered: false
              selected: root.sharingOn()
              fontSize: Style.font.caption
              enabled: !root.preferencesBusy && !root.shareBusy && root.host && !root.host.busy
              onClicked: root.runSettings(["settings", "share-set", "true"])
            }
          }
          PlainText {
            visible: !root.sharingOn()
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("settings.shareOffNote") : ""
            font.pixelSize: Style.font.caption
          }
          PlainText {
            visible: root.sharingOn()
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("settings.sharePick") : ""
            font.pixelSize: Style.font.caption
          }
          PlainText {
            visible: root.sharingOn() && root.shareNames.length === 0
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("settings.shareNoProjects") : ""
            font.pixelSize: Style.font.caption
          }
          Flow {
            visible: root.sharingOn() && root.shareNames.length > 0
            width: parent.width
            spacing: Style.space(4)
            Repeater {
              model: root.shareNames
              Button {
                required property string modelData
                text: modelData
                bordered: false
                selected: modelData === root.shareProject
                fontSize: Style.font.caption
                enabled: !root.shareBusy && !root.preferencesBusy && root.host && !root.host.busy
                onClicked: {
                  root.shareProject = modelData
                  root.shareReview = false
                }
              }
            }
          }
          PlainText {
            visible: root.sharingOn()
            text: root.phrases ? root.phrases.t("settings.shareMinutesLabel") : ""
            font.pixelSize: Style.font.caption
          }
          Flow {
            visible: root.sharingOn()
            width: parent.width
            spacing: Style.space(4)
            Button {
              text: root.phrases ? root.phrases.t("settings.shareMinutes15") : ""
              bordered: false
              selected: root.shareMinutes === 15
              fontSize: Style.font.caption
              enabled: !root.shareBusy && root.host && !root.host.busy
              onClicked: { root.shareMinutes = 15; root.shareReview = false }
            }
            Button {
              text: root.phrases ? root.phrases.t("settings.shareMinutes60") : ""
              bordered: false
              selected: root.shareMinutes === 60
              fontSize: Style.font.caption
              enabled: !root.shareBusy && root.host && !root.host.busy
              onClicked: { root.shareMinutes = 60; root.shareReview = false }
            }
            Button {
              text: root.phrases ? root.phrases.t("settings.shareMinutes240") : ""
              bordered: false
              selected: root.shareMinutes === 240
              fontSize: Style.font.caption
              enabled: !root.shareBusy && root.host && !root.host.busy
              onClicked: { root.shareMinutes = 240; root.shareReview = false }
            }
          }
          Button {
            visible: root.sharingOn() && !root.shareReview
            text: root.phrases ? root.phrases.t("settings.shareReview") : ""
            bordered: false
            fontSize: Style.font.caption
            enabled: root.projectNameOk(root.shareProject) && !root.shareBusy && !root.preferencesBusy && root.host && !root.host.busy
            onClicked: root.shareReview = true
          }
          Column {
            visible: root.sharingOn() && root.shareReview
            width: parent.width
            spacing: Style.space(5)
            PlainText {
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.phrases && root.projectNameOk(root.shareProject)
                    ? root.phrases.t("settings.shareReviewBody").arg(root.shareProject).arg(root.shareReviewUntil())
                    : ""
              color: Commons.Color.warning
              font.pixelSize: Style.font.caption
            }
            Flow {
              width: parent.width
              spacing: Style.space(4)
              Button {
                text: root.phrases ? root.phrases.t("settings.shareCreate") : ""
                bordered: false
                selected: true
                fontSize: Style.font.caption
                enabled: root.projectNameOk(root.shareProject) && !root.shareBusy && !root.preferencesBusy && root.host && !root.host.busy
                onClicked: root.createShare()
              }
              Button {
                text: root.phrases ? root.phrases.t("settings.shareCancel") : ""
                bordered: false
                fontSize: Style.font.caption
                enabled: !root.shareBusy
                onClicked: root.shareReview = false
              }
            }
          }
          PlainText {
            visible: root.shares.length === 0
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("settings.shareNone") : ""
            font.pixelSize: Style.font.caption
          }
          Repeater {
            model: root.shares
            Column {
              required property var modelData
              width: shareColumn.width
              spacing: Style.space(3)
              PlainText {
                text: root.phrases ? root.phrases.t("settings.shareRow").arg(modelData.site).arg(modelData.id) : ""
                font.pixelSize: Style.font.caption
              }
              PlainText {
                text: root.phrases ? root.phrases.t("settings.shareUntil").arg(root.shareWhen(modelData.expiresAt)) : ""
                font.pixelSize: Style.font.caption
              }
              PlainText {
                text: root.phrases ? root.phrases.t("settings.shareReachable") : ""
                font.pixelSize: Style.font.caption
              }
              Button {
                visible: root.shareRevokeId !== modelData.id
                text: root.phrases ? root.phrases.t("settings.shareRevoke") : ""
                bordered: false
                fontSize: Style.font.caption
                enabled: !root.shareBusy && !root.preferencesBusy && root.host && !root.host.busy
                onClicked: root.shareRevokeId = modelData.id
              }
              Column {
                visible: root.shareRevokeId === modelData.id
                width: parent.width
                spacing: Style.space(4)
                PlainText {
                  width: parent.width
                  wrapMode: Text.WordWrap
                  text: root.phrases ? root.phrases.t("settings.shareRevokeAsk") : ""
                  color: Commons.Color.warning
                  font.pixelSize: Style.font.caption
                }
                Flow {
                  width: parent.width
                  spacing: Style.space(4)
                  Button {
                    text: root.phrases ? root.phrases.t("settings.shareRevokeConfirm") : ""
                    bordered: false
                    selected: true
                    fontSize: Style.font.caption
                    enabled: !root.shareBusy && !root.preferencesBusy && root.host && !root.host.busy
                    onClicked: root.revokeShare()
                  }
                  Button {
                    text: root.phrases ? root.phrases.t("settings.shareCancel") : ""
                    bordered: false
                    fontSize: Style.font.caption
                    enabled: !root.shareBusy
                    onClicked: root.shareRevokeId = ""
                  }
                }
              }
            }
          }
          Button {
            text: root.phrases ? root.phrases.t("settings.refresh") : ""
            bordered: false
            fontSize: Style.font.caption
            enabled: !root.shareBusy && root.host && !root.host.previewMode
            onClicked: root.refreshShareList(false)
          }
          PlainText {
            visible: root.shareNotice !== ""
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.shareNotice
            font.pixelSize: Style.font.caption
          }
        }
      }

      Rectangle {
        visible: root.sectionShown("settings.removeTitle")
        width: parent.width
        radius: Style.cornerRadius
        color: Qt.alpha(Commons.Color.popups.text, 0.045)
        implicitHeight: removeColumn.implicitHeight + Style.space(18)
        height: implicitHeight

        Column {
          id: removeColumn
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: Style.space(9)
          spacing: Style.space(5)

          PlainText {
            text: root.phrases ? root.phrases.t("settings.removeTitle") : ""
            font.pixelSize: Style.font.body
            font.bold: true
          }
          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("settings.removeHelp") : ""
            color: Qt.darker(Commons.Color.popups.text, 1.25)
            font.pixelSize: Style.font.caption
          }
          PlainText {
            visible: root.footprint === null && root.footprintNotice === ""
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t(root.footprintBusy ? "settings.checking" : "settings.footprintEmpty") : ""
            font.pixelSize: Style.font.caption
          }
          Repeater {
            model: root.footprintLines()
            PlainText {
              required property string modelData
              width: removeColumn.width
              wrapMode: Text.WordWrap
              text: modelData
              font.pixelSize: Style.font.caption
            }
          }
          Button {
            text: root.phrases ? root.phrases.t("settings.refresh") : ""
            bordered: false
            fontSize: Style.font.caption
            enabled: !root.footprintBusy && !root.removeBusy && root.host && !root.host.previewMode
            onClicked: root.loadFootprint()
          }
          Button {
            visible: root.footprint && root.footprint.projectsKept === true && !root.removeReview
            text: root.phrases ? root.phrases.t("settings.removeReview") : ""
            bordered: false
            fontSize: Style.font.caption
            enabled: !root.footprintBusy && !root.removeBusy && !root.preferencesBusy && root.host && !root.host.busy
            onClicked: {
              root.removeData = false
              root.removeReview = true
            }
          }
          Column {
            visible: root.removeReview && root.footprint && root.footprint.projectsKept === true
            width: parent.width
            spacing: Style.space(5)
            PlainText {
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.phrases ? root.phrases.t("settings.removeAsk") : ""
              color: Commons.Color.warning
              font.pixelSize: Style.font.caption
            }
            Item {
              width: parent.width
              implicitHeight: removeDataLabel.implicitHeight
              visible: root.footprint && root.footprint.serviceData === true
              PlainText {
                id: removeDataLabel
                width: parent.width - removeDataBox.implicitWidth - Style.space(12)
                wrapMode: Text.WordWrap
                text: root.phrases ? root.phrases.t("settings.removeDataAsk") : ""
                font.pixelSize: Style.font.caption
              }
              CheckBox {
                id: removeDataBox
                anchors.right: parent.right
                anchors.top: parent.top
                checked: root.removeData
                enabled: !root.removeBusy && root.host && !root.host.busy
                onClicked: root.removeData = checked
              }
            }
            Flow {
              width: parent.width
              spacing: Style.space(4)
              Button {
                text: root.phrases ? root.phrases.t("settings.removeConfirm") : ""
                bordered: false
                selected: true
                fontSize: Style.font.caption
                enabled: !root.removeBusy && !root.footprintBusy && !root.preferencesBusy && root.host && !root.host.busy
                onClicked: root.removeYard()
              }
              Button {
                text: root.phrases ? root.phrases.t("settings.removeCancel") : ""
                bordered: false
                fontSize: Style.font.caption
                enabled: !root.removeBusy
                onClicked: {
                  root.removeReview = false
                  root.removeData = false
                }
              }
            }
          }
          PlainText {
            visible: root.footprintNotice !== ""
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.footprintNotice
            font.pixelSize: Style.font.caption
          }
        }
      }

      PlainText {
        width: parent.width
        wrapMode: Text.WordWrap
        text: root.phrases ? root.phrases.t("settings.savedAt") : ""
        color: Qt.darker(Commons.Color.popups.text, 1.4)
        font.pixelSize: Style.font.caption
      }
      PlainText {
        width: parent.width
        wrapMode: Text.WordWrap
        text: root.phrases ? root.phrases.t("settings.stateAt") : ""
        color: Qt.darker(Commons.Color.popups.text, 1.4)
        font.pixelSize: Style.font.caption
      }
    }
  }

  Process {
    id: settingsProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applySettings(text)
    }
  }

  Process {
    id: terminalOptionsProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyTerminalOptions(text)
    }
  }

  Process {
    id: frontStatusProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyFrontStatus(text)
    }
  }

  Process {
    id: frontActionProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyFrontAction(text)
    }
  }

  Process {
    id: updatesProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyUpdates(text)
    }
  }

  Process {
    id: pickProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyPickedFolder(text)
    }
  }

  Process {
    id: shareProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyShare(text)
    }
  }

  Process {
    id: footprintProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyFootprint(text)
    }
  }
}
