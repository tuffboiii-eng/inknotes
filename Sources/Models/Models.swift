import Foundation
import SwiftUI

/// A folder in the library shelf. Folders can nest via `parentID`, and notebooks
/// reference their containing folder by `id` (nil = the shelf root).
struct Folder: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var parentID: UUID?
    var createdAt: Date

    init(id: UUID = UUID(), name: String, parentID: UUID? = nil, createdAt: Date = .now) {
        self.id = id
        self.name = name
        self.parentID = parentID
        self.createdAt = createdAt
    }
}

/// Cosmetic cover shown on the shelf — deliberately just a color + SF Symbol so v1 needs
/// no image assets.
struct NotebookCover: Codable, Hashable {
    var colorHex: String
    var symbolName: String

    var color: Color { Color(hex: colorHex) }

    static let palette: [String] = [
        "5B7FDE", "E0785A", "4CAF8F", "C77DD1", "E0B84C", "6B7280"
    ]

    static func random() -> NotebookCover {
        NotebookCover(colorHex: palette.randomElement() ?? "5B7FDE", symbolName: "book.closed")
    }
}

/// One page inside a notebook. Deliberately lightweight — the actual ink lives in a
/// sidecar `.drawing` file (see `StorageManager`) so this struct stays cheap to encode
/// every time `notebook.json` is rewritten.
struct Page: Identifiable, Codable, Hashable {
    let id: UUID
    var template: PaperTemplate
    /// Index into the notebook's source PDF, if this page was created by importing one.
    /// `nil` for a page the user added freehand.
    var pdfPageIndex: Int?

    init(id: UUID = UUID(), template: PaperTemplate, pdfPageIndex: Int? = nil) {
        self.id = id
        self.template = template
        self.pdfPageIndex = pdfPageIndex
    }
}

/// A notebook: metadata + page order. Matches `notebook.json` on disk exactly, so it can
/// be encoded/decoded directly without a separate DTO.
struct Notebook: Identifiable, Codable, Hashable {
    let id: UUID
    var title: String
    var folderID: UUID?
    var cover: NotebookCover
    var pages: [Page]
    var createdAt: Date
    var updatedAt: Date
    /// True when this notebook was created via PDF import — `source.pdf` exists
    /// alongside `notebook.json` and pages render it as their background.
    var isPDFBacked: Bool

    init(
        id: UUID = UUID(),
        title: String,
        folderID: UUID? = nil,
        cover: NotebookCover = .random(),
        pages: [Page] = [Page(template: .blank)],
        createdAt: Date = .now,
        updatedAt: Date = .now,
        isPDFBacked: Bool = false
    ) {
        self.id = id
        self.title = title
        self.folderID = folderID
        self.cover = cover
        self.pages = pages
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.isPDFBacked = isPDFBacked
    }
}

/// Root index persisted as `library.json` — metadata only. Ink and PDFs live in their
/// own notebook directories (see `StorageManager`), so this file stays small even with
/// hundreds of notebooks.
struct LibraryIndex: Codable {
    var folders: [Folder]
    var notebooks: [Notebook]

    static let empty = LibraryIndex(folders: [], notebooks: [])
}

extension Color {
    /// Convenience for decoding the hex strings stored in `NotebookCover`.
    init(hex: String) {
        var hexString = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        hexString = hexString.replacingOccurrences(of: "#", with: "")
        var rgb: UInt64 = 0
        Scanner(string: hexString).scanHexInt64(&rgb)
        let r = Double((rgb >> 16) & 0xFF) / 255
        let g = Double((rgb >> 8) & 0xFF) / 255
        let b = Double(rgb & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}
