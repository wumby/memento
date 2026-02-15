import Foundation
import SwiftUI

struct PageExporter {
    let assetStore: AssetStore

    func exportImage(for page: Page, targetWidth: CGFloat = 2000) -> UIImage {
        let pageSize = PageSizePreset.portrait
        let scale = targetWidth / pageSize.width
        let targetSize = CGSize(width: pageSize.width * scale, height: pageSize.height * scale)
        let renderer = UIGraphicsImageRenderer(size: targetSize)

        return renderer.image { context in
            render(page: page, in: context.cgContext, scale: scale)
        }
    }

    func exportImageData(for page: Page, targetWidth: CGFloat = 2000) -> Data? {
        let image = exportImage(for: page, targetWidth: targetWidth)
        return image.pngData()
    }

    func render(page: Page, in context: CGContext, scale: CGFloat) {
        let pageSize = PageSizePreset.portrait
        let renderSize = CGSize(width: pageSize.width * scale, height: pageSize.height * scale)
        drawBackground(style: PageBackgroundStyle(rawValue: page.backgroundStyle) ?? .plain,
                       in: context,
                       rect: CGRect(origin: .zero, size: renderSize))

        let sorted = page.elements.sorted { $0.zIndex < $1.zIndex }
        for element in sorted {
            context.saveGState()
            let rect = CGRect(x: element.x - element.width * 0.5,
                              y: element.y - element.height * 0.5,
                              width: element.width,
                              height: element.height)
            let scaledRect = rect.applying(CGAffineTransform(scaleX: scale, y: scale))
            let center = CGPoint(x: scaledRect.midX, y: scaledRect.midY)
            context.translateBy(x: center.x, y: center.y)
            context.rotate(by: CGFloat(element.rotation * Double.pi / 180))
            context.translateBy(x: -center.x, y: -center.y)
            context.setAlpha(element.opacity)

            switch element.type {
            case .photo:
                if let assetId = element.assetId {
                    let url = assetStore.originalURL(for: assetId)
                    if let image = UIImage(contentsOfFile: url.path) {
                        drawPhoto(image: image, element: element, rect: scaledRect, in: context)
                    }
                }
            case .sticker:
                if let name = element.stickerName, let image = UIImage(named: name) {
                    image.draw(in: scaledRect)
                }
            case .text:
                let weight: UIFont.Weight = element.isBold ? .bold : .regular
                let font = UIFont(name: element.fontName, size: element.fontSize * scale) ?? .systemFont(ofSize: element.fontSize * scale, weight: weight)
                let color = UIColor(Color(hex: element.textColorHex))
                let paragraph = NSMutableParagraphStyle()
                paragraph.alignment = element.textAlignment == .center ? .center : (element.textAlignment == .trailing ? .right : .left)
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: font,
                    .foregroundColor: color,
                    .paragraphStyle: paragraph
                ]
                let textRect = scaledRect
                let bgColor = UIColor(Color(hex: element.textBackgroundHex))
                if bgColor.cgColor.alpha > 0.01 {
                    context.setFillColor(bgColor.cgColor)
                    context.fill(textRect.insetBy(dx: -8 * scale, dy: -6 * scale))
                }
                element.text.draw(in: textRect, withAttributes: attrs)
            }

            context.restoreGState()
        }
    }

    private func drawBackground(style: PageBackgroundStyle, in context: CGContext, rect: CGRect) {
        switch style {
        case .plain:
            context.setFillColor(UIColor.systemBackground.cgColor)
            context.fill(rect)
        case .warmPaper:
            context.setFillColor(UIColor(red: 0.98, green: 0.96, blue: 0.92, alpha: 1).cgColor)
            context.fill(rect)
        case .gridPaper:
            context.setFillColor(UIColor(red: 0.98, green: 0.98, blue: 0.96, alpha: 1).cgColor)
            context.fill(rect)
            context.setStrokeColor(UIColor(red: 0.85, green: 0.88, blue: 0.9, alpha: 0.5).cgColor)
            context.setLineWidth(1)
            let step: CGFloat = 60
            var x: CGFloat = 0
            while x <= rect.width {
                context.move(to: CGPoint(x: x, y: 0))
                context.addLine(to: CGPoint(x: x, y: rect.height))
                x += step
            }
            var y: CGFloat = 0
            while y <= rect.height {
                context.move(to: CGPoint(x: 0, y: y))
                context.addLine(to: CGPoint(x: rect.width, y: y))
                y += step
            }
            context.strokePath()
        case .lightSpeckle:
            context.setFillColor(UIColor(red: 0.99, green: 0.99, blue: 0.98, alpha: 1).cgColor)
            context.fill(rect)
            context.setFillColor(UIColor.black.withAlphaComponent(0.06).cgColor)
            for i in 0..<220 {
                let x = CGFloat((i * 37) % Int(rect.width))
                let y = CGFloat((i * 53) % Int(rect.height))
                context.fillEllipse(in: CGRect(x: x, y: y, width: 2, height: 2))
            }
        }
    }

    private func drawPhoto(image: UIImage, element: Element, rect: CGRect, in context: CGContext) {
        image.draw(in: rect)
        switch element.frame {
        case .none:
            break
        case .polaroid:
            let border = rect.insetBy(dx: -12, dy: -12)
            context.setFillColor(UIColor.white.cgColor)
            context.fill(border)
            let bottom = rect.insetBy(dx: -12, dy: -44)
            context.fill(bottom)
        case .rounded:
            context.setStrokeColor(UIColor.white.cgColor)
            context.setLineWidth(6)
            let path = UIBezierPath(roundedRect: rect.insetBy(dx: -6, dy: -6), cornerRadius: 18)
            context.addPath(path.cgPath)
            context.strokePath()
        case .softShadow:
            context.setShadow(offset: CGSize(width: 0, height: 8), blur: 12, color: UIColor.black.withAlphaComponent(0.18).cgColor)
            context.setStrokeColor(UIColor.white.cgColor)
            context.setLineWidth(4)
            context.stroke(rect.insetBy(dx: -4, dy: -4))
            context.setShadow(offset: .zero, blur: 0, color: nil)
        case .vintageBorder:
            context.setStrokeColor(UIColor(red: 0.9, green: 0.85, blue: 0.75, alpha: 1).cgColor)
            context.setLineWidth(8)
            context.stroke(rect.insetBy(dx: -8, dy: -8))
            context.setStrokeColor(UIColor.white.cgColor)
            context.setLineWidth(3)
            context.stroke(rect.insetBy(dx: -3, dy: -3))
        }

        drawTape(style: element.tape, rect: rect, in: context)
    }

    private func drawTape(style: TapeStyle, rect: CGRect, in context: CGContext) {
        guard style != .none else { return }
        context.setFillColor(UIColor(red: 0.98, green: 0.92, blue: 0.72, alpha: 0.7).cgColor)
        func drawTapeRect(_ tapeRect: CGRect, rotation: CGFloat) {
            context.saveGState()
            let center = CGPoint(x: tapeRect.midX, y: tapeRect.midY)
            context.translateBy(x: center.x, y: center.y)
            context.rotate(by: rotation)
            context.translateBy(x: -center.x, y: -center.y)
            context.fill(tapeRect)
            context.restoreGState()
        }
        switch style {
        case .tapeTopLeft:
            drawTapeRect(CGRect(x: rect.minX - 12, y: rect.minY - 16, width: rect.width * 0.4, height: 28), rotation: -0.2)
        case .tapeTop:
            drawTapeRect(CGRect(x: rect.midX - rect.width * 0.2, y: rect.minY - 18, width: rect.width * 0.4, height: 26), rotation: 0)
        case .tapeCorners:
            drawTapeRect(CGRect(x: rect.minX - 12, y: rect.minY - 16, width: rect.width * 0.3, height: 24), rotation: -0.15)
            drawTapeRect(CGRect(x: rect.maxX - rect.width * 0.3, y: rect.minY - 16, width: rect.width * 0.3, height: 24), rotation: 0.15)
        case .none:
            break
        }
    }
}

struct PDFExporter {
    let assetStore: AssetStore

    func exportPDF(for book: Book, settings: ExportSettingsStore) -> URL? {
        let pageSize = PageSizePreset.portrait
        let renderSize = settings.pageSizePoints()
        let margin = settings.margin.value
        let contentRect = CGRect(x: margin, y: margin, width: renderSize.width - margin * 2, height: renderSize.height - margin * 2)
        let renderScale = contentRect.width / pageSize.width

        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("Memento-\(book.id).pdf")
        UIGraphicsBeginPDFContextToFile(tempURL.path, CGRect(origin: .zero, size: renderSize), nil)
        let exporter = PageExporter(assetStore: assetStore)

        let pages = book.pages.sorted { $0.orderIndex < $1.orderIndex }
        var pageIndex = 0

        if settings.includeTitlePage {
            UIGraphicsBeginPDFPageWithInfo(CGRect(origin: .zero, size: renderSize), nil)
            if let context = UIGraphicsGetCurrentContext() {
                context.setFillColor(UIColor.systemBackground.cgColor)
                context.fill(CGRect(origin: .zero, size: renderSize))
                let title = book.title as NSString
                let titleAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 28, weight: .semibold),
                    .foregroundColor: UIColor.label
                ]
                title.draw(at: CGPoint(x: 48, y: 64), withAttributes: titleAttrs)
                let dateString = DateFormatter.localizedString(from: book.createdAt, dateStyle: .medium, timeStyle: .none) as NSString
                let dateAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 16, weight: .regular),
                    .foregroundColor: UIColor.secondaryLabel
                ]
                dateString.draw(at: CGPoint(x: 48, y: 104), withAttributes: dateAttrs)

                if let coverId = book.coverAssetId, let image = UIImage(contentsOfFile: assetStore.originalURL(for: coverId).path) {
                    let imageRect = CGRect(x: 48, y: 160, width: renderSize.width - 96, height: renderSize.height - 220)
                    image.draw(in: imageRect)
                }
            }
        }

        for page in pages {
            UIGraphicsBeginPDFPageWithInfo(CGRect(origin: .zero, size: renderSize), nil)
            if let context = UIGraphicsGetCurrentContext() {
                context.saveGState()
                context.translateBy(x: contentRect.minX, y: contentRect.minY)
                exporter.render(page: page, in: context, scale: renderScale)
                context.restoreGState()

                if settings.includePageNumbers {
                    let number = "\(pageIndex + 1)" as NSString
                    let attrs: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: 12, weight: .regular),
                        .foregroundColor: UIColor.secondaryLabel
                    ]
                    let size = number.size(withAttributes: attrs)
                    number.draw(at: CGPoint(x: renderSize.width - size.width - 24, y: renderSize.height - size.height - 18), withAttributes: attrs)
                }
            }
            pageIndex += 1
        }

        UIGraphicsEndPDFContext()
        return tempURL
    }
}
