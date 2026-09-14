import PDFKit
import SwiftUI

/// Renders one page of a notebook's `source.pdf` as the canvas background for
/// PDF-imported notebooks — used in place of `PaperBackground` whenever
/// `Notebook.isPDFBacked` is true.
struct PDFPageBackground: View {
    let notebookID: UUID
    let pdfPageIndex: Int

    var body: some View {
        if let image = Self.renderedImage(notebookID: notebookID, pdfPageIndex: pdfPageIndex) {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
        } else {
            // Falls back to blank paper if the source PDF is missing or the page index
            // is out of range, rather than leaving the canvas background empty/broken.
            PaperBackground(template: .blank)
        }
    }

    /// Rendering a `PDFPage` to `UIImage` isn't free, so callers that redraw often
    /// (e.g. scrolling a long notebook) should expect this to become a caching point
    /// later — kept as a static func for now to keep the view itself trivial.
    private static func renderedImage(notebookID: UUID, pdfPageIndex: Int) -> UIImage? {
        let url = StorageManager.shared.pdfURL(for: notebookID)
        guard let document = PDFDocument(url: url),
              let page = document.page(at: pdfPageIndex) else {
            return nil
        }

        let bounds = page.bounds(for: .mediaBox)
        let renderer = UIGraphicsImageRenderer(size: bounds.size)
        return renderer.image { context in
            UIColor.white.setFill()
            context.fill(bounds)
            context.cgContext.translateBy(x: 0, y: bounds.size.height)
            context.cgContext.scaleBy(x: 1, y: -1)
            page.draw(with: .mediaBox, to: context.cgContext)
        }
    }
}
