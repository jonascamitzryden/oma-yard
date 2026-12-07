import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Item {
  id: card

  property var owner: null

  readonly property var phrases: owner && owner.phrases ? owner.phrases : null
  readonly property string statusText: {
    if (!owner || !phrases) return ""
    if (owner.trouble !== "") return owner.trouble
    if (owner.statusReady && !owner.miseReady) return phrases.t("card.miseMissing")
    if (owner.notice !== "") return owner.notice
    if (owner.busyLine !== "") return owner.busyLine
    if (!owner.statusReady) return phrases.t("card.reading")
    return ""
  }
  readonly property bool statusUrgent: owner && (owner.trouble !== "" || (owner.statusReady && !owner.miseReady))

  function showPage() {
    if (!owner) return
    var file = "ApplicationsPane.qml"
    if (owner.page === "start") file = "StartPane.qml"
    else if (owner.page === "services") file = "ServicesPane.qml"
    else if (owner.page === "php") file = "RuntimesPane.qml"
    else if (owner.page === "settings") file = "SettingsPane.qml"
    var current = pages.source.toString()
    if (current.length > 0 && current.lastIndexOf(file) === current.length - file.length) return
    pages.setSource(file, { host: owner })
  }

  Component.onCompleted: showPage()

  Connections {
    target: card.owner
    function onPageChanged() { card.showPage() }
  }

  Column {
    id: nav
    width: parent.width
    height: implicitHeight
    spacing: Style.space(8)

    Item {
      width: parent.width
      height: Math.max(yardTitle.implicitHeight, pagesNav.implicitHeight, quitButton.implicitHeight)

      PlainText {
        id: yardTitle
        anchors.verticalCenter: parent.verticalCenter
        text: card.phrases ? card.phrases.t("nav.yard") : ""
        font.pixelSize: Style.font.title
        font.bold: true
      }

      Row {
        id: pagesNav
        anchors.left: yardTitle.right
        anchors.leftMargin: Style.space(12)
        anchors.right: quitButton.left
        anchors.rightMargin: Style.space(8)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(2)

        Button {
          text: card.phrases ? card.phrases.t("nav.start") : ""
          bordered: false
          selected: card.owner && card.owner.page === "start"
          fontSize: Style.font.bodySmall
          onClicked: {
            if (!card.owner) return
            card.owner.page = "start"
            card.showPage()
          }
        }
        Button {
          text: card.phrases ? card.phrases.t("nav.applications") : ""
          bordered: false
          selected: card.owner && card.owner.page === "apps"
          fontSize: Style.font.bodySmall
          onClicked: {
            if (!card.owner) return
            card.owner.page = "apps"
            card.showPage()
            card.owner.refreshSites()
          }
        }
        Button {
          text: card.phrases ? card.phrases.t("nav.services") : ""
          bordered: false
          selected: card.owner && card.owner.page === "services"
          fontSize: Style.font.bodySmall
          onClicked: {
            if (!card.owner) return
            card.owner.page = "services"
            card.showPage()
          }
        }
        Button {
          text: card.phrases ? card.phrases.t("nav.lang") : ""
          bordered: false
          selected: card.owner && card.owner.page === "php"
          fontSize: Style.font.bodySmall
          onClicked: {
            if (!card.owner) return
            card.owner.page = "php"
            card.showPage()
          }
        }
        Button {
          text: card.phrases ? card.phrases.t("nav.settings") : ""
          bordered: false
          selected: card.owner && card.owner.page === "settings"
          fontSize: Style.font.bodySmall
          onClicked: {
            if (!card.owner) return
            card.owner.page = "settings"
            card.showPage()
          }
        }
      }

      Button {
        id: quitButton
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: card.phrases ? card.phrases.t("nav.quit") : ""
        bordered: false
        fontSize: Style.font.bodySmall
        onClicked: {
          if (card.owner) card.owner.close()
        }
      }
    }

    PlainText {
      visible: card.statusText !== ""
      width: parent.width
      text: card.statusText
      color: card.statusUrgent ? Commons.Color.urgent : Commons.Color.popups.text
      wrapMode: Text.WordWrap
      maximumLineCount: 2
      elide: Text.ElideRight
      font.pixelSize: Style.font.bodySmall
    }
  }

  Loader {
    id: pages
    anchors.top: nav.bottom
    anchors.topMargin: Style.space(12)
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
  }
}
