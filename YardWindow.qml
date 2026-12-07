import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons

// The launcher opens this window. The bar icon and its card stay separate.
Item {
  id: root

  property var shell: null
  property bool closingFromHost: false

  function open(payloadJson) {
    closingFromHost = false
    window.visible = true
    host.checkUpdatesOnOpen()
    host.refresh()
    host.refreshSites()
    host.refreshServices()
    host.refreshPhp()
    host.refreshCreateInfo()
    host.refreshCreateStatus()
  }

  function close() {
    closingFromHost = true
    window.visible = false
    closingFromHost = false
  }

  function requestClose() {
    if (shell && typeof shell.hide === "function") shell.hide("camitzryden.yard")
    else close()
  }

  YardHost {
    id: host
    onDismissed: root.requestClose()
  }

  FloatingWindow {
    id: window
    visible: false
    title: "Omarchy Yard"
    color: Commons.Color.popups.background
    implicitWidth: 900
    implicitHeight: 680
    minimumSize: Qt.size(640, 420)

    onVisibleChanged: {
      if (!visible && !root.closingFromHost && root.shell && typeof root.shell.hide === "function")
        root.shell.hide("camitzryden.yard")
    }

    YardCard {
      anchors.fill: parent
      anchors.margins: Style.space(20)
      owner: host
    }
  }
}
