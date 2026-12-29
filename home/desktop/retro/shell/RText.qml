import QtQuick

// Phosphor text: the terminal font in the foreground colour.
Text {
    property bool caps: false

    color: Theme.fg
    font.family: Theme.font
    font.pixelSize: Theme.fontSize
    font.capitalization: caps ? Font.AllUppercase : Font.MixedCase
    textFormat: Text.PlainText
    // The font draws 1px scan rows. An even box height keeps centred text on
    // whole pixels; half a pixel off smears every row into a dim blur.
    bottomPadding: Math.ceil(contentHeight) % 2
}
