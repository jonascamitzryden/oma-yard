import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Column {
  id: root

  property var host
  property var strings
  property string toolId: ""
  property string fallbackLabel: ""
  property string fallbackRole: ""
  property string active: ""
  property string source: "none"
  property string systemVersion: ""
  property var installed: []
  property var releases: []
  property bool showRule: false
  property bool showReleases: false
  property bool projectScope: false
  property bool pinned: false
  property bool compact: false
  property bool showTitle: true
  property bool showRole: true
  property bool showVersions: true
  property bool showInstaller: true

  spacing: Style.space(6)
  width: parent.width

  readonly property string displayName: {
    var key = "lang." + toolId
    var translated = strings ? strings.t(key) : ""
    if (translated && translated !== key) return translated
    return fallbackLabel !== "" ? fallbackLabel : toolId
  }
  readonly property string displayRole: {
    var key = "role." + toolId
    var translated = strings ? strings.t(key) : ""
    if (translated && translated !== key) return translated
    return fallbackRole
  }
  readonly property bool canSwitch: host && host.miseReady && !host.busy
  readonly property string shownVersion: versionOk(active) ? String(active) : (versionOk(systemVersion) ? String(systemVersion) : "")
  readonly property string choiceKey: {
    if (!compact) return pinned && active !== "" ? active : "global"
    return shownVersion !== "" ? shownVersion : "global"
  }
  readonly property string versionHint: {
    var key = "hint." + toolId
    var translated = strings ? strings.t(key) : ""
    if (translated && translated !== key) return translated
    return strings ? strings.t("card.versionHint") : ""
  }

  function versionsMatch(a, b) {
    if (!a || !b) return false
    if (a === b) return true
    if (a.indexOf(b + ".") === 0) return true
    if (b.indexOf(a + ".") === 0) return true
    return false
  }

  function languageActive() {
    if (!host || !host.languages) return null
    for (var i = 0; i < host.languages.length; i++) {
      if (host.languages[i].id === toolId) return host.languages[i]
    }
    return null
  }

  function siteUses(site, version) {
    if (!site) return false
    if (toolId === "php" && versionsMatch(version, site.phpServing)) return true
    var tools = site.tools || []
    for (var t = 0; t < tools.length; t++) {
      if (tools[t].id === toolId && tools[t].from === "project" && versionsMatch(version, tools[t].version)) return true
    }
    return false
  }

  function versionListed(version) {
    var list = installed || []
    var want = String(version || "")
    if (want === "") return false
    for (var i = 0; i < list.length; i++) {
      if (String(list[i] || "") === want) return true
    }
    return false
  }

  function holderFor(version) {
    if (!host) return ""
    var lang = languageActive()
    if (lang && lang.source === "mise" && versionsMatch(version, lang.active)) return "global"
    var sites = host.sites || []
    for (var s = 0; s < sites.length; s++) {
      if (siteUses(sites[s], version)) return sites[s].name || "project"
    }
    return ""
  }

  function holderCaption(version) {
    if (!strings || !host) return ""
    var lang = languageActive()
    var global = lang && lang.source === "mise" && versionsMatch(version, lang.active)
    var named = ""
    var sites = host.sites || []
    var selected = String(host.selectedSite || "")
    if (selected !== "") {
      for (var s = 0; s < sites.length; s++) {
        if (sites[s].name === selected && siteUses(sites[s], version)) {
          named = selected
          break
        }
      }
    } else {
      for (var i = 0; i < sites.length; i++) {
        if (siteUses(sites[i], version)) {
          named = String(sites[i].name || "")
          break
        }
      }
    }
    if (global && named !== "") return strings.t("card.versionBoth").arg(named)
    if (named !== "") return strings.t("card.versionUsed").arg(named)
    if (global) return strings.t("card.versionGlobal")
    if (selected !== "" && holderFor(version) !== "") return strings.t("card.versionElsewhere")
    return ""
  }

  function versionOk(value) {
    return /^(latest|lts|[0-9]+(\.[0-9]+){0,3})$/.test(String(value || ""))
  }

  function versionOptions() {
    var out = []
    var list = installed || []
    var selected = choiceKey
    var seen = false
    if (compact) {
      if (projectScope && pinned) {
        out.push({ value: "global", label: strings ? strings.t("card.sameAsGlobal") : "" })
      }
    } else if (projectScope) {
      out.push({ value: "global", label: strings ? strings.t("card.sameAsGlobal") : "" })
    } else if (systemVersion !== "") {
      out.push({ value: "global", label: strings ? strings.t("card.system").arg(systemVersion) : systemVersion })
    }
    for (var i = 0; i < list.length; i++) {
      var version = String(list[i] || "")
      if (!versionOk(version)) continue
      if (version === selected) seen = true
      out.push({ value: version, label: version })
    }
    if (compact && !seen && versionOk(selected)) {
      out.push({ value: selected, label: selected })
    }
    return out
  }

  function pickVersion(value) {
    if (!canSwitch || !host) return
    if (value === choiceKey) return
    if (value === "global") host.startSystem(toolId)
    else host.startUse(toolId, value)
  }

  function submitInstall() {
    if (!canSwitch) return
    if (!/^(latest|lts|[0-9]+(\.[0-9]+){0,3})$/.test(versionField.text)) return
    host.startInstall(toolId, versionField.text)
    versionField.text = ""
  }

  Rectangle {
    visible: root.showRule
    width: parent.width
    height: Math.max(1, Style.space(1))
    color: Commons.Color.popups.border
  }

  Item {
    visible: root.showTitle || root.showRole || (root.compact && root.showVersions)
    width: parent.width
    implicitHeight: root.compact && root.showVersions ? Math.max(title.implicitHeight, versionDrop.implicitHeight) : title.implicitHeight

    PlainText {
      id: title
      visible: root.showTitle
      anchors.verticalCenter: parent.verticalCenter
      text: root.displayName
      font.pixelSize: Style.font.subtitle
      font.bold: true
    }
    PlainText {
      visible: !root.compact && root.showRole
      anchors.right: parent.right
      anchors.verticalCenter: title.verticalCenter
      text: root.displayRole
      color: Qt.darker(Commons.Color.popups.text, 1.35)
      font.pixelSize: Style.font.bodySmall
    }
    Dropdown {
      id: versionDrop
      visible: root.compact && root.showVersions
      enabled: root.canSwitch
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      width: root.showTitle ? Math.min(Style.space(168), parent.width * 0.62) : parent.width
      showLabel: false
      rowHeight: Style.space(32)
      popupRowHeight: Style.space(32)
      options: root.versionOptions()
      onChanged: function(value) { root.pickVersion(value) }

      Binding {
        target: versionDrop
        property: "value"
        value: root.choiceKey
        when: !versionDrop.popupOpen
      }
    }
  }

  PlainText {
    visible: !root.showVersions
    width: parent.width
    wrapMode: Text.WordWrap
    text: root.displayRole
    color: Qt.darker(Commons.Color.popups.text, 1.35)
    font.pixelSize: Style.font.bodySmall
  }

  Flow {
    visible: !root.compact && root.showVersions && root.installed && (root.projectScope || (root.systemVersion !== "" && !root.versionListed(root.systemVersion)))
    width: parent.width
    spacing: Style.space(6)

    Button {
      visible: root.projectScope
      text: strings ? strings.t("card.sameAsGlobal") : ""
      bordered: true
      selected: !root.pinned
      enabled: root.canSwitch && root.pinned
      fontSize: Style.font.bodySmall
      onClicked: root.host.startSystem(root.toolId)
    }

    Button {
      visible: !root.projectScope && root.systemVersion !== "" && root.installed && !root.versionListed(root.systemVersion)
      text: strings ? strings.t("card.system").arg(root.systemVersion) : root.systemVersion
      bordered: true
      selected: root.source === "system"
      enabled: root.canSwitch && root.source !== "system"
      fontSize: Style.font.bodySmall
      onClicked: root.host.startSystem(root.toolId)
    }

    Repeater {
      model: root.compact ? root.installed : []
      delegate: Button {
        required property string modelData
        text: modelData
        bordered: true
        selected: root.source === "mise" && modelData === root.active
        enabled: root.canSwitch && !(root.source === "mise" && modelData === root.active)
        fontSize: Style.font.bodySmall
        onClicked: root.host.startUse(root.toolId, modelData)
      }
    }
  }

  Column {
    visible: !root.compact
    width: parent.width
    spacing: Style.space(6)

    Repeater {
      model: root.compact ? [] : root.installed
      delegate: Column {
        required property string modelData
        width: parent.width
        spacing: Style.space(2)

        Item {
          id: versionRow
          width: parent.width
          readonly property bool cramped: width < versionButton.implicitWidth + removeButton.implicitWidth + updateButton.implicitWidth + Style.space(28)
          implicitHeight: cramped
                         ? versionButton.implicitHeight + actionFlow.implicitHeight + Style.space(4)
                         : Math.max(versionButton.implicitHeight, actionFlow.implicitHeight)

          Button {
            id: versionButton
            anchors.left: parent.left
            anchors.top: parent.top
            text: modelData
            bordered: true
            selected: root.projectScope
                      ? (root.pinned && root.source === "mise" && modelData === root.active)
                      : (root.source === "mise" && modelData === root.active)
            enabled: root.canSwitch && !(root.projectScope
                      ? (root.pinned && root.source === "mise" && modelData === root.active)
                      : (root.source === "mise" && modelData === root.active))
            fontSize: Style.font.bodySmall
            onClicked: root.host.startUse(root.toolId, modelData)
          }

          Flow {
            id: actionFlow
            anchors.top: versionRow.cramped ? versionButton.bottom : parent.top
            anchors.topMargin: versionRow.cramped ? Style.space(4) : 0
            anchors.left: versionRow.cramped ? parent.left : undefined
            anchors.right: versionRow.cramped ? undefined : parent.right
            spacing: Style.space(6)

            Button {
              id: removeButton
              text: root.strings ? root.strings.t("card.remove") : ""
              bordered: true
              enabled: root.canSwitch && root.host && root.host.languages && root.host.sites && root.holderFor(modelData) === ""
              fontSize: Style.font.bodySmall
              onClicked: root.host.startRemove(root.toolId, modelData)
            }
            Button {
              id: updateButton
              text: root.strings ? root.strings.t("card.update") : ""
              bordered: true
              enabled: root.canSwitch
              fontSize: Style.font.bodySmall
              onClicked: root.host.startUpdate(root.toolId, modelData)
            }
          }
        }

        PlainText {
          visible: captionText !== ""
          width: parent.width
          wrapMode: Text.WordWrap
          text: captionText
          color: Qt.darker(Commons.Color.popups.text, 1.35)
          font.pixelSize: Style.font.caption

          readonly property string captionText: {
            if (root.host) {
              var _langs = root.host.languages
              var _sites = root.host.sites
              var _site = root.host.selectedSite
            }
            return root.holderCaption(modelData)
          }
        }
      }
    }
  }

  PlainText {
    visible: root.projectScope && !root.compact && root.showVersions && root.installed && root.systemVersion !== "" && !root.versionListed(root.systemVersion)
    width: parent.width
    wrapMode: Text.WordWrap
    text: strings ? strings.t("card.system").arg(root.systemVersion) : ""
    color: Qt.darker(Commons.Color.popups.text, 1.35)
    font.pixelSize: Style.font.bodySmall
  }

  PlainText {
    visible: !root.compact && root.showVersions && (!root.installed || root.installed.length === 0)
    width: parent.width
    wrapMode: Text.WordWrap
    text: strings ? strings.t("card.noMiseVersions") : ""
    color: Qt.darker(Commons.Color.popups.text, 1.35)
    font.pixelSize: Style.font.bodySmall
  }

  Row {
    visible: root.showInstaller && root.host && root.host.miseReady && !root.compact
    width: parent.width
    spacing: Style.space(6)

    TextField {
      id: versionField
      width: Math.max(Style.space(80), parent.width - installButton.implicitWidth - parent.spacing)
      enabled: root.canSwitch
      placeholderText: root.versionHint
      validator: RegularExpressionValidator { regularExpression: /^(latest|lts|[0-9]+(\.[0-9]+){0,3})$/ }
      onAccepted: root.submitInstall()
    }

    Button {
      id: installButton
      text: strings ? strings.t("card.install") : ""
      bordered: true
      enabled: root.canSwitch && versionField.acceptableInput
      onClicked: root.submitInstall()
    }
  }

  Button {
    visible: root.showInstaller && root.host && root.host.miseReady && !root.showReleases && !root.compact
    text: strings ? strings.t("card.releases") : ""
    bordered: true
    fontSize: Style.font.bodySmall
    enabled: root.canSwitch
    onClicked: {
      root.showReleases = true
      if (root.releases.length === 0) root.host.startReleases(root.toolId)
    }
  }

  Flow {
    visible: root.showInstaller && root.showReleases && root.releases.length > 0 && !root.compact
    width: parent.width
    spacing: Style.space(6)

    Repeater {
      model: root.releases
      delegate: Button {
        required property string modelData
        text: modelData
        bordered: true
        enabled: root.canSwitch
        fontSize: Style.font.bodySmall
        onClicked: root.host.startInstall(root.toolId, modelData)
      }
    }
  }

  PlainText {
    visible: root.showInstaller && root.showReleases && !root.compact && root.releases.length === 0 && !(root.host && root.host.busy)
    text: strings ? strings.t("card.noReleases") : ""
    color: Qt.darker(Commons.Color.popups.text, 1.35)
    font.pixelSize: Style.font.bodySmall
  }

  PlainText {
    visible: root.showInstaller && root.toolId === "php" && !root.compact
    width: parent.width
    text: strings ? strings.t("card.phpNote") : ""
    color: Qt.darker(Commons.Color.popups.text, 1.35)
    font.pixelSize: Style.font.bodySmall
    wrapMode: Text.WordWrap
  }
}
