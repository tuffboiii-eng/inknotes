import SwiftUI

/// One tile on the shelf grid: cover color, symbol, title, and page count.
struct NotebookCoverView: View {
    let notebook: Notebook

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            RoundedRectangle(cornerRadius: 10)
                .fill(notebook.cover.color.gradient)
                .aspectRatio(3.0 / 4.0, contentMode: .fit)
                .overlay(
                    Image(systemName: notebook.cover.symbolName)
                        .font(.system(size: 28))
                        .foregroundStyle(.white.opacity(0.85))
                )
                .shadow(radius: 3, y: 2)

            Text(notebook.title)
                .font(.subheadline.weight(.medium))
                .lineLimit(1)
                .foregroundStyle(.primary)

            Text("\(notebook.pages.count) page\(notebook.pages.count == 1 ? "" : "s")")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
