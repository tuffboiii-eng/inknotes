import CoreGraphics

/// The background pattern drawn under a page's ink. Cases are declarative — each one
/// exposes the metrics `PaperBackground` needs to stroke it, so the renderer never
/// hardcodes per-template numbers itself.
enum PaperTemplate: String, Codable, CaseIterable, Identifiable {
    case blank
    case lined
    case grid
    case dotted
    case cornell

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .blank: return "Blank"
        case .lined: return "Lined"
        case .grid: return "Grid"
        case .dotted: return "Dotted"
        case .cornell: return "Cornell"
        }
    }

    /// Spacing between rule lines / grid cells / dots, in points. `nil` for templates
    /// with no repeating pattern.
    var lineSpacing: CGFloat? {
        switch self {
        case .blank: return nil
        case .lined, .cornell: return 32
        case .grid: return 24
        case .dotted: return 20
        }
    }

    /// Margin reserved on the leading edge, e.g. the red margin rule on lined paper or
    /// the Cornell cue column. `nil` when the template has no margin.
    var leadingMargin: CGFloat? {
        switch self {
        case .lined: return 56
        case .cornell: return 180
        default: return nil
        }
    }

    /// Height of the Cornell summary band reserved at the bottom of the page.
    var cornellSummaryHeight: CGFloat? {
        self == .cornell ? 120 : nil
    }
}
