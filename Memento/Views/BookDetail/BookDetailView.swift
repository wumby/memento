import SwiftUI
import SwiftData

struct BookDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var assetStore: AssetStore

    @State private var isShowingNewPage = false
    @State private var isShowingExport = false
    @State private var isEditing = false
    @State private var isShowingCoverPicker = false
    @State private var pageOrder: [Page] = []

    let book: Book

    private var sortedPages: [Page] {
        book.pages.sorted { $0.orderIndex < $1.orderIndex }
    }

    var body: some View {
        Group {
            if isEditing {
                List {
                    ForEach(pageOrder) { page in
                        HStack(spacing: 12) {
                            PageThumbnailView(page: page, assetStore: assetStore, height: 160)
                                .frame(width: 120, height: 160)
                            Text("Page \(page.orderIndex + 1)")
                                .font(.headline)
                            Spacer()
                        }
                        .contextMenu {
                            Button("Duplicate Page", systemImage: "plus.square.on.square") {
                                duplicate(page)
                            }
                        }
                    }
                    .onMove { from, to in
                        pageOrder.move(fromOffsets: from, toOffset: to)
                        updateOrderIndices()
                    }
                }
                .environment(\.editMode, .constant(.active))
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 16)], spacing: 16) {
                        ForEach(sortedPages) { page in
                            NavigationLink {
                                EditorView(page: page, book: book)
                            } label: {
                                PageThumbnailView(page: page, assetStore: assetStore)
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button("Duplicate Page", systemImage: "plus.square.on.square") {
                                    duplicate(page)
                                }
                            }
                        }
                    }
                    .padding(20)
                }
            }
        }
        .navigationTitle(book.title)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    isShowingNewPage = true
                } label: {
                    Label("Add Page", systemImage: "plus")
                }
            }
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    isShowingExport = true
                } label: {
                    Label("Export Book", systemImage: "square.and.arrow.up")
                }
            }
            ToolbarItem(placement: .topBarLeading) {
                Button(isEditing ? "Done" : "Edit") {
                    isEditing.toggle()
                    if isEditing {
                        pageOrder = sortedPages
                    }
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    isShowingCoverPicker = true
                } label: {
                    Label("Cover", systemImage: "photo")
                }
            }
        }
        .sheet(isPresented: $isShowingNewPage) {
            NewPageSheet {
                addPage()
            }
            .presentationDetents([.medium])
        }
        .sheet(isPresented: $isShowingExport) {
            ExportShareView(book: book)
                .presentationDetents([.medium])
        }
        .sheet(isPresented: $isShowingCoverPicker) {
            CoverPickerSheet(book: book, pages: sortedPages, assetStore: assetStore) { coverId in
                book.coverAssetId = coverId
                book.updatedAt = Date()
            }
            .presentationDetents([.medium, .large])
        }
        .onAppear {
            pageOrder = sortedPages
        }
        .onChange(of: book.pages.count) { _, _ in
            pageOrder = sortedPages
        }
    }

    private func addPage() {
        let page = Page(orderIndex: sortedPages.count)
        page.book = book
        modelContext.insert(page)
        book.updatedAt = Date()
    }

    private func updateOrderIndices() {
        for (index, page) in pageOrder.enumerated() {
            page.orderIndex = index
        }
        book.updatedAt = Date()
    }

    private func duplicate(_ page: Page) {
        let newPage = Page(orderIndex: page.orderIndex + 1,
                           sizePreset: page.sizePreset,
                           backgroundStyle: page.backgroundStyle)
        newPage.book = book
        modelContext.insert(newPage)

        for element in page.elements {
            let copy = Element(type: element.type,
                               zIndex: element.zIndex,
                               x: element.x,
                               y: element.y,
                               width: element.width,
                               height: element.height,
                               rotation: element.rotation,
                               scale: element.scale,
                               opacity: element.opacity,
                               cornerRadius: element.cornerRadius,
                               shadow: element.shadow,
                               fontName: element.fontName,
                               fontSize: element.fontSize,
                               textColorHex: element.textColorHex,
                               frameStyle: element.frameStyle,
                               tapeStyle: element.tapeStyle,
                               lockAspectRatio: element.lockAspectRatio,
                               textAlignmentRaw: element.textAlignmentRaw,
                               isBold: element.isBold,
                               textPresetRaw: element.textPresetRaw,
                               textBackgroundHex: element.textBackgroundHex,
                               assetId: element.assetId,
                               text: element.text,
                               stickerName: element.stickerName)
            copy.page = newPage
            modelContext.insert(copy)
        }

        let pagesToShift = book.pages.filter { $0.id != newPage.id && $0.orderIndex >= newPage.orderIndex }
        for shifted in pagesToShift {
            shifted.orderIndex += 1
        }

        book.updatedAt = Date()
        pageOrder = sortedPages
    }
}

private struct CoverPickerSheet: View {
    let book: Book
    let pages: [Page]
    let assetStore: AssetStore
    let onSelect: (String?) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Options") {
                    Button("Use first page") {
                        onSelect(coverAssetId(from: pages.first))
                        dismiss()
                    }
                    Button("Clear cover") {
                        onSelect(nil)
                        dismiss()
                    }
                }

                Section("Pick a page") {
                    ForEach(pages) { page in
                        Button {
                            onSelect(coverAssetId(from: page))
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                PageThumbnailView(page: page, assetStore: assetStore, height: 110)
                                    .frame(width: 80, height: 110)
                                Text("Page \(page.orderIndex + 1)")
                                Spacer()
                                if coverAssetId(from: page) == book.coverAssetId {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Choose Cover")
        }
    }

    private func coverAssetId(from page: Page?) -> String? {
        guard let page else { return nil }
        return page.elements.first(where: { $0.type == .photo })?.assetId
    }
}

private struct PageThumbnailView: View {
    let page: Page
    let assetStore: AssetStore
    var height: CGFloat = 200

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.secondarySystemBackground))
            Canvas { context, size in
                let scale = min(size.width / PageSizePreset.portrait.width, size.height / PageSizePreset.portrait.height)
                drawBackground(style: PageBackgroundStyle(rawValue: page.backgroundStyle) ?? .plain,
                               in: &context,
                               size: CGSize(width: PageSizePreset.portrait.width * scale,
                                            height: PageSizePreset.portrait.height * scale))
                context.scaleBy(x: scale, y: scale)
                for element in page.elements.sorted(by: { $0.zIndex < $1.zIndex }) {
                    draw(element: element, in: &context)
                }
            }
            .padding(8)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .frame(height: height)
        .overlay(alignment: .bottomTrailing) {
            Text("Page \(page.orderIndex + 1)")
                .font(.caption2.weight(.semibold))
                .padding(6)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .padding(10)
        }
        .shadow(color: Color.black.opacity(0.08), radius: 8, x: 0, y: 4)
    }

    private func draw(element: Element, in context: inout GraphicsContext) {
        let rect = CGRect(x: element.x - element.width * 0.5,
                          y: element.y - element.height * 0.5,
                          width: element.width,
                          height: element.height)
        context.drawLayer { layer in
            layer.opacity = element.opacity
            layer.translateBy(x: rect.midX, y: rect.midY)
            layer.rotate(by: .degrees(element.rotation))
            layer.translateBy(x: -rect.midX, y: -rect.midY)

            switch element.type {
            case .photo:
                if let assetId = element.assetId, let image = assetStore.thumbnailImage(for: assetId) {
                    layer.draw(Image(uiImage: image), in: rect)
                    drawPhotoFrame(element: element, rect: rect, in: &layer)
                }
            case .sticker:
                if let name = element.stickerName {
                    layer.draw(Image(name), in: rect)
                }
            case .text:
                let font = Font.custom(element.fontName, size: element.fontSize)
                let text = Text(element.text.isEmpty ? "Text" : element.text)
                    .font(font)
                    .foregroundColor(Color(hex: element.textColorHex))
                layer.draw(text, in: rect)
            }
        }
    }

    private func drawBackground(style: PageBackgroundStyle, in context: inout GraphicsContext, size: CGSize) {
        let rect = CGRect(origin: .zero, size: size)
        switch style {
        case .plain:
            context.fill(Path(rect), with: .color(Color(.systemBackground)))
        case .warmPaper:
            context.fill(Path(rect), with: .color(Color(red: 0.98, green: 0.96, blue: 0.92)))
        case .gridPaper:
            context.fill(Path(rect), with: .color(Color(red: 0.98, green: 0.98, blue: 0.96)))
            var path = Path()
            let step: CGFloat = 60
            var x: CGFloat = 0
            while x <= rect.width {
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: rect.height))
                x += step
            }
            var y: CGFloat = 0
            while y <= rect.height {
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: rect.width, y: y))
                y += step
            }
            context.stroke(path, with: .color(Color(red: 0.85, green: 0.88, blue: 0.9).opacity(0.5)), lineWidth: 1)
        case .lightSpeckle:
            context.fill(Path(rect), with: .color(Color(red: 0.99, green: 0.99, blue: 0.98)))
            for i in 0..<180 {
                let x = CGFloat((i * 37) % Int(rect.width))
                let y = CGFloat((i * 53) % Int(rect.height))
                let dot = CGRect(x: x, y: y, width: 2, height: 2)
                context.fill(Path(ellipseIn: dot), with: .color(.black.opacity(0.06)))
            }
        }
    }

    private func drawPhotoFrame(element: Element, rect: CGRect, in context: inout GraphicsContext) {
        switch element.frame {
        case .none:
            break
        case .polaroid:
            let border = rect.insetBy(dx: -12, dy: -12)
            context.fill(Path(border), with: .color(.white))
            let bottom = rect.insetBy(dx: -12, dy: -44)
            context.fill(Path(bottom), with: .color(.white))
        case .rounded:
            context.stroke(Path(roundedRect: rect.insetBy(dx: -6, dy: -6), cornerRadius: 18), with: .color(.white), lineWidth: 6)
        case .softShadow:
            context.stroke(Path(rect.insetBy(dx: -4, dy: -4)), with: .color(.white), lineWidth: 4)
        case .vintageBorder:
            context.stroke(Path(rect.insetBy(dx: -8, dy: -8)), with: .color(Color(red: 0.9, green: 0.85, blue: 0.75)), lineWidth: 8)
            context.stroke(Path(rect.insetBy(dx: -3, dy: -3)), with: .color(.white), lineWidth: 3)
        }

        drawTape(style: element.tape, rect: rect, in: &context)
    }

    private func drawTape(style: TapeStyle, rect: CGRect, in context: inout GraphicsContext) {
        guard style != .none else { return }
        let color = Color(red: 0.98, green: 0.92, blue: 0.72).opacity(0.7)
        func tapeRect(_ frame: CGRect, rotation: Angle) {
            context.drawLayer { layer in
                layer.translateBy(x: frame.midX, y: frame.midY)
                layer.rotate(by: rotation)
                layer.translateBy(x: -frame.midX, y: -frame.midY)
                layer.fill(Path(frame), with: .color(color))
            }
        }
        switch style {
        case .tapeTopLeft:
            tapeRect(CGRect(x: rect.minX - 12, y: rect.minY - 16, width: rect.width * 0.4, height: 28), rotation: .degrees(-12))
        case .tapeTop:
            tapeRect(CGRect(x: rect.midX - rect.width * 0.2, y: rect.minY - 18, width: rect.width * 0.4, height: 26), rotation: .degrees(0))
        case .tapeCorners:
            tapeRect(CGRect(x: rect.minX - 12, y: rect.minY - 16, width: rect.width * 0.3, height: 24), rotation: .degrees(-10))
            tapeRect(CGRect(x: rect.maxX - rect.width * 0.3, y: rect.minY - 16, width: rect.width * 0.3, height: 24), rotation: .degrees(10))
        case .none:
            break
        }
    }
}

private struct NewPageSheet: View {
    let onCreate: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("Add a new page to your Book.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding()
            .navigationTitle("New Page")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Add") {
                        onCreate()
                        dismiss()
                    }
                }
            }
        }
    }
}
