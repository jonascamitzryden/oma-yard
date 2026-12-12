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

  property string category: "php"
  property string kind: "laravel"

  readonly property var phrases: host && host.phrases ? host.phrases : null
  readonly property var kindOrder: host && host.createKinds ? host.createKinds : []
  readonly property var currentRecipe: selectedRecipe()
  readonly property bool requirementsReady: host && host.createKindReady(kind)

  function categoryLabel(id) {
    var key = "start.category." + id
    var text = phrases ? phrases.t(key) : ""
    return text && text !== key ? text : id
  }

  function kindLabel(id) {
    var key = "start.kind." + id
    var text = phrases ? phrases.t(key) : ""
    return text && text !== key ? text : id
  }

  function categoryOptions() {
    var order = ["php", "cms", "systems", "js"]
    var out = []
    for (var i = 0; i < order.length; i++) {
      for (var j = 0; j < kindOrder.length; j++) {
        if (kindOrder[j].category === order[i]) {
          out.push({ value: order[i], label: categoryLabel(order[i]) })
          break
        }
      }
    }
    return out
  }

  function recipeOptions() {
    var out = []
    for (var i = 0; i < kindOrder.length; i++) {
      if (kindOrder[i].category === category)
        out.push({ value: kindOrder[i].id, label: kindLabel(kindOrder[i].id) })
    }
    return out
  }

  function recipeShown(option) {
    if (!option) return false
    var q = host && host.query ? String(host.query).trim().toLowerCase() : ""
    if (q === "") return true
    if (option.value === kind) return true
    return String(option.label || "").toLowerCase().indexOf(q) >= 0
  }

  readonly property color ink: {
    var tone = Commons.Color.accent
    var light = 0.299 * tone.r + 0.587 * tone.g + 0.114 * tone.b
    return light > 0.62 ? "#141414" : "#f4f4f4"
  }

  function selectedRecipe() {
    for (var i = 0; i < kindOrder.length; i++) {
      if (kindOrder[i].id === kind) return kindOrder[i]
    }
    return null
  }

  function selectCategory(value) {
    category = value
    var options = recipeOptions()
    if (options.length > 0) kind = options[0].value
  }

  function keepSelection() {
    var recipe = selectedRecipe()
    if (recipe) {
      category = recipe.category
      return
    }
    var options = categoryOptions()
    if (options.length === 0) return
    category = options[0].value
    var recipes = recipeOptions()
    if (recipes.length > 0) kind = recipes[0].value
  }

  function aboutText() {
    var key = "start.about." + kind
    var text = phrases ? phrases.t(key) : ""
    return text && text !== key ? text : ""
  }

  function toolInfo(id) {
    if (!host || !host.createTools || !host.createTools[id])
      return { ready: false, version: "" }
    return host.createTools[id]
  }

  function toolName(id) {
    var key = "start.require." + id
    var text = phrases ? phrases.t(key) : ""
    return text && text !== key ? text : id
  }

  function toolStatusText(id) {
    if (!phrases) return id
    var info = toolInfo(id)
    if (info.ready === true) {
      var ready = phrases.t("start.ready")
      return info.version !== ""
        ? toolName(id) + " · " + ready + " · " + info.version
        : toolName(id) + " · " + ready
    }
    return toolName(id) + " · " + phrases.t("start.missing")
  }

  function missingRequirements() {
    if (!currentRecipe || !phrases) return ""
    var missing = []
    for (var i = 0; i < currentRecipe.requirements.length; i++) {
      var id = currentRecipe.requirements[i]
      if (toolInfo(id).ready !== true) missing.push(toolName(id))
    }
    if (missing.length === 0) return ""
    return phrases.t("start.missingList").arg(missing.join(", "))
  }

  function databaseState() {
    if (!host || !host.servicesReady) return "checking"
    var list = host && host.services ? host.services : []
    for (var i = 0; i < list.length; i++) {
      if (list[i].id === "postgresql") {
        return list[i].running === true ? "ready" : "stopped"
      }
    }
    return "missing"
  }

  function databaseText() {
    if (!phrases || (kind !== "go" && kind !== "rust")) return ""
    return phrases.t("start.database." + databaseState())
  }

  function folderText() {
    if (!phrases || !host) return ""
    var rootPath = host.createProjectRootDisplay || "~/Projects"
    var site = host.cleanCreateName(nameField.text)
    if (site === "") return phrases.t("start.folderEmpty").arg(rootPath)
    return phrases.t("start.folder").arg(rootPath).arg(site)
  }

  function submitCreate() {
    if (!host || !requirementsReady) return
    host.startCreate(kind, nameField.text)
  }

  Connections {
    target: root.host
    function onCreateKindsChanged() { root.keepSelection() }
  }

  Component.onCompleted: {
    if (host) {
      host.refreshCreateInfo()
      host.refreshCreateStatus()
    }
  }

  Flickable {
    id: flick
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
      width: flick.width
      spacing: Style.space(10)

      PlainText {
        width: parent.width
        wrapMode: Text.WordWrap
        text: root.phrases ? root.phrases.t("start.intro") : ""
        color: Qt.darker(Commons.Color.popups.text, 1.25)
        font.pixelSize: Style.font.bodySmall
      }

      Rectangle {
        visible: root.host && root.host.createInfoReady && root.currentRecipe !== null
        width: parent.width
        radius: Style.cornerRadius
        color: Qt.alpha(Commons.Color.popups.text, 0.045)
        implicitHeight: requirementColumn.implicitHeight + Style.space(18)
        height: implicitHeight

        Column {
          id: requirementColumn
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: Style.space(9)
          spacing: Style.space(6)

          PlainText {
            text: root.phrases ? root.phrases.t("start.requirements") : ""
            font.pixelSize: Style.font.body
            font.bold: true
          }
          Flow {
            width: parent.width
            spacing: Style.space(4)
            Repeater {
              model: root.currentRecipe ? root.currentRecipe.requirements : []
              delegate: Rectangle {
                id: requirementBadge
                required property string modelData
                readonly property var info: root.toolInfo(modelData)
                implicitWidth: requirementText.implicitWidth + Style.space(14)
                implicitHeight: requirementText.implicitHeight + Style.space(8)
                width: implicitWidth
                height: implicitHeight
                radius: Style.cornerRadius
                color: info.ready === true
                       ? Qt.alpha(Commons.Color.accent, 0.12)
                       : Qt.alpha(Commons.Color.urgent, 0.12)

                PlainText {
                  id: requirementText
                  anchors.centerIn: parent
                  text: root.toolStatusText(requirementBadge.modelData)
                  color: requirementBadge.info.ready === true ? Commons.Color.accent : Commons.Color.urgent
                  font.pixelSize: Style.font.caption
                }
              }
            }
          }
          PlainText {
            visible: root.missingRequirements() !== ""
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.missingRequirements()
            color: Commons.Color.urgent
            font.pixelSize: Style.font.caption
          }
          PlainText {
            visible: root.missingRequirements() !== ""
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("start.prerequisiteHelp") : ""
            color: Qt.darker(Commons.Color.popups.text, 1.35)
            font.pixelSize: Style.font.caption
          }
        }
      }

      Column {
        width: parent.width
        spacing: Style.space(5)
        PlainText {
          text: root.phrases ? root.phrases.t("start.chooseCategory") : ""
          font.pixelSize: Style.font.caption
          color: Qt.darker(Commons.Color.popups.text, 1.35)
        }
        PlainText {
          visible: root.host && !root.host.createInfoReady
          text: root.phrases ? root.phrases.t("start.loadingKinds") : ""
          color: Qt.darker(Commons.Color.popups.text, 1.35)
          font.pixelSize: Style.font.caption
        }
        Flow {
          width: parent.width
          spacing: Style.space(4)
          Repeater {
            model: root.categoryOptions()
            delegate: Button {
              required property var modelData
              text: modelData.label
              bordered: false
              selected: root.category === modelData.value
              fontSize: Style.font.bodySmall
              onClicked: root.selectCategory(modelData.value)
            }
          }
        }
      }

      Column {
        width: parent.width
        spacing: Style.space(5)
        PlainText {
          text: root.phrases ? root.phrases.t("start.template") : ""
          font.pixelSize: Style.font.caption
          color: Qt.darker(Commons.Color.popups.text, 1.35)
        }
        Rectangle {
          visible: root.host && root.host.createInfoReady
          width: parent.width
          radius: Style.cornerRadius
          color: "transparent"
          border.width: 1
          border.color: Qt.alpha(Commons.Color.popups.text, 0.16)
          implicitHeight: recipeColumn.implicitHeight + Style.space(8)
          height: implicitHeight

          Column {
            id: recipeColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Style.space(4)
            spacing: Style.space(2)

            Repeater {
              model: root.recipeOptions()
              delegate: Rectangle {
                id: recipeRow
                required property var modelData
                readonly property bool chosen: root.kind === modelData.value
                visible: root.recipeShown(modelData)
                width: parent.width
                height: Style.space(36)
                radius: Style.cornerRadius
                color: chosen ? Commons.Color.accent
                              : (recipeHit.containsMouse ? Qt.alpha(Commons.Color.popups.text, 0.06) : "transparent")

                PlainText {
                  anchors.left: parent.left
                  anchors.leftMargin: Style.space(10)
                  anchors.right: parent.right
                  anchors.rightMargin: Style.space(10)
                  anchors.verticalCenter: parent.verticalCenter
                  text: recipeRow.modelData.label
                  elide: Text.ElideRight
                  font.pixelSize: Style.font.body
                  font.bold: recipeRow.chosen
                  color: recipeRow.chosen ? root.ink : Commons.Color.popups.text
                }

                MouseArea {
                  id: recipeHit
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.kind = recipeRow.modelData.value
                }
              }
            }
          }
        }
      }

      Rectangle {
        visible: root.currentRecipe !== null
        width: parent.width
        radius: Style.cornerRadius
        color: Qt.alpha(Commons.Color.popups.text, 0.045)
        implicitHeight: summaryColumn.implicitHeight + Style.space(18)
        height: implicitHeight

        Column {
          id: summaryColumn
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: Style.space(9)
          spacing: Style.space(4)

          PlainText {
            text: root.kindLabel(root.kind)
            font.pixelSize: Style.font.body
            font.bold: true
          }
          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.aboutText()
            font.pixelSize: Style.font.bodySmall
          }
          PlainText {
            visible: root.databaseText() !== ""
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.databaseText()
            color: root.databaseState() === "ready" || root.databaseState() === "checking"
                   ? Qt.darker(Commons.Color.popups.text, 1.25)
                   : Commons.Color.urgent
            font.pixelSize: Style.font.caption
          }
          Button {
            visible: (root.kind === "go" || root.kind === "rust")
                     && root.host && root.host.servicesReady
                     && root.databaseState() !== "ready"
            text: root.phrases ? root.phrases.t("start.openDatabaseServices") : ""
            bordered: false
            fontSize: Style.font.caption
            onClicked: root.host.openDatabaseService("postgresql")
          }
        }
      }

      Rectangle {
        width: parent.width
        radius: Style.cornerRadius
        color: Qt.alpha(Commons.Color.accent, 0.07)
        implicitHeight: howColumn.implicitHeight + Style.space(18)
        height: implicitHeight

        Column {
          id: howColumn
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: Style.space(9)
          spacing: Style.space(3)

          PlainText {
            text: root.phrases ? root.phrases.t("start.howTitle") : ""
            font.pixelSize: Style.font.bodySmall
            font.bold: true
          }
          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("start.howCreate") : ""
            font.pixelSize: Style.font.caption
          }
          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("start.howFinish") : ""
            font.pixelSize: Style.font.caption
          }
        }
      }

      Column {
        width: parent.width
        spacing: Style.space(5)
        PlainText {
          text: root.phrases ? root.phrases.t("start.projectName") : ""
          font.pixelSize: Style.font.caption
          color: Qt.darker(Commons.Color.popups.text, 1.35)
        }
        TextField {
          id: nameField
          width: parent.width
          placeholderText: root.phrases ? root.phrases.t("start.name") : ""
          font.pixelSize: Style.font.bodySmall
          enabled: root.host && !root.host.busy
          onAccepted: root.submitCreate()
        }
        PlainText {
          width: parent.width
          text: root.folderText()
          color: Qt.darker(Commons.Color.popups.text, 1.35)
          font.pixelSize: Style.font.caption
        }
      }

      Row {
        spacing: Style.space(6)

        Button {
          text: root.phrases ? root.phrases.t("start.create") : ""
          bordered: false
          selected: true
          fontSize: Style.font.bodySmall
          enabled: root.host && root.host.createInfoReady && root.requirementsReady
                   && !root.host.busy && root.host.cleanCreateName(nameField.text) !== ""
          onClicked: root.submitCreate()
        }

        Button {
          visible: root.host && root.host.busyKind === "create"
          text: root.phrases ? root.phrases.t("start.cancel") : ""
          bordered: false
          fontSize: Style.font.bodySmall
          enabled: root.host && !root.host.previewMode
          onClicked: root.host.cancelCreate()
        }

        Button {
          visible: root.host && root.host.createInfoReady && root.host.createCli === false
                   && root.selectedRecipe() && root.selectedRecipe().needsCli === true
          width: visible ? implicitWidth : 0
          text: root.phrases ? root.phrases.t("start.installCli") : ""
          bordered: false
          fontSize: Style.font.bodySmall
          enabled: root.host && !root.host.busy
          onClicked: root.host.startCliInstall()
        }
      }
    }
  }
}
