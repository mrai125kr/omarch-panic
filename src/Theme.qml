pragma Singleton

import QtQuick

QtObject {
  readonly property color fallbackBackground: "#0B0912"
  readonly property color fallbackPrimary: "#8B5CF6"
  readonly property color fallbackSignal: "#C4B5FD"
  property bool shellPaletteAvailable: false
  property color shellBackground: fallbackBackground
  property color shellForeground: fallbackSignal
  property color shellAccent: fallbackPrimary
  property color shellUrgent: fallbackPrimary

  function usable(colorValue) {
    return colorValue !== undefined && colorValue !== null
      && isFinite(colorValue.r) && isFinite(colorValue.g) && isFinite(colorValue.b)
      && isFinite(colorValue.a) && colorValue.a >= 0.8
  }

  function channel(value) {
    return value <= 0.03928 ? value / 12.92 : Math.pow((value + 0.055) / 1.055, 2.4)
  }

  function luminance(colorValue) {
    return 0.2126 * channel(colorValue.r) + 0.7152 * channel(colorValue.g) + 0.0722 * channel(colorValue.b)
  }

  function contrast(first, second) {
    const bright = Math.max(luminance(first), luminance(second))
    const dark = Math.min(luminance(first), luminance(second))
    return (bright + 0.05) / (dark + 0.05)
  }

  function readable(candidate, backdrop, minimum) {
    return usable(candidate) && contrast(candidate, backdrop) >= minimum
  }

  function mix(first, second, amount) {
    const inverse = 1 - amount
    return Qt.rgba(first.r * inverse + second.r * amount,
      first.g * inverse + second.g * amount,
      first.b * inverse + second.b * amount, 1)
  }

  readonly property color background: shellPaletteAvailable && usable(shellBackground)
    ? shellBackground : fallbackBackground
  readonly property color primary: shellPaletteAvailable && readable(shellAccent, background, 3.0)
    ? shellAccent
    : (readable(fallbackPrimary, background, 3.0) ? fallbackPrimary : signal)
  readonly property color signal: shellPaletteAvailable && readable(shellForeground, background, 4.5)
    ? shellForeground
    : (readable(fallbackSignal, background, 4.5) ? fallbackSignal : fallbackBackground)
  readonly property color urgent: shellPaletteAvailable && readable(shellUrgent, background, 3.0)
    ? shellUrgent : primary
  readonly property color muted: mix(background, signal, 0.62)
  readonly property color border: mix(background, primary, 0.38)
  readonly property color texture: mix(background, primary, 0.16)
  readonly property string fontFamily: "monospace"
}
