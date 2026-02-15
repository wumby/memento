import SwiftUI
import SwiftData
import PhotosUI
import UIKit

struct EditorView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var assetStore: AssetStore
    let page: Page
    let book: Book

    @StateObject private var undoStack = EditorUndoStack()
    @AppStorage("snapEnabled") private var snapEnabled = true
    @State private var selectedElementId: UUID?
    @State private var isShowingAddSheet = false
    @State private var isShowingExport = false
    @State private var isEditingText = false
    @State private var isShowingInspector = false
    @State private var isShowingBackgroundPicker = false
    @State private var textDraft = ""
    @State private var snapGuides: [SnapGuide] = []

    @State private var canvasScale: CGFloat = 1
    @State private var canvasOffset: CGSize = .zero
    @State private var canvasStartOffset: CGSize?
    @State private var canvasStartScale: CGFloat?

    private let snapEngine = SnapEngine(threshold: 10)

    private var selectedElement: Element? {
        guard let id = selectedElementId else { return nil }
        return page.elements.first { $0.id == id }
    }

    private var sortedElements: [Element] {
        page.elements.sorted { $0.zIndex < $1.zIndex }
    }

    var body: some View {
        GeometryReader { geometry in
            let availableWidth = geometry.size.width - 32
            let availableHeight = geometry.size.height - 160
            let baseScale = min(availableWidth / PageSizePreset.portrait.width,
                                availableHeight / PageSizePreset.portrait.height)
            let effectiveScale = baseScale * canvasScale

            VStack(spacing: 0) {
                ZStack {
                    RoundedRectangle(cornerRadius: 20)
                        .fill(Color(.secondarySystemBackground))
                        .shadow(color: Color.black.opacity(0.08), radius: 10, x: 0, y: 6)

                    ZStack {
                        BackgroundView(style: PageBackgroundStyle(rawValue: page.backgroundStyle) ?? .plain)
                            .frame(width: PageSizePreset.portrait.width * baseScale,
                                   height: PageSizePreset.portrait.height * baseScale)

                        ZStack {
                            ForEach(sortedElements) { element in
                                ElementView(element: element,
                                            pageSize: PageSizePreset.portrait,
                                            displayScale: baseScale,
                                            gestureScale: effectiveScale,
                                            assetStore: assetStore,
                                            isSelected: element.id == selectedElementId,
                                            snapEnabled: snapEnabled,
                                            snapEngine: snapEngine,
                                            snapGuides: $snapGuides,
                                            onSelect: {
                                                selectedElementId = element.id
                                            },
                                            onEditStart: {
                                                undoStack.pushUndo(snapshot: undoStack.capture(page: page))
                                            },
                                            onEditEnd: {
                                                page.updatedAt = Date()
                                                book.updatedAt = Date()
                                            },
                                            onDuplicate: {
                                                duplicate(element: element)
                                            },
                                            onDelete: {
                                                selectedElementId = element.id
                                                deleteSelected()
                                            },
                                            onBringForward: {
                                                selectedElementId = element.id
                                                bringForward()
                                            },
                                            onSendBackward: {
                                                selectedElementId = element.id
                                                sendBackward()
                                            })
                            }
                        }
                        .frame(width: PageSizePreset.portrait.width * baseScale,
                               height: PageSizePreset.portrait.height * baseScale)
                        .scaleEffect(canvasScale)
                        .offset(canvasOffset)
                        .overlay {
                            SnapGuidesView(guides: snapGuides, scale: baseScale, canvasScale: canvasScale)
                        }
                        .background(Color(.systemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 18))
                        .contentShape(Rectangle())
                        .onTapGesture { selectedElementId = nil }
                        .simultaneousGesture(canvasPanGesture)
                        .simultaneousGesture(canvasZoomGesture)
                    }
                    .frame(width: PageSizePreset.portrait.width * baseScale,
                           height: PageSizePreset.portrait.height * baseScale)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, 16)
                .padding(.vertical, 24)

                EditorToolbar(selectedElement: selectedElement,
                              snapEnabled: snapEnabled,
                              canUndo: !undoStack.undoStack.isEmpty,
                              canRedo: !undoStack.redoStack.isEmpty,
                              onAdd: { isShowingAddSheet = true },
                              onDelete: { deleteSelected() },
                              onBringForward: { bringForward() },
                              onSendBackward: { sendBackward() },
                              onUndo: { undoStack.undo(page: page, context: modelContext) },
                              onRedo: { undoStack.redo(page: page, context: modelContext) },
                              onEditText: { beginTextEdit() },
                              onExport: { isShowingExport = true },
                              onInspector: { isShowingInspector = true },
                              onToggleSnap: { snapEnabled.toggle() },
                              onBackground: { isShowingBackgroundPicker = true })
            }
        }
        .navigationTitle("Page \(page.orderIndex + 1)")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    isShowingExport = true
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
            }
        }
        .sheet(isPresented: $isShowingAddSheet) {
            AddElementSheet(onAddText: { addText() },
                            onAddSticker: { addSticker(name: $0) },
                            onAddPhoto: { addPhoto(item: $0) },
                            onApplyTemplate: { applyTemplate($0) })
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $isShowingExport) {
            ExportShareView(page: page, book: book)
                .presentationDetents([.medium])
        }
        .sheet(isPresented: $isEditingText) {
            TextEditorSheet(text: $textDraft, onSave: { saveTextEdit() })
                .presentationDetents([.medium])
        }
        .sheet(isPresented: $isShowingInspector) {
            if let selectedElement {
                InspectorSheet(element: selectedElement,
                               onDuplicate: { duplicate(element: selectedElement) },
                               onResetRotation: { resetRotation() },
                               onBringToFront: { bringForward() },
                               onSendToBack: { sendBackward() },
                               onDismiss: { touchUpdated() },
                               onCapture: { undoStack.pushUndo(snapshot: undoStack.capture(page: page)) })
                .presentationDetents([.medium, .large])
            }
        }
        .sheet(isPresented: $isShowingBackgroundPicker) {
            BackgroundPickerSheet(current: PageBackgroundStyle(rawValue: page.backgroundStyle) ?? .plain) { style in
                undoStack.pushUndo(snapshot: undoStack.capture(page: page))
                page.backgroundStyle = style.rawValue
                touchUpdated()
            }
            .presentationDetents([.medium])
        }
        .onChange(of: snapEnabled) { _, newValue in
            if !newValue {
                snapGuides = []
            }
        }
    }

    private var canvasPanGesture: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { value in
                if canvasStartOffset == nil {
                    canvasStartOffset = canvasOffset
                }
                guard let start = canvasStartOffset else { return }
                canvasOffset = CGSize(width: start.width + value.translation.width,
                                      height: start.height + value.translation.height)
            }
            .onEnded { _ in
                canvasStartOffset = nil
            }
    }

    private var canvasZoomGesture: some Gesture {
        MagnificationGesture()
            .onChanged { value in
                if canvasStartScale == nil {
                    canvasStartScale = canvasScale
                }
                guard let start = canvasStartScale else { return }
                canvasScale = max(0.6, min(2.2, start * value))
            }
            .onEnded { _ in
                canvasStartScale = nil
            }
    }

    private func addText() {
        let position = Element.defaultPosition()
        let preset = StylePresets.textStyle(for: .caption)
        let element = Element(type: .text,
                              zIndex: nextZIndex(),
                              x: position.x,
                              y: position.y,
                              width: 420,
                              height: 140,
                              fontName: preset.fontName,
                              fontSize: preset.fontSize,
                              textColorHex: preset.colorHex,
                              textAlignmentRaw: preset.alignment.rawValue,
                              isBold: preset.isBold,
                              textPresetRaw: TextPreset.caption.rawValue,
                              textBackgroundHex: preset.backgroundHex,
                              assetId: nil,
                              text: "Your memory",
                              stickerName: nil)
        element.page = page
        undoStack.pushUndo(snapshot: undoStack.capture(page: page))
        modelContext.insert(element)
        selectedElementId = element.id
        touchUpdated()
    }

    private func addSticker(name: String) {
        let position = Element.defaultPosition()
        let element = Element(type: .sticker,
                              zIndex: nextZIndex(),
                              x: position.x,
                              y: position.y,
                              width: 260,
                              height: 260,
                              stickerName: name)
        element.page = page
        undoStack.pushUndo(snapshot: undoStack.capture(page: page))
        modelContext.insert(element)
        selectedElementId = element.id
        touchUpdated()
    }

    private func addPhoto(item: PhotosPickerItem) {
        Task {
            if let data = try? await item.loadTransferable(type: Data.self) {
                do {
                    let record = try await assetStore.saveImageData(data)
                    let position = Element.defaultPosition()
                    let element = Element(type: .photo,
                                          zIndex: nextZIndex(),
                                          x: position.x,
                                          y: position.y,
                                          width: 520,
                                          height: 640,
                                          frameStyle: PhotoFrameStyle.rounded.rawValue,
                                          tapeStyle: TapeStyle.none.rawValue,
                                          assetId: record.id,
                                          text: "",
                                          stickerName: nil)
                    element.page = page
                    undoStack.pushUndo(snapshot: undoStack.capture(page: page))
                    modelContext.insert(element)
                    if book.coverAssetId == nil {
                        book.coverAssetId = record.id
                    }
                    selectedElementId = element.id
                    touchUpdated()
                } catch {
                    print("Failed to save photo: \(error)")
                }
            }
        }
    }

    private func deleteSelected() {
        guard let element = selectedElement else { return }
        undoStack.pushUndo(snapshot: undoStack.capture(page: page))
        modelContext.delete(element)
        selectedElementId = nil
        touchUpdated()
    }

    private func duplicate(element: Element) {
        undoStack.pushUndo(snapshot: undoStack.capture(page: page))
        let copy = Element(type: element.type,
                           zIndex: nextZIndex(),
                           x: element.x + 30,
                           y: element.y + 30,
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
        copy.page = page
        modelContext.insert(copy)
        selectedElementId = copy.id
        touchUpdated()
    }

    private func bringForward() {
        guard let element = selectedElement else { return }
        undoStack.pushUndo(snapshot: undoStack.capture(page: page))
        element.zIndex = (page.elements.map { $0.zIndex }.max() ?? 0) + 1
        touchUpdated()
    }

    private func sendBackward() {
        guard let element = selectedElement else { return }
        undoStack.pushUndo(snapshot: undoStack.capture(page: page))
        element.zIndex = (page.elements.map { $0.zIndex }.min() ?? 0) - 1
        touchUpdated()
    }

    private func nextZIndex() -> Int {
        (page.elements.map { $0.zIndex }.max() ?? 0) + 1
    }

    private func beginTextEdit() {
        guard let element = selectedElement, element.type == .text else { return }
        textDraft = element.text
        isEditingText = true
    }

    private func saveTextEdit() {
        guard let element = selectedElement, element.type == .text else { return }
        undoStack.pushUndo(snapshot: undoStack.capture(page: page))
        element.text = textDraft
        touchUpdated()
        isEditingText = false
    }

    private func resetRotation() {
        guard let element = selectedElement else { return }
        undoStack.pushUndo(snapshot: undoStack.capture(page: page))
        element.rotation = 0
        touchUpdated()
    }

    private func applyTemplate(_ template: TemplateType) {
        undoStack.pushUndo(snapshot: undoStack.capture(page: page))
        for element in page.elements {
            modelContext.delete(element)
        }
        let presets = template.buildElements()
        for element in presets {
            element.page = page
            modelContext.insert(element)
        }
        selectedElementId = nil
        touchUpdated()
    }

    private func touchUpdated() {
        page.updatedAt = Date()
        book.updatedAt = Date()
    }
}

private struct BackgroundView: View {
    let style: PageBackgroundStyle

    var body: some View {
        GeometryReader { proxy in
            let rect = CGRect(origin: .zero, size: proxy.size)
            Canvas { context, _ in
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
        }
    }
}

private struct SnapGuidesView: View {
    let guides: [SnapGuide]
    let scale: CGFloat
    let canvasScale: CGFloat

    var body: some View {
        Canvas { context, size in
            let color = Color.accentColor.opacity(0.7)
            for guide in guides {
                var path = Path()
                switch guide.orientation {
                case .vertical:
                    let x = guide.position * scale * canvasScale
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: size.height))
                case .horizontal:
                    let y = guide.position * scale * canvasScale
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: size.width, y: y))
                }
                context.stroke(path, with: .color(color), lineWidth: 1)
            }
        }
        .allowsHitTesting(false)
    }
}

private struct EditorToolbar: View {
    let selectedElement: Element?
    let snapEnabled: Bool
    let canUndo: Bool
    let canRedo: Bool
    let onAdd: () -> Void
    let onDelete: () -> Void
    let onBringForward: () -> Void
    let onSendBackward: () -> Void
    let onUndo: () -> Void
    let onRedo: () -> Void
    let onEditText: () -> Void
    let onExport: () -> Void
    let onInspector: () -> Void
    let onToggleSnap: () -> Void
    let onBackground: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onAdd) {
                Label("Add", systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)

            Button(action: onInspector) {
                Image(systemName: "info.circle")
            }
            .disabled(selectedElement == nil)

            Button(action: onBackground) {
                Image(systemName: "paintpalette")
            }

            Button(action: onToggleSnap) {
                Image(systemName: snapEnabled ? "magnet" : "magnet.slash")
            }

            Spacer()

            Button(action: onUndo) {
                Image(systemName: "arrow.uturn.left")
            }
            .disabled(!canUndo)

            Button(action: onRedo) {
                Image(systemName: "arrow.uturn.right")
            }
            .disabled(!canRedo)

            Button(action: onBringForward) {
                Image(systemName: "arrow.up.to.line.compact")
            }
            .disabled(selectedElement == nil)

            Button(action: onSendBackward) {
                Image(systemName: "arrow.down.to.line.compact")
            }
            .disabled(selectedElement == nil)

            if selectedElement?.type == .text {
                Button(action: onEditText) {
                    Image(systemName: "text.cursor")
                }
            }

            Button(action: onDelete) {
                Image(systemName: "trash")
            }
            .disabled(selectedElement == nil)

            Button(action: onExport) {
                Image(systemName: "square.and.arrow.up")
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 16)
        .labelStyle(.iconOnly)
    }
}

private struct ElementView: View {
    @Bindable var element: Element
    let pageSize: CGSize
    let displayScale: CGFloat
    let gestureScale: CGFloat
    let assetStore: AssetStore
    let isSelected: Bool
    let snapEnabled: Bool
    let snapEngine: SnapEngine
    @Binding var snapGuides: [SnapGuide]
    let onSelect: () -> Void
    let onEditStart: () -> Void
    let onEditEnd: () -> Void
    let onDuplicate: () -> Void
    let onDelete: () -> Void
    let onBringForward: () -> Void
    let onSendBackward: () -> Void

    @State private var dragStart: CGPoint?
    @State private var rotationStart: Double?
    @State private var magnifyStart: CGSize?
    @State private var resizeStart: CGSize?
    @State private var isEditing = false
    @State private var didSnap = false

    var body: some View {
        content
            .frame(width: element.width * displayScale, height: element.height * displayScale)
            .position(x: element.x * displayScale, y: element.y * displayScale)
            .rotationEffect(.degrees(element.rotation))
            .contentShape(Rectangle())
            .overlay(selectionOverlay)
            .gesture(dragGesture)
            .simultaneousGesture(rotationGesture)
            .simultaneousGesture(magnificationGesture)
            .highPriorityGesture(TapGesture().onEnded { onSelect() })
            .contextMenu {
                Button("Duplicate", systemImage: "plus.square.on.square", action: onDuplicate)
                Button("Bring Forward", systemImage: "arrow.up.to.line.compact", action: onBringForward)
                Button("Send Backward", systemImage: "arrow.down.to.line.compact", action: onSendBackward)
                Divider()
                Button("Delete", systemImage: "trash", role: .destructive, action: onDelete)
            }
    }

    private var content: some View {
        ZStack {
            switch element.type {
            case .photo:
                if let assetId = element.assetId,
                   let image = assetStore.thumbnailImage(for: assetId) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .clipped()
                } else {
                    ZStack {
                        Rectangle().fill(Color(.tertiarySystemBackground))
                        Image(systemName: "photo")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                    }
                }
                photoFrameOverlay
                tapeOverlay
            case .sticker:
                if let name = element.stickerName {
                    Image(name)
                        .resizable()
                        .scaledToFit()
                }
            case .text:
                Text(element.text.isEmpty ? "Text" : element.text)
                    .font(.custom(element.fontName, size: element.fontSize * displayScale))
                    .fontWeight(element.isBold ? .bold : .regular)
                    .foregroundColor(Color(hex: element.textColorHex))
                    .multilineTextAlignment(element.textAlignment == .center ? .center : (element.textAlignment == .trailing ? .trailing : .leading))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
                    .padding(6)
                    .background(textBackground)
            }
        }
        .opacity(element.opacity)
        .cornerRadius(element.cornerRadius * displayScale)
        .shadow(color: Color.black.opacity(element.shadow * 0.2), radius: 6, x: 0, y: 4)
    }

    private var textBackground: some View {
        Group {
            if element.textBackgroundHex == "#00000000" {
                EmptyView()
            } else {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(hex: element.textBackgroundHex))
            }
        }
    }

    private var alignment: Alignment {
        switch element.textAlignment {
        case .center: return .center
        case .trailing: return .topTrailing
        case .leading: return .topLeading
        }
    }

    private var photoFrameOverlay: some View {
        Group {
            switch element.frame {
            case .none:
                EmptyView()
            case .polaroid:
                let width = element.width * displayScale + 24
                let height = element.height * displayScale + 64
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.white)
                    .frame(width: width, height: height)
                    .offset(y: (height - element.height * displayScale) * 0.5)
            case .rounded:
                RoundedRectangle(cornerRadius: 18)
                    .stroke(Color.white, lineWidth: 6)
                    .padding(-6)
            case .softShadow:
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.white, lineWidth: 4)
                    .padding(-4)
            case .vintageBorder:
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color(red: 0.9, green: 0.85, blue: 0.75), lineWidth: 8)
                    .padding(-8)
            }
        }
    }

    private var tapeOverlay: some View {
        Group {
            switch element.tape {
            case .none:
                EmptyView()
            case .tapeTopLeft:
                tapeStrip(width: 0.45, rotation: -12)
                    .offset(x: -element.width * displayScale * 0.18, y: -element.height * displayScale * 0.45)
            case .tapeTop:
                tapeStrip(width: 0.4, rotation: 0)
                    .offset(y: -element.height * displayScale * 0.48)
            case .tapeCorners:
                tapeStrip(width: 0.3, rotation: -10)
                    .offset(x: -element.width * displayScale * 0.2, y: -element.height * displayScale * 0.48)
                tapeStrip(width: 0.3, rotation: 10)
                    .offset(x: element.width * displayScale * 0.2, y: -element.height * displayScale * 0.48)
            }
        }
    }

    private func tapeStrip(width: CGFloat, rotation: Double) -> some View {
        RoundedRectangle(cornerRadius: 4)
            .fill(Color(red: 0.98, green: 0.92, blue: 0.72).opacity(0.7))
            .frame(width: element.width * displayScale * width, height: 18)
            .rotationEffect(.degrees(rotation))
    }

    private var selectionOverlay: some View {
        Group {
            if isSelected {
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.accentColor, lineWidth: 2)
                    .overlay(alignment: .bottomTrailing) {
                        Circle()
                            .fill(Color.accentColor)
                            .frame(width: 16, height: 16)
                            .offset(x: 8, y: 8)
                            .gesture(resizeGesture)
                    }
            }
        }
    }

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                beginEditIfNeeded()
                if dragStart == nil {
                    dragStart = CGPoint(x: element.x, y: element.y)
                }
                guard let start = dragStart else { return }
                let newX = start.x + Double(value.translation.width / gestureScale)
                let newY = start.y + Double(value.translation.height / gestureScale)
                let rect = CGRect(x: newX - element.width * 0.5,
                                  y: newY - element.height * 0.5,
                                  width: element.width,
                                  height: element.height)
                if snapEnabled {
                    let otherRects: [CGRect] = element.page?.elements.filter { $0.id != element.id }.compactMap { other in
                        let otherRect = CGRect(x: other.x - other.width * 0.5, y: other.y - other.height * 0.5, width: other.width, height: other.height)
                        let isNearby = otherRect.insetBy(dx: -200, dy: -200).intersects(rect)
                        return isNearby ? otherRect : nil
                    } ?? []
                    let result = snapEngine.snap(moving: rect, within: pageSize, to: otherRects)
                    snapGuides = result.guides
                    if result.didSnap, !didSnap {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        didSnap = true
                    }
                    let snapped = result.rect
                    element.x = clamp(snapped.midX, min: element.width * 0.5, max: pageSize.width - element.width * 0.5)
                    element.y = clamp(snapped.midY, min: element.height * 0.5, max: pageSize.height - element.height * 0.5)
                } else {
                    snapGuides = []
                    element.x = clamp(newX, min: element.width * 0.5, max: pageSize.width - element.width * 0.5)
                    element.y = clamp(newY, min: element.height * 0.5, max: pageSize.height - element.height * 0.5)
                }
            }
            .onEnded { _ in
                dragStart = nil
                snapGuides = []
                didSnap = false
                endEditIfNeeded()
            }
    }

    private var rotationGesture: some Gesture {
        RotationGesture()
            .onChanged { value in
                beginEditIfNeeded()
                if rotationStart == nil {
                    rotationStart = element.rotation
                }
                guard let start = rotationStart else { return }
                element.rotation = start + value.degrees
            }
            .onEnded { _ in
                rotationStart = nil
                endEditIfNeeded()
            }
    }

    private var magnificationGesture: some Gesture {
        MagnificationGesture()
            .onChanged { value in
                beginEditIfNeeded()
                if magnifyStart == nil {
                    magnifyStart = CGSize(width: element.width, height: element.height)
                }
                guard let start = magnifyStart else { return }
                let scaledWidth = max(80, start.width * value)
                let scaledHeight = max(80, start.height * value)
                if element.lockAspectRatio {
                    let ratio = start.width / max(start.height, 1)
                    element.width = Double(scaledWidth)
                    element.height = Double(scaledWidth / ratio)
                } else {
                    element.width = Double(scaledWidth)
                    element.height = Double(scaledHeight)
                }
            }
            .onEnded { _ in
                magnifyStart = nil
                endEditIfNeeded()
            }
    }

    private var resizeGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                beginEditIfNeeded()
                if resizeStart == nil {
                    resizeStart = CGSize(width: element.width, height: element.height)
                }
                guard let start = resizeStart else { return }
                let newWidth = max(80, start.width + value.translation.width / gestureScale)
                let newHeight = max(80, start.height + value.translation.height / gestureScale)
                if element.lockAspectRatio {
                    let ratio = start.width / max(start.height, 1)
                    element.width = Double(newWidth)
                    element.height = Double(newWidth / ratio)
                } else {
                    element.width = Double(newWidth)
                    element.height = Double(newHeight)
                }
                if snapEnabled {
                    let rect = CGRect(x: element.x - element.width * 0.5,
                                      y: element.y - element.height * 0.5,
                                      width: element.width,
                                      height: element.height)
                    let otherRects: [CGRect] = element.page?.elements.filter { $0.id != element.id }.compactMap { other in
                        let otherRect = CGRect(x: other.x - other.width * 0.5, y: other.y - other.height * 0.5, width: other.width, height: other.height)
                        let isNearby = otherRect.insetBy(dx: -200, dy: -200).intersects(rect)
                        return isNearby ? otherRect : nil
                    } ?? []
                    let result = snapEngine.snap(moving: rect, within: pageSize, to: otherRects)
                    snapGuides = result.guides
                    if result.didSnap, !didSnap {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        didSnap = true
                    }
                }
            }
            .onEnded { _ in
                resizeStart = nil
                snapGuides = []
                didSnap = false
                endEditIfNeeded()
            }
    }

    private func clamp(_ value: Double, min: Double, max: Double) -> Double {
        Swift.min(Swift.max(value, min), max)
    }

    private func beginEditIfNeeded() {
        if !isEditing {
            isEditing = true
            onEditStart()
        }
    }

    private func endEditIfNeeded() {
        if isEditing {
            isEditing = false
            onEditEnd()
        }
    }
}

private struct InspectorSheet: View {
    @Bindable var element: Element
    let onDuplicate: () -> Void
    let onResetRotation: () -> Void
    let onBringToFront: () -> Void
    let onSendToBack: () -> Void
    let onDismiss: () -> Void
    let onCapture: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Position") {
                    Stepper(value: $element.x, in: 0...PageSizePreset.portrait.width) {
                        Text("X: \(Int(element.x))")
                    }
                    Stepper(value: $element.y, in: 0...PageSizePreset.portrait.height) {
                        Text("Y: \(Int(element.y))")
                    }
                }

                Section("Size") {
                    Stepper(value: $element.width, in: 60...PageSizePreset.portrait.width) {
                        Text("Width: \(Int(element.width))")
                    }
                    Stepper(value: $element.height, in: 60...PageSizePreset.portrait.height) {
                        Text("Height: \(Int(element.height))")
                    }
                    if element.type == .photo {
                        Toggle("Lock aspect ratio", isOn: $element.lockAspectRatio)
                    }
                }

                Section("Style") {
                    Slider(value: $element.rotation, in: -180...180) {
                        Text("Rotation")
                    }
                    Slider(value: $element.opacity, in: 0.2...1) {
                        Text("Opacity")
                    }
                }

                if element.type == .photo {
                    Section("Photo Style") {
                        Picker("Frame", selection: $element.frameStyle) {
                            ForEach(PhotoFrameStyle.allCases, id: \.rawValue) { style in
                                Text(style.rawValue.capitalized).tag(style.rawValue)
                            }
                        }
                        Picker("Tape", selection: $element.tapeStyle) {
                            ForEach(TapeStyle.allCases, id: \.rawValue) { style in
                                Text(style.rawValue.capitalized).tag(style.rawValue)
                            }
                        }
                    }
                }

                if element.type == .text {
                    Section("Text") {
                        Picker("Preset", selection: $element.textPresetRaw) {
                            ForEach(TextPreset.allCases, id: \.rawValue) { preset in
                                Text(preset.rawValue.capitalized).tag(preset.rawValue)
                            }
                        }
                        Stepper(value: $element.fontSize, in: 12...96, step: 1) {
                            Text("Font size: \(Int(element.fontSize))")
                        }
                        Picker("Alignment", selection: $element.textAlignmentRaw) {
                            Text("Leading").tag(TextAlignmentStyle.leading.rawValue)
                            Text("Center").tag(TextAlignmentStyle.center.rawValue)
                            Text("Trailing").tag(TextAlignmentStyle.trailing.rawValue)
                        }
                        Toggle("Bold", isOn: $element.isBold)
                        ColorPicker("Text color", selection: Binding(
                            get: { Color(hex: element.textColorHex) },
                            set: { element.textColorHex = $0.toHex() }
                        ))
                    }
                }

                Section("Actions") {
                    Button("Duplicate", action: onDuplicate)
                    Button("Reset rotation", action: onResetRotation)
                    Button("Bring to front", action: onBringToFront)
                    Button("Send to back", action: onSendToBack)
                }
            }
            .navigationTitle("Inspector")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") {
                        onDismiss()
                        dismiss()
                    }
                }
            }
            .onAppear { onCapture() }
            .onDisappear { onDismiss() }
            .onChange(of: element.textPresetRaw) { _, newValue in
                guard let preset = TextPreset(rawValue: newValue) else { return }
                let style = StylePresets.textStyle(for: preset)
                element.fontName = style.fontName
                element.fontSize = style.fontSize
                element.textColorHex = style.colorHex
                element.isBold = style.isBold
                element.textAlignmentRaw = style.alignment.rawValue
                element.textBackgroundHex = style.backgroundHex
            }
        }
    }
}

private struct BackgroundPickerSheet: View {
    let current: PageBackgroundStyle
    let onSelect: (PageBackgroundStyle) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(PageBackgroundStyle.allCases, id: \.rawValue) { style in
                    Button {
                        onSelect(style)
                        dismiss()
                    } label: {
                        HStack {
                            Text(style.rawValue.replacingOccurrences(of: "([A-Z])", with: " $1", options: .regularExpression).capitalized)
                            Spacer()
                            if style == current {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            }
            .navigationTitle("Backgrounds")
        }
    }
}

private struct AddElementSheet: View {
    let onAddText: () -> Void
    let onAddSticker: (String) -> Void
    let onAddPhoto: (PhotosPickerItem) -> Void
    let onApplyTemplate: (TemplateType) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var selectedPhoto: PhotosPickerItem?

    private let stickers = ["StickerHeart", "StickerStar", "StickerNote"]

    var body: some View {
        NavigationStack {
            List {
                Section("Add") {
                    PhotosPicker(selection: $selectedPhoto, matching: .images, photoLibrary: .shared()) {
                        Label("Photo", systemImage: "photo")
                    }
                    Button {
                        onAddText()
                        dismiss()
                    } label: {
                        Label("Text", systemImage: "textformat")
                    }
                }

                Section("Stickers") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(stickers, id: \.self) { name in
                                Button {
                                    onAddSticker(name)
                                    dismiss()
                                } label: {
                                    Image(name)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 56, height: 56)
                                        .padding(6)
                                        .background(Color(.secondarySystemBackground))
                                        .clipShape(RoundedRectangle(cornerRadius: 12))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("Templates") {
                    ForEach(TemplateType.allCases, id: \.self) { template in
                        Button {
                            onApplyTemplate(template)
                            dismiss()
                        } label: {
                            HStack {
                                Text(template.title)
                                Spacer()
                                Image(systemName: "sparkles")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Add Element")
            .onChange(of: selectedPhoto) { _, newValue in
                guard let item = newValue else { return }
                onAddPhoto(item)
                dismiss()
            }
        }
    }
}

private enum TemplateType: CaseIterable {
    case polaroidTrio
    case postcard
    case grid2x2
    case journal

    var title: String {
        switch self {
        case .polaroidTrio: return "Polaroid Trio"
        case .postcard: return "Postcard"
        case .grid2x2: return "Grid 2x2"
        case .journal: return "Journal"
        }
    }

    func buildElements() -> [Element] {
        let centerX = PageSizePreset.portrait.width * 0.5
        let elements: [Element]
        switch self {
        case .polaroidTrio:
            elements = [
                Element(type: .photo, zIndex: 1, x: centerX - 220, y: 420, width: 300, height: 360, rotation: -6, frameStyle: PhotoFrameStyle.polaroid.rawValue),
                Element(type: .photo, zIndex: 2, x: centerX, y: 380, width: 320, height: 380, rotation: 3, frameStyle: PhotoFrameStyle.polaroid.rawValue),
                Element(type: .photo, zIndex: 3, x: centerX + 230, y: 460, width: 300, height: 360, rotation: 8, frameStyle: PhotoFrameStyle.polaroid.rawValue),
                Element(type: .text, zIndex: 4, x: centerX - 280, y: 980, width: 560, height: 160, fontSize: 48, textPresetRaw: TextPreset.title.rawValue, text: "Trip Highlights")
            ]
        case .postcard:
            elements = [
                Element(type: .photo, zIndex: 1, x: centerX, y: 520, width: 760, height: 760, frameStyle: PhotoFrameStyle.softShadow.rawValue),
                Element(type: .text, zIndex: 2, x: centerX - 340, y: 980, width: 680, height: 200, fontSize: 40, textPresetRaw: TextPreset.caption.rawValue, text: "Wish you were here")
            ]
        case .grid2x2:
            elements = [
                Element(type: .photo, zIndex: 1, x: 300, y: 400, width: 360, height: 360, frameStyle: PhotoFrameStyle.rounded.rawValue),
                Element(type: .photo, zIndex: 2, x: 700, y: 400, width: 360, height: 360, frameStyle: PhotoFrameStyle.rounded.rawValue),
                Element(type: .photo, zIndex: 3, x: 300, y: 820, width: 360, height: 360, frameStyle: PhotoFrameStyle.rounded.rawValue),
                Element(type: .photo, zIndex: 4, x: 700, y: 820, width: 360, height: 360, frameStyle: PhotoFrameStyle.rounded.rawValue)
            ]
        case .journal:
            elements = [
                Element(type: .photo, zIndex: 1, x: centerX, y: 360, width: 760, height: 520, frameStyle: PhotoFrameStyle.vintageBorder.rawValue),
                Element(type: .text, zIndex: 2, x: centerX - 340, y: 780, width: 680, height: 420, fontSize: 34, textPresetRaw: TextPreset.journal.rawValue, text: "Today felt like a postcard — slow mornings, warm light, and the sound of the ocean.")
            ]
        }
        for element in elements where element.type == .text {
            if let preset = TextPreset(rawValue: element.textPresetRaw) {
                let style = StylePresets.textStyle(for: preset)
                element.fontName = style.fontName
                element.fontSize = style.fontSize
                element.textColorHex = style.colorHex
                element.isBold = style.isBold
                element.textAlignmentRaw = style.alignment.rawValue
                element.textBackgroundHex = style.backgroundHex
            }
        }
        return elements
    }
}

private struct TextEditorSheet: View {
    @Binding var text: String
    let onSave: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            TextEditor(text: $text)
                .padding()
                .navigationTitle("Edit Text")
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Cancel") { dismiss() }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Save") {
                            onSave()
                            dismiss()
                        }
                    }
                }
        }
    }
}

private extension Color {
    func toHex() -> String {
        let ui = UIColor(self)
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X%02X", Int(a * 255), Int(r * 255), Int(g * 255), Int(b * 255))
    }
}
