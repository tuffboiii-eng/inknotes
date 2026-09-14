import SwiftUI

/// Floating tool palette overlaid on the notebook editor: tool picker, color swatches,
/// width slider, and undo/redo wired to the focused canvas's own `UndoManager`.
struct ToolPaletteView: View {
    @Bindable var toolState: ToolState
    /// The currently-visible `PKCanvasView`'s undo manager, supplied by the editor so
    /// undo/redo act on whichever page is on screen. `nil` before a canvas has appeared.
    var undoManager: UndoManager?

    var body: some View {
        HStack(spacing: 16) {
            toolPicker
            Divider().frame(height: 24)
            colorSwatches
            Divider().frame(height: 24)
            widthSlider
            Divider().frame(height: 24)
            undoRedoButtons
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.regularMaterial, in: Capsule())
        .shadow(radius: 6, y: 2)
    }

    private var toolPicker: some View {
        HStack(spacing: 10) {
            ForEach(DrawingTool.allCases) { tool in
                Button {
                    toolState.tool = tool
                } label: {
                    Image(systemName: tool.symbolName)
                        .frame(width: 30, height: 30)
                        .background(
                            toolState.tool == tool ? Color.accentColor.opacity(0.2) : .clear,
                            in: Circle()
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var colorSwatches: some View {
        HStack(spacing: 8) {
            ForEach(ToolState.swatches, id: \.self) { swatch in
                Circle()
                    .fill(swatch)
                    .frame(width: 20, height: 20)
                    .overlay(
                        Circle().stroke(.primary, lineWidth: toolState.color == swatch ? 2 : 0)
                    )
                    .onTapGesture { toolState.color = swatch }
            }
        }
    }

    private var widthSlider: some View {
        Slider(value: $toolState.width, in: 1...20)
            .frame(width: 100)
    }

    private var undoRedoButtons: some View {
        HStack(spacing: 12) {
            Button {
                undoManager?.undo()
            } label: {
                Image(systemName: "arrow.uturn.backward")
            }
            .disabled(undoManager?.canUndo != true)

            Button {
                undoManager?.redo()
            } label: {
                Image(systemName: "arrow.uturn.forward")
            }
            .disabled(undoManager?.canRedo != true)
        }
        .buttonStyle(.plain)
    }
}
