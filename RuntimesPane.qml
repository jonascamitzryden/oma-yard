import QtQuick
import QtQuick.Controls
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Item {
  id: root
  required property var host
  width: parent ? parent.width : 0
  height: parent ? parent.height : 0

  property string langId: "php"
  property bool addOpen: false
  property bool versionOpen: false
  property string addLang: "elixir"
  property string xdebugConfirmVersion: ""
  onLangIdChanged: xdebugConfirmVersion = ""

  readonly property bool stacked: width > 0 && width < 640
  readonly property var phrases: host && host.phrases ? host.phrases : null
  readonly property var addCatalog: ["elixir", "bun", "deno", "zig", "clojure", "scala", "vue", "react"]
  readonly property var current: {
    if (!host || host.selectedSite === "") return null
    var site = host.siteNamed(host.selectedSite)
    if (!site || site.hidden === true || site.missing === true) return null
    return site
  }
  readonly property var chosen: language(langId)
  readonly property var addOptions: missingLanguages()
  readonly property bool canAddVersion: canInstallVersion(langId)

  function language(id) {
    if (!host || !host.languages) return null
    for (var i = 0; i < host.languages.length; i++) {
      if (host.languages[i].id === id) return host.languages[i]
    }
    return null
  }

  function siteTool(id) {
    if (!current || !current.tools) return null
    for (var i = 0; i < current.tools.length; i++) {
      if (current.tools[i].id === id) return current.tools[i]
    }
    return null
  }

  function xdebugMismatchText(version) {
    if (!current) return ""
    var projectPhp = siteTool("php")
    if (!projectPhp || !projectPhp.version || projectPhp.version === version) return ""
    return phrases
        ? phrases.t("php.xdebugProjectMismatch").arg(current.name).arg(projectPhp.version).arg(version)
        : "The selected project uses PHP " + projectPhp.version + ". This affects PHP " + version + " only."
  }

  function matchesQuery(lang) {
    var q = host && host.query ? String(host.query).trim().toLowerCase() : ""
    if (q === "") return true
    if (!lang) return false
    var label = langLabel(lang.id)
    if (label === "" && lang.label) label = String(lang.label)
    return label.toLowerCase().indexOf(q) >= 0
  }

  function shownLanguageCount() {
    var list = host && host.languages ? host.languages : []
    var count = 0
    for (var i = 0; i < list.length; i++) {
      if (matchesQuery(list[i])) count++
    }
    return count
  }

  function langLabel(id) {
    if (!phrases) return ""
    var key = "lang." + id
    var label = phrases.t(key)
    return label && label !== key ? label : ""
  }

  function letter(label) {
    var text = String(label || "")
    for (var i = 0; i < text.length; i++) {
      var ch = text.charAt(i)
      if (/[A-Za-z]/.test(ch)) return ch.toUpperCase()
    }
    return ""
  }

  function missingLanguages() {
    var out = []
    var have = {}
    var langs = host && host.languages ? host.languages : []
    for (var i = 0; i < langs.length; i++) have[langs[i].id] = true
    for (var j = 0; j < addCatalog.length; j++) {
      var id = addCatalog[j]
      if (have[id] === true) continue
      var label = langLabel(id)
      if (label === "") continue
      out.push({ value: id, label: label })
    }
    return out
  }

  function canInstallVersion(id) {
    return id === "php" || id === "node" || id === "go" || id === "python"
        || id === "ruby" || id === "java" || id === "elixir" || id === "bun"
        || id === "deno" || id === "zig" || id === "clojure" || id === "scala"
        || id === "dotnet" || id === "vue" || id === "react"
  }

  function chooseLang(id) {
    if (!id) return
    langId = id
    versionOpen = false
  }

  function keepLang() {
    if (language(langId)) return
    if (language("php")) langId = "php"
    else if (host && host.languages && host.languages.length > 0) langId = host.languages[0].id
  }

  function focusRequestedLanguage() {
    var requested = host ? String(host.requestedRuntime || "") : ""
    if (requested === "") return
    if (language(requested)) chooseLang(requested)
    host.requestedRuntime = ""
  }

  function syncAddLang() {
    var options = addOptions
    for (var i = 0; i < options.length; i++) {
      if (options[i].value === addLang) return
    }
    addLang = options.length > 0 ? options[0].value : ""
  }

  function submitVersion() {
    if (!host || !canAddVersion) return
    if (!/^(latest|lts|[0-9]+(\.[0-9]+){0,3})$/.test(versionField.text)) return
    host.startInstall(langId, versionField.text)
    versionField.text = ""
    versionOpen = false
  }

  function submitLanguage() {
    if (!host || addLang === "") return
    host.startLangAdd(addLang)
    addOpen = false
  }

  function hasReleases() {
    if (!host || !host.releaseLists) return false
    var list = host.releaseLists[langId]
    return Array.isArray(list) && list.length > 0
  }

  Connections {
    target: root.host
    function onRequestedRuntimeChanged() { root.focusRequestedLanguage() }
    function onLanguagesChanged() {
      root.focusRequestedLanguage()
      root.keepLang()
      root.syncAddLang()
    }
  }

  Component.onCompleted: focusRequestedLanguage()

  Item {
    id: listPane
    width: root.stacked ? parent.width : Math.min(260, Math.round(parent.width * 0.42))
    height: root.stacked ? Math.round(parent.height * 0.5) : parent.height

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
        spacing: Style.space(2)

        Repeater {
          model: root.host ? root.host.languages : []
          delegate: LangRow {
            pane: root
            rowWidth: listColumn.width
            visible: root.matchesQuery(modelData)
          }
        }

        PlainText {
          visible: root.host && root.host.languages && root.host.languages.length > 0
                   && root.shownLanguageCount() === 0
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.phrases ? root.phrases.t("nav.none") : ""
          color: Qt.darker(Commons.Color.popups.text, 1.35)
          font.pixelSize: Style.font.bodySmall
        }

        PlainText {
          visible: root.host && root.host.statusReady && (!root.host.languages || root.host.languages.length === 0)
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.phrases ? root.phrases.t("lang.empty") : ""
          color: Qt.darker(Commons.Color.popups.text, 1.35)
          font.pixelSize: Style.font.bodySmall
        }

        Button {
          visible: root.addOptions.length > 0
          text: root.phrases ? root.phrases.t("lang.add") : ""
          bordered: false
          selected: root.addOpen
          fontSize: Style.font.bodySmall
          enabled: root.host && !root.host.busy
          onClicked: root.addOpen = !root.addOpen
        }

        Column {
          visible: root.addOpen && root.addOptions.length > 0
          width: parent.width
          spacing: Style.space(6)

          Dropdown {
            id: addDrop
            width: parent.width
            showLabel: false
            rowHeight: Style.space(32)
            popupRowHeight: Style.space(32)
            options: root.addOptions
            onChanged: function(value) { root.addLang = value }

            Binding {
              target: addDrop
              property: "value"
              value: root.addLang
              when: !addDrop.popupOpen
            }
          }

          PlainText {
            visible: root.addLang === "elixir"
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("lang.elixirNote") : ""
            color: Qt.darker(Commons.Color.popups.text, 1.35)
            font.pixelSize: Style.font.caption
          }
          PlainText {
            visible: root.addLang === "vue"
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("lang.vueNote") : ""
            color: Qt.darker(Commons.Color.popups.text, 1.35)
            font.pixelSize: Style.font.caption
          }
          PlainText {
            visible: root.addLang === "react"
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("lang.reactNote") : ""
            color: Qt.darker(Commons.Color.popups.text, 1.35)
            font.pixelSize: Style.font.caption
          }

          Button {
            text: root.phrases ? root.phrases.t("lang.addButton") : ""
            bordered: false
            selected: true
            fontSize: Style.font.bodySmall
            enabled: root.host && !root.host.busy && root.addLang !== ""
            onClicked: root.submitLanguage()
          }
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
          visible: !root.chosen
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.phrases ? root.phrases.t("lang.choose") : ""
          color: Qt.darker(Commons.Color.popups.text, 1.25)
          font.pixelSize: Style.font.body
        }

        PlainText {
          visible: root.chosen !== null
          width: parent.width
          wrapMode: Text.WordWrap
          text: {
            if (!root.host || !root.phrases) return ""
            if (!root.current) return root.phrases.t("card.forMachine")
            return root.phrases.t("card.forProject").arg(root.current.name)
          }
          font.pixelSize: Style.font.bodySmall
          color: Qt.darker(Commons.Color.popups.text, 1.35)
        }

        Button {
          visible: root.chosen !== null && root.host && root.host.selectedSite !== ""
          text: root.phrases ? root.phrases.t("card.allTerminals") : ""
          bordered: false
          fontSize: Style.font.bodySmall
          onClicked: {
            root.host.scopeChosen = true
            root.host.selectedSite = ""
          }
        }

        PlainText {
          visible: root.langId === "php" && root.current && root.current.phpWants !== ""
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.current && root.phrases ? root.phrases.t("card.phpWants").arg(root.current.phpWants) : ""
          font.pixelSize: Style.font.caption
          color: Qt.darker(Commons.Color.popups.text, 1.35)
        }
        PlainText {
          visible: root.langId === "node" && root.current && root.current.nodeWants !== ""
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.current && root.phrases ? root.phrases.t("card.nodeWants").arg(root.current.nodeWants) : ""
          font.pixelSize: Style.font.caption
          color: Qt.darker(Commons.Color.popups.text, 1.35)
        }
        PlainText {
          visible: root.langId === "php" && root.current && root.current.phpServing !== ""
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.current && root.phrases ? root.phrases.t("card.sitePhp").arg(root.current.phpServing) : ""
          font.pixelSize: Style.font.caption
          color: Qt.darker(Commons.Color.popups.text, 1.35)
        }
        PlainText {
          visible: root.langId === "node" && root.current && root.current.nvmrc !== ""
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.current && root.phrases ? root.phrases.t("card.nvmrc").arg(root.current.nvmrc) : ""
          font.pixelSize: Style.font.caption
          color: Qt.darker(Commons.Color.popups.text, 1.35)
        }
        PlainText {
          visible: root.langId === "rust" && root.current && root.current.rustWants !== ""
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.current && root.phrases ? root.phrases.t("card.rustWants").arg(root.current.rustWants) : ""
          font.pixelSize: Style.font.caption
          color: Qt.darker(Commons.Color.popups.text, 1.35)
        }
        PlainText {
          visible: root.langId === "php" && root.current !== null
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.phrases ? root.phrases.t("card.pickPhp") : ""
          font.pixelSize: Style.font.caption
          color: Qt.darker(Commons.Color.popups.text, 1.35)
        }

        LanguageRow {
          visible: root.chosen !== null
          width: parent.width
          compact: false
          showTitle: false
          showRole: false
          showRule: false
          showInstaller: false
          host: root.host
          strings: root.host ? root.host.phrases : null
          toolId: root.langId
          projectScope: root.current !== null
          releases: []
          fallbackLabel: root.chosen ? root.chosen.label : ""
          fallbackRole: root.chosen ? root.chosen.role : ""
          pinned: {
            var pin = root.siteTool(root.langId)
            return pin ? pin.from === "project" : false
          }
          active: {
            var pin = root.siteTool(root.langId)
            if (pin && pin.version !== "") return pin.version
            return root.chosen ? root.chosen.active : ""
          }
          source: {
            var pin = root.siteTool(root.langId)
            if (!pin) return root.chosen ? root.chosen.source : "none"
            return pin.from === "project" ? "mise" : "global"
          }
          systemVersion: root.chosen ? root.chosen.system : ""
          installed: root.chosen ? root.chosen.installed : []
        }

        Button {
          visible: root.chosen !== null && root.canAddVersion
          text: root.phrases ? root.phrases.t("lang.installVersion") : ""
          bordered: false
          selected: root.versionOpen
          fontSize: Style.font.bodySmall
          enabled: root.host && !root.host.busy
          onClicked: root.versionOpen = !root.versionOpen
        }

        Column {
          visible: root.versionOpen && root.canAddVersion
          width: parent.width
          spacing: Style.space(6)

          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: {
              if (!root.phrases) return ""
              return root.current ? root.phrases.t("card.projectHint") : root.phrases.t("card.installHint")
            }
            font.pixelSize: Style.font.caption
            color: Qt.darker(Commons.Color.popups.text, 1.35)
          }
          PlainText {
            visible: root.langId === "php"
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("card.phpNote") : ""
            font.pixelSize: Style.font.caption
            color: Qt.darker(Commons.Color.popups.text, 1.35)
          }

          Row {
            width: parent.width
            spacing: Style.space(6)

            TextField {
              id: versionField
              width: Math.max(Style.space(80), parent.width - versionInstall.implicitWidth - parent.spacing)
              enabled: root.host && !root.host.busy
              placeholderText: root.phrases ? root.phrases.t("card.versionHint") : ""
              font.pixelSize: Style.font.bodySmall
              validator: RegularExpressionValidator { regularExpression: /^(latest|lts|[0-9]+(\.[0-9]+){0,3})$/ }
              onAccepted: root.submitVersion()
            }

            Button {
              id: versionInstall
              text: root.phrases ? root.phrases.t("card.install") : ""
              bordered: false
              selected: true
              fontSize: Style.font.bodySmall
              enabled: root.host && !root.host.busy && versionField.acceptableInput
              onClicked: root.submitVersion()
            }
          }

          Button {
            text: root.phrases ? root.phrases.t("card.releases") : ""
            bordered: false
            fontSize: Style.font.bodySmall
            enabled: root.host && !root.host.busy
            onClicked: {
              if (!root.host.releaseLists[root.langId] || root.host.releaseLists[root.langId].length === 0)
                root.host.startReleases(root.langId)
            }
          }

          Flow {
            visible: root.hasReleases()
            width: parent.width
            spacing: Style.space(6)

            Repeater {
              model: root.host && root.host.releaseLists[root.langId] ? root.host.releaseLists[root.langId] : []
              delegate: Button {
                required property string modelData
                text: modelData
                bordered: false
                fontSize: Style.font.bodySmall
                enabled: root.host && !root.host.busy
                onClicked: root.host.startInstall(root.langId, modelData)
              }
            }
          }
        }

        PlainText {
          visible: root.langId === "php" && root.host && root.host.xdebugVersions.length > 0
          width: parent.width
          text: root.phrases ? root.phrases.t("php.xdebugTitle") : ""
          font.pixelSize: Style.font.bodySmall
          font.bold: true
        }
        Repeater {
          model: root.langId === "php" && root.host ? root.host.xdebugVersions : []
          delegate: Column {
            required property var modelData
            width: parent.width
            spacing: Style.space(4)

            Row {
              width: parent.width
              spacing: Style.space(8)

              PlainText {
                width: Math.max(Style.space(150), parent.width - xdebugAction.implicitWidth - parent.spacing)
                text: root.phrases
                    ? root.phrases.t("php.xdebugVersion").arg(modelData.version).arg(root.phrases.t("php.xdebug." + modelData.status))
                    : modelData.version + " · " + modelData.status
                font.pixelSize: Style.font.bodySmall
                verticalAlignment: Text.AlignVCenter
              }

              Button {
                id: xdebugAction
                visible: modelData.status === "enabled" || modelData.status === "broken"
                    || (modelData.status === "disabled" && root.xdebugConfirmVersion !== modelData.version)
                text: modelData.status === "enabled" || modelData.status === "broken"
                    ? (root.phrases ? root.phrases.t("php.xdebugDisable") : "Disable")
                    : (root.phrases ? root.phrases.t("php.xdebugEnable") : "Enable")
                bordered: false
                fontSize: Style.font.caption
                enabled: root.host && !root.host.busy && !root.host.xdebugBusy
                onClicked: {
                  if (modelData.status === "enabled" || modelData.status === "broken") root.host.setXdebug(modelData.version, false)
                  else root.xdebugConfirmVersion = modelData.version
                }
              }
            }

            PlainText {
              visible: root.xdebugMismatchText(modelData.version) !== ""
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.xdebugMismatchText(modelData.version)
              color: Qt.darker(Commons.Color.popups.text, 1.35)
              font.pixelSize: Style.font.caption
            }

            PlainText {
              visible: modelData.status === "broken"
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.phrases ? root.phrases.t("php.xdebugBroken") : "PHP could not load Xdebug. Disable it to recover."
              color: Commons.Color.warning
              font.pixelSize: Style.font.caption
            }

            Row {
              visible: root.xdebugConfirmVersion === modelData.version && modelData.status === "disabled"
              width: parent.width
              spacing: Style.space(6)

              PlainText {
                width: Math.max(Style.space(120), parent.width - xdebugConfirm.implicitWidth - xdebugCancel.implicitWidth - 2 * parent.spacing)
                wrapMode: Text.WordWrap
                text: root.phrases ? root.phrases.t("php.xdebugConfirm").arg(modelData.version) : "Enable Xdebug for this PHP version?"
                font.pixelSize: Style.font.caption
              }
              Button {
                id: xdebugConfirm
                text: root.phrases ? root.phrases.t("php.xdebugConfirmButton") : "Confirm"
                bordered: false
                selected: true
                fontSize: Style.font.caption
                enabled: root.host && !root.host.busy && !root.host.xdebugBusy
                onClicked: {
                  root.xdebugConfirmVersion = ""
                  root.host.setXdebug(modelData.version, true)
                }
              }
              Button {
                id: xdebugCancel
                text: root.phrases ? root.phrases.t("php.xdebugCancel") : "Cancel"
                bordered: false
                fontSize: Style.font.caption
                onClicked: root.xdebugConfirmVersion = ""
              }
            }
          }
        }
        PlainText {
          visible: root.langId === "php" && root.host && root.host.xdebugVersions.length === 0
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.phrases ? root.phrases.t("php.xdebugNone") : "No mise managed PHP versions are installed."
          color: Qt.darker(Commons.Color.popups.text, 1.35)
          font.pixelSize: Style.font.caption
        }
        PlainText {
          visible: root.langId === "php" && root.host && root.host.xdebugVersions.some(function(item) { return item.status === "unavailable" })
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.phrases ? root.phrases.t("php.xdebugUnavailable") : "Xdebug is not installed for one or more PHP versions."
          color: Qt.darker(Commons.Color.popups.text, 1.35)
          font.pixelSize: Style.font.caption
        }
        PlainText {
          visible: root.langId === "php" && root.host && root.host.xdebugError !== ""
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.host ? root.host.xdebugError : ""
          color: Commons.Color.warning
          font.pixelSize: Style.font.caption
        }
        PlainText {
          visible: root.langId === "php" && root.host && root.host.phpReady
          width: parent.width
          wrapMode: Text.WordWrap
          text: {
            if (!root.phrases || !root.host) return ""
            var version = root.host.phpini.version !== "" ? root.host.phpini.version : root.host.phpLabel
            return root.phrases.t("php.settingsFor").arg(version)
          }
          font.pixelSize: Style.font.bodySmall
          font.bold: true
        }
        PlainText {
          visible: root.langId === "php" && root.host && root.host.phpReady
          text: root.phrases ? root.phrases.t("php.memoryField") : ""
          font.pixelSize: Style.font.caption
          color: Qt.darker(Commons.Color.popups.text, 1.35)
        }
        TextField {
          id: memoryField
          visible: root.langId === "php" && root.host && root.host.phpReady
          width: parent.width
          placeholderText: root.phrases ? root.phrases.t("php.memoryField") : ""
          font.pixelSize: Style.font.bodySmall
          validator: RegularExpressionValidator { regularExpression: /^(-1|[0-9]+[KMG]?)$/ }
        }
        PlainText {
          visible: root.langId === "php" && root.host && root.host.phpReady
          text: root.phrases ? root.phrases.t("php.uploadField") : ""
          font.pixelSize: Style.font.caption
          color: Qt.darker(Commons.Color.popups.text, 1.35)
        }
        TextField {
          id: uploadField
          visible: root.langId === "php" && root.host && root.host.phpReady
          width: parent.width
          placeholderText: root.phrases ? root.phrases.t("php.uploadField") : ""
          font.pixelSize: Style.font.bodySmall
          validator: RegularExpressionValidator { regularExpression: /^(-1|[0-9]+[KMG]?)$/ }
        }
        Connections {
          target: root.host
          function onPhpiniChanged() {
            if (!memoryField.activeFocus) memoryField.text = root.host.phpini.memory
            if (!uploadField.activeFocus) uploadField.text = root.host.phpini.upload
          }
          Component.onCompleted: {
            if (!root.host) return
            memoryField.text = root.host.phpini.memory
            uploadField.text = root.host.phpini.upload
          }
        }
        Flow {
          visible: root.langId === "php" && root.host && root.host.phpReady
          width: parent.width
          spacing: Style.space(6)
          Button {
            text: root.phrases ? root.phrases.t("php.save") : ""
            bordered: false
            fontSize: Style.font.bodySmall
            enabled: root.host && !root.host.busy && memoryField.acceptableInput && uploadField.acceptableInput
            onClicked: root.host.savePhp(memoryField.text, uploadField.text)
          }
          Button {
            text: root.phrases ? root.phrases.t("php.open") : ""
            bordered: false
            fontSize: Style.font.bodySmall
            enabled: root.host && !root.host.busy && root.host.phpini.version !== ""
            onClicked: root.host.openPhpIni()
          }
        }
        PlainText {
          visible: root.langId === "php" && root.host && root.host.phpReady && root.host.phpini.post !== ""
          text: root.phrases ? root.phrases.t("php.post").arg(root.host.phpini.post) : ""
          font.pixelSize: Style.font.bodySmall
        }
        PlainText {
          visible: root.langId === "php" && root.host && root.host.phpReady && root.host.phpini.ini !== ""
          width: parent.width
          elide: Text.ElideMiddle
          text: root.phrases ? root.phrases.t("php.ini").arg(root.host.phpini.ini) : ""
          font.pixelSize: Style.font.bodySmall
        }
      }
    }
  }

  component LangRow: Item {
    id: row
    required property var modelData
    required property var pane
    required property real rowWidth
    width: rowWidth
    height: Math.max(Style.space(52), names.implicitHeight + Style.space(16))

    readonly property bool selected: pane.langId === (modelData ? modelData.id : "")
    readonly property string versionLine: {
      if (!modelData) return ""
      var installed = modelData.installed || []
      var parts = []
      var system = modelData.system ? String(modelData.system) : ""
      var seenSystem = false
      for (var i = 0; i < installed.length; i++) {
        if (!installed[i]) continue
        var version = String(installed[i])
        parts.push(version)
        if (system !== "" && version === system) seenSystem = true
      }
      if (system !== "" && !seenSystem) parts.push(system + " (system)")
      if (parts.length > 0) return parts.join(", ")
      return modelData.active ? String(modelData.active) : ""
    }
    readonly property string title: {
      var fromPhrase = pane.langLabel(modelData ? modelData.id : "")
      if (fromPhrase !== "") return fromPhrase
      return modelData && modelData.label ? modelData.label : ""
    }

    Rectangle {
      anchors.fill: parent
      radius: Style.cornerRadius
      color: row.selected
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
        text: pane.letter(row.title)
        font.bold: true
        font.pixelSize: Style.font.bodySmall
        color: row.selected ? Commons.Color.menu.selectedText : Commons.Color.popups.text
      }
    }

    Column {
      id: names
      anchors.left: mark.right
      anchors.leftMargin: Style.space(8)
      anchors.right: parent.right
      anchors.rightMargin: Style.space(8)
      anchors.top: parent.top
      anchors.topMargin: Style.space(8)
      spacing: Style.space(1)

      PlainText {
        width: parent.width
        text: row.title
        elide: Text.ElideRight
        font.pixelSize: Style.font.body
        font.bold: row.selected
        color: row.selected ? Commons.Color.menu.selectedText : Commons.Color.popups.text
      }
      PlainText {
        visible: row.versionLine !== ""
        width: parent.width
        wrapMode: Text.WordWrap
        text: row.versionLine
        font.pixelSize: Style.font.caption
        color: row.selected ? Commons.Color.menu.selectedText : Qt.darker(Commons.Color.popups.text, 1.35)
      }
    }

    MouseArea {
      id: rowHit
      anchors.fill: parent
      hoverEnabled: true
      onClicked: pane.chooseLang(row.modelData ? row.modelData.id : "")
    }
  }
}
