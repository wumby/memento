import Foundation
import SwiftData
import SwiftUI

enum ElementType: String, Codable, CaseIterable {
    case photo
    case text
    case sticker
}

enum PageBackgroundStyle: String, Codable, CaseIterable {
    case plain
    case warmPaper
    case gridPaper
    case lightSpeckle
}

enum PhotoFrameStyle: String, Codable, CaseIterable {
    case none
    case polaroid
    case rounded
    case softShadow
    case vintageBorder
}

enum TapeStyle: String, Codable, CaseIterable {
    case none
    case tapeTopLeft
    case tapeTop
    case tapeCorners
}

enum TextPreset: String, Codable, CaseIterable {
    case title
    case caption
    case journal
    case label
}

enum TextAlignmentStyle: String, Codable, CaseIterable {
    case leading
    case center
    case trailing
}

struct PageSizePreset {
    static let portrait = CGSize(width: 1000, height: 1400)
}

@Model
final class Book {
    @Attribute(.unique) var id: UUID
    var title: String
    var createdAt: Date
    var updatedAt: Date
    var coverAssetId: String?
    @Relationship(deleteRule: .cascade) var pages: [Page]

    init(title: String) {
        self.id = UUID()
        self.title = title
        self.createdAt = Date()
        self.updatedAt = Date()
        self.coverAssetId = nil
        self.pages = []
    }
}

@Model
final class Page {
    @Attribute(.unique) var id: UUID
    var createdAt: Date
    var updatedAt: Date
    var orderIndex: Int
    var sizePreset: String
    var backgroundStyle: String
    @Relationship(deleteRule: .cascade) var elements: [Element]
    var book: Book?

    init(orderIndex: Int, sizePreset: String = "portrait", backgroundStyle: String = PageBackgroundStyle.plain.rawValue) {
        self.id = UUID()
        self.createdAt = Date()
        self.updatedAt = Date()
        self.orderIndex = orderIndex
        self.sizePreset = sizePreset
        self.backgroundStyle = backgroundStyle
        self.elements = []
    }
}

@Model
final class Element {
    @Attribute(.unique) var id: UUID
    var typeRaw: String
    var zIndex: Int
    var x: Double
    var y: Double
    var width: Double
    var height: Double
    var rotation: Double
    var scale: Double
    var opacity: Double
    var cornerRadius: Double
    var shadow: Double
    var fontName: String
    var fontSize: Double
    var textColorHex: String
    var frameStyle: String = PhotoFrameStyle.none.rawValue
    var tapeStyle: String = TapeStyle.none.rawValue
    var lockAspectRatio: Bool = false

    var textAlignmentRaw: String = TextAlignmentStyle.leading.rawValue
    var isBold: Bool = false
    var textPresetRaw: String = TextPreset.caption.rawValue
    var textBackgroundHex: String = "#00000000"

    var assetId: String?
    var text: String
    var stickerName: String?

    var page: Page?

    var type: ElementType {
        get { ElementType(rawValue: typeRaw) ?? .text }
        set { typeRaw = newValue.rawValue }
    }

    init(type: ElementType,
         zIndex: Int,
         x: Double,
         y: Double,
         width: Double,
         height: Double,
         rotation: Double = 0,
         scale: Double = 1,
         opacity: Double = 1,
         cornerRadius: Double = 12,
         shadow: Double = 0.15,
         fontName: String = "AvenirNext-Regular",
         fontSize: Double = 36,
         textColorHex: String = "#1E1E1E",
         frameStyle: String = PhotoFrameStyle.none.rawValue,
         tapeStyle: String = TapeStyle.none.rawValue,
         lockAspectRatio: Bool = false,
         textAlignmentRaw: String = TextAlignmentStyle.leading.rawValue,
         isBold: Bool = false,
         textPresetRaw: String = TextPreset.caption.rawValue,
         textBackgroundHex: String = "#00000000",
         assetId: String? = nil,
         text: String = "",
         stickerName: String? = nil) {
        self.id = UUID()
        self.typeRaw = type.rawValue
        self.zIndex = zIndex
        self.x = x
        self.y = y
        self.width = width
        self.height = height
        self.rotation = rotation
        self.scale = scale
        self.opacity = opacity
        self.cornerRadius = cornerRadius
        self.shadow = shadow
        self.fontName = fontName
        self.fontSize = fontSize
        self.textColorHex = textColorHex
        self.frameStyle = frameStyle
        self.tapeStyle = tapeStyle
        self.lockAspectRatio = lockAspectRatio
        self.textAlignmentRaw = textAlignmentRaw
        self.isBold = isBold
        self.textPresetRaw = textPresetRaw
        self.textBackgroundHex = textBackgroundHex
        self.assetId = assetId
        self.text = text
        self.stickerName = stickerName
    }
}

extension Color {
    init(hex: String) {
        let hexString = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hexString).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hexString.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 30, 30, 30)
        }
        self.init(.sRGB,
                  red: Double(r) / 255,
                  green: Double(g) / 255,
                  blue: Double(b) / 255,
                  opacity: Double(a) / 255)
    }
}

extension Element {
    static func defaultPosition() -> CGPoint {
        CGPoint(x: PageSizePreset.portrait.width * 0.5, y: PageSizePreset.portrait.height * 0.5)
    }
}

extension Element {
    var frame: PhotoFrameStyle {
        get { PhotoFrameStyle(rawValue: frameStyle) ?? .none }
        set { frameStyle = newValue.rawValue }
    }

    var tape: TapeStyle {
        get { TapeStyle(rawValue: tapeStyle) ?? .none }
        set { tapeStyle = newValue.rawValue }
    }

    var textAlignment: TextAlignmentStyle {
        get { TextAlignmentStyle(rawValue: textAlignmentRaw) ?? .leading }
        set { textAlignmentRaw = newValue.rawValue }
    }

    var textPreset: TextPreset {
        get { TextPreset(rawValue: textPresetRaw) ?? .caption }
        set { textPresetRaw = newValue.rawValue }
    }
}
