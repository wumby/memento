# Memento
Digital scrapbook for memories.

## Build and Run
- Open `Memento.xcodeproj` in Xcode 15+.
- Select an iOS 17+ simulator or device.
- Run (⌘R).

If signing is required, set a Team in the target’s Signing & Capabilities.

## Architecture Overview
- SwiftUI + NavigationStack for Home → Book Detail → Editor.
- SwiftData models: `Book`, `Page`, and `Element`.
- File-based image storage in `Application Support/MementoAssets` via `AssetStore`.
- Fixed page coordinate system (1000 x 1400) mapped to device canvas.
- Basic editor undo/redo stack snapshots per page.
- Exporters for page PNG and book PDF.

## Future Enhancements
- iCloud sync
- Shared books
- Sticker packs / IAP
- Doodles with PencilKit
- Map/weather elements
- Better snapping/alignment and multi-select
