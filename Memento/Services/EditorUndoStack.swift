import Foundation
import SwiftData

struct ElementSnapshot: Hashable {
    let id: UUID
    let typeRaw: String
    let zIndex: Int
    let x: Double
    let y: Double
    let width: Double
    let height: Double
    let rotation: Double
    let scale: Double
    let opacity: Double
    let cornerRadius: Double
    let shadow: Double
    let fontName: String
    let fontSize: Double
    let textColorHex: String
    let frameStyle: String
    let tapeStyle: String
    let lockAspectRatio: Bool
    let textAlignmentRaw: String
    let isBold: Bool
    let textPresetRaw: String
    let textBackgroundHex: String
    let assetId: String?
    let text: String
    let stickerName: String?
}

struct PageSnapshot {
    let elements: [ElementSnapshot]
}

final class EditorUndoStack: ObservableObject {
    @Published private(set) var undoStack: [PageSnapshot] = []
    @Published private(set) var redoStack: [PageSnapshot] = []

    func capture(page: Page) -> PageSnapshot {
        let elements = page.elements.map { element in
            ElementSnapshot(id: element.id,
                            typeRaw: element.typeRaw,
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
        }
        return PageSnapshot(elements: elements)
    }

    func pushUndo(snapshot: PageSnapshot) {
        undoStack.append(snapshot)
        redoStack.removeAll()
    }

    func undo(page: Page, context: ModelContext) {
        guard let snapshot = undoStack.popLast() else { return }
        let current = capture(page: page)
        redoStack.append(current)
        apply(snapshot: snapshot, to: page, context: context)
    }

    func redo(page: Page, context: ModelContext) {
        guard let snapshot = redoStack.popLast() else { return }
        let current = capture(page: page)
        undoStack.append(current)
        apply(snapshot: snapshot, to: page, context: context)
    }

    private func apply(snapshot: PageSnapshot, to page: Page, context: ModelContext) {
        let existing = Dictionary(uniqueKeysWithValues: page.elements.map { ($0.id, $0) })
        let snapshotIds = Set(snapshot.elements.map { $0.id })

        for element in page.elements where !snapshotIds.contains(element.id) {
            context.delete(element)
        }

        for snap in snapshot.elements {
            if let element = existing[snap.id] {
                element.typeRaw = snap.typeRaw
                element.zIndex = snap.zIndex
                element.x = snap.x
                element.y = snap.y
                element.width = snap.width
                element.height = snap.height
                element.rotation = snap.rotation
                element.scale = snap.scale
                element.opacity = snap.opacity
                element.cornerRadius = snap.cornerRadius
                element.shadow = snap.shadow
                element.fontName = snap.fontName
                element.fontSize = snap.fontSize
                element.textColorHex = snap.textColorHex
                element.frameStyle = snap.frameStyle
                element.tapeStyle = snap.tapeStyle
                element.lockAspectRatio = snap.lockAspectRatio
                element.textAlignmentRaw = snap.textAlignmentRaw
                element.isBold = snap.isBold
                element.textPresetRaw = snap.textPresetRaw
                element.textBackgroundHex = snap.textBackgroundHex
                element.assetId = snap.assetId
                element.text = snap.text
                element.stickerName = snap.stickerName
            } else {
                let element = Element(type: ElementType(rawValue: snap.typeRaw) ?? .text,
                                      zIndex: snap.zIndex,
                                      x: snap.x,
                                      y: snap.y,
                                      width: snap.width,
                                      height: snap.height,
                                      rotation: snap.rotation,
                                      scale: snap.scale,
                                      opacity: snap.opacity,
                                      cornerRadius: snap.cornerRadius,
                                      shadow: snap.shadow,
                                      fontName: snap.fontName,
                                      fontSize: snap.fontSize,
                                      textColorHex: snap.textColorHex,
                                      frameStyle: snap.frameStyle,
                                      tapeStyle: snap.tapeStyle,
                                      lockAspectRatio: snap.lockAspectRatio,
                                      textAlignmentRaw: snap.textAlignmentRaw,
                                      isBold: snap.isBold,
                                      textPresetRaw: snap.textPresetRaw,
                                      textBackgroundHex: snap.textBackgroundHex,
                                      assetId: snap.assetId,
                                      text: snap.text,
                                      stickerName: snap.stickerName)
                element.page = page
                context.insert(element)
            }
        }
    }
}
