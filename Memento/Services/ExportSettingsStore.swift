import Foundation
import SwiftUI

enum ExportQuality: String, CaseIterable {
    case screen
    case print
}

enum PDFPaperSize: String, CaseIterable {
    case letter
    case a4
}

enum ExportMargin: String, CaseIterable {
    case none
    case small
    case medium

    var value: CGFloat {
        switch self {
        case .none: return 0
        case .small: return 24
        case .medium: return 48
        }
    }
}

final class ExportSettingsStore: ObservableObject {
    @AppStorage("exportQuality") var qualityRaw: String = ExportQuality.screen.rawValue
    @AppStorage("exportPaperSize") var paperSizeRaw: String = PDFPaperSize.letter.rawValue
    @AppStorage("exportMargin") var marginRaw: String = ExportMargin.small.rawValue
    @AppStorage("exportTitlePage") var includeTitlePage: Bool = true
    @AppStorage("exportPageNumbers") var includePageNumbers: Bool = true

    var quality: ExportQuality {
        get { ExportQuality(rawValue: qualityRaw) ?? .screen }
        set { qualityRaw = newValue.rawValue }
    }

    var paperSize: PDFPaperSize {
        get { PDFPaperSize(rawValue: paperSizeRaw) ?? .letter }
        set { paperSizeRaw = newValue.rawValue }
    }

    var margin: ExportMargin {
        get { ExportMargin(rawValue: marginRaw) ?? .small }
        set { marginRaw = newValue.rawValue }
    }

    func pageSizePoints() -> CGSize {
        switch paperSize {
        case .letter:
            return CGSize(width: 612, height: 792)
        case .a4:
            return CGSize(width: 595, height: 842)
        }
    }

    func targetWidth() -> CGFloat {
        switch quality {
        case .screen: return 2000
        case .print: return 3000
        }
    }
}
