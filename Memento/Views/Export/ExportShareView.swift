import SwiftUI

struct ExportShareView: View {
    @EnvironmentObject private var assetStore: AssetStore
    @EnvironmentObject private var exportSettings: ExportSettingsStore
    @State private var pageImageURL: URL?
    @State private var bookPDFURL: URL?
    @State private var isShowingSettings = false

    var page: Page?
    var book: Book?

    var body: some View {
        NavigationStack {
            List {
                Section("Export") {
                    if let page {
                        Button {
                            pageImageURL = exportPage(page)
                        } label: {
                            Label("Export Page PNG", systemImage: "photo")
                        }
                        if let url = pageImageURL {
                            ShareLink(item: url) {
                                Label("Share Page", systemImage: "square.and.arrow.up")
                            }
                        }
                    }

                    if let book {
                        Button {
                            bookPDFURL = exportBook(book)
                        } label: {
                            Label("Export Book PDF", systemImage: "doc")
                        }
                        if let url = bookPDFURL {
                            ShareLink(item: url) {
                                Label("Share Book", systemImage: "square.and.arrow.up")
                            }
                        }
                    }
                }

                Section("Settings") {
                    Button {
                        isShowingSettings = true
                    } label: {
                        Label("Export Settings", systemImage: "slider.horizontal.3")
                    }
                }
            }
            .navigationTitle("Export")
            .sheet(isPresented: $isShowingSettings) {
                ExportSettingsView()
                    .presentationDetents([.medium])
            }
        }
    }

    private func exportPage(_ page: Page) -> URL? {
        let exporter = PageExporter(assetStore: assetStore)
        guard let data = exporter.exportImageData(for: page, targetWidth: exportSettings.targetWidth()) else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Memento-Page-\(page.id).png")
        try? data.write(to: url, options: [.atomic])
        return url
    }

    private func exportBook(_ book: Book) -> URL? {
        let exporter = PDFExporter(assetStore: assetStore)
        return exporter.exportPDF(for: book, settings: exportSettings)
    }
}

private struct ExportSettingsView: View {
    @EnvironmentObject private var exportSettings: ExportSettingsStore

    var body: some View {
        NavigationStack {
            Form {
                Section("Quality") {
                    Picker("Quality", selection: $exportSettings.qualityRaw) {
                        Text("Screen").tag(ExportQuality.screen.rawValue)
                        Text("Print").tag(ExportQuality.print.rawValue)
                    }
                    .pickerStyle(.segmented)
                }

                Section("PDF") {
                    Picker("Paper size", selection: $exportSettings.paperSizeRaw) {
                        Text("Letter").tag(PDFPaperSize.letter.rawValue)
                        Text("A4").tag(PDFPaperSize.a4.rawValue)
                    }
                    Picker("Margins", selection: $exportSettings.marginRaw) {
                        Text("None").tag(ExportMargin.none.rawValue)
                        Text("Small").tag(ExportMargin.small.rawValue)
                        Text("Medium").tag(ExportMargin.medium.rawValue)
                    }
                    Toggle("Title page", isOn: $exportSettings.includeTitlePage)
                    Toggle("Page numbers", isOn: $exportSettings.includePageNumbers)
                }
            }
            .navigationTitle("Export Settings")
        }
    }
}
