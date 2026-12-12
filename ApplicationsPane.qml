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

  readonly property var phrases: host && host.phrases ? host.phrases : null
  readonly property var favoriteSites: filterSites(true)
  readonly property var otherSites: filterSites(false)
  readonly property var hiddenSites: hiddenList()
  readonly property var current: {
    if (!host || !host.sites) return null
    return host.siteNamed(host.selectedSite)
  }
  property string listLang: "all"
  property string listKind: "all"
  readonly property bool stacked: width > 0 && width < 640
  readonly property bool inList: current !== null && matchesLang(current) && matchesKind(current) && matchesQuery(current)
  readonly property bool currentVisible: inList && current.hidden !== true && current.missing !== true
  readonly property int listedCount: favoriteSites.length + otherSites.length + hiddenSites.length
  readonly property bool needsSetup: inList && (siteNeedsSetup(current) || runtimeMissing(current) !== "")
  readonly property bool startFailed: inList && current && host && host.finishedSite !== ""
      && host.finishedSite === current.name && !siteRunning(current)
  readonly property bool folderMissing: inList && current && current.missing === true
  readonly property bool showDoctor: needsSetup || startFailed || folderMissing
  property string aiPreview: ""
  property string aiAnswer: ""
  property string aiSource: ""
  property string aiNotice: ""
  property bool aiEnabled: false
  property string aiProvider: ""
  property string aiStep: ""
  property bool nameTouched: false
  property bool pathEdited: false
  property bool addOpen: false
  property bool quickStepsVisible: true
  property bool quickSettingsLoaded: false
  property bool picking: false
  property bool pickHandled: false
  property string pickPurpose: ""
  property string httpsArm: ""
  property string worktreeDb: "shared"
  property string worktreeArm: ""
  property string worktreeArmName: ""
  onCurrentChanged: {
    var site = current && current.name ? String(current.name) : ""
    worktreeArm = ""
    worktreeArmName = ""
    worktreeDb = "shared"
    aiPreview = ""
    aiAnswer = ""
    aiSource = ""
    aiNotice = ""
    aiEnabled = false
    aiProvider = ""
    if (host) host.refreshWorktrees(site)
    if (host && site !== "" && site === host.httpsFor) return
    httpsArm = ""
    if (host) host.refreshHttps(site)
  }

  readonly property bool quickStart: {
    if (!host || host.sitesKnown !== true) return false
    if (!host.sites || host.sites.length === 0) return true
    return host.projectRoots === 0
  }

  function loadQuickSettings() {
    if (!host || host.previewMode || quickSettingsLoaded || quickSettingsProc.running) {
      if (host && host.previewMode) quickSettingsLoaded = true
      return
    }
    quickSettingsProc.command = [host.yardProgram(), "settings", "get"]
    quickSettingsProc.running = true
  }

  function applyQuickSettings(raw) {
    quickSettingsLoaded = true
    var data
    try { data = JSON.parse(String(raw || "")) } catch (e) { return }
    if (data && data.ok === true && data.settings && data.settings.onboarding)
      quickStepsVisible = data.settings.onboarding.completed !== true
  }

  function setQuickStepsVisible(value) {
    quickStepsVisible = value === true
    if (!host || host.previewMode || quickSettingsProc.running) return
    quickSettingsProc.command = [
      host.yardProgram(), "settings", "onboarding-set", quickStepsVisible ? "false" : "true"
    ]
    quickSettingsProc.running = true
  }

  function siteLang(site) {
    var lang = site && site.lang ? site.lang : "php"
    if (lang !== "php" && lang !== "node" && lang !== "go" && lang !== "rust") lang = "php"
    return lang
  }

  function matchesLang(site) {
    if (listLang === "all") return true
    return siteLang(site) === listLang
  }

  function matchesKind(site) {
    if (!site || listKind === "all") return site ? true : false
    if (listKind === "parked") return site.linked !== true && site.missing !== true
    if (listKind === "linked") return site.linked === true
    if (listKind === "favorite") return site.favorite === true
    if (listKind === "hidden") return site.hidden === true
    if (listKind === "missing") return site.missing === true
    return true
  }

  function matchesQuery(site) {
    var q = host && host.query ? String(host.query).trim().toLowerCase() : ""
    if (q === "") return true
    var name = site && site.name ? String(site.name) : ""
    return name.toLowerCase().indexOf(q) >= 0
  }

  function kindLabel(site) {
    if (!site || !phrases) return ""
    var bits = []
    if (site.favorite === true) bits.push(phrases.t("apps.kindFavorite"))
    if (site.hidden === true) bits.push(phrases.t("apps.kindHidden"))
    if (site.missing === true) bits.push(phrases.t("apps.kindMissing"))
    else if (site.linked === true) bits.push(phrases.t("apps.kindLinked"))
    else bits.push(phrases.t("apps.kindParked"))
    return bits.join(" · ")
  }

  function listSubtitle(site) {
    var finished = host ? host.finishedSite : ""
    var health = healthText(site)
    var kind = kindLabel(site)
    if (kind === "" || health === "") return health || kind
    if (site && site.missing === true && site.favorite !== true && site.hidden !== true) return health
    if (site && site.missing === true) return kind
    return kind + " · " + health
  }

  function addressText(site) {
    if (!site || !root.phrases || site.holds === false) return ""
    if (site.hasFront === true) return root.phrases.t("apps.url").arg(site.name)
    var port = Number(site.devPort)
    if (site.hasDev === true && port >= 1 && port <= 65535) {
      return root.phrases.t("apps.rustUrl").arg(String(port))
    }
    return ""
  }

  function filterSites(wantFavorite) {
    var out = []
    var sites = host && host.sites ? host.sites : []
    for (var i = 0; i < sites.length; i++) {
      if (sites[i].hidden === true) continue
      if (!matchesLang(sites[i]) || !matchesKind(sites[i]) || !matchesQuery(sites[i])) continue
      if (sites[i].favorite === wantFavorite) out.push(sites[i])
    }
    return out
  }

  function hiddenList() {
    var out = []
    var sites = host && host.sites ? host.sites : []
    for (var i = 0; i < sites.length; i++) {
      if (sites[i].hidden === true && matchesLang(sites[i]) && matchesKind(sites[i]) && matchesQuery(sites[i])) out.push(sites[i])
    }
    return out
  }

  function suggestName(path) {
    var text = String(path || "")
    if (text.indexOf("..") >= 0) return ""
    var parts = text.split("/")
    var last = parts.length > 0 ? parts[parts.length - 1] : ""
    if (!host || host.cleanName(last) !== last || last === "") return ""
    return last
  }

  function composerLine(site) {
    if (!site || !phrases || site.setupComposer !== "composer install") return ""
    var name = site.setupPackage || ""
    var count = site.setupMissing || 0
    if (name !== "" && count === 1) return phrases.t("apps.composerOne").arg(name)
    if (name !== "" && count > 1) return phrases.t("apps.composerMany").arg(String(count)).arg(name)
    return phrases.t("apps.composerInstall")
  }

  function siteNeedsSetup(site) {
    if (!site || site.hidden === true || site.missing === true) return false
    return composerLine(site) !== ""
        || site.setupNpm === "npm install"
        || site.setupBuild === "npm run build"
        || databaseSetupLine(site) !== ""
        || runtimeMissing(site) !== ""
  }

  function doctorUsesDevLog() {
    var devSuffix = current ? String(current.devKind || "") : ""
    return ["ts", "go", "rust", "rustnative", "gonative"].indexOf(devSuffix) >= 0
  }

  function openProjectDoctorLog() {
    if (!host || !current) return
    host.page = "logs"
    var devSuffix = String(current.devKind || "")
    host.selectedLog = doctorUsesDevLog() ? "dev/" + String(current.name) + "--" + devSuffix : "setup/create"
    if (host.refreshLogs) host.refreshLogs()
    if (host.refreshLog) host.refreshLog()
  }

  function textFieldFocused() {
    var item = Window.activeFocusItem
    return item instanceof TextInput
  }

  function siteKey(site) {
    if (!site) return ""
    return site.select || site.name || ""
  }

  function cycleSite(delta) {
    if (!host) return
    var sites = []
    var groups = [favoriteSites, otherSites, hiddenSites]
    var g, i, index, next
    for (g = 0; g < groups.length; g++) {
      var list = groups[g]
      for (i = 0; i < list.length; i++) sites.push(list[i])
    }
    if (sites.length === 0) return
    index = -1
    for (i = 0; i < sites.length; i++) {
      if (siteKey(sites[i]) === host.selectedSite) {
        index = i
        break
      }
    }
    if (index < 0) next = delta < 0 ? sites.length - 1 : 0
    else next = (index + delta + sites.length) % sites.length
    host.scopeChosen = true
    host.selectedSite = siteKey(sites[next])
  }

  function siteRunning(site) {
    if (!site) return false
    if (site.hasDev === true) return Number(site.devPort) > 0 || site.devOwned === true
    return Number(site.port) > 0
  }

  function siteBrowsable(site) {
    if (!site || site.holds === false) return false
    if (site.hasDev === true) return Number(site.devPort) > 0
    return Number(site.port) > 0
  }

  function siteNoUrl(site) {
    return site && site.hasDev === true && site.devOwned === true && !(Number(site.devPort) > 0)
  }

  function laravelBackend(site) {
    return site && (site.devKind === "go" || site.devKind === "rust")
  }

  function devIdleText(site) {
    if (!site || !phrases) return ""
    if (site.devKind === "ts") return phrases.t("apps.tsIdle")
    if (site.devKind === "gonative") return phrases.t("apps.goNativeIdle")
    if (site.devKind === "rustnative") return phrases.t("apps.rustNativeIdle")
    if (site.devKind === "go") return phrases.t("apps.goIdle")
    return phrases.t("apps.rustIdle")
  }

  function healthText(site) {
    if (!site || !phrases) return ""
    var finished = host ? host.finishedSite : ""
    if (site.holds === false) return phrases.t("apps.kindHeld")
    if (site.missing === true) return phrases.t("apps.healthMissing")
    if (finished !== "" && finished === site.name && !siteRunning(site))
      return phrases.t("apps.healthFailed")
    if (siteNeedsSetup(site)) return phrases.t("apps.healthSetup")
    if (siteNoUrl(site)) return phrases.t("apps.healthRunningNoUrl")
    if (siteRunning(site)) return phrases.t("apps.healthRunning")
    if (site.hasDev === true || site.hasFront === true) return phrases.t("apps.healthStopped")
    return phrases.t("apps.healthNeedsRun")
  }

  function runtimeLine() {
    var langs = host && host.languages ? host.languages : []
    if (!phrases) return ""
    var names = []
    var order = ["php", "node", "go", "rust"]
    for (var i = 0; i < order.length; i++) {
      var found = null
      for (var j = 0; j < langs.length; j++) {
        if (langs[j].id === order[i]) found = langs[j]
      }
      if (!found) continue
      var version = found.active || found.system || ""
      if (version === "") continue
      var key = "lang." + order[i]
      var label = phrases.t(key)
      if (!label || label === key) label = order[i]
      names.push(label + " " + version)
    }
    if (names.length === 0) return phrases.t("apps.quickRuntimesNone")
    return phrases.t("apps.quickRuntimes").arg(names.join(", "))
  }

  function databaseSetupLine(site) {
    if (!site || site.hidden === true || site.missing === true || !laravelBackend(site) || !phrases)
      return ""
    if (site.dbConfigured !== true || !site.dbDriver)
      return phrases.t("apps.dbConfigUnknown")
    if (site.dbDriver !== "sqlite" && site.dbLocal === true
        && Number(site.dbPort) > 0 && site.dbPortOpen !== true) {
      return phrases.t("apps.dbNotRunning").arg(serviceLabelForDb(site.dbDriver))
    }
    var check = host ? host.setupCheckFor(site.name) : { status: "unchecked", pending: 0 }
    if (check.status === "ready") return ""
    if (check.status === "pending") return phrases.t("apps.migrationsPendingLine").arg(String(check.pending))
    if (check.status === "unavailable") return phrases.t("apps.migrationsUnavailable")
    if (check.status === "timeout") return phrases.t("apps.migrationsTimeout")
    return phrases.t("apps.migrationsNeedCheck")
  }

  function serviceLabelForDb(driver) {
    if (!phrases) return driver
    var id = driver === "postgresql" ? "postgresql" : driver
    var key = "svc.name." + id
    var value = phrases.t(key)
    return value && value !== key ? value : driver
  }

  function databaseCanCheck(site) {
    if (!site || site.dbConfigured !== true || !site.dbDriver) return false
    if (site.dbDriver === "sqlite" || site.dbLocal !== true) return true
    return Number(site.dbPort) > 0 && site.dbPortOpen === true
  }

  function databaseServiceNeeded(site) {
    return site && site.dbConfigured === true && site.dbDriver !== "sqlite"
        && site.dbLocal === true && Number(site.dbPort) > 0 && site.dbPortOpen !== true
  }

  function databaseServiceActionText(site) {
    if (!site || !host || !phrases) return ""
    var service = host.databaseServiceForDriver(site.dbDriver)
    if (service && service.controllable === true && service.running !== true)
      return phrases.t("apps.startDatabaseService").arg(serviceLabelForDb(site.dbDriver))
    return phrases.t("apps.installDatabaseService").arg(serviceLabelForDb(site.dbDriver))
  }

  function pathLine(site) {
    if (!site || !phrases) return ""
    if (site.path && site.path !== "") return String(site.path)
    var leaf = site.folder && site.folder !== "" ? site.folder : site.name
    if (site.park && site.park !== "") return phrases.t("apps.path").arg(site.park).arg(leaf)
    return ""
  }

  function domainValue(site) {
    if (!site || !phrases) return ""
    if (site.holds === false) {
      var holder = site.heldBy && site.heldBy !== "" ? String(site.heldBy) : site.name
      return phrases.t("apps.heldBy").arg(site.name).arg(holder)
    }
    if (site.hasFront === true) return phrases.t("apps.url").arg(site.name)
    var port = Number(site.devPort)
    if (site.hasDev === true && port >= 1 && port <= 65535)
      return phrases.t("apps.rustUrl").arg(String(port))
    return phrases.t("apps.noDomain")
  }

  function runtimeSourceWord(site) {
    if (!site || !phrases) return ""
    var lang = siteLang(site)
    var tools = site.tools || []
    var from = ""
    for (var i = 0; i < tools.length; i++) {
      if (tools[i].id === lang) from = String(tools[i].from || "")
    }
    var key = ""
    if (from === "project") key = "apps.sourceProject"
    else if (from === "global") key = "apps.sourceGlobal"
    else if (from === "system") key = "apps.sourceSystem"
    if (key === "") return ""
    var word = phrases.t(key)
    if (!word || word === key) return ""
    return word
  }

  function runtimeValue(site) {
    if (!site || !phrases) return ""
    var lang = siteLang(site)
    var key = "lang." + lang
    var label = phrases.t(key)
    if (!label || label === key) label = lang
    var tools = site.tools || []
    var version = ""
    for (var i = 0; i < tools.length; i++) {
      if (tools[i].id === lang && tools[i].version) version = String(tools[i].version)
    }
    if (version === "") return label
    var source = runtimeSourceWord(site)
    if (source === "") return label + " " + version
    return label + " " + version + " · " + source
  }

  function runtimeMissing(site) {
    if (!site || !phrases) return ""
    if (site.askInstalled !== false) return ""
    var version = String(site.askVersion || "")
    if (version === "") return ""
    var tool = String(site.askTool || "")
    var key = "lang." + tool
    var label = phrases.t(key)
    if (!label || label === key) return ""
    return phrases.t("apps.notInstalled").arg(label).arg(version)
  }

  function serverValue(site) {
    if (!site || !phrases) return ""
    if (site.devKind === "ts") return phrases.t("apps.serverVite")
    if (site.devKind === "gonative") return phrases.t("apps.serverGo")
    if (site.devKind === "rustnative") return phrases.t("apps.serverRust")
    if (site.devKind === "go" || site.devKind === "rust") return phrases.t("apps.serverLaravel")
    if (site.hasFront === true || siteLang(site) === "php") return phrases.t("apps.serverPhp")
    return phrases.t("apps.serverNone")
  }

  function portValue(site) {
    if (!site || !phrases) return ""
    var port = site.hasDev === true ? Number(site.devPort) : Number(site.port)
    if (port >= 1 && port <= 65535) return String(port)
    return phrases.t("apps.notListening")
  }

  function processValue(site) {
    if (!site || !phrases) return ""
    if (site.holds === false) return phrases.t("apps.ownsHeld")
    if (Number(site.port) > 0 || site.devOwned === true) return phrases.t("apps.ownsYes")
    if (siteRunning(site)) return phrases.t("apps.ownsNo")
    return phrases.t("apps.ownsIdle")
  }

  function submitAlias() {
    if (!host || !current || current.holds === false) return
    host.startAliasAdd(current.name, aliasField.text)
    if (host.busy) aliasField.text = ""
  }

  function submitAdd() {
    if (!host) return
    var name = nameField.text
    if (name === "") name = suggestName(pathField.text)
    host.startLink(name, pathField.text)
    if (host.busy) {
      stopPick()
      nameField.text = ""
      pathField.text = ""
      nameTouched = false
      pathEdited = false
      addOpen = false
    }
  }

  function stopPick() {
    pickTimer.stop()
    pickHandled = true
    picking = false
    if (pickProc.running) pickProc.running = false
  }

  function openLinkForm() {
    addOpen = true
  }

  function startPick(purpose) {
    if (!host || host.busy || host.previewMode || picking) return
    pickPurpose = purpose === "root" ? "root" : "link"
    if (pickPurpose === "link") {
      if (!addOpen && !quickStart) return
      addOpen = true
    }
    pickHandled = false
    picking = true
    pickTimer.restart()
    var title = phrases ? phrases.t("apps.pickTitle") : ""
    if (title && title !== "apps.pickTitle") pickProc.command = [host.yardProgram(), "pick", title]
    else pickProc.command = [host.yardProgram(), "pick"]
    pickProc.running = true
  }

  function notePick(kind, detail) {
    if (!host || !phrases) return
    if (!addOpen && pickPurpose !== "root") return
    if (kind === "path") {
      host.notice = ""
      host.trouble = phrases.t("apps.badPath")
      return
    }
    host.reportTrouble(phrases.t("apps.pickFailed"), "pick", detail || "")
  }

  function finishRoot(raw) {
    if (!host || !phrases) return
    var text = String(raw || "")
    var brace = text.indexOf("{")
    if (brace > 0) text = text.slice(brace)
    var data
    try { data = JSON.parse(text) } catch (e) {
      host.reportTrouble(phrases.t("apps.pickFailed"), "settings", "")
      return
    }
    if (!data || data.ok !== true) {
      var reason = data && data.error ? String(data.error) : ""
      host.reportTrouble(reason !== "" ? reason : phrases.t("apps.pickFailed"), "settings", reason)
      return
    }
    host.notice = phrases.t("apps.quickLead")
    host.trouble = ""
    host.refreshSites()
  }

  function finishPick(raw) {
    pickTimer.stop()
    picking = false
    if (pickHandled || !host) return
    if (pickPurpose !== "root" && !addOpen) return
    pickHandled = true
    var text = String(raw || "")
    var brace = text.indexOf("{")
    if (brace > 0) text = text.slice(brace)
    var data
    try { data = JSON.parse(text) } catch (e) {
      notePick("chooser", "")
      return
    }
    if (data && data.ok === true && data.cancelled === true) return
    if (data && data.ok === true) {
      var folder = host.cleanPath(data.path)
      if (folder === "") {
        notePick("path")
        return
      }
      if (pickPurpose === "root") {
        rootProc.command = [host.yardProgram(), "settings", "root-add", folder]
        rootProc.running = true
        return
      }
      if (pathEdited) return
      pathField.text = folder
      if (!nameTouched) nameField.text = suggestName(folder)
      return
    }
    if (data && data.error === "invalid path") {
      notePick("path")
      return
    }
    var extra = data && data.detail ? String(data.detail) : ""
    notePick("chooser", extra)
  }

  function abandonPick() {
    if (pickHandled) return
    pickHandled = true
    picking = false
    if (pickProc.running) pickProc.running = false
    notePick("chooser")
  }

  function letter(name) {
    var text = String(name || "")
    return text.length > 0 ? text.charAt(0).toUpperCase() : ""
  }

  function language(id) {
    if (!host || !host.languages) return null
    for (var i = 0; i < host.languages.length; i++) {
      if (host.languages[i].id === id) return host.languages[i]
    }
    return null
  }

  function textOrEmpty(value) {
    if (value === undefined || value === null) return ""
    return String(value)
  }

  function listOrEmpty(value) {
    if (!value || value.length === undefined) return []
    return value
  }

  function languageField(id, key) {
    var lang = language(id)
    if (!lang) return ""
    return textOrEmpty(lang[key])
  }

  function languageInstalled(id) {
    var lang = language(id)
    return listOrEmpty(lang && lang.installed)
  }

  function siteTool(id) {
    if (!current || !current.tools) return null
    for (var i = 0; i < current.tools.length; i++) {
      if (current.tools[i].id === id) return current.tools[i]
    }
    return null
  }

  function choose(name) {
    if (!host) return
    host.scopeChosen = true
    host.selectedSite = name
  }

  Shortcut {
    sequence: "Right"
    context: Qt.WindowShortcut
    enabled: !root.textFieldFocused()
    onActivated: root.cycleSite(Commons.I18n.rightToLeft ? -1 : 1)
  }
  Shortcut {
    sequence: "Left"
    context: Qt.WindowShortcut
    enabled: !root.textFieldFocused()
    onActivated: root.cycleSite(Commons.I18n.rightToLeft ? 1 : -1)
  }

  Item {
    id: listPane
    width: root.stacked ? parent.width : Math.min(260, Math.round(parent.width * 0.42))
    height: {
      if (!root.stacked) return parent.height
      if (root.httpsArm !== "") return Math.round(parent.height * 0.32)
      if (root.quickStart && root.listedCount === 0)
        return Math.min(Math.round(parent.height * 0.46), listColumn.implicitHeight)
      return Math.round(parent.height * 0.5)
    }

    Flickable {
      id: listFlick
      anchors.fill: parent
      anchors.rightMargin: Style.space(8)
      contentWidth: width
      contentHeight: listColumn.implicitHeight
      clip: true
      boundsBehavior: Flickable.StopAtBounds
      flickableDirection: Flickable.VerticalFlick
      interactive: contentHeight > height
      ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

      Column {
        id: listColumn
        width: listFlick.width
        spacing: Style.space(4)

        Flow {
          id: listFilter
          width: parent.width
          spacing: Style.space(4)

          Repeater {
            model: {
              var all = root.phrases ? root.phrases.t("apps.all") : ""
              if (!all || all === "apps.all") all = "All"
              var out = [{ value: "all", label: all }]
              var order = ["php", "node", "go", "rust"]
              for (var i = 0; i < order.length; i++) {
                var id = order[i]
                var key = "lang." + id
                var label = root.phrases ? root.phrases.t(key) : ""
                if (!label || label === key) label = id
                out.push({ value: id, label: label })
              }
              return out
            }
            delegate: Button {
              required property var modelData
              text: modelData.label
              bordered: false
              selected: root.listLang === modelData.value
              fontSize: Style.font.bodySmall
              onClicked: {
                var value = modelData.value
                if (value === "all" || value === "php" || value === "node" || value === "go" || value === "rust")
                  root.listLang = value
              }
            }
          }
        }

        Flow {
          id: kindFilter
          width: parent.width
          spacing: Style.space(4)

          Repeater {
            model: {
              var phrases = root.phrases
              function label(key, fallback) {
                var text = phrases ? phrases.t(key) : ""
                return text && text !== key ? text : fallback
              }
              return [
                { value: "all", label: label("apps.all", "All") },
                { value: "parked", label: label("apps.filterParked", "Parked") },
                { value: "linked", label: label("apps.filterLinked", "Linked") },
                { value: "favorite", label: label("apps.filterFavorites", "Favorites") },
                { value: "hidden", label: label("apps.filterHidden", "Hidden") },
                { value: "missing", label: label("apps.filterMissing", "Missing") }
              ]
            }
            delegate: Button {
              required property var modelData
              text: modelData.label
              bordered: false
              selected: root.listKind === modelData.value
              fontSize: Style.font.bodySmall
              onClicked: {
                var value = modelData.value
                if (value === "all" || value === "parked" || value === "linked"
                    || value === "favorite" || value === "hidden" || value === "missing")
                  root.listKind = value
              }
            }
          }
        }

        Column {
          width: parent.width
          spacing: Style.space(2)

          Button {
            text: root.phrases ? root.phrases.t("apps.add") : ""
            bordered: false
            selected: root.addOpen
            fontSize: Style.font.bodySmall
            enabled: root.host && !root.host.busy
            onClicked: {
              root.addOpen = !root.addOpen
              if (!root.addOpen) root.stopPick()
            }
          }

          Button {
            text: root.phrases ? root.phrases.t("apps.refresh") : ""
            bordered: false
            fontSize: Style.font.bodySmall
            enabled: root.host && !root.host.busy
            onClicked: root.host.refreshSites()
          }
        }

        Column {
          id: addForm
          visible: root.addOpen
          width: parent.width
          spacing: Style.space(6)

          TextField {
            id: nameField
            width: parent.width
            placeholderText: root.phrases ? root.phrases.t("apps.addName") : ""
            font.pixelSize: Style.font.bodySmall
            onTextEdited: root.nameTouched = true
          }

          TextField {
            id: pathField
            width: parent.width
            placeholderText: root.phrases ? root.phrases.t("apps.addPath") : ""
            font.pixelSize: Style.font.bodySmall
            onTextEdited: {
              root.pathEdited = true
              if (!root.nameTouched) nameField.text = root.suggestName(pathField.text)
            }
            onAccepted: root.submitAdd()
          }

          Flow {
            width: parent.width
            spacing: Style.space(8)

            Button {
              text: root.phrases ? root.phrases.t("apps.browse") : ""
              bordered: false
              fontSize: Style.font.bodySmall
              enabled: root.host && !root.host.busy && !root.picking
              onClicked: root.startPick("link")
            }
            Button {
              text: root.phrases ? root.phrases.t("apps.addButton") : ""
              bordered: false
              selected: true
              fontSize: Style.font.bodySmall
              enabled: root.host && !root.host.busy
              onClicked: root.submitAdd()
            }
          }
        }

        PlainText {
          visible: root.host && root.host.sitesKnown !== true
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.phrases ? root.phrases.t("apps.loading") : ""
          color: Qt.darker(Commons.Color.popups.text, 1.35)
          font.pixelSize: Style.font.bodySmall
        }

        PlainText {
          visible: root.quickStart
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.phrases ? root.phrases.t("apps.empty") : ""
          color: Qt.darker(Commons.Color.popups.text, 1.35)
          font.pixelSize: Style.font.bodySmall
        }

        PlainText {
          visible: root.host && root.host.sites.length > 0 && root.listedCount === 0
                   && root.host.query && String(root.host.query).trim() !== ""
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.phrases ? root.phrases.t("nav.none") : ""
          color: Qt.darker(Commons.Color.popups.text, 1.35)
          font.pixelSize: Style.font.bodySmall
        }

        PlainText {
          visible: root.host && root.host.sites.length > 0 && root.listedCount === 0
                   && root.listKind === "all"
                   && !(root.host.query && String(root.host.query).trim() !== "")
          width: parent.width
          wrapMode: Text.WordWrap
          text: {
            if (!root.phrases) return ""
            var key = "lang." + root.listLang
            var name = root.phrases.t(key)
            if (!name || name === key) return ""
            return root.phrases.t("apps.noneOf").arg(name)
          }
          color: Qt.darker(Commons.Color.popups.text, 1.35)
          font.pixelSize: Style.font.bodySmall
        }

        PlainText {
          visible: root.host && root.host.sites.length > 0 && root.listedCount === 0
                   && root.listKind !== "all"
                   && !(root.host.query && String(root.host.query).trim() !== "")
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.phrases ? root.phrases.t("apps.noneFilter") : ""
          color: Qt.darker(Commons.Color.popups.text, 1.35)
          font.pixelSize: Style.font.bodySmall
        }

        SiteGroup {
          title: root.phrases ? root.phrases.t("apps.favorites") : ""
          sites: root.favoriteSites
          pane: root
          rowWidth: listColumn.width
        }
        SiteGroup {
          title: root.phrases ? root.phrases.t("apps.ungrouped") : ""
          sites: root.otherSites
          pane: root
          rowWidth: listColumn.width
        }
        SiteGroup {
          title: root.phrases ? root.phrases.t("apps.hiddenGroup") : ""
          sites: root.hiddenSites
          pane: root
          rowWidth: listColumn.width
        }
      }
    }
  }

  Rectangle {
    id: split
    anchors.left: root.stacked ? parent.left : listPane.right
    anchors.top: root.stacked ? listPane.bottom : parent.top
    width: root.stacked ? parent.width : 1
    height: root.stacked ? 1 : parent.height
    color: Qt.alpha(Commons.Color.popups.text, 0.12)
  }

  Item {
    id: detailPane
    anchors.top: root.stacked ? split.bottom : parent.top
    anchors.topMargin: root.stacked ? Style.space(12) : 0
    anchors.left: root.stacked ? parent.left : split.right
    anchors.leftMargin: root.stacked ? 0 : Style.space(16)
    anchors.right: parent.right
    anchors.bottom: parent.bottom

    Flickable {
      id: detailFlick
      anchors.fill: parent
  Connections {
        target: root
        function onHttpsArmChanged() { detailFlick.contentY = 0 }
      }
      contentWidth: width
      contentHeight: detailColumn.implicitHeight
      clip: true
      boundsBehavior: Flickable.StopAtBounds
      flickableDirection: Flickable.VerticalFlick
      interactive: contentHeight > height
      ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

      Column {
        id: detailColumn
        width: detailFlick.width
        spacing: Style.space(10)

        PlainText {
          visible: !root.inList && !root.quickStart
          width: parent.width
          wrapMode: Text.WordWrap
          text: {
            if (!root.phrases) return ""
            if (root.host && root.host.sitesKnown !== true) return root.phrases.t("apps.loading")
            return root.phrases.t("apps.choose")
          }
          color: Qt.darker(Commons.Color.popups.text, 1.25)
          font.pixelSize: Style.font.body
        }

        Rectangle {
          visible: root.quickStart && !root.inList
          width: parent.width
          radius: Style.cornerRadius
          color: Qt.alpha(Commons.Color.popups.text, 0.035)
          implicitHeight: quickColumn.implicitHeight + Style.space(24)
          height: implicitHeight

          Column {
            id: quickColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: Style.space(12)
            anchors.rightMargin: Style.space(12)
            anchors.topMargin: Style.space(12)
            spacing: Style.space(6)

            PlainText {
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.phrases ? root.phrases.t("apps.quickTitle") : ""
              font.pixelSize: Style.font.subtitle
              font.bold: true
            }
            PlainText {
              width: parent.width
              wrapMode: Text.WordWrap
              text: {
                if (!root.phrases || !root.host) return ""
                var roots = root.host.projectRoots
                return roots === 0 ? root.phrases.t("apps.quickNoRoot") : root.phrases.t("apps.quickLead")
              }
              font.pixelSize: Style.font.bodySmall
            }
            Flow {
              width: parent.width
              spacing: Style.space(8)

              Button {
                text: root.phrases ? root.phrases.t("apps.quickChoose") : ""
                bordered: false
                selected: true
                fontSize: Style.font.bodySmall
                enabled: root.host && !root.host.busy && !root.picking
                onClicked: root.startPick(root.host && root.host.projectRoots === 0 ? "root" : "link")
              }
              Button {
                text: root.phrases ? root.phrases.t("apps.quickCreate") : ""
                bordered: false
                fontSize: Style.font.bodySmall
                enabled: root.host && !root.host.busy
                onClicked: if (root.host) root.host.page = "start"
              }
              Button {
                text: root.phrases ? root.phrases.t("apps.quickLink") : ""
                bordered: false
                fontSize: Style.font.bodySmall
                enabled: root.host && !root.host.busy
                onClicked: root.openLinkForm()
              }
              Button {
                text: root.phrases ? root.phrases.t("apps.quickOpenRuntimes") : ""
                bordered: false
                fontSize: Style.font.bodySmall
                enabled: root.host && !root.host.busy
                onClicked: root.host.page = "php"
              }
              Button {
                text: root.phrases
                  ? root.phrases.t(root.quickStepsVisible ? "apps.quickHideSteps" : "apps.quickShowSteps")
                  : ""
                bordered: false
                fontSize: Style.font.caption
                enabled: root.host && !root.host.busy && !quickSettingsProc.running
                onClicked: root.setQuickStepsVisible(!root.quickStepsVisible)
              }
            }
            QuickStep {
              visible: root.quickStepsVisible
              number: "1"; label: root.phrases ? root.phrases.t("apps.quickStepFolder") : ""
            }
            QuickStep {
              visible: root.quickStepsVisible
              number: "2"; label: root.phrases ? root.phrases.t("apps.quickStepProject") : ""
            }
            QuickStep {
              visible: root.quickStepsVisible
              number: "3"; label: root.phrases ? root.phrases.t("apps.quickStepRuntime") : ""
            }
            QuickStep {
              visible: root.quickStepsVisible
              number: "4"; label: root.phrases ? root.phrases.t("apps.quickStepStart") : ""
            }
            QuickStep {
              visible: root.quickStepsVisible
              number: "5"; label: root.phrases ? root.phrases.t("apps.quickStepBrowser") : ""
            }
            PlainText {
              width: parent.width
              wrapMode: Text.WordWrap
              text: {
                var langs = root.host ? root.host.languages : []
                return root.runtimeLine()
              }
              color: Qt.darker(Commons.Color.popups.text, 1.25)
              font.pixelSize: Style.font.caption
            }
            PlainText {
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.phrases ? root.phrases.t("apps.quickOwns") : ""
              color: Qt.darker(Commons.Color.popups.text, 1.25)
              font.pixelSize: Style.font.caption
            }
            PlainText {
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.phrases ? root.phrases.t("apps.quickOptional") : ""
              color: Qt.darker(Commons.Color.popups.text, 1.25)
              font.pixelSize: Style.font.caption
            }
          }
        }

        PlainText {
          visible: root.inList
          width: parent.width
          text: root.current ? root.current.name : ""
          elide: Text.ElideRight
          font.pixelSize: Style.font.subtitle
          font.bold: true
        }

        PlainText {
          visible: root.inList && root.kindLabel(root.current) !== ""
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.kindLabel(root.current)
          color: Qt.darker(Commons.Color.popups.text, 1.25)
          font.pixelSize: Style.font.caption
        }

        PlainText {
          visible: root.currentVisible && root.healthText(root.current) !== ""
          text: {
            var finished = root.host ? root.host.finishedSite : ""
            return root.healthText(root.current)
          }
          color: {
            var finished = root.host ? root.host.finishedSite : ""
            if (root.current && finished === root.current.name && !root.siteRunning(root.current))
              return Commons.Color.warning
            return root.siteNeedsSetup(root.current) ? Commons.Color.accent
                   : (root.siteRunning(root.current) ? Commons.Color.accent : Qt.darker(Commons.Color.popups.text, 1.25))
          }
          font.pixelSize: Style.font.caption
        }

        PlainText {
          visible: root.inList && root.pathLine(root.current) !== ""
          width: parent.width
          text: root.pathLine(root.current)
          elide: Text.ElideMiddle
          color: Qt.darker(Commons.Color.popups.text, 1.25)
          font.pixelSize: Style.font.caption
        }

        Rectangle {
          visible: root.showDoctor
          width: parent.width
          radius: Style.cornerRadius
          color: Qt.alpha(Commons.Color.accent, 0.12)
          implicitHeight: setupColumn.implicitHeight + Style.space(20)
          height: implicitHeight

          Column {
            id: setupColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: Style.space(12)
            anchors.rightMargin: Style.space(12)
            anchors.topMargin: Style.space(10)
            spacing: Style.space(4)

            PlainText {
              text: root.phrases ? root.phrases.t("apps.doctorTitle") : ""
              font.pixelSize: Style.font.bodySmall
              font.bold: true
            }
            PlainText {
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.phrases ? root.phrases.t("apps.doctorNote") : "Yard found items to check. Choose an action below to change this project."
              color: Qt.darker(Commons.Color.popups.text, 1.35)
              font.pixelSize: Style.font.caption
            }
            PlainText {
              visible: root.folderMissing
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.phrases ? root.phrases.t("apps.missing") : ""
              color: Commons.Color.warning
              font.pixelSize: Style.font.bodySmall
            }
            PlainText {
              visible: root.startFailed
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.phrases ? root.phrases.t("apps.failedNext") : ""
              color: Commons.Color.warning
              font.pixelSize: Style.font.bodySmall
            }
            PlainText {
              visible: root.runtimeMissing(root.current) !== ""
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.runtimeMissing(root.current)
              color: Commons.Color.warning
              font.pixelSize: Style.font.bodySmall
            }
            Button {
              visible: root.runtimeMissing(root.current) !== ""
              text: root.phrases ? root.phrases.t("apps.openRuntime") : "Open runtime settings"
              bordered: false
              fontSize: Style.font.caption
              enabled: root.host && !root.host.busy && root.current
              onClicked: root.host.openRuntimeTool(root.current.askTool)
            }
            PlainText {
              visible: root.currentVisible && root.composerLine(root.current) !== ""
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.composerLine(root.current)
              font.pixelSize: Style.font.bodySmall
            }
            PlainText {
              visible: root.currentVisible && root.current.setupNpm === "npm install"
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.phrases ? root.phrases.t("apps.npmInstall") : ""
              font.pixelSize: Style.font.bodySmall
            }
            PlainText {
              visible: root.currentVisible && root.current.setupBuild === "npm run build"
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.phrases ? root.phrases.t("apps.npmBuild") : ""
              font.pixelSize: Style.font.bodySmall
            }
            Row {
              visible: root.currentVisible && root.current.setupComposer === "composer install"
              spacing: Style.space(4)
              Button {
                text: root.phrases ? root.phrases.t("apps.runComposer") : ""
                bordered: false
                fontSize: Style.font.caption
                enabled: root.host && !root.host.busy
                onClicked: root.host.startProjectAction(root.current.name, "composer")
              }
            }
            Row {
              visible: root.currentVisible && root.current.setupNpm === "npm install"
              spacing: Style.space(4)
              Button {
                text: root.phrases ? root.phrases.t("apps.runNpm") : ""
                bordered: false
                fontSize: Style.font.caption
                enabled: root.host && !root.host.busy
                onClicked: root.host.startProjectAction(root.current.name, "npm")
              }
            }
            Row {
              visible: root.currentVisible && root.current.setupBuild === "npm run build"
              spacing: Style.space(4)
              Button {
                text: root.phrases ? root.phrases.t("apps.runBuild") : ""
                bordered: false
                fontSize: Style.font.caption
                enabled: root.host && !root.host.busy
                onClicked: root.host.startProjectAction(root.current.name, "build")
              }
            }
            Button {
              visible: root.currentVisible && (root.needsSetup || root.startFailed)
              text: root.phrases
                    ? root.phrases.t(root.doctorUsesDevLog() ? "apps.viewDevLog" : "apps.viewSetupLog")
                    : ""
              bordered: false
              fontSize: Style.font.caption
              enabled: root.host && !root.host.busy
              onClicked: root.openProjectDoctorLog()
            }
            PlainText {
              visible: root.currentVisible && root.databaseSetupLine(root.current) !== ""
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.databaseSetupLine(root.current)
              font.pixelSize: Style.font.bodySmall
            }
            PlainText {
              visible: root.currentVisible && root.laravelBackend(root.current)
                       && root.databaseCanCheck(root.current)
                       && root.host
                       && root.host.setupCheckFor(root.current.name).status !== "pending"
                       && root.host.setupCheckFor(root.current.name).status !== "ready"
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.phrases ? root.phrases.t("apps.migrationCheckInfo") : ""
              color: Qt.darker(Commons.Color.popups.text, 1.35)
              font.pixelSize: Style.font.caption
            }
            Row {
              visible: root.currentVisible && (root.databaseCanCheck(root.current)
                         || root.databaseServiceNeeded(root.current))
              spacing: Style.space(4)

              Button {
                visible: root.databaseServiceNeeded(root.current)
                text: root.databaseServiceActionText(root.current)
                bordered: false
                fontSize: Style.font.caption
                enabled: root.host && !root.host.busy
                onClicked: root.host.setupDatabaseService(root.current.dbDriver)
              }
              Button {
                visible: root.current && root.laravelBackend(root.current) && root.databaseCanCheck(root.current)
                text: {
                  if (!root.host || !root.phrases || !root.current) return ""
                  var state = root.host.setupCheckFor(root.current.name).status
                  return state === "unchecked" ? root.phrases.t("apps.checkMigrations")
                    : root.phrases.t("apps.recheckMigrations")
                }
                bordered: false
                fontSize: Style.font.caption
                enabled: root.host && !root.host.busy
                onClicked: root.host.startMigrationCheck(root.current.name)
              }
              Button {
                visible: root.current && root.laravelBackend(root.current)
                         && root.host
                         && root.host.setupCheckFor(root.current.name).status === "pending"
                         && root.databaseCanCheck(root.current)
                text: root.phrases ? root.phrases.t("apps.runMigrations") : ""
                bordered: false
                fontSize: Style.font.caption
                enabled: root.host && !root.host.busy
                onClicked: root.host.startMigrations(root.current.name)
              }
            }
            PlainText {
              visible: root.current && root.laravelBackend(root.current) && root.host
                       && root.host.setupCheckFor(root.current.name).status === "pending"
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.phrases ? root.phrases.t("apps.migrationsSafety") : ""
              color: Qt.darker(Commons.Color.popups.text, 1.35)
              font.pixelSize: Style.font.caption
            }
          }
        }

        Flow {
          visible: root.currentVisible
          width: parent.width
          spacing: Style.space(2)

          Button {
            visible: root.current
                     && root.current.holds !== false
                     && !root.siteRunning(root.current)
                     && (root.current.hasFront === true || root.current.hasDev === true)
            text: root.phrases ? root.phrases.t("apps.start") : ""
            bordered: false
            selected: true
            enabled: root.host && !root.host.busy && root.runtimeMissing(root.current) === ""
            fontSize: Style.font.bodySmall
            onClicked: root.host.startDev(root.current.name)
          }
          Button {
            visible: root.current && root.current.holds !== false
            width: visible ? implicitWidth : 0
            text: root.phrases ? root.phrases.t("apps.browser") : ""
            bordered: false
            selected: true
            enabled: root.host && !root.host.busy && root.current && root.siteBrowsable(root.current)
            fontSize: Style.font.bodySmall
            onClicked: root.host.startOpen("browser")
          }
          Button {
            visible: root.current && root.currentVisible && root.current.holds !== false
                     && root.siteRunning(root.current)
                     && (root.current.devOwned === true || Number(root.current.port) > 0)
            width: visible ? implicitWidth : 0
            text: root.phrases ? root.phrases.t("apps.stop") : ""
            bordered: false
            enabled: root.host && !root.host.busy
            fontSize: Style.font.bodySmall
            onClicked: root.host.startDevStop()
          }
          Button {
            visible: root.current && root.current.holds !== false
            width: visible ? implicitWidth : 0
            text: root.phrases ? root.phrases.t("apps.editor") : ""
            bordered: false
            enabled: root.host && !root.host.busy && root.current
            fontSize: Style.font.bodySmall
            onClicked: root.host.startOpen("editor")
          }
          Button {
            visible: root.current && root.current.holds !== false
            width: visible ? implicitWidth : 0
            text: root.phrases ? root.phrases.t("apps.terminal") : ""
            bordered: false
            enabled: root.host && !root.host.busy && root.current
            fontSize: Style.font.bodySmall
            onClicked: root.host.startOpen("terminal")
          }
          Button {
            visible: root.current && root.current.holds !== false
            width: visible ? implicitWidth : 0
            text: root.phrases ? root.phrases.t("apps.folder") : ""
            bordered: false
            enabled: root.host && !root.host.busy && root.current
            fontSize: Style.font.bodySmall
            onClicked: root.host.startOpen("folder")
          }
        }

        Rectangle {
          visible: root.currentVisible
          width: parent.width
          radius: Style.cornerRadius
          color: Qt.alpha(Commons.Color.popups.text, 0.045)
          implicitHeight: aiColumn.implicitHeight + Style.space(20)
          height: implicitHeight

          Column {
            id: aiColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: Style.space(12)
            anchors.rightMargin: Style.space(12)
            anchors.topMargin: Style.space(10)
            spacing: Style.space(4)

            PlainText {
              text: root.phrases ? root.phrases.t("ai.title") : ""
              font.pixelSize: Style.font.bodySmall
              font.bold: true
            }
            PlainText {
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.phrases ? root.phrases.t("ai.help") : ""
              color: Qt.darker(Commons.Color.popups.text, 1.35)
              font.pixelSize: Style.font.caption
            }
            Button {
              text: root.phrases ? root.phrases.t("ai.show") : ""
              bordered: false
              fontSize: Style.font.caption
              enabled: root.host && !root.host.busy && !aiProc.running && root.current
              onClicked: root.showAiPreview()
            }
            PlainText {
              visible: root.aiPreview !== ""
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.aiPreview
              font.pixelSize: Style.font.caption
            }
            PlainText {
              visible: root.aiNotice !== ""
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.aiNotice
              color: Qt.darker(Commons.Color.popups.text, 1.25)
              font.pixelSize: Style.font.caption
            }
            Button {
              visible: root.aiPreview !== ""
              text: root.phrases ? root.phrases.t("ai.send") : ""
              bordered: false
              selected: true
              fontSize: Style.font.caption
              enabled: root.host && !root.host.busy && !aiProc.running && root.current
              onClicked: root.sendAiSummary()
            }
            PlainText {
              visible: root.aiAnswer !== ""
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.aiAnswer
              font.pixelSize: Style.font.bodySmall
            }
            PlainText {
              visible: root.aiSource !== ""
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.phrases ? root.phrases.t("ai.source").arg(root.aiSource) : ""
              color: Qt.darker(Commons.Color.popups.text, 1.35)
              font.pixelSize: Style.font.caption
            }
            Button {
              text: root.phrases ? root.phrases.t("ai.clear") : ""
              bordered: false
              fontSize: Style.font.caption
              enabled: root.host && !root.host.busy && !aiProc.running
              onClicked: root.clearAiSummary()
            }
          }
        }

        PlainText {
          visible: root.currentVisible
          width: parent.width
          text: root.phrases ? root.phrases.t("apps.detailsTitle") : ""
          color: Qt.darker(Commons.Color.popups.text, 1.35)
          font.pixelSize: Style.font.caption
        }

        Column {
          id: worktreeColumn
          visible: root.currentVisible && root.host && root.host.worktreesGit === true
                   && root.host.worktreesFor === (root.current ? root.current.name : "")
          width: parent.width
          spacing: Style.space(6)

          PlainText {
            text: root.phrases ? root.phrases.t("apps.worktreeTitle") : ""
            font.pixelSize: Style.font.bodySmall
            font.bold: true
          }
          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("apps.worktreeNote") : ""
            color: Qt.darker(Commons.Color.popups.text, 1.35)
            font.pixelSize: Style.font.caption
          }
          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("apps.worktreeRule") : ""
            color: Qt.darker(Commons.Color.popups.text, 1.35)
            font.pixelSize: Style.font.caption
          }
          PlainText {
            visible: {
              var rows = root.host ? root.host.worktreeRows : []
              var i
              for (i = 0; i < rows.length; i++) {
                if (rows[i] && rows[i].main !== true) return false
              }
              return true
            }
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("apps.worktreeEmpty") : ""
            color: Qt.darker(Commons.Color.popups.text, 1.25)
            font.pixelSize: Style.font.bodySmall
          }
          Repeater {
            model: root.host ? root.host.worktreeRows : []
            delegate: Column {
              required property var modelData
              width: worktreeColumn.width
              visible: modelData && modelData.main !== true
              spacing: Style.space(4)

              PlainText {
                width: parent.width
                elide: Text.ElideRight
                text: modelData && modelData.name ? modelData.name : ""
                font.pixelSize: Style.font.bodySmall
              }
              PlainText {
                visible: modelData && modelData.branch !== ""
                width: parent.width
                elide: Text.ElideMiddle
                text: modelData ? modelData.branch : ""
                color: Qt.darker(Commons.Color.popups.text, 1.25)
                font.pixelSize: Style.font.caption
              }
              PlainText {
                visible: modelData && modelData.recipe !== ""
                width: parent.width
                wrapMode: Text.WordWrap
                text: modelData ? modelData.recipe : ""
                color: Qt.darker(Commons.Color.popups.text, 1.25)
                font.pixelSize: Style.font.caption
              }
              PlainText {
                visible: modelData && modelData.setup !== ""
                width: parent.width
                wrapMode: Text.WordWrap
                text: modelData && root.phrases
                      ? root.phrases.t("apps.worktreeNotRun").arg(modelData.setup)
                      : ""
                color: Qt.darker(Commons.Color.popups.text, 1.25)
                font.pixelSize: Style.font.caption
              }
              Flow {
                width: parent.width
                spacing: Style.space(8)
                visible: root.worktreeArm === "" || root.worktreeArmName !== (modelData ? modelData.name : "")

                Button {
                  text: root.phrases ? root.phrases.t("apps.worktreeOpen") : ""
                  bordered: false
                  fontSize: Style.font.caption
                  enabled: root.host && !root.host.busy && modelData && modelData.site !== ""
                  onClicked: root.host.startWorktreeOpen(modelData.site)
                }
                Button {
                  text: root.phrases ? root.phrases.t("apps.worktreeStart") : ""
                  bordered: false
                  fontSize: Style.font.caption
                  enabled: root.host && !root.host.busy && modelData && modelData.site !== ""
                  onClicked: root.host.startWorktreeDev(modelData.site)
                }
                Button {
                  text: root.phrases ? root.phrases.t("apps.worktreeStop") : ""
                  bordered: false
                  fontSize: Style.font.caption
                  enabled: root.host && !root.host.busy && modelData && modelData.site !== ""
                  onClicked: root.host.startWorktreeStop(modelData.site)
                }
                Button {
                  text: root.phrases ? root.phrases.t("apps.worktreeRun") : ""
                  bordered: false
                  fontSize: Style.font.caption
                  visible: modelData && modelData.setup !== ""
                  enabled: root.host && !root.host.busy && modelData && modelData.name !== ""
                  onClicked: {
                    root.worktreeArm = "setup"
                    root.worktreeArmName = modelData.name
                  }
                }
                Button {
                  text: root.phrases ? root.phrases.t("apps.worktreeRemove") : ""
                  bordered: false
                  fontSize: Style.font.caption
                  enabled: root.host && !root.host.busy && modelData && modelData.name !== ""
                  onClicked: {
                    root.worktreeArm = "remove"
                    root.worktreeArmName = modelData.name
                  }
                }
              }
              Column {
                width: parent.width
                spacing: Style.space(4)
                visible: root.worktreeArm !== "" && root.worktreeArmName === (modelData ? modelData.name : "")

                PlainText {
                  width: parent.width
                  wrapMode: Text.WordWrap
                  text: root.worktreeArm === "setup"
                        ? (root.phrases ? root.phrases.t("apps.worktreeConfirmRun") : "")
                        : (root.phrases ? root.phrases.t("apps.worktreeConfirmRemove") : "")
                  color: Commons.Color.warning
                  font.pixelSize: Style.font.caption
                }
                Flow {
                  width: parent.width
                  spacing: Style.space(8)

                  Button {
                    text: root.worktreeArm === "setup"
                          ? (root.phrases ? root.phrases.t("apps.worktreeRun") : "")
                          : (root.phrases ? root.phrases.t("apps.worktreeRemove") : "")
                    bordered: false
                    selected: true
                    fontSize: Style.font.caption
                    enabled: root.host && !root.host.busy
                    onClicked: {
                      var mode = root.worktreeArm
                      var target = root.worktreeArmName
                      root.worktreeArm = ""
                      root.worktreeArmName = ""
                      if (!root.host) return
                      if (mode === "setup") root.host.startWorktreeSetup(target)
                      else root.host.startWorktreeRemove(target)
                    }
                  }
                  Button {
                    text: root.phrases ? root.phrases.t("apps.worktreeCancel") : ""
                    bordered: false
                    fontSize: Style.font.caption
                    onClicked: {
                      root.worktreeArm = ""
                      root.worktreeArmName = ""
                    }
                  }
                }
              }
            }
          }
          Flow {
            width: parent.width
            spacing: Style.space(8)

            TextField {
              id: worktreeBranch
              width: Math.min(parent.width, Style.space(220))
              placeholderText: root.phrases ? root.phrases.t("apps.worktreePlaceholder") : ""
              font.pixelSize: Style.font.bodySmall
            }
            TextField {
              id: worktreeSetup
              width: Math.min(parent.width, Style.space(220))
              placeholderText: root.phrases ? root.phrases.t("apps.worktreeSetupPlaceholder") : ""
              font.pixelSize: Style.font.bodySmall
            }
          }
          Flow {
            width: parent.width
            spacing: Style.space(8)

            Button {
              text: root.phrases ? root.phrases.t("apps.worktreeShared") : ""
              bordered: false
              selected: root.worktreeDb === "shared"
              fontSize: Style.font.caption
              onClicked: root.worktreeDb = "shared"
            }
            Button {
              text: root.phrases ? root.phrases.t("apps.worktreeFresh") : ""
              bordered: false
              selected: root.worktreeDb === "fresh"
              fontSize: Style.font.caption
              onClicked: root.worktreeDb = "fresh"
            }
            Button {
              text: root.phrases ? root.phrases.t("apps.worktreeCopy") : ""
              bordered: false
              selected: root.worktreeDb === "copy"
              fontSize: Style.font.caption
              onClicked: root.worktreeDb = "copy"
            }
            Button {
              text: root.phrases ? root.phrases.t("apps.worktreeCreate") : ""
              bordered: false
              selected: true
              fontSize: Style.font.bodySmall
              enabled: root.host && !root.host.busy && root.current
              onClicked: root.host.startWorktreeCreate(root.current.name, worktreeBranch.text, root.worktreeDb, worktreeSetup.text)
            }
          }
        }

        Column {
          visible: root.inList
          width: parent.width
          spacing: Style.space(2)

          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("apps.domainLine").arg(root.domainValue(root.current)) : ""
            color: root.current && root.current.holds === false ? Commons.Color.warning : Qt.darker(Commons.Color.popups.text, 1.25)
            font.pixelSize: Style.font.caption
          }
          Column {
            id: httpsColumn
            visible: root.currentVisible && root.current && root.current.holds !== false && root.current.hasFront === true
            width: parent.width
            spacing: Style.space(4)

            PlainText {
              width: parent.width
              wrapMode: Text.WordWrap
              text: {
                var site = root.current ? root.current.name : ""
                var forName = root.host ? root.host.httpsFor : ""
                var on = root.host ? root.host.httpsOn : false
                var http = root.host ? root.host.httpsHttp : false
                var cert = root.host ? root.host.httpsCert : ""
                var trouble = root.host ? root.host.httpsTrouble : ""
                if (!root.phrases) return ""
                if (forName !== site) return root.phrases.t("apps.httpsReading")
                if (trouble !== "") return trouble
                if (!http) return root.phrases.t("apps.httpsNotFront")
                if (on) return root.phrases.t("apps.httpsOn")
                if (cert === "ready") return root.phrases.t("apps.httpsCertReady")
                return root.phrases.t("apps.httpsOff")
              }
              color: {
                var site = root.current ? root.current.name : ""
                var forName = root.host ? root.host.httpsFor : ""
                var trouble = root.host ? root.host.httpsTrouble : ""
                var http = root.host ? root.host.httpsHttp : false
                if (forName === site && (trouble !== "" || !http)) return Commons.Color.warning
                return Qt.darker(Commons.Color.popups.text, 1.25)
              }
              font.pixelSize: Style.font.caption
            }
            PlainText {
              width: parent.width
              wrapMode: Text.WordWrap
              visible: {
                var site = root.current ? root.current.name : ""
                var forName = root.host ? root.host.httpsFor : ""
                var on = root.host ? root.host.httpsOn : false
                return on && forName === site
              }
              text: root.phrases ? root.phrases.t("apps.httpsOnly") : ""
              color: Qt.darker(Commons.Color.popups.text, 1.25)
              font.pixelSize: Style.font.caption
            }
            Button {
              visible: root.httpsArm === "" && !(root.host && root.host.httpsOn === true && root.host.httpsFor === (root.current ? root.current.name : ""))
              text: root.phrases ? root.phrases.t("apps.httpsTurnOn") : ""
              bordered: false
              fontSize: Style.font.caption
              enabled: {
                var site = root.current ? root.current.name : ""
                var forName = root.host ? root.host.httpsFor : ""
                var http = root.host ? root.host.httpsHttp : false
                return root.host && !root.host.busy && http && forName === site
              }
              onClicked: root.httpsArm = "on"
            }
            Button {
              visible: root.httpsArm === "" && root.host && root.host.httpsOn === true && root.host.httpsFor === (root.current ? root.current.name : "")
              text: root.phrases ? root.phrases.t("apps.httpsTurnOff") : ""
              bordered: false
              fontSize: Style.font.caption
              enabled: root.host && !root.host.busy
              onClicked: root.httpsArm = "off"
            }
            Column {
              id: httpsConfirm
              visible: root.httpsArm !== ""
              width: parent.width
              spacing: Style.space(6)

              PlainText {
                width: parent.width
                wrapMode: Text.WordWrap
                text: {
                  var site = root.current ? root.current.name : ""
                  var trust = root.host ? root.host.httpsTrust : false
                  if (!root.phrases) return ""
                  if (root.httpsArm === "off") return root.phrases.t("apps.httpsConfirmOff")
                  if (trust) return root.phrases.t("apps.httpsConfirmTrust").arg(site)
                  return root.phrases.t("apps.httpsConfirmKnown").arg(site)
                }
                font.pixelSize: Style.font.bodySmall
              }
              Flow {
                width: parent.width
                spacing: Style.space(8)

                Button {
                  text: root.httpsArm === "off"
                        ? (root.phrases ? root.phrases.t("apps.httpsStop") : "")
                        : (root.phrases ? root.phrases.t("apps.httpsUse") : "")
                  bordered: false
                  selected: true
                  fontSize: Style.font.bodySmall
                  enabled: root.host && !root.host.busy && root.current
                  onClicked: {
                    var mode = root.httpsArm
                    var site = root.current ? root.current.name : ""
                    root.httpsArm = ""
                    if (root.host) root.host.startHttps(site, mode)
                  }
                }
                Button {
                  text: root.phrases ? root.phrases.t("apps.httpsCancel") : ""
                  bordered: false
                  fontSize: Style.font.bodySmall
                  onClicked: root.httpsArm = ""
                }
              }
            }
          }
          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("apps.runtimeLine").arg(root.runtimeValue(root.current)) : ""
            color: Qt.darker(Commons.Color.popups.text, 1.25)
            font.pixelSize: Style.font.caption
          }
          PlainText {
            visible: root.runtimeMissing(root.current) !== ""
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.runtimeMissing(root.current)
            color: Commons.Color.warning
            font.pixelSize: Style.font.caption
          }
          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("apps.serverLine").arg(root.serverValue(root.current)) : ""
            color: Qt.darker(Commons.Color.popups.text, 1.25)
            font.pixelSize: Style.font.caption
          }
          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("apps.portLine").arg(root.portValue(root.current)) : ""
            color: Qt.darker(Commons.Color.popups.text, 1.25)
            font.pixelSize: Style.font.caption
          }
          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("apps.processLine").arg(root.processValue(root.current)) : ""
            color: Qt.darker(Commons.Color.popups.text, 1.25)
            font.pixelSize: Style.font.caption
          }
        }

        Flow {
          id: addressRow
          visible: root.currentVisible && root.addressText(root.current) !== ""
          width: parent.width
          spacing: Style.space(8)

          Button {
            id: addressButton
            text: root.addressText(root.current)
            bordered: false
            fontSize: Style.font.bodySmall
            enabled: root.host && !root.host.busy && root.siteBrowsable(root.current)
            onClicked: root.host.startOpen("browser")
          }

          Item {
            visible: root.currentVisible && root.current.hasFront === true && root.current.port === 0
            width: visible ? notRunningLabel.implicitWidth : 0
            height: addressButton.implicitHeight

            PlainText {
              id: notRunningLabel
              anchors.verticalCenter: parent.verticalCenter
              text: root.phrases ? root.phrases.t("apps.notRunning") : ""
              color: Qt.darker(Commons.Color.popups.text, 1.35)
              font.pixelSize: Style.font.caption
            }
          }
        }

        Column {
          id: aliasColumn
          visible: root.currentVisible && root.current && root.current.holds !== false && root.current.hasFront === true
          width: parent.width
          spacing: Style.space(4)

          PlainText {
            text: root.phrases ? root.phrases.t("apps.aliasTitle") : ""
            font.pixelSize: Style.font.bodySmall
            font.bold: true
          }
          Repeater {
            model: root.current && root.current.aliases ? root.current.aliases : []
            delegate: Row {
              required property var modelData
              width: aliasColumn.width
              spacing: Style.space(6)

              PlainText {
                width: parent.width - aliasRemove.implicitWidth - Style.space(6)
                wrapMode: Text.WordWrap
                text: {
                  if (!root.phrases || !modelData) return ""
                  if (modelData.heldBy && modelData.heldBy !== "")
                    return root.phrases.t("apps.aliasHeld").arg(modelData.name).arg(modelData.heldBy)
                  return root.phrases.t("apps.url").arg(modelData.name)
                }
                color: modelData && modelData.heldBy && modelData.heldBy !== ""
                       ? Commons.Color.warning
                       : Qt.darker(Commons.Color.popups.text, 1.25)
                font.pixelSize: Style.font.caption
              }
              Button {
                id: aliasRemove
                text: root.phrases ? root.phrases.t("apps.aliasRemove") : ""
                bordered: false
                fontSize: Style.font.caption
                enabled: root.host && !root.host.busy && root.current
                onClicked: root.host.startAliasRemove(root.current.name, modelData.name)
              }
            }
          }
          Flow {
            width: parent.width
            spacing: Style.space(8)

            TextField {
              id: aliasField
              width: Math.min(parent.width, Style.space(220))
              placeholderText: root.phrases ? root.phrases.t("apps.aliasPlaceholder") : ""
              font.pixelSize: Style.font.bodySmall
              onAccepted: root.submitAlias()
            }
            Button {
              text: root.phrases ? root.phrases.t("apps.aliasAdd") : ""
              bordered: false
              selected: true
              fontSize: Style.font.bodySmall
              enabled: root.host && !root.host.busy && root.current
              onClicked: root.submitAlias()
            }
          }
          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("apps.aliasNote") : ""
            color: Qt.darker(Commons.Color.popups.text, 1.35)
            font.pixelSize: Style.font.caption
          }
          PlainText {
            visible: root.host && String(root.host.trouble).indexOf(".test is held by ") >= 0
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.host ? root.host.trouble : ""
            color: Commons.Color.warning
            font.pixelSize: Style.font.bodySmall
          }
        }

        PlainText {
          visible: root.currentVisible && root.current.devKind === "ts"
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.phrases ? root.phrases.t("apps.httpsVite") : ""
          color: Qt.darker(Commons.Color.popups.text, 1.25)
          font.pixelSize: Style.font.bodySmall
        }

        PlainText {
          visible: root.currentVisible && root.current.hasFront !== true && root.current.hasDev !== true
                   && root.siteLang(root.current) === "php"
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.phrases ? root.phrases.t("apps.noFront") : ""
          color: Qt.darker(Commons.Color.popups.text, 1.35)
          font.pixelSize: Style.font.bodySmall
        }

        PlainText {
          visible: root.currentVisible && root.current.hasDev === true
                   && !(Number(root.current.devPort) > 0) && !root.siteRunning(root.current)
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.devIdleText(root.current)
          color: Qt.darker(Commons.Color.popups.text, 1.35)
          font.pixelSize: Style.font.bodySmall
        }

        PlainText {
          visible: root.currentVisible && root.current.devWildcard === true
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.phrases ? root.phrases.t("apps.devWildcard") : ""
          color: Commons.Color.accent
          font.pixelSize: Style.font.bodySmall
        }

        Row {
          visible: root.inList
          spacing: Style.space(2)

          Button {
            id: favoriteButton
            visible: root.inList && root.current.missing !== true && root.current.holds !== false
            width: visible ? implicitWidth : 0
            text: root.current && root.current.favorite
                  ? (root.phrases ? root.phrases.t("apps.unstar") : "")
                  : (root.phrases ? root.phrases.t("apps.star") : "")
            bordered: false
            selected: root.current && root.current.favorite
            fontSize: Style.font.bodySmall
            enabled: root.host && !root.host.busy
            onClicked: root.host.startStar()
          }
          Button {
            id: hideButton
            visible: root.current && root.current.holds !== false
                     && (root.current.hidden === true || root.current.missing !== true)
            width: visible ? implicitWidth : 0
            text: root.current && root.current.hidden
                  ? (root.phrases ? root.phrases.t("apps.show") : "")
                  : (root.phrases ? root.phrases.t("apps.hide") : "")
            bordered: false
            fontSize: Style.font.bodySmall
            enabled: root.host && !root.host.busy
            onClicked: root.current && root.current.hidden ? root.host.startShow() : root.host.startHide()
          }
          Button {
            id: unlinkButton
            visible: root.current && root.current.linked === true && root.current.holds !== false
            width: visible ? implicitWidth : 0
            text: root.phrases ? root.phrases.t("apps.unlink") : ""
            bordered: false
            fontSize: Style.font.bodySmall
            enabled: root.host && !root.host.busy
            onClicked: root.host.startUnlink()
          }
        }

        Column {
          id: langColumn
          visible: root.currentVisible && root.current.holds !== false
          width: parent.width
          spacing: Style.space(4)
          property string tool: root.siteLang(root.current)

          LanguageRow {
            width: parent.width
            compact: true
            showTitle: true
            showRule: false
            host: root.host
            strings: root.host ? root.host.phrases : null
            toolId: langColumn.tool
            projectScope: true
            releases: []
            fallbackLabel: root.languageField(langColumn.tool, "label")
            fallbackRole: root.languageField(langColumn.tool, "role")
            pinned: {
              var chosen = root.siteTool(langColumn.tool)
              return chosen ? chosen.from === "project" : false
            }
            active: {
              var chosen = root.siteTool(langColumn.tool)
              if (chosen && chosen.version !== "") return chosen.version
              var lang = root.language(langColumn.tool)
              return root.languageField(langColumn.tool, "active")
            }
            source: {
              var chosen = root.siteTool(langColumn.tool)
              if (!chosen) {
                var source = root.languageField(langColumn.tool, "source")
                return source !== "" ? source : "none"
              }
              return chosen.from === "project" ? "mise" : "global"
            }
            systemVersion: root.languageField(langColumn.tool, "system")
            installed: root.languageInstalled(langColumn.tool)
          }

          PlainText {
            visible: langColumn.tool === "php" && root.current && root.current.phpWants !== ""
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.current && root.phrases ? root.phrases.t("card.phpWants").arg(root.current.phpWants) : ""
            color: Qt.darker(Commons.Color.popups.text, 1.35)
            font.pixelSize: Style.font.caption
          }
          PlainText {
            visible: langColumn.tool === "php" && root.current && root.current.phpServing !== ""
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.current && root.phrases ? root.phrases.t("card.sitePhp").arg(root.current.phpServing) : ""
            color: Qt.darker(Commons.Color.popups.text, 1.35)
            font.pixelSize: Style.font.caption
          }
          PlainText {
            visible: langColumn.tool === "node" && root.current && root.current.nodeWants !== ""
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.current && root.phrases ? root.phrases.t("card.nodeWants").arg(root.current.nodeWants) : ""
            color: Qt.darker(Commons.Color.popups.text, 1.35)
            font.pixelSize: Style.font.caption
          }
          PlainText {
            visible: langColumn.tool === "node" && root.current && root.current.nvmrc !== ""
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.current && root.phrases ? root.phrases.t("card.nvmrc").arg(root.current.nvmrc) : ""
            color: Qt.darker(Commons.Color.popups.text, 1.35)
            font.pixelSize: Style.font.caption
          }
          PlainText {
            visible: root.current && root.current.askFile === "node-version"
                     && root.current.askVersion !== ""
                     && langColumn.tool === root.current.askTool
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.current && root.phrases ? root.phrases.t("card.nodeVersion").arg(root.current.askVersion) : ""
            color: Qt.darker(Commons.Color.popups.text, 1.35)
            font.pixelSize: Style.font.caption
          }
          PlainText {
            visible: root.current && root.current.askFile === "tool-versions"
                     && root.current.askVersion !== ""
                     && langColumn.tool === root.current.askTool
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.current && root.phrases ? root.phrases.t("card.toolVersions").arg(root.current.askVersion) : ""
            color: Qt.darker(Commons.Color.popups.text, 1.35)
            font.pixelSize: Style.font.caption
          }
          PlainText {
            visible: langColumn.tool === "rust" && root.current && root.current.rustWants !== ""
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.current && root.phrases ? root.phrases.t("card.rustWants").arg(root.current.rustWants) : ""
            color: Qt.darker(Commons.Color.popups.text, 1.35)
            font.pixelSize: Style.font.caption
          }

          Column {
            id: stackColumn
            visible: root.current && root.current.stack && root.current.stack.length > 0
            width: parent.width
            spacing: Style.space(10)

            PlainText {
              text: root.phrases ? root.phrases.t("stack.heading") : ""
              font.pixelSize: Style.font.bodySmall
              font.bold: true
            }

            Repeater {
              model: root.current && root.current.stack ? root.current.stack : []
              delegate: Column {
                width: stackColumn.width
                spacing: Style.space(2)
                visible: stackName !== ""

                readonly property string stackId: modelData && modelData.id ? String(modelData.id) : ""
                readonly property string stackName: {
                  if (!root.phrases || stackId === "") return ""
                  var key = "stack." + stackId
                  var label = root.phrases.t(key)
                  return label && label !== key ? label : ""
                }
                readonly property string stackAbout: {
                  if (!root.phrases || stackId === "") return ""
                  var key = "stack.about." + stackId
                  var label = root.phrases.t(key)
                  return label && label !== key ? label : ""
                }
                readonly property string stackVersion: {
                  if (!root.phrases || !modelData) return ""
                  var version = String(modelData.version || "")
                  var from = String(modelData.from || "")
                  if (version === "") return ""
                  if (from === "lock") return root.phrases.t("stack.version").arg(version)
                  if (from === "ask") return root.phrases.t("stack.asks").arg(version)
                  return ""
                }

                PlainText {
                  width: parent.width
                  text: stackName
                  elide: Text.ElideRight
                  font.pixelSize: Style.font.body
                }
                PlainText {
                  visible: stackVersion !== ""
                  width: parent.width
                  wrapMode: Text.WordWrap
                  text: stackVersion
                  color: Qt.darker(Commons.Color.popups.text, 1.35)
                  font.pixelSize: Style.font.caption
                }
                PlainText {
                  visible: stackAbout !== ""
                  width: parent.width
                  wrapMode: Text.WordWrap
                  text: stackAbout
                  color: Qt.darker(Commons.Color.popups.text, 1.35)
                  font.pixelSize: Style.font.caption
                }
              }
            }
          }
        }
      }
    }
  }

  Component.onCompleted: root.loadQuickSettings()

  component QuickStep: Row {
    id: quickStep
    required property string number
    required property string label
    width: parent ? parent.width : 0
    height: visible ? implicitHeight : 0
    spacing: Style.space(8)

    Rectangle {
      width: Style.space(22)
      height: Style.space(22)
      radius: Style.space(7)
      color: Qt.alpha(Commons.Color.accent, 0.18)
      PlainText {
        anchors.centerIn: parent
        text: quickStep.number
        font.pixelSize: Style.font.caption
        font.bold: true
        color: Commons.Color.accent
      }
    }

    PlainText {
      width: parent.width - Style.space(30)
      wrapMode: Text.WordWrap
      text: quickStep.label
      font.pixelSize: Style.font.bodySmall
    }
  }

  component SiteGroup: Column {
    id: group
    required property string title
    required property var sites
    required property var pane
    required property real rowWidth
    width: rowWidth
    visible: sites.length > 0
    spacing: Style.space(2)

    Item {
      width: 1
      height: Style.space(10)
    }

    PlainText {
      text: group.title
      font.pixelSize: Style.font.caption
      color: Qt.darker(Commons.Color.popups.text, 1.35)
    }

    Repeater {
      model: group.sites
      delegate: SiteRow { pane: group.pane; rowWidth: group.rowWidth }
    }
  }

  component SiteRow: Item {
    id: row
    required property var modelData
    required property var pane
    required property real rowWidth
    width: rowWidth
    height: Style.space(52)

    readonly property bool chosen: pane.host && pane.host.selectedSite === (modelData.select || modelData.name)
    readonly property bool showSetup: pane.siteNeedsSetup(modelData)
    readonly property bool running: pane.siteRunning(modelData)
    opacity: modelData && modelData.hidden === true ? 0.55 : 1

    Rectangle {
      anchors.fill: parent
      radius: Style.cornerRadius
      color: row.chosen
            ? Commons.Color.menu.selectedBackground
            : (rowHit.containsMouse ? Qt.alpha(Commons.Color.popups.text, 0.06) : "transparent")
    }

    Rectangle {
      id: mark
      x: Style.space(8)
      anchors.verticalCenter: parent.verticalCenter
      width: Style.space(28)
      height: Style.space(28)
      radius: Style.space(8)
      color: Qt.alpha(Commons.Color.accent, 0.18)

      PlainText {
        anchors.centerIn: parent
        text: pane.letter(row.modelData ? row.modelData.name : "")
        font.bold: true
        font.pixelSize: Style.font.bodySmall
        color: row.chosen ? Commons.Color.menu.selectedText : Commons.Color.popups.text
      }
    }

    Column {
      anchors.left: mark.right
      anchors.leftMargin: Style.space(8)
      anchors.right: parent.right
      anchors.rightMargin: Style.space(8)
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(1)

      PlainText {
        width: parent.width
        text: row.modelData ? row.modelData.name : ""
        elide: Text.ElideRight
        font.pixelSize: Style.font.body
        font.bold: row.chosen
        color: row.chosen ? Commons.Color.menu.selectedText : Commons.Color.popups.text
      }
      PlainText {
        width: parent.width
        text: {
          var finished = pane.host ? pane.host.finishedSite : ""
          return pane.listSubtitle(row.modelData)
        }
        elide: Text.ElideRight
        font.pixelSize: Style.font.caption
        color: {
          var finished = pane.host ? pane.host.finishedSite : ""
          if (row.modelData && finished === row.modelData.name && !pane.siteRunning(row.modelData))
            return Commons.Color.warning
          return row.showSetup || row.running
                 ? Commons.Color.accent
                 : Qt.darker(Commons.Color.popups.text, 1.35)
        }
      }
    }

    MouseArea {
      id: rowHit
      anchors.fill: parent
      hoverEnabled: true
      onClicked: pane.choose(row.modelData.select || row.modelData.name)
    }
  }

  Timer {
    id: sitesRefreshTimer
    // Keep idle scanning cheap; tighten the loop only while Yard is waiting
    // for a server start/stop transition.
    interval: root.host && (root.host.busyKind === "dev" || root.host.busyKind === "dev-stop")
              ? 1500 : 15000
    repeat: true
    running: root.visible && root.host && root.host.page === "apps"
    onRunningChanged: {
      if (!running || !root.host) return
      root.host.refreshSites()
    }
    onTriggered: {
      if (root.host) root.host.refreshSites()
    }
  }

  Timer {
    id: pickTimer
    interval: 130000
    repeat: false
    onTriggered: root.abandonPick()
  }

  Process {
    id: pickProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.finishPick(text)
    }
  }

  Process {
    id: rootProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.finishRoot(text)
    }
  }

  Process {
    id: quickSettingsProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyQuickSettings(text)
    }
  }

  function showAiPreview() {
    if (!host || !current || aiProc.running) return
    aiStep = "preview"
    aiNotice = ""
    aiProc.command = [host.yardProgram(), "ai", "preview", String(current.name)]
    aiProc.running = true
  }

  function sendAiSummary() {
    if (!host || !current || aiPreview === "" || aiProc.running) return
    aiStep = "ask"
    aiProc.command = [host.yardProgram(), "ai", "ask", String(current.name), "--send"]
    aiProc.running = true
  }

  function clearAiSummary() {
    if (!host || aiProc.running) return
    aiStep = "clear"
    aiProc.command = [host.yardProgram(), "ai", "clear"]
    aiProc.running = true
  }

  function applyAi(raw) {
    var data
    var preview
    try { data = JSON.parse(String(raw || "")) } catch (e) { data = null }
    if (!data || data.ok !== true) {
      aiNotice = data && data.error && host ? host.plain(data.error) : (phrases ? phrases.t("ai.failed") : "")
      return
    }
    if (aiStep === "preview" || aiStep === "ask") {
      preview = data.preview || {}
      aiEnabled = data.enabled === true
      aiProvider = String(data.provider || "")
      aiPreview = JSON.stringify(preview)
      if (aiStep === "ask") {
        aiAnswer = String(data.text || "")
        aiSource = String(data.source || "")
        aiNotice = data.leavesMachine === true
            ? (phrases ? phrases.t("ai.sent") : "")
            : (phrases ? phrases.t("ai.localDone") : "")
      } else if (!data.enabled) {
        aiAnswer = ""
        aiSource = ""
        aiNotice = phrases ? phrases.t("ai.off") : ""
      } else if (data.leavesMachine === true) {
        aiAnswer = ""
        aiSource = ""
        aiNotice = phrases ? phrases.t("ai.leaves") : ""
      } else {
        aiAnswer = ""
        aiSource = ""
        aiNotice = phrases ? phrases.t("ai.stays") : ""
      }
      return
    }
    aiAnswer = ""
    aiSource = ""
    aiNotice = phrases ? phrases.t("ai.cleared") : ""
  }

  Process {
    id: aiProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyAi(text)
    }
  }
}
