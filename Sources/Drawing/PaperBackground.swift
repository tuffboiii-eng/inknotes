import SwiftUI

/// Draws a page's paper pattern (lines/grid/dots/Cornell rules) beneath the ink layer.
/// Pure vector drawing via SwiftUI's `Canvas` — no bitmap assets, so it stays crisp at
/// any zoom level and costs nothing to theme or recolor later.
struct PaperBackground: View {
    let template: PaperTemplate

    var body: some View {
        Canvas { context, size in
            switch template {
            case .blank:
                break
            case .lined:
                drawHorizontalRules(context: context, size: size)
                drawMarginRule(context: context, size: size)
            case .grid:
                drawHorizontalRules(context: context, size: size)
                drawVerticalRules(context: context, size: size)
            case .dotted:
                drawDots(context: context, size: size)
            case .cornell:
                drawHorizontalRules(context: context, size: size)
                drawMarginRule(context: context, size: size)
                drawCornellSummaryLine(context: context, size: size)
            }
        }
        .background(Color.white)
    }

    private var ruleColor: Color { Color.blue.opacity(0.18) }
    private var marginColor: Color { Color.red.opacity(0.35) }

    private func drawHorizontalRules(context: GraphicsContext, size: CGSize) {
        guard let spacing = template.lineSpacing else { return }
        var y: CGFloat = spacing
        while y < size.height {
            var path = Path()
            path.move(to: CGPoint(x: 0, y: y))
            path.addLine(to: CGPoint(x: size.width, y: y))
            context.stroke(path, with: .color(ruleColor), lineWidth: 1)
            y += spacing
        }
    }

    private func drawVerticalRules(context: GraphicsContext, size: CGSize) {
        guard let spacing = template.lineSpacing else { return }
        var x: CGFloat = spacing
        while x < size.width {
            var path = Path()
            path.move(to: CGPoint(x: x, y: 0))
            path.addLine(to: CGPoint(x: x, y: size.height))
            context.stroke(path, with: .color(ruleColor), lineWidth: 1)
            x += spacing
        }
    }

    private func drawDots(context: GraphicsContext, size: CGSize) {
        guard let spacing = template.lineSpacing else { return }
        let radius: CGFloat = 1.2
        var y: CGFloat = spacing
        while y < size.height {
            var x: CGFloat = spacing
            while x < size.width {
                let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
                context.fill(Path(ellipseIn: rect), with: .color(.gray.opacity(0.4)))
                x += spacing
            }
            y += spacing
        }
    }

    private func drawMarginRule(context: GraphicsContext, size: CGSize) {
        guard let margin = template.leadingMargin else { return }
        var path = Path()
        path.move(to: CGPoint(x: margin, y: 0))
        path.addLine(to: CGPoint(x: margin, y: size.height))
        context.stroke(path, with: .color(marginColor), lineWidth: 1)
    }

    private func drawCornellSummaryLine(context: GraphicsContext, size: CGSize) {
        guard let summaryHeight = template.cornellSummaryHeight else { return }
        let y = size.height - summaryHeight
        var path = Path()
        path.move(to: CGPoint(x: 0, y: y))
        path.addLine(to: CGPoint(x: size.width, y: y))
        context.stroke(path, with: .color(marginColor), lineWidth: 1)
    }
}
