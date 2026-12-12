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

  readonly property bool stacked: width > 0 && width < 640
  readonly property var phrases: host && host.phrases ? host.phrases : null
  readonly property var groupOrder: ["app", "server", "dev", "service", "front", "setup"]
  readonly property var current: {
    var selected = host ? host.selectedLog : ""
    var list = host ? host.logs : []
    if (!selected) return null
    for (var i = 0; i < list.length; i++) {
      if (list[i].id === selected) return list[i]
    }
    return null
  }
  readonly property bool detailReady: {
    var selected = host ? host.selectedLog : ""
    var forId = host ? host.logFor : ""
    return selected !== "" && selected === forId
  }

  function matchesQuery(item) {
    var q = host && host.query ? String(host.query).trim().toLowerCase() : ""
    if (q === "") return true
    var title = item && item.title ? String(item.title).toLowerCase() : ""
    var place = item && item.place ? String(item.place).toLowerCase() : ""
    return title.indexOf(q) >= 0 || place.indexOf(q) >= 0
  }

  function shownCount() {
    var list = host && host.logs ? host.logs : []
    var q = host && host.query ? host.query : ""
    var count = 0
    for (var i = 0; i < list.length; i++) {
      if (matchesQuery(list[i])) count++
    }
    return count
  }

  function logsIn(group) {
    var out = []
    var list = host && host.logs ? host.logs : []
    var q = host && host.query ? host.query : ""
    for (var i = 0; i < list.length; i++) {
      if (list[i].group === group && matchesQuery(list[i])) out.push(list[i])
    }
    return out
  }

  function groupLabel(group) {
    if (!phrases) return group
    var key = "logs.group." + group
    var translated = phrases.t(key)
    return translated && translated !== key ? translated : group
  }

  function rowStatus(item) {
    if (!phrases || !item) return ""
    if (item.exists !== true) return phrases.t("logs.absent")
    if (item.locked === true) return phrases.t("logs.unreadable")
    if (item.owned === true) return phrases.t("logs.owns")
    return phrases.t("logs.keep")
  }

  function choose(id) {
    if (!host || !id) return
    host.selectedLog = id
    if (host.refreshLog) host.refreshLog()
  }

  function clearCurrent() {
    if (host && host.clearLog) host.clearLog()
  }

  Component.onCompleted: {
    if (host && host.refreshLogs) host.refreshLogs()
  }

  Item {
    id: listPane
    width: root.stacked ? parent.width : Math.min(260, Math.round(parent.width * 0.42))
    height: root.stacked ? Math.round(parent.height * 0.38) : parent.height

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
          visible: root.host && !root.host.logsReady
          text: root.phrases ? root.phrases.t("logs.reading") : ""
          color: Qt.darker(Commons.Color.popups.text, 1.35)
          font.pixelSize: Style.font.bodySmall
        }

        Repeater {
          model: root.groupOrder
          delegate: Column {
            required property string modelData
            width: listColumn.width
            spacing: Style.space(2)
            visible: {
              var all = root.host ? root.host.logs : []
              var q = root.host ? root.host.query : ""
              return root.logsIn(modelData).length > 0
            }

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
              model: root.logsIn(modelData)
              delegate: Item {
                id: logRow
                required property var modelData
                width: parent.width
                height: Style.space(52)

                readonly property bool chosen: {
                  var selected = root.host ? root.host.selectedLog : ""
                  return selected === logRow.modelData.id
                }

                Rectangle {
                  anchors.fill: parent
                  radius: Style.cornerRadius
                  color: logRow.chosen
                        ? Commons.Color.menu.selectedBackground
                        : (logHit.containsMouse ? Qt.alpha(Commons.Color.popups.text, 0.06) : "transparent")
                }

                Column {
                  anchors.left: parent.left
                  anchors.leftMargin: Style.space(12)
                  anchors.right: parent.right
                  anchors.rightMargin: Style.space(8)
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: Style.space(1)

                  PlainText {
                    width: parent.width
                    text: logRow.modelData.title ? logRow.modelData.title : ""
                    elide: Text.ElideRight
                    font.pixelSize: Style.font.body
                    font.bold: logRow.chosen
                    color: logRow.chosen ? Commons.Color.menu.selectedText : Commons.Color.popups.text
                  }
                  PlainText {
                    width: parent.width
                    text: root.rowStatus(logRow.modelData)
                    elide: Text.ElideRight
                    font.pixelSize: Style.font.caption
                    color: Qt.darker(Commons.Color.popups.text, 1.35)
                  }
                }

                MouseArea {
                  id: logHit
                  anchors.fill: parent
                  hoverEnabled: true
                  onClicked: root.choose(logRow.modelData.id)
                }
              }
            }
          }
        }

        PlainText {
          visible: {
            var list = root.host ? root.host.logs : []
            var q = root.host ? root.host.query : ""
            return root.host && root.host.logsReady && list.length > 0 && root.shownCount() === 0
          }
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.phrases ? root.phrases.t("nav.none") : ""
          color: Qt.darker(Commons.Color.popups.text, 1.35)
          font.pixelSize: Style.font.bodySmall
        }

        PlainText {
          visible: {
            var list = root.host ? root.host.logs : []
            return root.host && root.host.logsReady && list.length === 0
          }
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.phrases ? root.phrases.t("logs.none") : ""
          color: Qt.darker(Commons.Color.popups.text, 1.35)
          font.pixelSize: Style.font.bodySmall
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

    Column {
      id: detailHead
      width: parent.width
      spacing: Style.space(8)

      PlainText {
        visible: root.current === null && root.host && root.host.logsReady
        text: root.phrases ? root.phrases.t("logs.none") : ""
        color: Qt.darker(Commons.Color.popups.text, 1.35)
        font.pixelSize: Style.font.bodySmall
      }

      PlainText {
        visible: root.current !== null
        width: parent.width
        text: root.current && root.current.title ? root.current.title : ""
        elide: Text.ElideRight
        font.pixelSize: Style.font.subtitle
        font.bold: true
      }

      PlainText {
        visible: {
          var place = root.host ? root.host.logPlace : ""
          var selected = root.host ? root.host.selectedLog : ""
          var forId = root.host ? root.host.logFor : ""
          var catalog = root.current && root.current.place ? root.current.place : ""
          return root.current !== null && (place !== "" || catalog !== "")
        }
        width: parent.width
        wrapMode: Text.WordWrap
        text: {
          var place = root.host ? root.host.logPlace : ""
          var selected = root.host ? root.host.selectedLog : ""
          var forId = root.host ? root.host.logFor : ""
          var catalog = root.current && root.current.place ? root.current.place : ""
          if (selected !== "" && selected === forId && place !== "") return place
          return catalog
        }
        font.pixelSize: Style.font.bodySmall
      }

      PlainText {
        visible: {
          var owned = root.host ? root.host.logOwned : false
          var selected = root.host ? root.host.selectedLog : ""
          var forId = root.host ? root.host.logFor : ""
          return root.detailReady && root.current !== null
        }
        width: parent.width
        wrapMode: Text.WordWrap
        text: {
          var owned = root.host ? root.host.logOwned : false
          var forId = root.host ? root.host.logFor : ""
          if (!root.phrases) return ""
          if (owned === true && forId !== "") return root.phrases.t("logs.owns")
          return root.phrases.t("logs.keep")
        }
        color: Qt.darker(Commons.Color.popups.text, 1.15)
        font.pixelSize: Style.font.bodySmall
      }

      Button {
        visible: {
          var owned = root.host ? root.host.logOwned : false
          var exists = root.host ? root.host.logExists : false
          var selected = root.host ? root.host.selectedLog : ""
          var forId = root.host ? root.host.logFor : ""
          return root.detailReady && owned === true && exists === true
        }
        text: root.phrases ? root.phrases.t("logs.clear") : ""
        bordered: true
        fontSize: Style.font.bodySmall
        enabled: {
          var busy = root.host ? root.host.logBusy : false
          var job = root.host ? root.host.busy : false
          return root.host && busy !== true && job !== true
        }
        onClicked: root.clearCurrent()
      }

      PlainText {
        visible: {
          var exists = root.host ? root.host.logExists : false
          var locked = root.host ? root.host.logLocked : false
          var lines = root.host ? root.host.logLines : []
          var selected = root.host ? root.host.selectedLog : ""
          var forId = root.host ? root.host.logFor : ""
          if (!root.current) return false
          if (!root.detailReady) return true
          if (locked === true || exists !== true) return true
          return !lines || lines.length === 0
        }
        width: parent.width
        wrapMode: Text.WordWrap
        text: {
          var exists = root.host ? root.host.logExists : false
          var locked = root.host ? root.host.logLocked : false
          var lines = root.host ? root.host.logLines : []
          var selected = root.host ? root.host.selectedLog : ""
          var forId = root.host ? root.host.logFor : ""
          if (!root.phrases) return ""
          if (selected === "" || selected !== forId) return root.phrases.t("logs.reading")
          if (locked === true) return root.phrases.t("logs.unreadable")
          if (exists !== true) return root.phrases.t("logs.absent")
          if (!lines || lines.length === 0) return root.phrases.t("logs.empty")
          return ""
        }
        color: Qt.darker(Commons.Color.popups.text, 1.2)
        font.pixelSize: Style.font.bodySmall
      }
    }

    Flickable {
      id: linesFlick
      anchors.top: detailHead.bottom
      anchors.topMargin: Style.space(8)
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      visible: {
        var lines = root.host ? root.host.logLines : []
        var selected = root.host ? root.host.selectedLog : ""
        var forId = root.host ? root.host.logFor : ""
        var locked = root.host ? root.host.logLocked : false
        return root.detailReady && locked !== true && lines && lines.length > 0
      }
      contentWidth: width
      contentHeight: linesText.implicitHeight
      clip: true
      boundsBehavior: Flickable.StopAtBounds
      flickableDirection: Flickable.VerticalFlick
      interactive: contentHeight > height
      ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

      PlainText {
        id: linesText
        width: linesFlick.width
        wrapMode: Text.WordWrap
        text: {
          var lines = root.host ? root.host.logLines : []
          var forId = root.host ? root.host.logFor : ""
          var selected = root.host ? root.host.selectedLog : ""
          if (!root.detailReady || !lines) return ""
          return lines.join("\n")
        }
        color: Qt.darker(Commons.Color.popups.text, 1.2)
        font.pixelSize: Style.font.caption
      }
    }
  }
}
