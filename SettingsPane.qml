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
    updates: { automatic: false, yard: true, runtimes: true, mailpit: true }
  })
  property var frontStatus: null
  property bool preferencesBusy: false
  property bool frontBusy: false
  property bool updatesBusy: false
  property string settingsError: ""
  property string frontNotice: ""
  property string updatesError: ""
  property string addPath: ""
  property var updateResult: null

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
        || sectionShown("settings.projectsTitle")
        || sectionShown("settings.frontTitle")
  }
  readonly property bool frontInstalled: frontStatus
      && (frontStatus.nginxConfig || frontStatus.nginx || frontStatus.dnsmasq || frontStatus.route || frontStatus.helper)
  readonly property bool frontReady: frontStatus
      && frontStatus.nginx && frontStatus.dnsmasq && frontStatus.route

  function yard() {
    return host ? host.yardProgram() : ""
  }

  function refresh() {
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
      updates: data.settings.updates || { automatic: false, yard: true, runtimes: true, mailpit: true }
    }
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
    return updates.yard === true || updates.runtimes === true || updates.mailpit === true
  }

  function updateTimeText() {
    if (!phrases || !updateResult || !updateResult.checkedAtText) return ""
    return phrases.t("settings.lastChecked").arg(updateResult.checkedAtText)
  }

  Component.onCompleted: refresh()

  Connections {
    target: root.host
    function onUpdateCheckResultChanged() {
      if (!root.host || !root.host.updateCheckResult) return
      root.updateResult = root.host.updateCheckResult
      root.updatesBusy = false
      root.updatesError = ""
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

      PlainText {
        width: parent.width
        wrapMode: Text.WordWrap
        text: root.phrases ? root.phrases.t("settings.savedAt") : ""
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
}
