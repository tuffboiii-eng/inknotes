import Foundation
import PencilKit

/// All `FileManager` I/O for the app lives here — nothing else touches disk directly.
/// Layout (relative to the app's Documents directory):
///
///   library.json                          folders + notebook index (metadata only)
///   Notebooks/<notebookID>/
///     notebook.json                       title, cover, page order, per-page template
///     pages/<pageID>.drawing              PKDrawing.dataRepresentation()
///     source.pdf                          present only for PDF-imported notebooks
///
/// Drawings are separate binary files rather than base64-in-JSON so a single page's
/// ink can be saved incrementally without re-serializing the whole notebook.
final class StorageManager {
    static let shared = StorageManager()

    private let fileManager = FileManager.default
    private let documentsURL: URL

    private lazy var libraryIndexURL = documentsURL.appendingPathComponent("library.json")
    private lazy var notebooksRootURL = documentsURL.appendingPathComponent("Notebooks", isDirectory: true)

    init(documentsURL: URL? = nil) {
        self.documentsURL = documentsURL
            ?? fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    // MARK: - Library index

    func loadLibraryIndex() -> LibraryIndex {
        guard let data = try? Data(contentsOf: libraryIndexURL) else { return .empty }
        return (try? JSONDecoder().decode(LibraryIndex.self, from: data)) ?? .empty
    }

    func saveLibraryIndex(_ index: LibraryIndex) {
        guard let data = try? JSONEncoder().encode(index) else { return }
        try? data.write(to: libraryIndexURL, options: .atomic)
    }

    // MARK: - Notebook directories

    private func directoryURL(for notebookID: UUID) -> URL {
        notebooksRootURL.appendingPathComponent(notebookID.uuidString, isDirectory: true)
    }

    private func pagesDirectoryURL(for notebookID: UUID) -> URL {
        directoryURL(for: notebookID).appendingPathComponent("pages", isDirectory: true)
    }

    func pdfURL(for notebookID: UUID) -> URL {
        directoryURL(for: notebookID).appendingPathComponent("source.pdf")
    }

    /// Creates `Notebooks/<id>/` and `Notebooks/<id>/pages/` if they don't already exist.
    /// Every write path below calls this first, so callers never have to think about it.
    @discardableResult
    func ensureDirectoryExists(for notebookID: UUID) -> URL {
        let dir = directoryURL(for: notebookID)
        let pagesDir = pagesDirectoryURL(for: notebookID)
        try? fileManager.createDirectory(at: pagesDir, withIntermediateDirectories: true)
        return dir
    }

    func deleteNotebookDirectory(for notebookID: UUID) {
        try? fileManager.removeItem(at: directoryURL(for: notebookID))
    }

    // MARK: - Page drawings

    private func drawingURL(notebookID: UUID, pageID: UUID) -> URL {
        pagesDirectoryURL(for: notebookID).appendingPathComponent("\(pageID.uuidString).drawing")
    }

    func loadDrawing(notebookID: UUID, pageID: UUID) -> PKDrawing {
        let url = drawingURL(notebookID: notebookID, pageID: pageID)
        guard let data = try? Data(contentsOf: url),
              let drawing = try? PKDrawing(data: data) else {
            return PKDrawing()
        }
        return drawing
    }

    func saveDrawing(_ drawing: PKDrawing, notebookID: UUID, pageID: UUID) {
        ensureDirectoryExists(for: notebookID)
        let url = drawingURL(notebookID: notebookID, pageID: pageID)
        try? drawing.dataRepresentation().write(to: url, options: .atomic)
    }

    func deleteDrawing(notebookID: UUID, pageID: UUID) {
        try? fileManager.removeItem(at: drawingURL(notebookID: notebookID, pageID: pageID))
    }

    // MARK: - PDF import

    /// Copies an externally-picked PDF into the notebook's own directory so the
    /// notebook remains self-contained (the original file may live in an ephemeral
    /// security-scoped location that disappears after the picker session ends).
    func importPDF(from sourceURL: URL, notebookID: UUID) throws {
        ensureDirectoryExists(for: notebookID)
        let destination = pdfURL(for: notebookID)
        if fileManager.fileExists(atPath: destination.path) {
            try fileManager.removeItem(at: destination)
        }
        try fileManager.copyItem(at: sourceURL, to: destination)
    }
}
