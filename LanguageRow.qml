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

  function holderFor(version) {
    if (!host) return ""
    var lang = null
    for (var i = 0; i < host.languages.length; i++) {
      if (host.languages[i].id === toolId) {
        lang = host.languages[i]
        break
      }
    }
    if (lang && lang.source === "mise" && versionsMatch(version, lang.active)) return "global"
    var sites = host.sites || []
    for (var s = 0; s < sites.length; s++) {
      var site = sites[s]
      if (toolId === "php" && versionsMatch(version, site.phpServing)) return site.name
      var tools = site.tools || []
      for (var t = 0; t < tools.length; t++) {
        if (tools[t].id === toolId && tools[t].from === "project" && versionsMatch(version, tools[t].version)) {
          return site.name
        }
      }
    }
    return ""
  }

  function holderCaption(version) {
    var holder = holderFor(version)
    if (!strings || holder === "") return ""
    if (holder === "global") return strings.t("card.versionGlobal")
    return strings.t("card.versionUsed").arg(holder)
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
    width: parent.width
    implicitHeight: root.compact ? Math.max(title.implicitHeight, versionDrop.implicitHeight) : title.implicitHeight

    PlainText {
      id: title
      visible: root.showTitle
      anchors.verticalCenter: parent.verticalCenter
      text: root.displayName
      font.pixelSize: Style.font.subtitle
      font.bold: true
    }
    PlainText {
      visible: !root.compact
      anchors.right: parent.right
      anchors.verticalCenter: title.verticalCenter
      text: root.displayRole
      color: Qt.darker(Commons.Color.popups.text, 1.35)
      font.pixelSize: Style.font.bodySmall
    }
    Dropdown {
      id: versionDrop
      visible: root.compact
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

  Flow {
    visible: !root.compact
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
      visible: !root.projectScope && root.systemVersion !== ""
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

        Flow {
          width: parent.width
          spacing: Style.space(6)

          Button {
            text: modelData
            bordered: true
            selected: root.source === "mise" && modelData === root.active
            enabled: root.canSwitch && !(root.source === "mise" && modelData === root.active)
            fontSize: Style.font.bodySmall
            onClicked: root.host.startUse(root.toolId, modelData)
          }
          Button {
            text: root.strings ? root.strings.t("card.remove") : ""
            bordered: true
            enabled: root.canSwitch && root.holderFor(modelData) === ""
            fontSize: Style.font.bodySmall
            onClicked: root.host.startRemove(root.toolId, modelData)
          }
          Button {
            text: root.strings ? root.strings.t("card.update") : ""
            bordered: true
            enabled: root.canSwitch
            fontSize: Style.font.bodySmall
            onClicked: root.host.startUpdate(root.toolId, modelData)
          }
        }

        PlainText {
          visible: root.holderCaption(modelData) !== ""
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.holderCaption(modelData)
          color: Qt.darker(Commons.Color.popups.text, 1.35)
          font.pixelSize: Style.font.caption
        }
      }
    }
  }

  PlainText {
    visible: root.installed.length === 0 && !root.compact
    text: strings ? strings.t("card.noMiseVersions") : ""
    color: Qt.darker(Commons.Color.popups.text, 1.35)
    font.pixelSize: Style.font.bodySmall
  }

  Row {
    visible: root.host && root.host.miseReady && !root.compact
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
    visible: root.host && root.host.miseReady && !root.showReleases && !root.compact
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
    visible: root.showReleases && root.releases.length > 0 && !root.compact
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
    visible: root.showReleases && !root.compact && root.releases.length === 0 && !(root.host && root.host.busy)
    text: strings ? strings.t("card.noReleases") : ""
    color: Qt.darker(Commons.Color.popups.text, 1.35)
    font.pixelSize: Style.font.bodySmall
  }

  PlainText {
    visible: root.toolId === "php" && !root.compact
    width: parent.width
    text: strings ? strings.t("card.phpNote") : ""
    color: Qt.darker(Commons.Color.popups.text, 1.35)
    font.pixelSize: Style.font.bodySmall
    wrapMode: Text.WordWrap
  }
}
