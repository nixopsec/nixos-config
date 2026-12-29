import QtQuick
import QtQuick.Effects

// Phosphor bloom: a blurred copy of the content in the phosphor colour,
// drawn behind it. Used as `layer.effect: Glow {}`.
MultiEffect {
    property real strength: 1.0

    shadowEnabled: true
    shadowColor: Theme.fg
    shadowBlur: 0.45
    shadowOpacity: Math.min(1, 1.0 * strength)
    shadowHorizontalOffset: 0
    shadowVerticalOffset: 0
    blurMax: 14
    autoPaddingEnabled: true
}
