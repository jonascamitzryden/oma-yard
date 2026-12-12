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
  property string dumpArm: ""

  readonly property var currentSite: {
    var selected = host ? host.selectedDumpSite : ""
    var list = host ? host.dumpSites : []
    var i
    for (i = 0; i < list.length; i++) {
      if (list[i] && list[i].name === selected) return list[i]
    }
    return null
  }

  readonly property var currentDump: {
    var selected = host ? host.selectedDump : ""
    var list = host ? host.dumpRows : []
    var forSite = host ? host.dumpsFor : ""
    var site = host ? host.selectedDumpSite : ""
    if (selected === "" || forSite !== site) return null
    var i
    for (i = 0; i < list.length; i++) {
      if (list[i] && list[i].id === selected) return list[i]
    }
    return null
  }

  function matchesQuery(name) {
    var q = host && host.query ? String(host.query).trim().toLowerCase() : ""
    if (q === "") return true
    return String(name || "").toLowerCase().indexOf(q) >= 0
  }

  readonly property var siteRows: {
    var out = []
    var list = host && host.dumpSites ? host.dumpSites : []
    var i
    for (i = 0; i < list.length; i++) {
      if (list[i] && matchesQuery(list[i].name)) out.push(list[i])
    }
    return out
  }

  function chooseSite(name) {
    if (!host || !name) return
    dumpArm = ""
    host.selectedDumpSite = name
    host.selectedDump = ""
    if (host.refreshDumps) host.refreshDumps(name)
  }

  function chooseDump(id) {
    if (!host || !id) return
    dumpArm = ""
    host.selectedDump = id
  }

  Component.onCompleted: {
    if (host && host.refreshDumpSites) host.refreshDumpSites()
  }

  Item {
    id: listPane
    width: root.stacked ? parent.width : Math.min(260, Math.round(parent.width * 0.42))
    height: {
      if (!root.stacked) return parent.height
      if (root.dumpArm !== "") return Math.round(parent.height * 0.28)
      return Math.round(parent.height * 0.38)
    }

    Flickable {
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
        width: parent.width
        spacing: Style.space(4)

        PlainText {
          visible: root.host && !root.host.dumpsReady
          text: root.phrases ? root.phrases.t("dumps.reading") : ""
          color: Qt.darker(Commons.Color.popups.text, 1.35)
          font.pixelSize: Style.font.bodySmall
        }

        Repeater {
          model: root.siteRows
          delegate: Item {
            id: siteRow
            required property var modelData
            width: listColumn.width
            height: Style.space(52)

            readonly property bool chosen: {
              var selected = root.host ? root.host.selectedDumpSite : ""
              return selected === siteRow.modelData.name
            }

            Rectangle {
              anchors.fill: parent
              radius: Style.cornerRadius
              color: siteRow.chosen
                    ? Commons.Color.menu.selectedBackground
                    : (siteHit.containsMouse ? Qt.alpha(Commons.Color.popups.text, 0.06) : "transparent")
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
                text: siteRow.modelData.name ? siteRow.modelData.name : ""
                elide: Text.ElideRight
                font.pixelSize: Style.font.body
                font.bold: siteRow.chosen
                color: siteRow.chosen ? Commons.Color.menu.selectedText : Commons.Color.popups.text
              }
              PlainText {
                width: parent.width
                text: {
                  var count = Number(siteRow.modelData.count)
                  if (!root.phrases) return ""
                  if (!count) return root.phrases.t("dumps.noneYet")
                  return root.phrases.t("dumps.saved").arg(String(count))
                }
                elide: Text.ElideRight
                font.pixelSize: Style.font.caption
                color: Qt.darker(Commons.Color.popups.text, 1.35)
              }
            }

            MouseArea {
              id: siteHit
              anchors.fill: parent
              hoverEnabled: true
              onClicked: root.chooseSite(siteRow.modelData.name)
            }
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

    Column {
      id: detailHead
      width: parent.width
      spacing: Style.space(8)

      PlainText {
        width: parent.width
        text: root.phrases ? root.phrases.t("dumps.title") : ""
        font.pixelSize: Style.font.subtitle
        font.bold: true
      }

      PlainText {
        width: parent.width
        wrapMode: Text.WordWrap
        text: root.phrases ? root.phrases.t("dumps.retention") : ""
        color: Qt.darker(Commons.Color.popups.text, 1.35)
        font.pixelSize: Style.font.caption
      }

      PlainText {
        visible: root.host && root.host.dumpsReady && root.currentSite && (!root.host.dumpRows || root.host.dumpRows.length === 0) && root.host.dumpsFor === root.host.selectedDumpSite
        width: parent.width
        wrapMode: Text.WordWrap
        text: root.phrases ? root.phrases.t("dumps.empty") : ""
        color: Qt.darker(Commons.Color.popups.text, 1.25)
        font.pixelSize: Style.font.bodySmall
      }

      Flow {
        width: parent.width
        spacing: Style.space(8)
        visible: root.currentDump !== null && root.dumpArm === ""

        Repeater {
          model: {
            var rows = root.host && root.host.dumpsFor === root.host.selectedDumpSite ? root.host.dumpRows : []
            return rows || []
          }
          delegate: Button {
            required property var modelData
            text: modelData && root.phrases ? root.phrases.t("dumps.request").arg(modelData.method).arg(modelData.path) : ""
            bordered: false
            selected: root.host && root.host.selectedDump === modelData.id
            fontSize: Style.font.caption
            onClicked: root.chooseDump(modelData.id)
          }
        }
      }

      PlainText {
        visible: root.currentDump !== null
        width: parent.width
        wrapMode: Text.WordWrap
        text: root.currentDump ? root.currentDump.text : ""
        font.pixelSize: Style.font.bodySmall
      }

      Flow {
        width: parent.width
        spacing: Style.space(8)
        visible: root.currentDump !== null && root.dumpArm === ""

        Button {
          text: root.phrases ? root.phrases.t("dumps.delete") : ""
          bordered: false
          fontSize: Style.font.caption
          enabled: root.host && !root.host.dumpBusy
          onClicked: root.dumpArm = "one"
        }
        Button {
          text: root.phrases ? root.phrases.t("dumps.deleteAll") : ""
          bordered: false
          fontSize: Style.font.caption
          enabled: root.host && !root.host.dumpBusy
          onClicked: root.dumpArm = "all"
        }
      }

      Column {
        width: parent.width
        spacing: Style.space(6)
        visible: root.dumpArm !== ""

        PlainText {
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.dumpArm === "all"
                ? (root.phrases ? root.phrases.t("dumps.confirmAll") : "")
                : (root.phrases ? root.phrases.t("dumps.confirm") : "")
          color: Commons.Color.warning
          font.pixelSize: Style.font.caption
        }
        Flow {
          width: parent.width
          spacing: Style.space(8)

          Button {
            text: root.dumpArm === "all"
                  ? (root.phrases ? root.phrases.t("dumps.deleteAll") : "")
                  : (root.phrases ? root.phrases.t("dumps.delete") : "")
            bordered: false
            selected: true
            fontSize: Style.font.caption
            enabled: root.host && !root.host.dumpBusy
            onClicked: {
              var mode = root.dumpArm
              var site = root.host ? root.host.selectedDumpSite : ""
              var id = root.host ? root.host.selectedDump : ""
              root.dumpArm = ""
              if (!root.host) return
              if (mode === "all") root.host.startDumpDeleteAll(site)
              else root.host.startDumpDelete(site, id)
            }
          }
          Button {
            text: root.phrases ? root.phrases.t("dumps.cancel") : ""
            bordered: false
            fontSize: Style.font.caption
            onClicked: root.dumpArm = ""
          }
        }
      }
    }
  }
}
