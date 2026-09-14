import PencilKit
import SwiftUI
import UniformTypeIdentifiers

/// The page editor: a vertically-scrolling stack of pages, each with its paper (or PDF)
/// background and a PencilKit canvas on top, plus a floating tool palette and export.
struct NotebookEditorView: View {
    @Environment(LibraryStore.self) private var library
    let notebookID: UUID

    @State private var toolState = ToolState()
    @State private var focusedUndoManager: UndoManager?
    @State private var isExporting = false
    @State private var exportedPDFURL: URL?

    private var notebook: Notebook? {
        library.notebooks.first { $0.id == notebookID }
    }

    var body: some View {
        Group {
            if let notebook {
                ScrollView {
                    LazyVStack(spacing: 24) {
                        ForEach(notebook.pages) { page in
                            pageView(notebook: notebook, page: page)
                        }

                        Button {
                            library.addPage(to: notebook, template: notebook.pages.last?.template ?? .blank)
                        } label: {
                            Label("Add Page", systemImage: "plus.rectangle.on.rectangle")
                                .padding()
                        }
                    }
                    .padding(20)
                }
                .navigationTitle(notebook.title)
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            exportPDF(notebook: notebook)
                        } label: {
                            Label("Export PDF", systemImage: "square.and.arrow.up")
                        }
                    }
                }
                .overlay(alignment: .bottom) {
                    ToolPaletteView(toolState: toolState, undoManager: focusedUndoManager)
                        .padding(.bottom, 16)
                }
                .fileExporter(
                    isPresented: $isExporting,
                    document: exportedPDFURL.map(PDFFileDocument.init),
                    contentType: .pdf,
                    defaultFilename: notebook.title
                ) { _ in }
            } else {
                ContentUnavailableView("Notebook not found", systemImage: "questionmark.folder")
            }
        }
    }

    @ViewBuilder
    private func pageView(notebook: Notebook, page: Page) -> some View {
        ZStack {
            if notebook.isPDFBacked, let pdfPageIndex = page.pdfPageIndex {
                PDFPageBackground(notebookID: notebook.id, pdfPageIndex: pdfPageIndex)
            } else {
                PaperBackground(template: page.template)
            }

            DrawingCanvasView(notebookID: notebook.id, pageID: page.id, toolState: toolState)
        }
        .aspectRatio(PDFExporter.defaultPageSize.width / PDFExporter.defaultPageSize.height, contentMode: .fit)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .shadow(radius: 4, y: 2)
    }

    private func exportPDF(notebook: Notebook) {
        let data = PDFExporter.export(notebook: notebook)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(notebook.title)
            .appendingPathExtension("pdf")
        try? data.write(to: url)
        exportedPDFURL = url
        isExporting = true
    }
}

/// Minimal `FileDocument` wrapper so `PDFExporter`'s output can go through
/// `.fileExporter` without introducing a second, competing PDF-writing code path.
private struct PDFFileDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.pdf] }
    let url: URL

    init(url: URL) { self.url = url }

    init(configuration: ReadConfiguration) throws {
        throw CocoaError(.fileReadUnsupportedScheme)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        try FileWrapper(url: url)
    }
}
