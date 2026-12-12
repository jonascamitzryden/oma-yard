import QtQuick
import QtQuick.Controls
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Item {
  id: card

  property var owner: null
  property bool keyNav: false
  property string versionText: ""

  readonly property var phrases: owner && owner.phrases ? owner.phrases : null
  readonly property bool narrow: width > 0 && width < 640
  readonly property bool wide: width >= 900
  readonly property int railWidth: wide ? Style.space(240) : Style.space(200)
  readonly property color ink: {
    var tone = Commons.Color.accent
    var light = 0.299 * tone.r + 0.587 * tone.g + 0.114 * tone.b
    return light > 0.62 ? "#141414" : "#f4f4f4"
  }
  readonly property color muted: Commons.Color.muted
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
  readonly property var pages: [
    { id: "start", group: "work" },
    { id: "apps", group: "work" },
    { id: "services", group: "work" },
    { id: "logs", group: "work" },
    { id: "dumps", group: "work" },
    { id: "php", group: "machine" },
    { id: "settings", group: "machine" }
  ]

  function showPage() {
    if (!owner) return
    var file = "ApplicationsPane.qml"
    if (owner.page === "start") file = "StartPane.qml"
    else if (owner.page === "services") file = "ServicesPane.qml"
    else if (owner.page === "logs") file = "LogsPane.qml"
    else if (owner.page === "dumps") file = "DumpsPane.qml"
    else if (owner.page === "php") file = "RuntimesPane.qml"
    else if (owner.page === "settings") file = "SettingsPane.qml"
    var current = pagesLoader.source.toString()
    if (current.length > 0 && current.lastIndexOf(file) === current.length - file.length) return
    pagesLoader.setSource(file, { host: owner })
  }

  function pageLabel(id) {
    if (!phrases) return ""
    var key = id === "php" ? "nav.languages" : (id === "apps" ? "nav.applications" : ("nav." + id))
    var label = phrases.t(key)
    return label && label !== key ? label : id
  }

  function pageGlyph(id) {
    if (id === "start") return "\u{F040A}"
    if (id === "apps") return "\u{F003B}"
    if (id === "services") return "\u{F048B}"
    if (id === "logs") return "\u{F021A}"
    if (id === "dumps") return "\u{F00AF}"
    if (id === "php") return "\u{F0169}"
    if (id === "settings") return "\u{F0493}"
    return ""
  }

  function openPage(id) {
    if (!owner || !id) return
    var refresh = id === "apps" && owner.page !== "apps"
    var logs = id === "logs"
    var dumps = id === "dumps"
    owner.page = id
    showPage()
    if (refresh) owner.refreshSites()
    if (logs && owner.refreshLogs) owner.refreshLogs()
    if (dumps && owner.refreshDumpSites) owner.refreshDumpSites()
  }

  function pagesIn(group) {
    var out = []
    for (var i = 0; i < pages.length; i++) {
      if (pages[i].group === group) out.push(pages[i])
    }
    return out
  }

  function syncSearch(field) {
    if (!field || !owner) return
    if (field.text !== owner.query) field.text = owner.query
  }

  Component.onCompleted: showPage()

  Connections {
    target: card.owner
    function onPageChanged() { card.showPage() }
    function onQueryChanged() {
      card.syncSearch(searchField)
      card.syncSearch(narrowSearch)
    }
    function onFocusSearch() {
      if (card.narrow) narrowSearch.forceActiveFocus()
      else searchField.forceActiveFocus()
    }
  }

  FileView {
    path: {
      var url = Qt.resolvedUrl("manifest.json").toString()
      if (url.indexOf("file://") === 0) url = url.substring(7)
      return decodeURIComponent(url)
    }
    printErrors: false
    onLoaded: {
      try {
        var data = JSON.parse(text())
        card.versionText = data && data.version ? String(data.version) : ""
      } catch (e) {
        card.versionText = ""
      }
    }
  }

  Column {
    id: header
    width: parent.width
    spacing: 0

    Item {
      width: parent.width
      height: Style.space(44)

      Row {
        id: brandRow
        anchors.left: parent.left
        anchors.leftMargin: Style.space(12)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(8)

        PlainText {
          anchors.verticalCenter: parent.verticalCenter
          text: card.phrases ? card.phrases.t("nav.yard") : ""
          font.pixelSize: Style.font.title
          font.bold: true
        }
        PlainText {
          anchors.verticalCenter: parent.verticalCenter
          visible: card.versionText !== ""
          text: card.versionText
          color: card.muted
          font.pixelSize: Style.font.caption
        }
      }

      PlainText {
        anchors.left: brandRow.right
        anchors.leftMargin: Style.space(12)
        anchors.right: parent.right
        anchors.rightMargin: Style.space(12)
        anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: Text.AlignRight
        elide: Text.ElideLeft
        text: card.statusText
        color: card.statusUrgent ? Commons.Color.urgent : card.muted
        font.pixelSize: Style.font.caption
      }
    }

    Rectangle {
      width: parent.width
      height: 1
      color: Qt.alpha(Commons.Color.popups.text, 0.12)
    }
  }

  Item {
    id: body
    anchors.top: header.bottom
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: footer.top

    Rectangle {
      id: rail
      visible: !card.narrow
      width: card.railWidth
      height: parent.height
      color: Qt.alpha(Commons.Color.popups.text, 0.035)

      Column {
        anchors.fill: parent
        anchors.margins: Style.space(10)
        spacing: Style.space(10)

        TextField {
          id: searchField
          width: parent.width
          placeholderText: card.phrases ? card.phrases.t("nav.search") : ""
          font.pixelSize: Style.font.bodySmall
          onTextChanged: if (card.owner && card.owner.query !== text) card.owner.query = text
        }

        Flickable {
          width: parent.width
          height: parent.height - searchField.height - parent.spacing
          contentWidth: width
          contentHeight: railColumn.implicitHeight
          clip: true
          boundsBehavior: Flickable.StopAtBounds
          flickableDirection: Flickable.VerticalFlick
          interactive: contentHeight > height

          Column {
            id: railColumn
            width: parent.width
            spacing: Style.space(12)

            Repeater {
              model: ["work", "machine"]
              delegate: Column {
                required property string modelData
                width: railColumn.width
                spacing: Style.space(2)

                PlainText {
                  leftPadding: Style.space(10)
                  text: {
                    var key = "nav.group." + modelData
                    var label = card.phrases ? card.phrases.t(key) : ""
                    return label && label !== key ? label : modelData
                  }
                  color: card.muted
                  font.pixelSize: Style.font.caption
                  font.bold: true
                  font.capitalization: Font.AllUppercase
                  font.letterSpacing: 1
                }

                Repeater {
                  model: card.pagesIn(modelData)
                  delegate: NavButton {
                    required property var modelData
                    width: parent.width
                    pageId: modelData.id
                    label: card.pageLabel(modelData.id)
                    selected: card.owner && card.owner.page === modelData.id
                    onClicked: card.openPage(modelData.id)
                  }
                }
              }
            }
          }
        }
      }

      Rectangle {
        anchors.right: parent.right
        width: 1
        height: parent.height
        color: Qt.alpha(Commons.Color.popups.text, 0.12)
      }
    }

    Column {
      anchors.left: card.narrow ? parent.left : rail.right
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.bottom: parent.bottom
      anchors.leftMargin: Style.space(16)
      anchors.rightMargin: Style.space(16)
      anchors.topMargin: Style.space(8)
      spacing: Style.space(8)

      Flickable {
        id: narrowFlick
        visible: card.narrow
        width: parent.width
        height: visible ? Style.space(40) : 0
        contentWidth: width
        contentHeight: height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.HorizontalFlick
        interactive: false

        Row {
          id: narrowRow
          width: parent.width
          height: parent.height
          spacing: Style.space(4)

          Repeater {
            model: card.pages
            delegate: NavButton {
              required property var modelData
              width: (narrowFlick.width - Style.space(4) * (card.pages.length - 1)) / card.pages.length
              pageId: modelData.id
              label: card.pageLabel(modelData.id)
              compact: true
              selected: card.owner && card.owner.page === modelData.id
              onClicked: card.openPage(modelData.id)
            }
          }
        }
      }

      TextField {
        id: narrowSearch
        visible: card.narrow
        width: parent.width
        placeholderText: card.phrases ? card.phrases.t("nav.search") : ""
        font.pixelSize: Style.font.bodySmall
        onTextChanged: if (card.owner && card.owner.query !== text) card.owner.query = text
      }

      PlainText {
        width: parent.width
        text: card.owner ? card.pageLabel(card.owner.page) : ""
        font.pixelSize: Style.font.title
        font.bold: true
        elide: Text.ElideRight
      }

      Loader {
        id: pagesLoader
        width: parent.width
        height: Math.max(0, parent.height - y)
        clip: true
      }
    }
  }

  Rectangle {
    id: footer
    visible: card.keyNav
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    height: visible ? Style.space(36) : 0
    color: Commons.Color.popups.background

    Rectangle {
      anchors.top: parent.top
      width: parent.width
      height: 1
      color: Qt.alpha(Commons.Color.popups.text, 0.12)
    }

    Row {
      anchors.left: parent.left
      anchors.leftMargin: Style.space(12)
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(14)

      KeyHint { keys: "↑↓"; caption: card.phrases ? card.phrases.t("nav.move") : "" }
      KeyHint {
        visible: card.owner && card.owner.page === "apps"
        keys: "←→"
        caption: card.phrases ? card.phrases.t("nav.projects") : ""
      }
      KeyHint { keys: "/"; caption: card.phrases ? card.phrases.t("nav.find") : "" }
      KeyHint { keys: "esc"; caption: card.phrases ? card.phrases.t("nav.close") : "" }
    }
  }

  component NavButton: Rectangle {
    id: navButton
    property string pageId: ""
    property string label: ""
    property bool selected: false
    property bool compact: false
    signal clicked()

    readonly property string glyph: card.pageGlyph(pageId)

    implicitWidth: compact
                  ? Math.min(Style.space(148), labelText.implicitWidth + Style.space(46))
                  : (parent ? parent.width : Style.space(160))
    implicitHeight: Style.space(36)
    height: Style.space(36)
    radius: Style.cornerRadius
    color: selected ? Commons.Color.accent : (hit.containsMouse ? Qt.alpha(Commons.Color.popups.text, 0.06) : "transparent")

    Rectangle {
      id: mark
      anchors.left: parent.left
      anchors.leftMargin: Style.space(6)
      anchors.verticalCenter: parent.verticalCenter
      width: Style.space(22)
      height: Style.space(22)
      radius: Style.space(6)
      color: navButton.selected ? Qt.alpha(card.ink, 0.16) : Qt.alpha(Commons.Color.accent, 0.18)

      PlainText {
        anchors.centerIn: parent
        text: navButton.glyph
        font.pixelSize: Style.font.bodySmall
        color: navButton.selected ? card.ink : Commons.Color.popups.text
      }
    }

    PlainText {
      id: labelText
      anchors.left: mark.right
      anchors.leftMargin: Style.space(8)
      anchors.right: parent.right
      anchors.rightMargin: Style.space(8)
      anchors.verticalCenter: parent.verticalCenter
      text: navButton.label
      elide: Text.ElideRight
      font.pixelSize: Style.font.body
      font.bold: true
      color: navButton.selected ? card.ink : Commons.Color.popups.text
    }

    MouseArea {
      id: hit
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: navButton.clicked()
    }
  }

  component KeyHint: Row {
    property string keys: ""
    property string caption: ""
    spacing: Style.space(6)

    Rectangle {
      anchors.verticalCenter: parent.verticalCenter
      implicitWidth: keyLabel.implicitWidth + Style.space(10)
      implicitHeight: keyLabel.implicitHeight + Style.space(4)
      radius: Style.space(4)
      color: Qt.alpha(Commons.Color.popups.text, 0.08)
      border.width: 1
      border.color: Qt.alpha(Commons.Color.popups.text, 0.16)

      PlainText {
        id: keyLabel
        anchors.centerIn: parent
        text: keys
        font.pixelSize: Style.font.caption
        color: Commons.Color.popups.text
      }
    }

    PlainText {
      anchors.verticalCenter: parent.verticalCenter
      text: caption
      color: card.muted
      font.pixelSize: Style.font.caption
    }
  }

  Rectangle {
    id: runModal
    anchors.fill: parent
    visible: card.owner
             && (card.owner.busyKind === "dev" || card.owner.busyKind === "dev-stop")
    z: 20
    color: Qt.alpha(Commons.Color.popups.background, 0.82)

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
      onWheel: function(wheel) { wheel.accepted = true }
    }

    Rectangle {
      anchors.centerIn: parent
      width: Math.min(parent.width - Style.space(48), Style.space(420))
      height: runMessage.implicitHeight + Style.space(36)
      radius: Style.cornerRadius
      color: Commons.Color.popups.background
      border.width: 1
      border.color: Qt.alpha(Commons.Color.popups.text, 0.22)

      PlainText {
        id: runMessage
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: Style.space(18)
        anchors.rightMargin: Style.space(18)
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: card.owner ? card.owner.busyLine : ""
        font.pixelSize: Style.font.body
        color: Commons.Color.popups.text
      }
    }
  }
}
