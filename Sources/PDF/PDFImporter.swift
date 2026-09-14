import Foundation
import PDFKit

/// Turns a user-picked PDF into a new PDF-backed notebook: copies the file into the
/// notebook's own directory (see `StorageManager.importPDF`) and builds one `Page` per
/// PDF page so `LibraryStore.createPDFNotebook` has everything it needs.
enum PDFImporter {
    enum ImportError: Error {
        case unreadablePDF
    }

    struct Result {
        let notebookID: UUID
        let pages: [Page]
        let title: String
    }

    static func importPDF(at sourceURL: URL, storage: StorageManager = .shared) throws -> Result {
        // Security-scoped URLs from a file picker only stay valid while accessed; read
        // the page count before copying, and while still inside the access window.
        let didStartAccessing = sourceURL.startAccessingSecurityScopedResource()
        defer { if didStartAccessing { sourceURL.stopAccessingSecurityScopedResource() } }

        guard let document = PDFDocument(url: sourceURL) else {
            throw ImportError.unreadablePDF
        }

        let notebookID = UUID()
        try storage.importPDF(from: sourceURL, notebookID: notebookID)

        let pages = (0..<document.pageCount).map { index in
            Page(template: .blank, pdfPageIndex: index)
        }

        let title = sourceURL.deletingPathExtension().lastPathComponent
        return Result(notebookID: notebookID, pages: pages, title: title)
    }
}
