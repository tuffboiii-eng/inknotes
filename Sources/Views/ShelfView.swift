import SwiftUI
import UniformTypeIdentifiers

/// The library shelf: a grid of notebooks in the current folder, folder navigation,
/// and actions to create a blank notebook or import a PDF.
struct ShelfView: View {
    @Environment(LibraryStore.self) private var library

    /// nil = shelf root
    var folderID: UUID?
    var folderName: String = "Inkwell"

    @State private var isImportingPDF = false
    @State private var isShowingNewFolderPrompt = false
    @State private var newFolderName = ""
    @State private var importError: String?

    private let columns = [GridItem(.adaptive(minimum: 130), spacing: 20)]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 24) {
                ForEach(library.subfolders(of: folderID)) { folder in
                    NavigationLink(value: folder) {
                        folderTile(folder)
                    }
                    .buttonStyle(.plain)
                }

                ForEach(library.notebooks(in: folderID)) { notebook in
                    NavigationLink(value: notebook) {
                        NotebookCoverView(notebook: notebook)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(20)
        }
        .navigationTitle(folderName)
        .navigationDestination(for: Folder.self) { folder in
            ShelfView(folderID: folder.id, folderName: folder.name)
        }
        .navigationDestination(for: Notebook.self) { notebook in
            NotebookEditorView(notebookID: notebook.id)
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    isShowingNewFolderPrompt = true
                } label: {
                    Label("New Folder", systemImage: "folder.badge.plus")
                }

                Button {
                    isImportingPDF = true
                } label: {
                    Label("Import PDF", systemImage: "doc.badge.plus")
                }

                Button {
                    library.createNotebook(title: "Untitled Notebook", folderID: folderID)
                } label: {
                    Label("New Notebook", systemImage: "plus")
                }
            }
        }
        .fileImporter(isPresented: $isImportingPDF, allowedContentTypes: [.pdf]) { result in
            handlePDFImportResult(result)
        }
        .alert("New Folder", isPresented: $isShowingNewFolderPrompt) {
            TextField("Folder name", text: $newFolderName)
            Button("Create") {
                let name = newFolderName.trimmingCharacters(in: .whitespaces)
                if !name.isEmpty {
                    library.createFolder(name: name, parentID: folderID)
                }
                newFolderName = ""
            }
            Button("Cancel", role: .cancel) { newFolderName = "" }
        }
        .alert("Couldn't Import PDF", isPresented: .constant(importError != nil), actions: {
            Button("OK") { importError = nil }
        }, message: {
            Text(importError ?? "")
        })
    }

    private func folderTile(_ folder: Folder) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.secondary.opacity(0.15))
                .aspectRatio(3.0 / 4.0, contentMode: .fit)
                .overlay(
                    Image(systemName: "folder.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(.secondary)
                )
            Text(folder.name)
                .font(.subheadline.weight(.medium))
                .lineLimit(1)
        }
    }

    private func handlePDFImportResult(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            do {
                let imported = try PDFImporter.importPDF(at: url)
                library.createPDFNotebookMatchingID(
                    id: imported.notebookID,
                    title: imported.title,
                    folderID: folderID,
                    pages: imported.pages
                )
            } catch {
                importError = "This PDF couldn't be read."
            }
        case .failure:
            importError = "The import was cancelled or failed."
        }
    }
}
