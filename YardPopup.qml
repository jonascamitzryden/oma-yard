import QtQuick
import qs.Commons
import qs.Ui

PopupCard {
  id: popup
  contentWidth: popup.fittedContentWidth(Style.space(700))
  contentHeight: popup.fittedContentHeight(Style.space(460), Style.space(560))

  YardCard {
    anchors.fill: parent
    owner: popup.owner
  }
}
