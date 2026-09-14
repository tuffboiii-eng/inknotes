import Foundation
import Observation

/// App-wide state: folders, notebooks, and current navigation selection. Every mutation
/// delegates the actual disk write to `StorageManager` — this class owns the in-memory
/// shape and when to persist, not the file format.
@Observable
final class LibraryStore {
    private(set) var folders: [Folder]
    private(set) var notebooks: [Notebook]

    private let storage: StorageManager

    init(storage: StorageManager = .shared) {
        self.storage = storage
        let index = storage.loadLibraryIndex()
        self.folders = index.folders
        self.notebooks = index.notebooks
    }

    private func persistIndex() {
        storage.saveLibraryIndex(LibraryIndex(folders: folders, notebooks: notebooks))
    }

    // MARK: - Folders

    @discardableResult
    func createFolder(name: String, parentID: UUID? = nil) -> Folder {
        let folder = Folder(name: name, parentID: parentID)
        folders.append(folder)
        persistIndex()
        return folder
    }

    func deleteFolder(_ folder: Folder) {
        // Notebooks inside a deleted folder move back to the shelf root rather than
        // being deleted themselves — losing a folder shouldn't lose the user's notes.
        for index in notebooks.indices where notebooks[index].folderID == folder.id {
            notebooks[index].folderID = nil
        }
        folders.removeAll { $0.id == folder.id }
        persistIndex()
    }

    func notebooks(in folderID: UUID?) -> [Notebook] {
        notebooks
            .filter { $0.folderID == folderID }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    func subfolders(of parentID: UUID?) -> [Folder] {
        folders
            .filter { $0.parentID == parentID }
            .sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
    }

    // MARK: - Notebooks

    @discardableResult
    func createNotebook(title: String, folderID: UUID? = nil, template: PaperTemplate = .blank) -> Notebook {
        let notebook = Notebook(title: title, folderID: folderID, pages: [Page(template: template)])
        storage.ensureDirectoryExists(for: notebook.id)
        notebooks.append(notebook)
        persistIndex()
        return notebook
    }

    /// Creates a notebook from an already-imported PDF. `id` must match the notebook
    /// directory `PDFImporter` already copied `source.pdf` into — the notebook record
    /// and its on-disk directory have to share one ID, so this can't mint its own.
    @discardableResult
    func createPDFNotebookMatchingID(id: UUID, title: String, folderID: UUID? = nil, pages: [Page]) -> Notebook {
        let notebook = Notebook(id: id, title: title, folderID: folderID, pages: pages, isPDFBacked: true)
        notebooks.append(notebook)
        persistIndex()
        return notebook
    }

    func deleteNotebook(_ notebook: Notebook) {
        storage.deleteNotebookDirectory(for: notebook.id)
        notebooks.removeAll { $0.id == notebook.id }
        persistIndex()
    }

    func renameNotebook(_ notebook: Notebook, to title: String) {
        updateNotebook(notebook) { $0.title = title }
    }

    func addPage(to notebook: Notebook, template: PaperTemplate) {
        updateNotebook(notebook) { $0.pages.append(Page(template: template)) }
    }

    /// Applies `mutate` to the stored copy of `notebook` and re-persists the index.
    /// Centralizing this keeps `updatedAt` bumping consistent across every call site.
    func updateNotebook(_ notebook: Notebook, mutate: (inout Notebook) -> Void) {
        guard let index = notebooks.firstIndex(where: { $0.id == notebook.id }) else { return }
        mutate(&notebooks[index])
        notebooks[index].updatedAt = .now
        persistIndex()
    }
}
