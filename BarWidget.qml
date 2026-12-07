import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "camitzryden.yard"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property bool previewMode: moduleName === "preview"
  property bool popupOpen: false

  YardHost {
    id: host
    previewMode: root.previewMode
    onDismissed: root.popupOpen = false
  }

  readonly property string barLabel: host.phpLabel

  function openPopup() {
    if (previewMode) return
    var wasOpen = popupOpen
    popupOpen = true
    if (!wasOpen) {
      host.checkUpdatesOnOpen()
      host.refreshSites()
      host.refreshServices()
      host.refreshPhp()
    }
  }

  function close() { popupOpen = false }

  Component.onCompleted: {
    if (previewMode) return
    host.refresh()
    launcherProc.running = true
  }

  Process {
    id: launcherProc
    command: [host.yardProgram(), "launcher"]
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    // md-land_plots. One private-use glyph, so WidgetButton paints an icon
    // slot. A version in this string is ordinary text and the mark shrinks.
    text: "\u{F1AB3}"
    tooltipText: !host.phrases ? ""
      : root.barLabel === "PHP"
        ? host.phrases.t("bar.tooltip")
        : host.phrases.t("bar.tooltipVersion").arg(root.barLabel)
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        host.refresh()
        if (root.popupOpen) {
          host.refreshSites()
          host.refreshServices()
          host.refreshPhp()
        }
      } else if (root.popupOpen) {
        root.close()
      } else {
        root.openPopup()
      }
    }
  }

  Loader {
    id: cardLoader
    active: root.popupOpen && root.bar !== null
    sourceComponent: YardPopup {
      anchorItem: root
      bar: root.bar
      owner: host
      open: true
    }
  }
}
