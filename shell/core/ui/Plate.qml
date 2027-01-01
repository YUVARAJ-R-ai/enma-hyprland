import QtQuick
import ".."

// A small surface (button, tile, card, field) with the world's own corners, scaled down by `k`.
Rectangle {
    property real k: 0.58
    topLeftRadius: Math.min(height / 2, Theme.corners[0] * k)
    topRightRadius: Math.min(height / 2, Theme.corners[1] * k)
    bottomRightRadius: Math.min(height / 2, Theme.corners[2] * k)
    bottomLeftRadius: Math.min(height / 2, Theme.corners[3] * k)
    color: Qt.alpha(Theme.paper, 0.08)
}
