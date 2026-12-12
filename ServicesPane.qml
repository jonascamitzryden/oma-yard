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

  property bool addOpen: false
  property bool removeOpen: false
  property bool deleteData: false
  property bool deleteMail: false
  property string addService: "mysql"

  readonly property bool stacked: width > 0 && width < 640
  readonly property var phrases: host && host.phrases ? host.phrases : null
  readonly property var groupOrder: ["mail", "database", "cache", "search"]
  readonly property var addCatalog: ["mysql", "mariadb", "postgresql", "redis", "valkey", "mongodb", "meilisearch", "typesense", "minio", "mailpit"]
  readonly property var addOptions: missingServices()
  readonly property var current: {
    if (!host || !host.services) return null
    for (var i = 0; i < host.services.length; i++) {
      if (host.services[i].id === host.selectedService) return host.services[i]
    }
    return null
  }

  function matchesQuery(item) {
    var q = host && host.query ? String(host.query).trim().toLowerCase() : ""
    if (q === "") return true
    return serviceLabel(item && item.id ? item.id : "").toLowerCase().indexOf(q) >= 0
  }

  function shownServiceCount() {
    var list = host && host.services ? host.services : []
    var count = 0
    for (var i = 0; i < list.length; i++) {
      if (matchesQuery(list[i])) count++
    }
    return count
  }

  function servicesIn(group) {
    var out = []
    var list = host && host.services ? host.services : []
    for (var i = 0; i < list.length; i++) {
      if (list[i].group === group && matchesQuery(list[i])) out.push(list[i])
    }
    return out
  }

  function groupLabel(group) {
    if (!phrases) return group
    var key = "svc.group." + group
    var translated = phrases.t(key)
    return translated && translated !== key ? translated : group
  }

  function serviceLabel(id) {
    if (!phrases) return id
    var key = "svc.name." + id
    var translated = phrases.t(key)
    return translated && translated !== key ? translated : id
  }

  function missingServices() {
    var present = {}
    var list = host && host.services ? host.services : []
    for (var i = 0; i < list.length; i++) present[list[i].id] = true
    var block3306 = (host && host.port3306 === true) || present.mysql === true || present.mariadb === true
    var out = []
    for (var j = 0; j < addCatalog.length; j++) {
      var id = addCatalog[j]
      if (present[id] === true) continue
      if (block3306 && (id === "mysql" || id === "mariadb")) continue
      var label = serviceLabel(id)
      if (!label || label === id) continue
      out.push({ value: id, label: label })
    }
    return out
  }

  function syncAdd(preferSelected) {
    var options = addOptions
    if (preferSelected && host && host.selectedService !== "") {
      for (var selected = 0; selected < options.length; selected++) {
        if (options[selected].value === host.selectedService) {
          addService = host.selectedService
          return
        }
      }
    }
    for (var i = 0; i < options.length; i++) {
      if (options[i].value === addService) return
    }
    addService = options.length > 0 ? options[0].value : ""
  }

  function choose(id) {
    if (!host) return
    host.selectedService = id
    removeOpen = false
    deleteData = false
    deleteMail = false
    dbField.text = ""
  }

  function isDatabase(id) {
    return id === "mysql" || id === "mariadb" || id === "postgresql" || id === "mongodb"
  }

  function canCreateDb(item) {
    if (!item || item.running !== true) return false
    return item.id === "mysql" || item.id === "mariadb" || item.id === "postgresql"
  }

  function healthText(item) {
    if (!item || !phrases) return ""
    if (item.health === "healthy") return phrases.t("svc.health.healthy")
    if (item.health === "down") return phrases.t("svc.health.down")
    if (item.health === "stopped") return phrases.t("svc.health.stopped")
    return ""
  }

  function dataText(item) {
    if (!item || !phrases) return ""
    if (item.dataPath) return phrases.t("svc.data").arg(item.dataPath)
    if (item.id === "mailpit" || isDatabase(item.id)) return phrases.t("svc.dataNone")
    return ""
  }

  function portConflictText(item) {
    if (!item || !phrases || item.running === true || item.portBusy !== true) return ""
    if (item.portOwner) return phrases.t("svc.portUsed").arg(String(item.port)).arg(item.portOwner)
    return phrases.t("svc.portBusy").arg(String(item.port))
  }

  function confirmText(item) {
    if (!item || !phrases) return ""
    if (item.id === "mailpit") return phrases.t("svc.removeMail")
    if (isDatabase(item.id)) return phrases.t("svc.removeData").arg(serviceLabel(item.id))
    return phrases.t("svc.removeContainer").arg(serviceLabel(item.id))
  }

  function versionText(item) {
    if (!item || !phrases) return ""
    var value = item.version !== "" ? item.version : item.release
    if (!value) return ""
    return phrases.t("svc.version").arg(value)
  }

  function loginText(item) {
    if (!item || !phrases) return ""
    if (item.id === "meilisearch") {
      if (!/^[0-9a-f]{32}$/.test(String(item.secret || ""))) return ""
      return phrases.t("svc.login.meilisearch").arg(item.secret)
    }
    var key = "svc.login." + item.id
    var text = phrases.t(key)
    if (!text || text === key) return ""
    return text
  }

  function submitInstall() {
    if (!host || addService === "") return
    host.startServiceInstall(addService)
    addOpen = false
  }

  function confirmRemove() {
    if (!host || !current) return
    var mode = ""
    if (current.id === "mailpit" && deleteMail) mode = "delete-mail"
    else if (isDatabase(current.id) && deleteData) mode = "delete-data"
    host.startServiceRemove(current.id, mode)
    removeOpen = false
    deleteData = false
    deleteMail = false
  }

  function submitDatabase() {
    if (!host || !current || !canCreateDb(current)) return
    if (!/^[A-Za-z][A-Za-z0-9_]{0,62}$/.test(dbField.text)) return
    host.startServiceDb(current.id, dbField.text)
  }

  Connections {
    target: root.host
    function onServicesChanged() {
      root.syncAdd(false)
      if (root.host) root.host.refreshServiceLogs()
    }
    function onPort3306Changed() { root.syncAdd(false) }
    function onSelectedServiceChanged() {
      root.syncAdd(true)
      root.removeOpen = false
      root.deleteData = false
      root.deleteMail = false
      if (root.host) root.host.refreshServiceLogs()
    }
  }

  Component.onCompleted: {
    syncAdd(true)
    if (host) host.refreshServiceLogs()
  }

  Item {
    id: listPane
    width: root.stacked ? parent.width : Math.min(260, Math.round(parent.width * 0.42))
    // A narrow tile splits the page in half. Opening removal needs the
    // checkbox and confirm button above the footer, so the list yields
    // whatever space that block measures.
    height: {
      if (!root.stacked) return parent.height
      if (root.removeOpen && root.current !== null) {
        let need = confirmColumn.y + confirmColumn.implicitHeight + Style.space(16)
        let room = parent.height - need - Style.space(12) - 1
        return Math.max(Style.space(96), Math.min(listColumn.implicitHeight, room))
      }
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

        PlainText {
          visible: root.host && !root.host.servicesReady
          text: root.phrases ? root.phrases.t("card.reading") : ""
          color: Qt.darker(Commons.Color.popups.text, 1.35)
          font.pixelSize: Style.font.bodySmall
        }

        Repeater {
          model: root.groupOrder
          delegate: Column {
            required property string modelData
            width: listColumn.width
            spacing: Style.space(2)
            visible: root.servicesIn(modelData).length > 0

            Item {
              width: 1
              height: Style.space(10)
            }

            PlainText {
              text: root.groupLabel(modelData)
              font.pixelSize: Style.font.caption
              color: Qt.darker(Commons.Color.popups.text, 1.35)
            }

            Repeater {
              model: root.servicesIn(modelData)
              delegate: Item {
                id: serviceRow
                required property var modelData
                width: parent.width
                height: Style.space(52)

                readonly property bool chosen: root.host && root.host.selectedService === modelData.id

                Rectangle {
                  anchors.fill: parent
                  radius: Style.cornerRadius
                  color: serviceRow.chosen
                        ? Commons.Color.menu.selectedBackground
                        : (serviceHit.containsMouse ? Qt.alpha(Commons.Color.popups.text, 0.06) : "transparent")
                }

                Rectangle {
                  x: Style.space(10)
                  anchors.verticalCenter: parent.verticalCenter
                  width: Style.space(8)
                  height: Style.space(8)
                  radius: width / 2
                  color: serviceRow.modelData.running ? Commons.Color.accent : Commons.Color.muted
                }

                Column {
                  anchors.left: parent.left
                  anchors.leftMargin: Style.space(28)
                  anchors.right: parent.right
                  anchors.rightMargin: Style.space(8)
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: Style.space(1)

                  PlainText {
                    width: parent.width
                    text: root.serviceLabel(serviceRow.modelData.id)
                    elide: Text.ElideRight
                    font.pixelSize: Style.font.body
                    font.bold: serviceRow.chosen
                    color: serviceRow.chosen ? Commons.Color.menu.selectedText : Commons.Color.popups.text
                  }
                  PlainText {
                    width: parent.width
                    text: serviceRow.modelData.running
                          ? (root.phrases ? root.phrases.t("svc.running") : "")
                          : (root.phrases ? root.phrases.t("svc.stopped") : "")
                    elide: Text.ElideRight
                    font.pixelSize: Style.font.caption
                    color: Qt.darker(Commons.Color.popups.text, 1.35)
                  }
                }

                MouseArea {
                  id: serviceHit
                  anchors.fill: parent
                  hoverEnabled: true
                  onClicked: root.choose(serviceRow.modelData.id)
                }
              }
            }
          }
        }

        PlainText {
          visible: root.host && root.host.servicesReady && root.host.services && root.host.services.length > 0
                   && root.shownServiceCount() === 0
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.phrases ? root.phrases.t("nav.none") : ""
          color: Qt.darker(Commons.Color.popups.text, 1.35)
          font.pixelSize: Style.font.bodySmall
        }

        PlainText {
          visible: root.host && root.host.servicesReady && (!root.host.services || root.host.services.length === 0)
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.phrases ? root.phrases.t("svc.empty") : ""
          color: Qt.darker(Commons.Color.popups.text, 1.35)
          font.pixelSize: Style.font.bodySmall
        }

        Button {
          visible: root.addOptions.length > 0
          text: root.phrases ? root.phrases.t("svc.install") : ""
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
            onChanged: function(value) { root.addService = value }

            Binding {
              target: addDrop
              property: "value"
              value: root.addService
              when: !addDrop.popupOpen
            }
          }

          PlainText {
            visible: root.addService !== "" && root.addService !== "mailpit"
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("svc.password") : ""
            color: Qt.darker(Commons.Color.popups.text, 1.35)
            font.pixelSize: Style.font.caption
          }

          PlainText {
            visible: root.addService === "meilisearch"
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("svc.meiliNote") : ""
            color: Qt.darker(Commons.Color.popups.text, 1.35)
            font.pixelSize: Style.font.caption
          }

          Button {
            text: root.phrases ? root.phrases.t("svc.installButton") : ""
            bordered: false
            selected: true
            fontSize: Style.font.bodySmall
            enabled: root.host && !root.host.busy && root.addService !== ""
            onClicked: root.submitInstall()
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

      Connections {
        target: root
        function onStackedChanged() { detailFlick.contentY = 0 }
      }
      boundsBehavior: Flickable.StopAtBounds
      flickableDirection: Flickable.VerticalFlick
      interactive: contentHeight > height
      ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

      Column {
        id: detailColumn
        width: detailFlick.width
        spacing: Style.space(10)

        PlainText {
          visible: root.current === null && root.host && root.host.servicesReady
          text: root.phrases ? root.phrases.t("svc.choose") : ""
          color: Qt.darker(Commons.Color.popups.text, 1.35)
          font.pixelSize: Style.font.bodySmall
        }

        PlainText {
          visible: root.current !== null
          text: root.current ? root.serviceLabel(root.current.id) : ""
          font.pixelSize: Style.font.subtitle
          font.bold: true
        }

        PlainText {
          visible: root.current !== null
          text: {
            if (!root.current || !root.phrases) return ""
            if (root.current.running) return root.phrases.t("svc.running")
            return root.phrases.t("svc.stopped")
          }
          color: root.current && root.current.running ? Commons.Color.accent : Qt.darker(Commons.Color.popups.text, 1.25)
          font.pixelSize: Style.font.bodySmall
        }

        PlainText {
          visible: {
            var item = root.current
            var health = item ? item.health : ""
            return health !== ""
          }
          width: parent.width
          wrapMode: Text.WordWrap
          text: {
            var item = root.current
            var health = item ? item.health : ""
            return root.healthText(item)
          }
          color: root.current && root.current.health === "down" ? Commons.Color.warning : Qt.darker(Commons.Color.popups.text, 1.15)
          font.pixelSize: Style.font.bodySmall
        }

        PlainText {
          visible: {
            var item = root.current
            var path = item ? item.dataPath : ""
            return root.dataText(item) !== ""
          }
          width: parent.width
          wrapMode: Text.WordWrap
          text: {
            var item = root.current
            var path = item ? item.dataPath : ""
            return root.dataText(item)
          }
          font.pixelSize: Style.font.bodySmall
        }

        PlainText {
          visible: {
            var item = root.current
            var busy = item ? item.portBusy : false
            var owner = item ? item.portOwner : ""
            return root.portConflictText(item) !== ""
          }
          width: parent.width
          wrapMode: Text.WordWrap
          text: {
            var item = root.current
            var busy = item ? item.portBusy : false
            var owner = item ? item.portOwner : ""
            return root.portConflictText(item)
          }
          color: Commons.Color.warning
          font.pixelSize: Style.font.bodySmall
        }

        Row {
          spacing: Style.space(6)
          visible: root.current && root.current.controllable

          Button {
            text: root.current && root.current.running
                  ? (root.phrases ? root.phrases.t("svc.stop") : "")
                  : (root.phrases ? root.phrases.t("svc.start") : "")
            bordered: false
            selected: true
            enabled: root.host && !root.host.busy
            onClicked: {
              if (!root.current) return
              root.host.startService(root.current.running ? "stop" : "start", root.current.id)
            }
          }
          Button {
            text: root.phrases ? root.phrases.t("svc.restart") : ""
            bordered: false
            enabled: root.host && !root.host.busy
            onClicked: {
              if (!root.current) return
              root.host.startService("restart", root.current.id)
            }
          }
          Button {
            visible: root.current && root.current.id === "mailpit" && root.current.running
            text: root.phrases ? root.phrases.t("svc.open") : ""
            bordered: false
            enabled: root.host && !root.host.busy
            onClicked: root.host.startService("open", "mailpit")
          }
        }

        Button {
          visible: root.current !== null
          text: root.phrases ? root.phrases.t("svc.remove") : ""
          bordered: false
          selected: root.removeOpen
          fontSize: Style.font.bodySmall
          enabled: root.host && !root.host.busy
          onClicked: {
            root.deleteData = false
            root.deleteMail = false
            root.removeOpen = !root.removeOpen
            if (root.removeOpen) detailFlick.contentY = 0
          }
        }

        Column {
          id: confirmColumn
          visible: root.removeOpen && root.current !== null
          width: parent.width
          spacing: Style.space(6)

          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.confirmText(root.current)
            font.pixelSize: Style.font.bodySmall
          }

          Item {
            width: parent.width
            implicitHeight: deleteLabel.implicitHeight
            visible: root.current && (root.current.id === "mailpit" || root.isDatabase(root.current.id))

            PlainText {
              id: deleteLabel
              width: parent.width - deleteBox.implicitWidth - Style.space(12)
              wrapMode: Text.WordWrap
              text: {
                if (!root.current || !root.phrases) return ""
                if (root.current.id === "mailpit") return root.phrases.t("svc.deleteMail")
                return root.phrases.t("svc.deleteData")
              }
              font.pixelSize: Style.font.bodySmall
            }
            CheckBox {
              id: deleteBox
              anchors.right: parent.right
              anchors.top: parent.top
              checked: root.current && root.current.id === "mailpit" ? root.deleteMail : root.deleteData
              enabled: root.host && !root.host.busy
              onClicked: {
                if (!root.current) return
                if (root.current.id === "mailpit") root.deleteMail = checked
                else root.deleteData = checked
              }
            }
          }

          Button {
            text: root.phrases ? root.phrases.t("svc.remove") : ""
            bordered: false
            selected: true
            fontSize: Style.font.bodySmall
            enabled: root.host && !root.host.busy
            onClicked: root.confirmRemove()
          }
        }

        PlainText {
          visible: root.versionText(root.current) !== ""
          text: root.versionText(root.current)
          font.pixelSize: Style.font.bodySmall
        }
        PlainText {
          visible: root.current && root.current.port > 0
          text: root.current && root.phrases ? root.phrases.t("svc.port").arg(String(root.current.port)) : ""
          font.pixelSize: Style.font.bodySmall
        }
        PlainText {
          visible: root.current && root.current.extraPort > 0
          text: root.current && root.phrases ? root.phrases.t("svc.smtp").arg(String(root.current.extraPort)) : ""
          font.pixelSize: Style.font.bodySmall
        }
        PlainText {
          visible: root.current && root.current.autostart
          width: parent.width
          wrapMode: Text.WordWrap
          text: {
            if (!root.phrases || !root.current) return ""
            if (root.current.kind === "docker") return root.phrases.t("svc.autostartBoot")
            return root.phrases.t("svc.autostart")
          }
          font.pixelSize: Style.font.bodySmall
        }

        PlainText {
          visible: root.current && root.current.kind === "docker" && root.current.controllable
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.phrases ? root.phrases.t("svc.password") : ""
          color: Qt.darker(Commons.Color.popups.text, 1.35)
          font.pixelSize: Style.font.caption
        }

        PlainText {
          visible: root.loginText(root.current) !== ""
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.loginText(root.current)
          font.pixelSize: Style.font.bodySmall
        }

        PlainText {
          visible: root.current && root.current.id === "meilisearch" && root.loginText(root.current) !== ""
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.phrases ? root.phrases.t("svc.meiliNote") : ""
          color: Qt.darker(Commons.Color.popups.text, 1.35)
          font.pixelSize: Style.font.caption
        }

        PlainText {
          visible: root.current && root.current.id === "mailpit"
          text: root.phrases ? root.phrases.t("svc.envTitle") : ""
          font.pixelSize: Style.font.bodySmall
          font.bold: true
        }

        Rectangle {
          visible: root.current && root.current.id === "mailpit"
          width: parent.width
          height: envText.implicitHeight + Style.space(16)
          radius: Style.cornerRadius
          color: Qt.alpha(Commons.Color.popups.text, 0.06)
          border.color: Commons.Color.popups.border
          border.width: Math.max(1, Style.space(1))

          PlainText {
            id: envText
            x: Style.space(8)
            y: Style.space(8)
            width: parent.width - Style.space(16)
            text: root.phrases ? root.phrases.t("svc.mailEnv") : ""
            wrapMode: Text.WordWrap
            font.pixelSize: Style.font.bodySmall
          }
        }

        Column {
          visible: root.canCreateDb(root.current)
          width: parent.width
          spacing: Style.space(6)

          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.phrases ? root.phrases.t("svc.createDbHint") : ""
            color: Qt.darker(Commons.Color.popups.text, 1.25)
            font.pixelSize: Style.font.caption
          }

          Row {
            width: parent.width
            spacing: Style.space(6)

            TextField {
              id: dbField
              width: Math.max(Style.space(120), parent.width - createDbButton.implicitWidth - parent.spacing)
              enabled: root.host && !root.host.busy
              placeholderText: root.phrases ? root.phrases.t("svc.createDbName") : ""
              validator: RegularExpressionValidator { regularExpression: /^[A-Za-z][A-Za-z0-9_]{0,62}$/ }
              onAccepted: root.submitDatabase()
            }

            Button {
              id: createDbButton
              text: root.phrases ? root.phrases.t("svc.createDb") : ""
              bordered: true
              fontSize: Style.font.bodySmall
              enabled: root.host && !root.host.busy && dbField.acceptableInput
              onClicked: root.submitDatabase()
            }
          }
        }

        PlainText {
          visible: root.current !== null
          text: root.phrases ? root.phrases.t("svc.logs") : ""
          font.pixelSize: Style.font.bodySmall
          font.bold: true
        }

        PlainText {
          visible: root.current !== null
          width: parent.width
          wrapMode: Text.WordWrap
          text: {
            var locked = root.host ? root.host.serviceLogsLocked : false
            var lines = root.host ? root.host.serviceLogs : []
            if (!root.phrases) return ""
            if (locked === true) return root.phrases.t("svc.logsLocked")
            if (!lines || !lines.length) return root.phrases.t("svc.logsEmpty")
            return lines.join("\n")
          }
          color: Qt.darker(Commons.Color.popups.text, 1.2)
          font.pixelSize: Style.font.caption
        }
      }
    }
  }
}
