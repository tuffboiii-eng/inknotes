import PDFKit
import PencilKit
import UIKit

/// Flattens a notebook back into a standalone PDF: each page composites its background
/// (the source PDF page for imported notebooks, blank paper otherwise) with the user's
/// ink drawn on top, via `UIGraphicsPDFRenderer`.
enum PDFExporter {
    /// Page size used for non-PDF-backed notebooks. US Letter at 72 DPI.
    static let defaultPageSize = CGSize(width: 612, height: 792)

    static func export(notebook: Notebook, storage: StorageManager = .shared) -> Data {
        let sourceDocument: PDFDocument? = notebook.isPDFBacked
            ? PDFDocument(url: storage.pdfURL(for: notebook.id))
            : nil

        let renderer = UIGraphicsPDFRenderer(bounds: .zero)
        return renderer.pdfData { context in
            for page in notebook.pages {
                let pageBounds = bounds(for: page, sourceDocument: sourceDocument)
                context.beginPage(withBounds: pageBounds, pageInfo: [:])
                let cgContext = context.cgContext

                if let pdfPageIndex = page.pdfPageIndex,
                   let sourcePage = sourceDocument?.page(at: pdfPageIndex) {
                    drawSourcePage(sourcePage, in: cgContext, bounds: pageBounds)
                } else {
                    UIColor.white.setFill()
                    cgContext.fill(pageBounds)
                }

                let drawing = storage.loadDrawing(notebookID: notebook.id, pageID: page.id)
                drawing.image(from: pageBounds, scale: UIScreen.main.scale)
                    .draw(in: pageBounds)
            }
        }
    }

    private static func bounds(for page: Page, sourceDocument: PDFDocument?) -> CGRect {
        if let pdfPageIndex = page.pdfPageIndex,
           let sourcePage = sourceDocument?.page(at: pdfPageIndex) {
            return sourcePage.bounds(for: .mediaBox)
        }
        return CGRect(origin: .zero, size: defaultPageSize)
    }

    private static func drawSourcePage(_ page: PDFPage, in context: CGContext, bounds: CGRect) {
        context.saveGState()
        context.translateBy(x: 0, y: bounds.height)
        context.scaleBy(x: 1, y: -1)
        page.draw(with: .mediaBox, to: context)
        context.restoreGState()
    }
}
