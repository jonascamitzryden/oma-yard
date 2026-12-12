import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

// Shared Yard state for the bar card and the standalone window.
Item {
  id: root

  property bool previewMode: false
  property string phpLabel: "PHP"
  property bool statusReady: false
  property bool miseReady: false
  property bool busy: false
  property string busyName: ""
  property string busyVersion: ""
  property string busyKind: ""
  property string jobState: "idle"
  property string jobOperation: ""
  property string jobTarget: ""
  property double jobStartedAt: 0
  property int jobExitCode: -1
  readonly property bool jobCancellable: jobState === "running" && jobOperation === "create"
  property string notice: ""
  property string trouble: ""
  property var languages: []
  property var sites: []
  readonly property bool sitesLoading: sitesProc.running
  property bool sitesKnown: false
  property int projectRoots: -1
  property string finishedSite: ""
  property string selectedSite: ""
  property bool scopeChosen: false
  property string page: "apps"
  property string query: ""
  signal focusSearch()
  property string selectedService: "mailpit"
  property var services: []
  property bool servicesReady: false
  property bool port3306: false
  property var serviceLogs: []
  property bool serviceLogsLocked: false
  property string serviceLogsFor: ""
  property var logs: []
  property bool logsReady: false
  property string selectedLog: ""
  property string logPlace: ""
  property string logGroup: ""
  property var logLines: []
  property bool logOwned: false
  property bool logExists: false
  property bool logLocked: false
  property string logFor: ""
  property bool logBusy: false
  property var dumpSites: []
  property bool dumpsReady: false
  property string selectedDumpSite: ""
  property string dumpsFor: ""
  property var dumpRows: []
  property string selectedDump: ""
  property string dumpsPending: ""
  property bool dumpBusy: false
  property string httpsFor: ""
  property bool httpsOn: false
  property bool httpsHttp: false
  property string httpsCert: ""
  property bool httpsTrusted: false
  property bool httpsTrust: false
  property string httpsTrouble: ""
  property string worktreesFor: ""
  property bool worktreesGit: false
  property var worktreeRows: []
  property string requestedRuntime: ""
  property var phpini: ({ memory: "", upload: "", post: "", ini: "", version: "" })
  property bool phpReady: false
  property bool phpRefreshPending: false
  property var xdebugVersions: []
  property bool xdebugBusy: false
  property string xdebugError: ""
  property bool sitesRefreshPending: false
  property double runModalUntil: 0
  property var releaseLists: ({})
  property string jobOut: ""
  property bool createCli: true
  property bool createInfoReady: false
  property var createKinds: []
  property var createTools: ({})
  property string createProjectRoot: ""
  property string createProjectRootDisplay: ""
  property var setupChecks: ({})
  property var updateCheckResult: null

  signal dismissed()

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }
  readonly property var phrases: strings

  readonly property string busyLine: {
    if (!busy || busyName === "") return ""
    if (busyKind === "releases") return strings.t("card.fetching").arg(busyName)
    if (busyKind === "open") return strings.t("card.opening").arg(busyName)
    if (busyKind === "dev") return strings.t("card.starting").arg(busyName)
    if (busyKind === "dev-stop") return strings.t("card.stopping").arg(busyName)
    if (busyKind === "service") return strings.t("card.serviceBusy").arg(busyName)
    if (busyKind === "service-restart") return strings.t("svc.restarting").arg(busyName)
    if (busyKind === "service-install") return strings.t("svc.installing").arg(busyName)
    if (busyKind === "service-remove") return strings.t("svc.removing").arg(busyName)
    if (busyKind === "service-db") return strings.t("svc.creatingDb").arg(busyName)
    if (busyKind === "setup-check") return strings.t("apps.checkingMigrations").arg(busyName)
    if (busyKind === "migrate") return strings.t("apps.openingMigrationTerminal").arg(busyName)
    if (busyKind === "project-action") return strings.t("apps.openingProjectTerminal").arg(busyName)
    if (busyKind === "star") return ""
    if (busyKind === "install") return strings.t("card.installing").arg(busyName).arg(busyVersion)
    if (busyKind === "lang-add") return strings.t("lang.adding").arg(busyName)
    if (busyKind === "remove") return strings.t("card.removing").arg(busyName).arg(busyVersion)
    if (busyKind === "update") return strings.t("card.updating").arg(busyName).arg(busyVersion)
    if (busyKind === "phpini") return strings.t("card.phpSaving").arg(busyVersion)
    if (busyKind === "create") return strings.t("start.creating").arg(busyName)
    if (busyKind === "create-cancel") return strings.t("start.cancelling").arg(busyName)
    if (busyKind === "cli-install") return strings.t("start.installingCli")
    if (busyKind === "link") return strings.t("apps.adding").arg(busyName)
    if (busyKind === "hide") return strings.t("apps.hiding").arg(busyName)
    if (busyKind === "show") return strings.t("apps.showing").arg(busyName)
    if (busyKind === "unlink") return strings.t("apps.removing").arg(busyName)
    if (busyKind === "https") return strings.t("apps.httpsWorking").arg(busyName)
    if (busyKind === "worktree") return strings.t("apps.worktreeWorking").arg(busyName)
    return strings.t("card.working").arg(busyName).arg(busyVersion)
  }

  function close() { dismissed() }

  function cyclePage(delta) {
    var order = ["start", "apps", "services", "logs", "dumps", "php", "settings"]
    var index = 0
    for (var i = 0; i < order.length; i++) {
      if (order[i] === page) index = i
    }
    var next = index + delta
    while (next < 0) next += order.length
    while (next >= order.length) next -= order.length
    page = order[next]
  }

  function yardProgram() {
    var path = Qt.resolvedUrl("bin/yard").toString()
    if (path.startsWith("file://")) path = decodeURIComponent(path.substring(7))
    return path
  }

  function cleanVersion(value) {
    var text = String(value || "")
    return /^(latest|lts|[0-9]+(\.[0-9]+){0,3})$/.test(text) ? text : ""
  }

  function cleanName(value) {
    var text = String(value || "")
    if (text.indexOf("..") >= 0) return ""
    return /^[A-Za-z0-9][A-Za-z0-9._-]{0,80}$/.test(text) ? text : ""
  }

  function cleanCreateName(value) {
    var text = String(value || "")
    return /^[A-Za-z][A-Za-z0-9-]{0,80}$/.test(text) ? text : ""
  }

  function cleanDbName(value) {
    var text = String(value || "")
    return /^[A-Za-z][A-Za-z0-9_]{0,62}$/.test(text) ? text : ""
  }

  function createKindOk(kind) {
    var id = String(kind || "")
    for (var i = 0; i < createKinds.length; i++)
      if (createKinds[i].id === id) return true
    return false
  }

  function createKindReady(kind) {
    if (!createInfoReady) return false
    for (var i = 0; i < createKinds.length; i++) {
      if (createKinds[i].id !== String(kind || "")) continue
      for (var j = 0; j < createKinds[i].requirements.length; j++) {
        var tool = createTools[createKinds[i].requirements[j]]
        if (!tool || tool.ready !== true) return false
      }
      return true
    }
    return false
  }

  function cleanPath(value) {
    var text = String(value || "")
    if (text.indexOf("..") >= 0) return ""
    return /^\/[^<>&\u0000-\u001f\u007f]+$/.test(text) ? text : ""
  }

  function scopedName() {
    return commandSite()
  }

  function cleanAskTool(value) {
    var text = cleanId(value)
    if (text === "php" || text === "node" || text === "go" || text === "rust") return text
    return ""
  }

  function cleanAskFile(value) {
    var text = String(value || "")
    if (text === "nvmrc" || text === "node-version" || text === "tool-versions" || text === "pin")
      return text
    return ""
  }

  function cleanConstraint(value) {
    var text = String(value || "")
    return /^[0-9.^| >=<~*xX-]{1,40}$/.test(text) ? text : ""
  }

  function cleanCommand(value) {
    var text = String(value || "")
    if (text === "composer install" || text === "npm install" || text === "npm run build") return text
    return ""
  }

  function cleanPackage(value) {
    var text = String(value || "")
    if (text.indexOf("..") >= 0) return ""
    return /^[a-z0-9][a-z0-9._-]*\/[a-z0-9][a-z0-9._-]*$/.test(text) ? text : ""
  }

  function cleanCount(value) {
    var count = Number(value)
    if (count >= 1 && count <= 500 && Math.floor(count) === count) return count
    return 0
  }

  function cleanId(value) {
    var text = String(value || "")
    return /^[a-z][a-z0-9]{0,15}$/.test(text) ? text : ""
  }

  function cleanLang(value) {
    var text = cleanId(value)
    if (text === "php" || text === "node" || text === "go" || text === "rust") return text
    return "php"
  }

  function cleanStackVersion(value) {
    var text = String(value || "")
    if (text === "" || text.length > 40) return ""
    if (!/^[\^~=]?[0-9]+(\.[0-9]+){0,3}(@(alpha|beta|RC|dev|stable))?$/.test(text)) return ""
    return text
  }

  function cleanStack(list) {
    var allowed = {
      statamic: 1, filament: 1, livewire: 1, flux: 1, volt: 1, fortify: 1,
      sanctum: 1, horizon: 1, reverb: 1, inertia: 1, react: 1, vue: 1,
      svelte: 1, alpine: 1, tailwind: 1, vite: 1
    }
    var order = [
      "statamic", "filament", "livewire", "flux", "volt", "fortify", "sanctum",
      "horizon", "reverb", "inertia", "react", "vue", "svelte", "alpine",
      "tailwind", "vite"
    ]
    var have = {}
    var raw = list || []
    for (var i = 0; i < raw.length && i < 24; i++) {
      var item = raw[i]
      var id = ""
      var version = ""
      var from = ""
      if (typeof item === "string") {
        id = item
      } else if (item) {
        id = String(item.id || "")
        version = cleanStackVersion(item.version)
        from = String(item.from || "")
      }
      if (allowed[id] !== 1) continue
      if (version === "" || (from !== "lock" && from !== "ask")) have[id] = { id: id }
      else have[id] = { id: id, version: version, from: from }
    }
    var out = []
    for (var j = 0; j < order.length && out.length < 12; j++) {
      if (have[order[j]]) out.push(have[order[j]])
    }
    return out
  }

  function cleanLabel(value) {
    var text = String(value || "")
    return /^[A-Za-z0-9.+# -]{1,32}$/.test(text) ? text : ""
  }

  function plain(value) {
    return String(value || "").replace(/[<>&\u0000-\u001f]/g, "").slice(0, 240)
  }

  function retypeError(value) {
    var text = String(value || "")
    if (/^[A-Za-z0-9][A-Za-z0-9._-]{0,80}\.test is held by \/[A-Za-z0-9._+/-]+$/.test(text))
      return true
    if (/^(PHP|Node\.js|Go|Rust) [0-9]+(\.[0-9]+){0,3} is not installed\.$/.test(text))
      return true
    if (/^Port [0-9]+ is used by [A-Za-z0-9_.-]{1,32}\.$/.test(text))
      return true
    if (/^Port [0-9]+ is already in use\.$/.test(text))
      return true
    switch (text) {
      case "invalid name":
      case "invalid path":
      case "that name is already in use.":
      case "that folder is not a project.":
      case "the list is full.":
      case "the hidden list is full.":
      case "unknown project":
      case "this project has no public/index.php.":
      case "Use a name that starts with a letter. Letters, numbers, and dashes only.":
      case "A folder with that name is already in ~/Projects.":
      case "Yard is already creating an application.":
      case "Install the Laravel CLI first.":
      case "the database client is not installed":
      case "that service cannot create a database":
      case "that service is not running":
      case "Use a database name that starts with a letter. Letters, numbers, and underscores only.":
      case "could not delete the mail":
      case "Yard does not own that log.":
      case "that log is not there":
      case "unknown log":
      case "That site is not on the front door.":
      case "The certificate was not trusted. HTTP is unchanged.":
      case "nginx did not accept the HTTPS server. HTTP is unchanged.":
      case "Port 443 is not free.":
      case "That certificate is not for this name.":
      case "The certificate for this name is missing. HTTP is unchanged.":
        return true
    }
    return false
  }

  function reportTrouble(sentence, command, detail) {
    var text = String(sentence || "")
    if (text === "") text = strings.t("card.failed")
    trouble = text
    notice = ""
    if (previewMode || retypeError(text)) return
    var headline = strings.t("notify.headline")
    if (!headline || headline === "notify.headline") headline = "Yard"
    var label = strings.t("notify.fix")
    if (!label || label === "notify.fix") label = "Fix with AI"
    var fallback = strings.t("notify.fallback")
    if (!fallback || fallback === "notify.fallback") fallback = "Yard could not finish that."
    var token = cleanId(command)
    if (token === "") token = "job"
    if (notifyProc.running) notifyProc.running = false
    notifyProc.command = [yardProgram(), "notify", headline, label, text, fallback, token, String(detail || "")]
    notifyProc.running = true
  }

  function languageName(tool) {
    var key = "lang." + tool
    var translated = strings.t(key)
    if (translated && translated !== key) return translated
    for (var i = 0; i < languages.length; i++) {
      if (languages[i].id === tool && languages[i].label) return languages[i].label
    }
    return tool
  }

  function serviceName(id) {
    var key = "svc.name." + id
    var translated = strings.t(key)
    if (translated && translated !== key) return translated
    return id
  }

  function createDoneSentence(kind, site) {
    var key = "start.done.php"
    if (kind === "filament") key = "start.done.filament"
    else if (kind === "statamic") key = "start.done.statamic"
    else if (kind === "rust") key = "start.done.rust"
    else if (kind === "go") key = "start.done.go"
    else if (kind === "rust-native") key = "start.done.rustNative"
    else if (kind === "go-native") key = "start.done.goNative"
    else if (kind === "typescript") key = "start.done.typescript"
    else if (kind === "react-app") key = "start.done.reactApp"
    else if (kind === "vue-app") key = "start.done.vueApp"
    var text = strings.t(key)
    if (!text || text === key) text = strings.t("start.done.php")
    return text.arg(site).arg(site)
  }

  function refresh() {
    if (previewMode || statusProc.running) return
    statusProc.command = [yardProgram(), "runtimes", "--json"]
    statusProc.running = true
    refreshXdebug()
  }

  function refreshXdebug() {
    if (previewMode || xdebugStatusProc.running) return
    xdebugStatusProc.command = [yardProgram(), "xdebug", "status"]
    xdebugStatusProc.running = true
  }

  function applyXdebugStatus(raw) {
    var data
    try { data = JSON.parse(String(raw || "")) } catch (e) { return }
    if (!data || data.ok !== true || !Array.isArray(data.versions)) return
    var next = []
    for (var i = 0; i < data.versions.length && next.length < 24; i++) {
      var item = data.versions[i]
      var version = cleanVersion(item && item.version)
      var status = String(item && item.status || "")
      if (!/^[0-9]+(\.[0-9]+){1,3}$/.test(version)) continue
      if (["enabled", "disabled", "external", "broken", "unavailable"].indexOf(status) < 0) status = "unavailable"
      next.push({ version: version, status: status })
    }
    xdebugVersions = next
  }

  function setXdebug(version, enabled) {
    if (busy || xdebugBusy || previewMode) return
    var safeVersion = cleanVersion(version)
    if (!/^[0-9]+(\.[0-9]+){1,3}$/.test(safeVersion)) return
    xdebugBusy = true
    xdebugError = ""
    xdebugActionProc.command = [yardProgram(), "xdebug", enabled ? "enable" : "disable", safeVersion]
    xdebugActionProc.running = true
  }

  function finishXdebugAction(raw) {
    xdebugBusy = false
    var data
    try { data = JSON.parse(String(raw || "")) } catch (e) { data = null }
    if (!data || data.ok !== true) {
      xdebugError = plain(data && data.error || "")
      if (xdebugError === "") xdebugError = strings.t("php.xdebugFailed")
      return
    }
    refreshXdebug()
  }

  function refreshSites() {
    if (previewMode) return
    if (sitesProc.running) {
      sitesRefreshPending = true
      return
    }
    sitesRefreshPending = false
    sitesProc.command = [yardProgram(), "sites", "--json"]
    sitesProc.running = true
  }

  // A warm start can finish before the next frame. Keep the sentence on
  // screen long enough to read it, and for the whole command when that is longer.
  function holdRunModal(kind) {
    busy = true
    busyKind = kind
    var wait = runModalUntil - Date.now()
    if (wait > 40) {
      runModalTimer.interval = Math.ceil(wait)
      runModalTimer.start()
      return
    }
    runModalUntil = 0
    busy = false
    busyKind = ""
  }

  function finishSitesRefresh() {
    if (!sitesRefreshPending || previewMode) return
    sitesRefreshPending = false
    Qt.callLater(function() { refreshSites() })
  }

  function refreshServices() {
    if (previewMode || servicesProc.running) return
    servicesProc.command = [yardProgram(), "services", "--json"]
    servicesProc.running = true
  }

  function phpSettingsVersion() {
    var site = siteNamed(scopedName())
    if (site && site.tools) {
      for (var i = 0; i < site.tools.length; i++) {
        if (site.tools[i].id === "php" && site.tools[i].from === "project") {
          var pinned = cleanVersion(site.tools[i].version)
          if (pinned !== "") return pinned
        }
      }
    }
    for (var j = 0; j < languages.length; j++) {
      if (languages[j].id === "php") return cleanVersion(languages[j].active)
    }
    return ""
  }

  function refreshPhp() {
    if (previewMode) return
    if (phpProc.running) {
      phpRefreshPending = true
      return
    }
    phpRefreshPending = false
    var version = phpSettingsVersion()
    if (version !== "") phpProc.command = [yardProgram(), "phpini", version]
    else phpProc.command = [yardProgram(), "phpini"]
    phpProc.running = true
  }

  onSelectedSiteChanged: {
    trouble = ""
    notice = ""
    refreshPhp()
  }

  function applySites(raw) {
    var data
    try { data = JSON.parse(String(raw || "")) } catch (e) {
      finishSitesRefresh()
      return
    }
    if (!data || data.ok !== true || !Array.isArray(data.sites)) {
      finishSitesRefresh()
      return
    }
    var next = []
    var stillThere = selectedSite === ""
    for (var i = 0; i < data.sites.length && next.length < 40; i++) {
      var item = data.sites[i]
      var name = cleanName(item && item.name)
      if (name === "") continue
      var tools = []
      var list = item.tools || []
      for (var j = 0; j < list.length && tools.length < 8; j++) {
        var id = cleanId(list[j] && list[j].id)
        if (id === "") continue
        var from = list[j].from
        tools.push({
          id: id,
          version: cleanVersion(list[j].version),
          from: from === "project" || from === "global" || from === "system" ? from : "none"
        })
      }
      var park = String(item.park || "")
      if (!/^[A-Za-z0-9._-]{1,32}$/.test(park)) park = ""
      var folder = String(item.folder || "")
      if (folder.indexOf("..") >= 0 || !/^[A-Za-z0-9._-]{1,80}$/.test(folder)) folder = ""
      var port = Number(item.port)
      if (!(port >= 8100 && port <= 8199)) port = 0
      var select = cleanName(item.select)
      if (select === "") select = name
      var heldBy = cleanPath(item.heldBy)
      var aliases = []
      var rawAliases = item.aliases || []
      for (var a = 0; a < rawAliases.length && aliases.length < 8; a++) {
        var aliasName = cleanName(rawAliases[a] && rawAliases[a].name)
        if (aliasName === "" || aliasName === name) continue
        aliases.push({ name: aliasName, heldBy: cleanPath(rawAliases[a].heldBy) })
      }
      next.push({
        name: name,
        select: select,
        holds: item.holds !== false,
        heldBy: heldBy,
        aliases: aliases,
        park: park,
        phpWants: cleanConstraint(item.phpWants),
        nodeWants: cleanConstraint(item.nodeWants),
        phpServing: cleanVersion(item.phpServing),
        nvmrc: cleanVersion(item.nvmrc),
        askTool: cleanAskTool(item.askTool),
        askVersion: cleanVersion(item.askVersion),
        askFile: cleanAskFile(item.askFile),
        askInstalled: item.askInstalled !== false,
        lang: cleanLang(item.lang),
        rustWants: cleanVersion(item.rustWants),
        stack: cleanStack(item.stack),
        setupComposer: cleanCommand(item.setupComposer),
        setupPackage: cleanPackage(item.setupPackage),
        setupMissing: cleanCount(item.setupMissing),
        setupNpm: cleanCommand(item.setupNpm),
        setupBuild: cleanCommand(item.setupBuild),
        dbDriver: ["postgresql", "mysql", "mariadb", "sqlite"].indexOf(String(item.dbDriver || "")) >= 0
                  ? String(item.dbDriver) : "",
        dbConfigured: item.dbConfigured === true,
        dbLocal: item.dbLocal === true,
        dbPort: cleanDevPort(item.dbPort),
        dbPortOpen: item.dbPortOpen === true,
        tools: tools,
        favorite: item.favorite === true,
        hasArtisan: item.hasArtisan === true,
        hasFront: item.hasFront === true,
        hasDev: item.hasDev === true,
        devPort: cleanDevPort(item.devPort),
        devOwned: item.devOwned === true,
        devKind: cleanDevKind(item.devKind),
        devWildcard: item.devWildcard === true,
        port: port,
        path: cleanPath(item.path),
        folder: folder,
        linked: item.linked === true,
        hidden: item.hidden === true,
        missing: item.missing === true
      })
      if (select === selectedSite || name === selectedSite) stillThere = true
    }
    sites = next
    sitesKnown = true
    if (typeof data.roots === "number" && data.roots >= 0 && data.roots <= 12)
      projectRoots = data.roots
    if (!stillThere) selectedSite = ""
    if (!scopeChosen && selectedSite === "" && next.length > 0) {
      var pick = ""
      for (var k = 0; k < next.length; k++) {
        if (next[k].hidden === true || next[k].missing === true || next[k].holds === false) continue
        if (pick === "") pick = next[k].select || next[k].name
        if (next[k].favorite === true) {
          pick = next[k].select || next[k].name
          break
        }
      }
      if (pick !== "") selectedSite = pick
    }
    finishSitesRefresh()
  }

  function patchSite(name, fields) {
    var next = []
    for (var i = 0; i < sites.length; i++) {
      if (sites[i].name !== name || sites[i].holds === false) {
        next.push(sites[i])
        continue
      }
      var copy = {
        name: sites[i].name,
        select: sites[i].select || sites[i].name,
        holds: sites[i].holds !== false,
        heldBy: sites[i].heldBy || "",
        aliases: sites[i].aliases || [],
        park: sites[i].park,
        phpWants: sites[i].phpWants,
        nodeWants: sites[i].nodeWants || "",
        phpServing: cleanVersion(sites[i].phpServing),
        nvmrc: sites[i].nvmrc,
        askTool: sites[i].askTool || "",
        askVersion: sites[i].askVersion || "",
        askFile: sites[i].askFile || "",
        askInstalled: sites[i].askInstalled !== false,
        lang: cleanLang(sites[i].lang),
        rustWants: cleanVersion(sites[i].rustWants),
        stack: sites[i].stack || [],
        setupComposer: cleanCommand(sites[i].setupComposer),
        setupPackage: cleanPackage(sites[i].setupPackage),
        setupMissing: cleanCount(sites[i].setupMissing),
        setupNpm: cleanCommand(sites[i].setupNpm),
        setupBuild: cleanCommand(sites[i].setupBuild),
        dbDriver: sites[i].dbDriver || "",
        dbConfigured: sites[i].dbConfigured === true,
        dbLocal: sites[i].dbLocal === true,
        dbPort: cleanDevPort(sites[i].dbPort),
        dbPortOpen: sites[i].dbPortOpen === true,
        tools: sites[i].tools,
        favorite: sites[i].favorite,
        hasArtisan: sites[i].hasArtisan,
        hasFront: sites[i].hasFront === true,
        hasDev: sites[i].hasDev === true,
        devPort: cleanDevPort(sites[i].devPort),
        devOwned: sites[i].devOwned === true,
        devKind: cleanDevKind(sites[i].devKind),
        devWildcard: sites[i].devWildcard === true,
        port: sites[i].port,
        path: sites[i].path || "",
        folder: sites[i].folder || "",
        linked: sites[i].linked === true,
        hidden: sites[i].hidden === true,
        missing: sites[i].missing === true
      }
      if (fields.favorite === true || fields.favorite === false) copy.favorite = fields.favorite
      if (fields.port >= 8100 && fields.port <= 8199) copy.port = fields.port
      next.push(copy)
    }
    sites = next
  }

  function applyServices(raw) {
    var data
    try { data = JSON.parse(String(raw || "")) } catch (e) { return }
    if (!data || data.ok !== true || !Array.isArray(data.services)) return
    var groups = { mail: true, database: true, cache: true, search: true }
    var next = []
    for (var i = 0; i < data.services.length && next.length < 16; i++) {
      var item = data.services[i]
      var id = cleanId(item && item.id)
      if (id === "" || !groups[item.group]) continue
      var port = Number(item.port)
      var extra = Number(item.extraPort)
      if (!(port >= 1 && port <= 65535)) port = 0
      if (!(extra >= 1 && extra <= 65535)) extra = 0
      var secret = String(item.secret || "")
      if (!/^[0-9a-f]{32}$/.test(secret)) secret = ""
      var release = String(item.release || "")
      if (!/^[A-Za-z0-9.]{1,16}$/.test(release)) release = ""
      var health = String(item.health || "")
      if (health !== "healthy" && health !== "stopped" && health !== "down") health = ""
      var portOwner = String(item.portOwner || "")
      if (!/^[A-Za-z0-9_.-]{1,32}$/.test(portOwner)) portOwner = ""
      next.push({
        id: id,
        group: item.group,
        kind: item.kind === "docker" ? "docker" : "user",
        version: cleanVersion(item.version),
        release: release,
        secret: secret,
        installed: item.installed === true,
        running: item.running === true,
        controllable: item.controllable === true,
        autostart: item.autostart === true,
        port: port,
        extraPort: extra,
        health: health,
        dataPath: cleanPath(item.dataPath),
        portOwner: portOwner,
        portBusy: item.portBusy === true
      })
    }
    services = next
    port3306 = data.port3306 === true
    servicesReady = true
    keepService()
  }

  function keepService() {
    var i
    for (i = 0; i < services.length; i++) {
      if (services[i].id === selectedService) return
    }
    for (i = 0; i < services.length; i++) {
      if (services[i].id === "mailpit") {
        selectedService = "mailpit"
        return
      }
    }
    selectedService = services.length > 0 ? services[0].id : ""
  }

  function applyPhp(raw) {
    var data
    try { data = JSON.parse(String(raw || "")) } catch (e) { return }
    if (!data || data.ok !== true) return
    var memory = String(data.memory || "")
    var upload = String(data.upload || "")
    var post = String(data.post || "")
    var ini = String(data.ini || "")
    if (!/^(-1|[0-9]+[KMG]?)$/.test(memory)) memory = ""
    if (!/^(-1|[0-9]+[KMG]?)$/.test(upload)) upload = ""
    if (!/^(-1|[0-9]+[KMG]?)$/.test(post)) post = ""
    if (!/^\/[A-Za-z0-9._+/-]+$/.test(ini) || ini.indexOf("..") >= 0) ini = ""
    var version = cleanVersion(data.version)
    phpini = { memory: memory, upload: upload, post: post, ini: ini, version: version }
    phpReady = true
  }

  function cleanDevPort(value) {
    var port = Number(value)
    if (!(port >= 1 && port <= 65535)) return 0
    return port
  }

  function cleanDevKind(value) {
    var text = String(value || "")
    if (["rust", "go", "ts", "rustnative", "gonative"].indexOf(text) >= 0) return text
    return ""
  }

  function siteNamed(name) {
    var key = String(name || "")
    if (key === "") return null
    var i
    for (i = 0; i < sites.length; i++) {
      if ((sites[i].select || sites[i].name) === key) return sites[i]
    }
    for (i = 0; i < sites.length; i++) {
      if (sites[i].name === key && sites[i].holds !== false) return sites[i]
    }
    return null
  }

  function namedSite() {
    var site = siteNamed(selectedSite)
    if (!site || site.holds === false) return ""
    return cleanName(site.name)
  }

  function commandSite() {
    var site = siteNamed(selectedSite)
    if (!site || site.holds === false || site.hidden === true || site.missing === true) return ""
    return cleanName(site.name)
  }

  function setupCheckFor(name) {
    var key = cleanName(name)
    if (key === "" || !setupChecks || !setupChecks[key]) return { status: "unchecked", pending: 0 }
    return setupChecks[key]
  }

  function startMigrationCheck(name) {
    var key = cleanName(name)
    var site = siteNamed(key)
    if (!site || (site.devKind !== "go" && site.devKind !== "rust") || busy || previewMode) return
    busy = true
    busyKind = "setup-check"
    busyName = key
    busyVersion = ""
    trouble = ""
    notice = ""
    setupCheckProc.command = [yardProgram(), "setup-check", key]
    setupCheckProc.running = true
  }

  function startMigrations(name) {
    var key = cleanName(name)
    var site = siteNamed(key)
    if (!site || (site.devKind !== "go" && site.devKind !== "rust") || busy || previewMode) return
    if (!beginJob("migrate", key)) return
    jobProc.command = [yardProgram(), "migrate-terminal", key]
    jobProc.running = true
  }

  function startProjectAction(name, action) {
    var key = cleanName(name)
    var step = String(action || "")
    if (key === "" || ["composer", "npm", "build"].indexOf(step) < 0 || busy || previewMode) return
    if (!beginJob("project-action", key)) return
    jobProc.command = [yardProgram(), "project-action", key, step]
    jobProc.running = true
  }

  function applySetupCheck(raw) {
    var data
    try { data = JSON.parse(String(raw || "")) } catch (e) { data = null }
    var site = cleanName(data && data.site)
    var status = String(data && data.status || "")
    if (site !== "" && (status === "pending" || status === "ready" || status === "unavailable"
                        || status === "timeout" || status === "unsupported")) {
      var checks = Object.assign({}, setupChecks)
      checks[site] = { status: status, pending: cleanCount(data.pending) }
      setupChecks = checks
      if (status === "ready") notice = strings.t("apps.migrationsReady").arg(site)
      else if (status === "pending") notice = strings.t("apps.migrationsPending").arg(String(checks[site].pending))
      else if (status === "timeout") notice = strings.t("apps.migrationsTimeout")
      else if (status === "unavailable") notice = strings.t("apps.migrationsUnavailable")
    } else {
      var fallback = Object.assign({}, setupChecks)
      fallback[busyName] = { status: "unavailable", pending: 0 }
      setupChecks = fallback
      notice = strings.t("apps.migrationsUnavailable")
    }
    busy = false
    busyKind = ""
    busyName = ""
    busyVersion = ""
  }

  function databaseServiceId(driver) {
    if (driver === "postgresql") return "postgresql"
    if (driver === "mysql") return "mysql"
    if (driver === "mariadb") return "mariadb"
    return "postgresql"
  }

  function databaseServiceForDriver(driver) {
    var id = databaseServiceId(driver)
    for (var i = 0; i < services.length; i++) {
      if (services[i].id === id) return services[i]
    }
    return null
  }

  function setupDatabaseService(driver) {
    var service = databaseServiceForDriver(driver)
    if (service && service.controllable === true && service.running !== true) {
      startService("start", service.id)
      return
    }
    openDatabaseService(driver)
  }

  function openDatabaseService(driver) {
    page = "services"
    selectedService = databaseServiceId(driver)
    refreshServices()
  }

  function openRuntimeTool(tool) {
    var id = cleanId(tool)
    if (["php", "node", "go", "rust", "python", "ruby", "java"].indexOf(id) < 0) return
    requestedRuntime = id
    page = "php"
  }

  function applyStatus(raw) {
    var data
    try { data = JSON.parse(String(raw || "")) } catch (e) { return }
    if (!data || data.ok !== true || !Array.isArray(data.languages)) return
    var next = []
    var php = ""
    for (var i = 0; i < data.languages.length && next.length < 16; i++) {
      var item = data.languages[i]
      var id = cleanId(item && item.id)
      if (id === "") continue
      var installed = []
      var list = item.installed || []
      for (var j = 0; j < list.length && installed.length < 24; j++) {
        var version = cleanVersion(list[j])
        if (version !== "") installed.push(version)
      }
      var active = cleanVersion(item.active)
      next.push({
        id: id,
        label: cleanLabel(item.label),
        role: cleanLabel(item.role),
        active: active,
        source: item.source === "mise" || item.source === "system" ? item.source : "none",
        system: cleanVersion(item.system),
        installed: installed
      })
      if (id === "php") php = active
    }
    languages = next
    miseReady = data.mise === true
    statusReady = true
    phpLabel = php !== "" ? php : "PHP"
  }

  function beginJob(kind, label) {
    if (busy || previewMode) return false
    var clean = plain(label)
    if (clean === "") return false
    busy = true
    busyKind = kind
    busyName = clean
    busyVersion = ""
    jobState = "running"
    jobOperation = kind
    jobTarget = clean
    jobStartedAt = Date.now()
    jobExitCode = -1
    trouble = ""
    notice = ""
    jobOut = ""
    if (kind === "dev" || kind === "dev-stop") runModalUntil = Date.now() + 1000
    return true
  }

  function startOpen(kind) {
    var site = scopedName()
    if (site === "" || (kind !== "browser" && kind !== "editor" && kind !== "terminal" && kind !== "folder")) return
    if (!beginJob("open", site)) return
    jobProc.command = kind === "browser"
      ? [yardProgram(), "browser", "--json", site]
      : [yardProgram(), "open", site, kind]
    jobProc.running = true
  }

  function startDev(name) {
    var site = commandSite()
    if (site === "" || (name && cleanName(name) !== site) || !beginJob("dev", site)) return
    jobProc.command = [yardProgram(), "dev-start", site]
    jobProc.running = true
  }

  function startDevStop() {
    var site = scopedName()
    if (site === "" || !beginJob("dev-stop", site)) return
    jobProc.command = [yardProgram(), "dev-stop", site]
    jobProc.running = true
  }

  function startCreate(kind, name) {
    var id = String(kind || "")
    var site = cleanCreateName(name)
    if (!createKindOk(id) || site === "") {
      trouble = strings.t("start.badName")
      notice = ""
      return
    }
    if (!beginJob("create", site)) return
    jobProc.command = [yardProgram(), "create", id, site]
    jobProc.running = true
  }

  function cancelCreate() {
    if (previewMode || busyKind !== "create" || jobProc.running) return
    busyKind = "create-cancel"
    jobState = "running"
    jobOut = ""
    jobProc.command = [yardProgram(), "create-cancel"]
    jobProc.running = true
  }

  function startCliInstall() {
    if (!beginJob("cli-install", "Laravel CLI")) return
    jobProc.command = [yardProgram(), "cli-install"]
    jobProc.running = true
  }

  function refreshCreateStatus() {
    if (previewMode || createProc.running) return
    createProc.command = [yardProgram(), "create-status"]
    createProc.running = true
  }

  function refreshCreateInfo() {
    if (previewMode || createInfoProc.running) return
    createInfoProc.command = [yardProgram(), "create-info"]
    createInfoProc.running = true
  }

  function checkUpdatesOnOpen() {
    if (previewMode || updatesProc.running) return
    updateCheckResult = null
    updatesProc.command = [yardProgram(), "updates", "check"]
    updatesProc.running = true
  }

  function applyUpdateCheck(raw) {
    var data
    try { data = JSON.parse(String(raw || "")) } catch (e) { data = null }
    if (data && data.ok === true && data.result) updateCheckResult = data.result
  }

  function applyCreateInfo(raw) {
    var text = String(raw || "")
    var brace = text.indexOf("{")
    if (brace > 0) text = text.slice(brace)
    var data
    try { data = JSON.parse(text) } catch (e) { return }
    if (!data || data.ok !== true || !Array.isArray(data.kinds)) return
    var allowedRequirements = {
      php: true, composer: true, node: true, git: true,
      rust: true, go: true, "laravel-cli": true
    }
    var allowedCategories = { php: true, cms: true, systems: true, js: true }
    var nextKinds = []
    for (var i = 0; i < data.kinds.length && nextKinds.length < 16; i++) {
      var item = data.kinds[i]
      var id = String(item && item.id || "")
      if (!/^[a-z][a-z0-9-]{0,20}$/.test(id)) continue
      var category = String(item && item.category || "")
      if (allowedCategories[category] !== true) category = "php"
      var requirements = []
      var rawRequirements = item.requirements || []
      for (var j = 0; j < rawRequirements.length && requirements.length < 8; j++) {
        var requirement = String(rawRequirements[j] || "")
        if (allowedRequirements[requirement] === true) requirements.push(requirement)
      }
      nextKinds.push({
        id: id,
        category: category,
        needsCli: item.needsCli === true,
        requirements: requirements
      })
    }
    var nextTools = ({})
    var rawTools = data.tools || ({})
    for (var name in allowedRequirements) {
      if (!Object.prototype.hasOwnProperty.call(allowedRequirements, name)) continue
      var item = rawTools[name]
      nextTools[name] = {
        ready: item && item.ready === true,
        version: item && item.version ? plain(item.version) : ""
      }
    }
    createKinds = nextKinds
    createTools = nextTools
    createCli = nextTools["laravel-cli"].ready === true
    createProjectRoot = cleanPath(data.projectRoot)
    createProjectRootDisplay = plain(data.projectRootDisplay)
    createInfoReady = true
  }

  function applyCreateStatus(raw) {
    var text = String(raw || "")
    var brace = text.indexOf("{")
    if (brace > 0) text = text.slice(brace)
    var data
    try { data = JSON.parse(text) } catch (e) { return }
    if (!data) return
    var phase = String(data.phase || "")
    var site = cleanCreateName(data.site)
    var kind = createKindOk(data.kind) ? String(data.kind) : ""
    if (phase === "running" && site !== "") {
      busy = true
      busyKind = "create"
      busyName = site
      busyVersion = ""
      jobState = "running"
      jobOperation = "create"
      jobTarget = site
      jobStartedAt = jobStartedAt > 0 ? jobStartedAt : Date.now()
      trouble = ""
      if (!createPoll.running) createPoll.start()
      return
    }
    if (phase === "done" && site !== "" && kind !== "") {
      createPoll.stop()
      busy = false
      busyKind = ""
      jobState = "succeeded"
      jobExitCode = 0
      notice = createDoneSentence(kind, site)
      trouble = ""
      scopeChosen = true
      selectedSite = site
      page = "apps"
      refreshSites()
      return
    }
    if (phase === "cancelled" && site !== "") {
      createPoll.stop()
      busy = false
      busyKind = ""
      jobState = "cancelled"
      jobExitCode = 130
      notice = strings.t("start.cancelled").arg(site)
      trouble = ""
      refreshSites()
      return
    }
    if (phase === "failed") {
      createPoll.stop()
      busy = false
      busyKind = ""
      jobState = "failed"
      jobExitCode = 1
      var reason = plain(data.error)
      reportTrouble(reason !== "" ? reason : strings.t("card.failed"), "create", reason)
      return
    }
    if (busyKind === "create") {
      createPoll.stop()
      busy = false
      busyKind = ""
    }
  }

  function startLink(name, path) {
    var site = cleanName(name)
    var folder = cleanPath(path)
    if (site === "") {
      trouble = strings.t("apps.badName")
      notice = ""
      return
    }
    if (folder === "") {
      trouble = strings.t("apps.badPath")
      notice = ""
      return
    }
    if (!beginJob("link", site)) return
    jobProc.command = [yardProgram(), "link", site, folder]
    jobProc.running = true
  }

  function refreshHttps(name) {
    if (previewMode) return
    var site = cleanName(name)
    httpsFor = ""
    httpsOn = false
    httpsHttp = false
    httpsCert = ""
    httpsTrusted = false
    httpsTrust = false
    httpsTrouble = ""
    if (site === "") return
    if (httpsProc.running) httpsProc.running = false
    httpsProc.command = [yardProgram(), "https-status", site]
    httpsProc.running = true
  }

  function applyHttps(raw) {
    var text = String(raw || "")
    var data
    try { data = JSON.parse(text) } catch (e) { return }
    if (!data || data.ok !== true || data.action !== "https-status") return
    var site = cleanName(data.site)
    if (site === "" || site !== cleanName(selectedSite)) return
    httpsFor = site
    httpsOn = data.https === true
    httpsHttp = data.http === true
    httpsCert = data.cert === "ready" ? "ready" : ""
    httpsTrusted = data.trusted === true
    httpsTrust = data.trust === true
    httpsTrouble = plain(data.trouble)
  }

  function refreshWorktrees(name) {
    if (previewMode) return
    var site = cleanName(name)
    if (site === "") {
      worktreesFor = ""
      worktreesGit = false
      worktreeRows = []
      return
    }
    if (worktreesFor !== site) {
      worktreesGit = false
      worktreeRows = []
    }
    if (worktreesProc.running) worktreesProc.running = false
    worktreesProc.command = [yardProgram(), "worktrees", site]
    worktreesProc.running = true
  }

  function applyWorktrees(raw) {
    var text = String(raw || "")
    var data
    try { data = JSON.parse(text) } catch (e) { return }
    if (!data || data.ok !== true || data.action !== "worktrees") return
    var site = cleanName(data.site)
    if (site === "" || site !== cleanName(selectedSite)) return
    var next = []
    var list = data.worktrees || []
    var i
    for (i = 0; i < list.length && next.length < 40; i++) {
      var item = list[i]
      var path = cleanPath(item && item.path)
      if (path === "") continue
      var branch = plain(item && item.branch)
      if (branch.indexOf("..") >= 0) branch = ""
      var database = String(item && item.database || "")
      if (database !== "shared" && database !== "fresh" && database !== "copy") database = ""
      next.push({
        path: path,
        branch: branch,
        name: cleanName(item && item.name),
        main: item.main === true,
        detached: item.detached === true,
        site: cleanName(item && item.site),
        database: database,
        setup: plain(item && item.setup),
        recipe: plain(item && item.recipe)
      })
    }
    worktreesFor = site
    worktreesGit = data.git === true
    worktreeRows = next
  }

  function startWorktreeCreate(parent, branch, db, setup) {
    var site = cleanName(parent)
    var choice = db === "fresh" || db === "copy" ? db : "shared"
    var command = plain(setup).replace(/^\s+|\s+$/g, "")
    var leaf = plain(branch).replace(/^\s+|\s+$/g, "")
    if (site === "" || leaf === "" || leaf.indexOf("..") >= 0) {
      trouble = strings.t("apps.worktreeBranch")
      notice = ""
      return
    }
    if (!beginJob("worktree", site)) return
    jobProc.command = command === ""
      ? [yardProgram(), "worktree-create", site, leaf, choice]
      : [yardProgram(), "worktree-create", site, leaf, choice, command]
    jobProc.running = true
  }

  function startWorktreeRemove(name) {
    var site = cleanName(name)
    if (site === "" || !beginJob("worktree", site)) return
    jobProc.command = [yardProgram(), "worktree-remove", site, "--yes"]
    jobProc.running = true
  }

  function startWorktreeSetup(name) {
    var site = cleanName(name)
    if (site === "" || !beginJob("worktree", site)) return
    jobProc.command = [yardProgram(), "worktree-setup", site, "--yes"]
    jobProc.running = true
  }

  function startWorktreeOpen(name) {
    var site = cleanName(name)
    if (site === "" || !beginJob("open", site)) return
    jobProc.command = [yardProgram(), "open", site, "folder"]
    jobProc.running = true
  }

  function startWorktreeDev(name) {
    var site = cleanName(name)
    if (site === "" || !beginJob("dev", site)) return
    jobProc.command = [yardProgram(), "dev-start", site]
    jobProc.running = true
  }

  function startWorktreeStop(name) {
    var site = cleanName(name)
    if (site === "" || !beginJob("dev-stop", site)) return
    jobProc.command = [yardProgram(), "dev-stop", site]
    jobProc.running = true
  }

  function startHttps(name, mode) {
    var site = cleanName(name)
    if (site === "" || (mode !== "on" && mode !== "off")) return
    if (!beginJob("https", site)) return
    jobProc.command = [yardProgram(), mode === "on" ? "https-on" : "https-off", site, "--yes"]
    jobProc.running = true
  }

  function startAliasAdd(name, alias) {
    var site = namedSite()
    var extra = cleanName(alias)
    if (site === "" || cleanName(name) !== site) return
    if (extra === "") {
      trouble = strings.t("apps.badName")
      notice = ""
      return
    }
    if (!beginJob("alias", extra)) return
    jobProc.command = [yardProgram(), "alias", "add", site, extra]
    jobProc.running = true
  }

  function startAliasRemove(name, alias) {
    var site = namedSite()
    var extra = cleanName(alias)
    if (site === "" || cleanName(name) !== site || extra === "") return
    if (!beginJob("alias", extra)) return
    jobProc.command = [yardProgram(), "alias", "remove", site, extra]
    jobProc.running = true
  }

  function startHide() {
    var site = namedSite()
    if (site === "" || !beginJob("hide", site)) return
    jobProc.command = [yardProgram(), "hide", site]
    jobProc.running = true
  }

  function startShow() {
    var site = namedSite()
    if (site === "" || !beginJob("show", site)) return
    jobProc.command = [yardProgram(), "show", site]
    jobProc.running = true
  }

  function startUnlink() {
    var site = namedSite()
    if (site === "" || !beginJob("unlink", site)) return
    jobProc.command = [yardProgram(), "unlink", site]
    jobProc.running = true
  }

  function startStar() {
    var site = namedSite()
    if (site === "" || !beginJob("star", site)) return
    jobProc.command = [yardProgram(), "star", site]
    jobProc.running = true
  }

  function startService(action, id) {
    var service = cleanId(id)
    if (service === "" || (action !== "start" && action !== "stop" && action !== "open" && action !== "restart")) return
    var kind = action === "restart" ? "service-restart" : "service"
    if (!beginJob(kind, serviceName(service))) return
    jobProc.command = [yardProgram(), "service", action, service]
    jobProc.running = true
  }

  function startServiceInstall(id) {
    var service = cleanId(id)
    if (service === "") return
    var label = serviceName(service)
    if (!label || label === "svc.name." + service) return
    if (!beginJob("service-install", label)) return
    jobProc.command = [yardProgram(), "service-install", service]
    jobProc.running = true
  }

  function startServiceRemove(id, mode) {
    var service = cleanId(id)
    if (service === "") return
    var flag = String(mode || "")
    if (flag !== "" && flag !== "delete-data" && flag !== "delete-mail") return
    var label = serviceName(service)
    if (!label || label === "svc.name." + service) return
    if (!beginJob("service-remove", label)) return
    if (flag === "") jobProc.command = [yardProgram(), "service-remove", service]
    else jobProc.command = [yardProgram(), "service-remove", service, flag]
    jobProc.running = true
  }

  function startServiceDb(id, name) {
    var service = cleanId(id)
    var db = cleanDbName(name)
    if (service !== "mysql" && service !== "mariadb" && service !== "postgresql") return
    if (db === "" || !beginJob("service-db", db)) return
    jobProc.command = [yardProgram(), "service-db", service, db]
    jobProc.running = true
  }

  function cleanLogId(value) {
    var text = String(value || "")
    if (!/^(app|server|dev|service|front|setup)\/[A-Za-z0-9][A-Za-z0-9._-]{0,80}$/.test(text)) return ""
    if (text.indexOf("..") >= 0) return ""
    return text
  }

  function cleanPlace(value) {
    var text = String(value || "")
    if (text.indexOf("..") >= 0) return ""
    if (/^\/[A-Za-z0-9._+/-]+$/.test(text)) return text
    if (/^[A-Za-z0-9_.: -]{1,80}$/.test(text)) return text
    return ""
  }

  function cleanDumpId(value) {
    var text = String(value || "")
    if (!/^[0-9]{8}T[0-9]{6}-[a-f0-9]{16}-[0-9]{4}$/.test(text)) return ""
    return text
  }

  function dumpPlain(value) {
    return String(value || "").replace(/[<>&\u0000-\u001f]/g, "").slice(0, 2000)
  }

  function refreshDumpSites() {
    if (previewMode) return
    if (dumpsProc.running) {
      dumpsPending = "sites"
      return
    }
    dumpsProc.command = [yardProgram(), "dumps"]
    dumpsProc.running = true
  }

  function refreshDumps(site) {
    if (previewMode) return
    var name = cleanName(site)
    if (name === "") {
      dumpsFor = ""
      dumpRows = []
      selectedDump = ""
      return
    }
    if (dumpsProc.running) {
      dumpsPending = name
      return
    }
    dumpsProc.command = [yardProgram(), "dumps", name]
    dumpsProc.running = true
  }

  function startDumpDelete(site, id) {
    var name = cleanName(site)
    var dumpId = cleanDumpId(id)
    if (name === "" || dumpId === "" || previewMode || dumpBusy || dumpsDeleteProc.running) return
    trouble = ""
    notice = ""
    dumpBusy = true
    dumpsDeleteProc.command = [yardProgram(), "dumps-delete", name, dumpId, "--yes"]
    dumpsDeleteProc.running = true
  }

  function startDumpDeleteAll(site) {
    var name = cleanName(site)
    if (name === "" || previewMode || dumpBusy || dumpsDeleteProc.running) return
    trouble = ""
    notice = ""
    dumpBusy = true
    dumpsDeleteProc.command = [yardProgram(), "dumps-delete", name, "--all", "--yes"]
    dumpsDeleteProc.running = true
  }

  function applyDumpSites(data) {
    var out = []
    var list = data.sites || []
    var current = cleanName(selectedSite)
    var chosen = cleanName(selectedDumpSite)
    var haveCurrent = false
    var haveChosen = false
    var i
    for (i = 0; i < list.length && out.length < 40; i++) {
      var item = list[i]
      if (!item) continue
      var name = cleanName(item.name)
      if (name === "") continue
      var count = Number(item.count)
      if (!isFinite(count) || count < 0) count = 0
      if (count > 40) count = 40
      out.push({ name: name, count: count })
      if (name === current) haveCurrent = true
      if (name === chosen) haveChosen = true
    }
    if (current !== "" && !haveCurrent && out.length < 40) {
      out.unshift({ name: current, count: 0 })
      if (current === chosen) haveChosen = true
    }
    dumpSites = out
    dumpsReady = true
    if (chosen === "" || !haveChosen) {
      selectedDumpSite = current !== "" ? current : (out.length > 0 ? out[0].name : "")
    }
    if (selectedDumpSite !== "") refreshDumps(selectedDumpSite)
  }

  function applyDumpRows(data) {
    var site = cleanName(data.site)
    if (site === "" || site !== cleanName(selectedDumpSite)) return
    dumpsFor = site
    var out = []
    var list = data.dumps || []
    var keep = ""
    var i
    for (i = 0; i < list.length && out.length < 40; i++) {
      var item = list[i]
      if (!item) continue
      var id = cleanDumpId(item.id)
      var request = String(item.request || "")
      var method = String(item.method || "")
      var time = String(item.time || "")
      if (!/^[a-f0-9]{16}$/.test(request)) continue
      if (!/^[A-Z]{1,8}$/.test(method)) continue
      if (!/^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$/.test(time)) continue
      var path = dumpPlain(item.path)
      var text = dumpPlain(item.text)
      if (id === "" || path === "" || text === "") continue
      out.push({
        id: id,
        request: request,
        method: method,
        path: path,
        time: time,
        text: text
      })
      if (id === selectedDump) keep = id
    }
    dumpRows = out
    if (keep !== "") selectedDump = keep
    else if (out.length > 0) selectedDump = out[0].id
    else selectedDump = ""
  }

  function applyDumps(raw) {
    var data
    try { data = JSON.parse(String(raw || "")) } catch (e) { data = null }
    var follow = dumpsPending
    dumpsPending = ""
    if (data && data.ok === true && data.action === "dumps") {
      if (data.scope === "index") applyDumpSites(data)
      else if (data.scope === "site") applyDumpRows(data)
    }
    if (follow === "sites") {
      if (dumpsProc.running) dumpsPending = "sites"
      else refreshDumpSites()
    } else if (follow !== "" && follow !== "sites" && follow !== cleanName(selectedDumpSite)) {
      if (dumpsProc.running) dumpsPending = follow
      else refreshDumps(follow)
    }
  }

  function applyDumpDelete(raw) {
    dumpBusy = false
    var data
    try { data = JSON.parse(String(raw || "")) } catch (e) { return }
    if (!data || data.ok !== true) {
      var err = data && data.error ? String(data.error) : ""
      if (err !== "") trouble = err
      return
    }
    if (data.action !== "dumps-delete") return
    var site = cleanName(data.site)
    if (data.all === true) notice = strings.t("dumps.deletedAll").arg(site)
    else notice = strings.t("dumps.deleted")
    trouble = ""
    refreshDumpSites()
  }

  function refreshLogs() {
    if (previewMode || logsProc.running) return
    logsProc.command = [yardProgram(), "logs", "--json"]
    logsProc.running = true
  }

  function refreshLog() {
    if (previewMode) return
    var id = cleanLogId(selectedLog)
    logFor = id
    if (id === "") {
      logLines = []
      logOwned = false
      logExists = false
      logLocked = false
      logPlace = ""
      logGroup = ""
      return
    }
    if (logProc.running) return
    logProc.command = [yardProgram(), "log", id]
    logProc.running = true
  }

  function clearLog() {
    var id = cleanLogId(selectedLog)
    if (id === "" || busy || logBusy || previewMode) return
    if (logProc.running || logClearProc.running) return
    if (!logOwned || !logExists || id !== logFor) return
    logBusy = true
    trouble = ""
    notice = ""
    logClearProc.command = [yardProgram(), "log-clear", id]
    logClearProc.running = true
  }

  function applyLogs(raw) {
    var data
    try { data = JSON.parse(String(raw || "")) } catch (e) { return }
    if (!data || data.ok !== true || data.action !== "logs") return
    var out = []
    var list = data.logs || []
    var keep = ""
    for (var i = 0; i < list.length && out.length < 80; i++) {
      var item = list[i]
      if (!item) continue
      var id = cleanLogId(item.id)
      var group = String(item.group || "")
      if (id === "" || (group !== "app" && group !== "server" && group !== "dev" && group !== "service" && group !== "front" && group !== "setup")) continue
      var title = plain(item.title)
      if (title === "") title = id
      out.push({
        id: id,
        group: group,
        title: title.slice(0, 80),
        place: cleanPlace(item.place),
        owned: item.owned === true,
        exists: item.exists === true,
        locked: item.locked === true
      })
      if (id === selectedLog) keep = id
    }
    logs = out
    logsReady = true
    if (keep === "" && out.length > 0) selectedLog = out[0].id
    else if (keep !== "") selectedLog = keep
    refreshLog()
  }

  function applyLog(raw) {
    logBusy = false
    var data
    try { data = JSON.parse(String(raw || "")) } catch (e) { return }
    if (!data) return
    if (data.ok !== true) {
      reportTrouble(String(data.error || ""), "log", String(data.detail || ""))
      return
    }
    if (data.action !== "log" && data.action !== "log-clear") return
    var id = cleanLogId(data.id)
    if (id === "" || id !== logFor) {
      if (!logProc.running && !logClearProc.running) refreshLog()
      return
    }
    logGroup = String(data.group || "")
    logPlace = cleanPlace(data.place)
    logOwned = data.owned === true
    logExists = data.exists === true
    logLocked = data.locked === true
    var lines = []
    var list = data.lines || []
    for (var i = 0; i < list.length && lines.length < 40; i++) {
      var line = plain(list[i])
      if (line !== "") lines.push(line)
    }
    logLines = lines
    if (data.action === "log-clear") notice = strings.t("logs.cleared")
  }

  function refreshServiceLogs() {
    if (previewMode) return
    var id = cleanId(selectedService)
    serviceLogsFor = id
    if (id === "") {
      serviceLogs = []
      serviceLogsLocked = false
      return
    }
    if (serviceLogsProc.running) return
    serviceLogsProc.command = [yardProgram(), "service-logs", id]
    serviceLogsProc.running = true
  }

  function applyServiceLogs(raw) {
    var data
    try { data = JSON.parse(String(raw || "")) } catch (e) { return }
    if (!data || data.ok !== true || data.action !== "service-logs") return
    var id = cleanId(data.id)
    if (id === "" || id !== serviceLogsFor) {
      if (!serviceLogsProc.running) refreshServiceLogs()
      return
    }
    var lines = []
    var list = data.lines || []
    for (var i = 0; i < list.length && lines.length < 40; i++) {
      var line = plain(list[i])
      if (line !== "") lines.push(line)
    }
    serviceLogs = lines
    serviceLogsLocked = data.locked === true
  }

  function begin(kind, tool, version) {
    if (busy || previewMode) return false
    var id = cleanId(tool)
    if (id === "") return false
    busy = true
    busyKind = kind
    busyName = languageName(id)
    busyVersion = cleanVersion(version)
    jobState = "running"
    jobOperation = kind
    jobTarget = busyName
    jobStartedAt = Date.now()
    jobExitCode = -1
    trouble = ""
    notice = ""
    jobOut = ""
    return true
  }

  function startUse(tool, version) {
    var clean = cleanVersion(version)
    var site = scopedName()
    if (clean === "" || !begin("use", tool, clean)) return
    if (site !== "") jobProc.command = [yardProgram(), "isolate", site, cleanId(tool), clean]
    else jobProc.command = [yardProgram(), "use", cleanId(tool), clean]
    jobProc.running = true
  }

  function startLangAdd(tool) {
    var id = cleanId(tool)
    if (id === "") return
    var label = languageName(id)
    if (label === "") {
      var key = "lang." + id
      label = strings.t(key)
      if (!label || label === key) return
    }
    if (!beginJob("lang-add", label)) return
    jobProc.command = [yardProgram(), "lang-add", id]
    jobProc.running = true
  }

  function startInstall(tool, version) {
    var clean = cleanVersion(version)
    if (clean === "" || !begin("install", tool, clean)) return
    jobProc.command = [yardProgram(), "install", cleanId(tool), clean]
    jobProc.running = true
  }

  function startRemove(tool, version) {
    var clean = cleanVersion(version)
    if (clean === "" || !begin("remove", tool, clean)) return
    jobProc.command = [yardProgram(), "remove", cleanId(tool), clean]
    jobProc.running = true
  }

  function startUpdate(tool, version) {
    var clean = cleanVersion(version)
    if (clean === "" || !begin("update", tool, clean)) return
    jobProc.command = [yardProgram(), "update", cleanId(tool), clean]
    jobProc.running = true
  }

  function savePhp(memory, upload) {
    var version = phpSettingsVersion()
    var mem = String(memory || "")
    var up = String(upload || "")
    if (!/^(-1|[0-9]+[KMG]?)$/.test(mem) || !/^(-1|[0-9]+[KMG]?)$/.test(up)) {
      trouble = strings.t("php.invalid")
      notice = ""
      return
    }
    if (version === "" || !begin("phpini", "php", version)) return
    jobProc.command = [yardProgram(), "phpini", "save", version, mem, up]
    jobProc.running = true
  }

  function openPhpIni() {
    var version = phpSettingsVersion()
    if (version === "" || !beginJob("open", version)) return
    jobProc.command = [yardProgram(), "phpini", "open", version]
    jobProc.running = true
  }

  function startSystem(tool) {
    var site = scopedName()
    if (!begin("system", tool, "")) return
    if (site !== "") jobProc.command = [yardProgram(), "unisolate", site, cleanId(tool)]
    else jobProc.command = [yardProgram(), "unuse", cleanId(tool)]
    jobProc.running = true
  }

  function startReleases(tool) {
    if (!begin("releases", tool, "")) return
    jobProc.command = [yardProgram(), "releases", cleanId(tool)]
    jobProc.running = true
  }

  function finishJob(raw, code) {
    runModalTimer.stop()
    busy = false
    var kind = busyKind
    busyKind = ""
    jobExitCode = Number(code)
    var text = String(raw || "")
    var brace = text.indexOf("{")
    if (brace > 0) text = text.slice(brace)
    var data
    try { data = JSON.parse(text) } catch (e) {
      jobState = "failed"
      reportTrouble(strings.t("card.unreadable"), kind, "")
      return
    }
    if (!data || data.ok !== true) {
      var rawError = String(data && data.error || "")
      jobState = rawError === "cancelled" ? "cancelled" : "failed"
      if (rawError === "cancelled") {
        refreshServices()
        return
      }
      var reason = plain(rawError)
      var sentence = reason !== "" ? reason : strings.t("card.failed")
      var extra = String(data && data.detail || rawError)
      reportTrouble(sentence, kind, extra)
      return
    }
    jobState = "succeeded"
    var id = cleanId(data.id)
    if (data.action === "releases") {
      var versions = []
      var list = data.versions || []
      for (var i = 0; i < list.length && versions.length < 8; i++) {
        var version = cleanVersion(list[i])
        if (version !== "") versions.push(version)
      }
      var lists = Object.assign({}, releaseLists)
      lists[id] = versions
      releaseLists = lists
      return
    }
    var name = languageName(id)
    var site = cleanName(data.site)
    if (data.action === "migrate-terminal") {
      notice = strings.t("apps.migrationTerminalOpened")
      return
    }
    if (data.action === "project-action") {
      notice = strings.t("apps.projectTerminalOpened")
      refreshSites()
      return
    }
    if (data.action === "create" && data.started === true) {
      var creating = cleanCreateName(data.site)
      if (creating === "") {
        busy = false
        return
      }
      busy = true
      busyKind = "create"
      busyName = creating
      busyVersion = ""
      jobState = "running"
      jobOperation = "create"
      jobTarget = creating
      jobStartedAt = Date.now()
      jobExitCode = -1
      if (!createPoll.running) createPoll.start()
      return
    }
    if (data.action === "create-cancel") {
      createPoll.stop()
      busy = false
      busyKind = ""
      jobState = "cancelled"
      jobExitCode = 130
      notice = strings.t("start.cancelled").arg(cleanCreateName(data.site))
      trouble = ""
      refreshCreateStatus()
      refreshSites()
      return
    }
    if (data.action === "cli-install") {
      notice = strings.t("start.cliInstalled")
      refreshCreateInfo()
      return
    }
    if (data.action === "worktree-create" || data.action === "worktree-remove" || data.action === "worktree-setup") {
      if (data.action === "worktree-create") notice = strings.t("apps.worktreeCreated").arg(site)
      else if (data.action === "worktree-remove") notice = strings.t("apps.worktreeRemoved").arg(site)
      else if (data.ran === true) notice = strings.t("apps.worktreeRan").arg(site)
      else notice = strings.t("apps.worktreeHeld")
      refreshSites()
      refreshWorktrees(selectedSite)
      return
    }
    if (data.action === "https-on" || data.action === "https-off") {
      if (data.action === "https-on") notice = strings.t("apps.httpsOn")
      else notice = strings.t("apps.httpsOff")
      refreshHttps(site)
      return
    }
    if (data.action === "alias-add" || data.action === "alias-remove") {
      var aliasName = cleanName(data.alias)
      if (data.action === "alias-add") notice = strings.t("apps.aliasAdded").arg(aliasName).arg(site)
      else notice = strings.t("apps.aliasRemoved").arg(aliasName).arg(site)
      refreshSites()
      return
    }
    if (data.action === "link" || data.action === "hide" || data.action === "show" || data.action === "unlink") {
      if (data.action === "link") {
        notice = strings.t("apps.linked").arg(site)
        if (site !== "") {
          scopeChosen = true
          selectedSite = site
        }
      } else if (data.action === "hide") {
        notice = strings.t("apps.hiddenNotice").arg(site)
      } else if (data.action === "show") {
        notice = strings.t("apps.shownNotice").arg(site)
      } else {
        notice = strings.t("apps.unlinkedNotice").arg(site)
      }
      refreshSites()
      return
    }
    if (data.action === "isolate") {
      if (id === "php") notice = strings.t("card.isolatedPhp").arg(site).arg(cleanVersion(data.version))
      else if (data.version === "latest" || data.version === "lts") notice = strings.t("card.isolatedLoose").arg(name).arg(site)
      else notice = strings.t("card.isolated").arg(name).arg(site).arg(cleanVersion(data.version))
      refreshSites()
      if (id === "php") refreshPhp()
      return
    }
    if (data.action === "unisolate") {
      if (id === "php") notice = strings.t("card.unisolatedPhp").arg(site)
      else notice = strings.t("card.unisolated").arg(name).arg(site)
      refreshSites()
      if (id === "php") refreshPhp()
      return
    }
    if (data.action === "lang-add") {
      var added = languageName(id)
      if (added === "") {
        var addedKey = "lang." + id
        added = strings.t(addedKey)
      }
      if (added && added !== "lang." + id) notice = strings.t("lang.added").arg(added)
      refresh()
      return
    }
    if (data.action === "install" || data.action === "remove" || data.action === "update") {
      var installedVersion = cleanVersion(data.version)
      if (data.action === "install") notice = strings.t("card.installed").arg(name).arg(installedVersion)
      else if (data.action === "remove") notice = strings.t("card.removed").arg(name).arg(installedVersion)
      else notice = strings.t("card.updated").arg(name).arg(installedVersion)
      refresh()
      if (id === "php") {
        refreshSites()
        refreshPhp()
      }
      return
    }
    if (data.action === "phpini") {
      if (data.step === "save") {
        notice = strings.t("card.phpSaved").arg(cleanVersion(data.version))
        refreshSites()
        refreshPhp()
      }
      return
    }
    if (data.action === "dev-start") {
      var startedSite = cleanName(data.site)
      if (startedSite !== "" && data.finished === true) {
        notice = strings.t("apps.devFinished").arg(startedSite)
        finishedSite = startedSite
      } else if (startedSite !== "") {
        notice = strings.t("card.started").arg(startedSite)
        if (finishedSite === startedSite) finishedSite = ""
      }
      if (kind === "dev") holdRunModal(kind)
      refreshSites()
      return
    }
    if (data.action === "dev-stop") {
      var stoppedSite = cleanName(data.site)
      if (stoppedSite !== "") notice = strings.t("card.stopped").arg(stoppedSite)
      if (stoppedSite !== "" && finishedSite === stoppedSite) finishedSite = ""
      if (kind === "dev-stop") holdRunModal(kind)
      refreshSites()
      return
    }
    if (data.action === "browser" || data.action === "open") {
      var opened = cleanName(data.site)
      var target = data.target
      var openedPort = Number(data.port)
      if ((target === "browser" || data.action === "browser") && data.dev === true) {
        if (openedPort >= 1024 && openedPort <= 65535) {
          notice = strings.t("card.rustOpened").arg(String(openedPort))
        }
        refreshSites()
        return
      }
      if (target === "browser" && openedPort >= 8100 && openedPort <= 8199) {
        patchSite(opened, { port: openedPort })
        notice = strings.t("card.serving").arg(opened)
        refreshSites()
      } else if (opened !== "" && (target === "editor" || target === "terminal" || target === "folder")) {
        notice = strings.t("card.opened").arg(opened)
      }
      return
    }
    if (data.action === "star") {
      var starred = cleanName(data.site)
      patchSite(starred, { favorite: data.favorite === true })
      notice = data.favorite === true
        ? strings.t("card.starred").arg(starred)
        : strings.t("card.unstarred").arg(starred)
      return
    }
    if (data.action === "service-db") {
      notice = strings.t("svc.createdDb").arg(cleanDbName(data.name))
      return
    }
    if (data.action === "service" || data.action === "service-install" || data.action === "service-remove") {
      var serviceId = cleanId(data.id)
      if (data.action === "service-install") notice = strings.t("svc.installed").arg(serviceName(serviceId))
      else if (data.action === "service-remove") notice = strings.t("svc.removed").arg(serviceName(serviceId))
      else if (data.restarted === true) notice = strings.t("svc.restarted").arg(serviceName(serviceId))
      else if (data.running === true) notice = strings.t("card.started").arg(serviceName(serviceId))
      else notice = strings.t("card.stopped").arg(serviceName(serviceId))
      refreshServices()
      refreshSites()
      return
    }
    if (data.action === "system") notice = strings.t("card.usingSystem").arg(name)
    else if (data.version === "latest" || data.version === "lts") notice = strings.t("card.switchedLoose").arg(name)
    else notice = strings.t("card.switched").arg(name).arg(cleanVersion(data.version))
    refresh()
    if (id === "php") {
      refreshSites()
      refreshPhp()
    }
  }


  Process {
    id: statusProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyStatus(text)
    }
  }

  Process {
    id: sitesProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applySites(text)
    }
  }

  Process {
    id: servicesProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyServices(text)
    }
  }

  Process {
    id: serviceLogsProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyServiceLogs(text)
    }
  }

  Process {
    id: logsProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyLogs(text)
    }
  }

  Process {
    id: logProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyLog(text)
    }
  }

  Process {
    id: logClearProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyLog(text)
    }
  }

  Process {
    id: dumpsProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyDumps(text)
    }
  }

  Process {
    id: dumpsDeleteProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyDumpDelete(text)
    }
  }

  Process {
    id: httpsProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyHttps(text)
    }
  }

  Process {
    id: worktreesProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyWorktrees(text)
    }
  }

  Process {
    id: phpProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyPhp(text)
    }
    onExited: {
      if (root.phpRefreshPending) root.refreshPhp()
    }
  }

  Process {
    id: xdebugStatusProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyXdebugStatus(text)
    }
  }

  Process {
    id: xdebugActionProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.finishXdebugAction(text)
    }
    onExited: {
      if (exitCode !== 0 && !root.xdebugError)
        root.xdebugError = root.strings.t("php.xdebugFailed")
    }
  }

  Process {
    id: jobProc
    stdout: SplitParser { onRead: function(line) { root.jobOut += line } }
    onExited: root.finishJob(root.jobOut, exitCode)
  }

  Process {
    id: notifyProc
  }

  Process {
    id: createProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyCreateStatus(text)
    }
  }

  Process {
    id: createInfoProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyCreateInfo(text)
    }
  }

  Process {
    id: setupCheckProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applySetupCheck(text)
    }
  }

  Process {
    id: updatesProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyUpdateCheck(text)
    }
  }

  Timer {
    id: createPoll
    interval: 1000
    repeat: true
    running: false
    onTriggered: root.refreshCreateStatus()
  }

  Timer {
    id: runModalTimer
    repeat: false
    onTriggered: {
      if (root.busyKind !== "dev" && root.busyKind !== "dev-stop") return
      root.runModalUntil = 0
      root.busy = false
      root.busyKind = ""
    }
  }
}
