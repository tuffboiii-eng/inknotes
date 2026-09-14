import PencilKit
import SwiftUI

/// Bridges `PKCanvasView` into SwiftUI for one page. Owns loading the page's saved
/// drawing on appear and persisting it (debounced) whenever the user draws.
struct DrawingCanvasView: UIViewRepresentable {
    let notebookID: UUID
    let pageID: UUID
    var toolState: ToolState

    func makeUIView(context: Context) -> PKCanvasView {
        let canvas = PKCanvasView()
        canvas.delegate = context.coordinator
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        // Without this the canvas only accepts Apple Pencil input, which makes it
        // appear completely dead in the Simulator (no pencil hardware) and to anyone
        // testing with a mouse/trackpad before they have a physical iPad.
        canvas.drawingPolicy = .anyInput
        canvas.tool = toolState.pkTool
        canvas.drawing = StorageManager.shared.loadDrawing(notebookID: notebookID, pageID: pageID)
        canvas.alwaysBounceVertical = false
        return canvas
    }

    func updateUIView(_ canvas: PKCanvasView, context: Context) {
        canvas.tool = toolState.pkTool
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(notebookID: notebookID, pageID: pageID)
    }

    /// Persists the drawing on a short debounce so every single stroke doesn't trigger
    /// its own disk write, while still saving promptly enough that a crash or app
    /// switch doesn't lose meaningful work.
    final class Coordinator: NSObject, PKCanvasViewDelegate {
        private let notebookID: UUID
        private let pageID: UUID
        private var saveWorkItem: DispatchWorkItem?

        init(notebookID: UUID, pageID: UUID) {
            self.notebookID = notebookID
            self.pageID = pageID
        }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            let drawing = canvasView.drawing
            let notebookID = notebookID
            let pageID = pageID

            saveWorkItem?.cancel()
            let workItem = DispatchWorkItem {
                StorageManager.shared.saveDrawing(drawing, notebookID: notebookID, pageID: pageID)
            }
            saveWorkItem = workItem
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: workItem)
        }
    }
}
