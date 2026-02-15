import Foundation
import SwiftUI

struct TextPresetStyle {
    let fontName: String
    let fontSize: Double
    let colorHex: String
    let isBold: Bool
    let alignment: TextAlignmentStyle
    let backgroundHex: String
}

enum StylePresets {
    static func textStyle(for preset: TextPreset) -> TextPresetStyle {
        switch preset {
        case .title:
            return TextPresetStyle(fontName: "AvenirNext-DemiBold",
                                   fontSize: 52,
                                   colorHex: "#1E1E1E",
                                   isBold: true,
                                   alignment: .leading,
                                   backgroundHex: "#00000000")
        case .caption:
            return TextPresetStyle(fontName: "AvenirNext-Regular",
                                   fontSize: 30,
                                   colorHex: "#3A3A3A",
                                   isBold: false,
                                   alignment: .leading,
                                   backgroundHex: "#00000000")
        case .journal:
            return TextPresetStyle(fontName: "AvenirNext-Italic",
                                   fontSize: 32,
                                   colorHex: "#2B2B2B",
                                   isBold: false,
                                   alignment: .leading,
                                   backgroundHex: "#00000000")
        case .label:
            return TextPresetStyle(fontName: "AvenirNext-Medium",
                                   fontSize: 26,
                                   colorHex: "#1E1E1E",
                                   isBold: true,
                                   alignment: .center,
                                   backgroundHex: "#FFF3C4FF")
        }
    }
}
