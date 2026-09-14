import PencilKit
import SwiftUI

/// The five drawing tools exposed in the palette. Maps to PencilKit's own tool types —
/// kept as a separate enum (rather than using `PKInkingTool.InkType` directly) so the
/// eraser can be a case here too.
enum DrawingTool: String, CaseIterable, Identifiable {
    case pen
    case pencil
    case marker
    case highlighter
    case eraser

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .pen: return "pencil.tip"
        case .pencil: return "pencil"
        case .marker: return "highlighter"
        case .highlighter: return "paintbrush.pointed"
        case .eraser: return "eraser"
        }
    }

    var inkType: PKInkingTool.InkType? {
        switch self {
        case .pen: return .pen
        case .pencil: return .pencil
        case .marker: return .marker
        case .highlighter: return .marker
        case .eraser: return nil
        }
    }

    /// Default alpha for a freshly-selected tool — highlighter starts translucent like
    /// a real highlighter, everything else starts opaque.
    var defaultAlpha: CGFloat {
        self == .highlighter ? 0.4 : 1.0
    }
}

/// Current tool selection, shared between the palette and every open canvas via
/// `@Environment`. `@Observable` so canvases re-derive their `PKTool` whenever this
/// changes, without each canvas needing its own copy of the selection logic.
@Observable
final class ToolState {
    var tool: DrawingTool = .pen
    var color: Color = .black
    var width: CGFloat = 4

    /// The `PKTool` PencilKit actually wants, derived from the current selection.
    var pkTool: PKTool {
        guard let inkType = tool.inkType else {
            return PKEraserTool(.bitmap)
        }
        let uiColor = UIColor(color).withAlphaComponent(tool.defaultAlpha)
        return PKInkingTool(inkType, color: uiColor, width: width)
    }

    static let swatches: [Color] = [
        .black, .red, .orange, .yellow, .green, .blue, .purple
    ]
}
