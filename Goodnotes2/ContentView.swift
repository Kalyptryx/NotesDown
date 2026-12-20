import AVFoundation
import PencilKit
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import UIKit
import VisionKit

struct ContentView: View {
    @EnvironmentObject private var store: NotebookStore
    @State private var currentFolderID: UUID?
    @State private var homeSheet: HomeSheet?
    @State private var showingPDFImporter = false
    @State private var showingBackupImporter = false
    @State private var showingBackupShare = false
    @State private var showingRestoreConfirmation = false
    @State private var recognizingHandwriting = false
    @State private var backupToShare: URL?
    @State private var searchText = ""
    @State private var showingFavorites = false

    private var currentFolder: NotebookFolder? {
        store.folders.first { $0.id == currentFolderID }
    }

    private var foldersInView: [NotebookFolder] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if showingFavorites {
            return store.folders.filter {
                store.isFavoriteFolder($0.id)
                    && (query.isEmpty || $0.name.localizedCaseInsensitiveContains(query))
            }
        }
        if !query.isEmpty {
            return store.folders.filter { $0.name.localizedCaseInsensitiveContains(query) }
        }
        return store.folders.filter { $0.parentFolderID == currentFolderID }
    }

    private var notebooksInView: [Notebook] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if showingFavorites {
            return store.notebooks.filter {
                store.isFavorite($0.id) && (query.isEmpty || notebook($0, matches: query))
            }
        }
        if !query.isEmpty {
            return store.notebooks.filter { notebook($0, matches: query) }
        }
        return store.notebooks.filter { $0.folderID == currentFolderID }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if currentFolderID != nil && !showingFavorites && searchText.isEmpty {
                    folderBreadcrumbs
                }

                List {
                    Section("Ordner") {
                        if foldersInView.isEmpty {
                            Text("Hier liegen noch keine Ordner.")
                                .foregroundStyle(.secondary)
                        }
                        ForEach(foldersInView) { folder in
                            Button {
                                currentFolderID = folder.id
                            } label: {
                                FolderRow(folder: folder)
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button("Ordner anpassen", systemImage: "slider.horizontal.3") {
                                    homeSheet = .folder(folder, folder.parentFolderID, UUID())
                                }
                                Button("Ordner löschen", systemImage: "trash", role: .destructive) {
                                    store.deleteFolder(folder.id)
                                }
                                Button(
                                    store.isFavoriteFolder(folder.id) ? "Aus Favoriten entfernen" : "Zu Favoriten hinzufügen",
                                    systemImage: store.isFavoriteFolder(folder.id) ? "star.slash" : "star"
                                ) {
                                    store.toggleFavoriteFolder(folder.id)
                                }
                            }
                        }
                    }

                    Section("Notizbücher") {
                        if notebooksInView.isEmpty {
                            Text("Erstelle hier ein Notizbuch oder öffne einen Ordner.")
                                .foregroundStyle(.secondary)
                        }
                        ForEach(notebooksInView) { notebook in
                            NavigationLink {
                                NotebookDestinationView(notebookID: notebook.id)
                            } label: {
                                NotebookRow(notebook: notebook)
                            }
                            .contextMenu {
                                Button("Notizbuch anpassen", systemImage: "slider.horizontal.3") {
                                    homeSheet = .notebook(notebook, currentFolderID, UUID(), notebook.documentKind)
                                }
                                Button(
                                    store.isFavorite(notebook.id) ? "Aus Favoriten entfernen" : "Zu Favoriten hinzufügen",
                                    systemImage: store.isFavorite(notebook.id) ? "star.slash" : "star"
                                ) {
                                    store.toggleFavorite(notebook.id)
                                }
                            }
                        }
                        .onDelete { offsets in
                            for index in offsets.sorted(by: >) {
                                store.deleteNotebook(notebooksInView[index].id)
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .searchable(text: $searchText, prompt: "Notizbücher, Text und erkannte Handschrift")
            }
            .navigationTitle(showingFavorites ? "Favoriten" : (currentFolder?.name ?? "Meine Notizen"))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if let folder = currentFolder,
                       let parentID = folder.parentFolderID {
                        Button {
                            currentFolderID = parentID
                        } label: {
                            Label("Zurück", systemImage: "chevron.left")
                        }
                    } else if currentFolderID != nil {
                        Button {
                            currentFolderID = nil
                        } label: {
                            Label("Startseite", systemImage: "house")
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingFavorites.toggle()
                        if showingFavorites { currentFolderID = nil }
                    } label: {
                        Label(
                            showingFavorites ? "Alle Notizen" : "Favoriten",
                            systemImage: showingFavorites ? "star.fill" : "star"
                        )
                    }
                    .accessibilityLabel(showingFavorites ? "Alle Notizen anzeigen" : "Favoriten anzeigen")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Neuer Ordner", systemImage: "folder.badge.plus") {
                            homeSheet = .folder(nil, currentFolderID, UUID())
                        }
                        Button("Neues Notizbuch", systemImage: "book.closed") {
                            homeSheet = .notebook(nil, currentFolderID, UUID(), "notebook")
                        }
                        Button("Textdokument", systemImage: "doc.text") {
                            homeSheet = .notebook(nil, currentFolderID, UUID(), "text")
                        }
                        Button("Whiteboard", systemImage: "scribble.variable") {
                            homeSheet = .notebook(nil, currentFolderID, UUID(), "whiteboard")
                        }
                        Button("Karteikarten", systemImage: "rectangle.stack") {
                            homeSheet = .notebook(nil, currentFolderID, UUID(), "flashcards")
                        }
                        Button("PDF importieren", systemImage: "doc.badge.plus") {
                            showingPDFImporter = true
                        }
                        Divider()
                        Button("Bibliothek sichern", systemImage: "externaldrive.badge.timemachine") {
                            if let url = store.exportBackup() {
                                backupToShare = url
                                showingBackupShare = true
                            }
                        }
                        Button("Sicherung wiederherstellen", systemImage: "arrow.clockwise.icloud") {
                            showingRestoreConfirmation = true
                        }
                    } label: {
                        Label("Erstellen", systemImage: "plus")
                    }
                }
            }
            .sheet(item: $homeSheet) { sheet in
                switch sheet {
                case .folder(let folder, let parentID, _):
                    FolderEditorSheet(folder: folder, parentFolderID: parentID)
                        .environmentObject(store)
                case .notebook(let notebook, let folderID, _, let kind):
                    NotebookEditorSheet(notebook: notebook, folderID: folderID, kind: kind)
                        .environmentObject(store)
                }
            }
            .fileImporter(
                isPresented: $showingPDFImporter,
                allowedContentTypes: [.pdf],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    if let url = urls.first {
                        store.importPDF(from: url, folderID: currentFolderID)
                    }
                case .failure(let error):
                    if (error as? CocoaError)?.code != .userCancelled {
                        store.errorMessage = "PDF konnte nicht geöffnet werden: \(error.localizedDescription)"
                    }
                }
            }
            .fileImporter(
                isPresented: $showingBackupImporter,
                allowedContentTypes: [.data],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    if let url = urls.first {
                        store.importBackup(from: url)
                    }
                case .failure(let error):
                    if (error as? CocoaError)?.code != .userCancelled {
                        store.errorMessage = "Sicherung konnte nicht geöffnet werden: \(error.localizedDescription)"
                    }
                }
            }
            .confirmationDialog(
                "Bibliothek ersetzen?",
                isPresented: $showingRestoreConfirmation,
                titleVisibility: .visible
            ) {
                Button("Sicherungsdatei auswählen", role: .destructive) {
                    showingBackupImporter = true
                }
                Button("Abbrechen", role: .cancel) {}
            } message: {
                Text("Die aktuelle Bibliothek wird durch die ausgewählte Sicherung ersetzt.")
            }
            .sheet(isPresented: $showingBackupShare) {
                if let backupToShare {
                    ShareSheet(url: backupToShare)
                }
            }
            .storeErrorAlert()
        }
    }

    private var folderBreadcrumbs: some View {
        let path = folderPath(to: currentFolderID)
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button("Meine Notizen") { currentFolderID = nil }
                ForEach(path) { folder in
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Button(folder.name) { currentFolderID = folder.id }
                        .foregroundStyle(folder.id == currentFolderID ? .primary : .secondary)
                }
            }
            .font(.subheadline)
            .padding(.horizontal)
            .padding(.vertical, 9)
        }
    }

    private func folderPath(to folderID: UUID?) -> [NotebookFolder] {
        var result: [NotebookFolder] = []
        var nextID = folderID
        while let id = nextID,
              let folder = store.folders.first(where: { $0.id == id }),
              result.count <= store.folders.count {
            result.append(folder)
            nextID = folder.parentFolderID
        }
        return result.reversed()
    }

    private func notebook(_ notebook: Notebook, matches query: String) -> Bool {
        notebook.title.localizedCaseInsensitiveContains(query)
            || notebook.textContent?.localizedCaseInsensitiveContains(query) == true
            || notebook.pages.contains { page in
                page.outlineTitle?.localizedCaseInsensitiveContains(query) == true
                    || page.textBoxes.contains { $0.text.localizedCaseInsensitiveContains(query) }
                    || page.stickyNotes.contains { $0.text.localizedCaseInsensitiveContains(query) }
                    || page.learningTapes.contains { $0.text.localizedCaseInsensitiveContains(query) }
                    || page.comments.contains { $0.text.localizedCaseInsensitiveContains(query) }
                    || page.recognizedText?.localizedCaseInsensitiveContains(query) == true
            }
    }
}

private enum HomeSheet: Identifiable {
    case folder(NotebookFolder?, UUID?, UUID)
    case notebook(Notebook?, UUID?, UUID, String)

    var id: String {
        switch self {
        case .folder(_, _, let id), .notebook(_, _, let id, _): id.uuidString
        }
    }
}

private struct NotebookDestinationView: View {
    @EnvironmentObject private var store: NotebookStore
    let notebookID: UUID

    @ViewBuilder
    var body: some View {
        if let notebook = store.notebooks.first(where: { $0.id == notebookID }) {
            switch notebook.documentKind {
            case "text":
                NativeTextDocumentView(notebookID: notebookID)
            case "flashcards":
                NativeFlashcardReaderView(notebookID: notebookID)
            case "whiteboard":
                NativeWhiteboardView(notebookID: notebookID)
            default:
                NotebookReaderView(notebookID: notebookID)
            }
        } else {
            ContentUnavailableView("Dokument nicht gefunden", systemImage: "exclamationmark.triangle")
        }
    }
}

private struct NativeTextDocumentView: View {
    @EnvironmentObject private var store: NotebookStore
    @Environment(\.dismiss) private var dismiss

    let notebookID: UUID
    @State private var content = ""
    @State private var saveTask: Task<Void, Never>?

    private var notebook: Notebook? {
        store.notebooks.first { $0.id == notebookID }
    }

    var body: some View {
        VStack(spacing: 0) {
            TextEditor(text: $content)
                .font(.system(size: 19, design: .serif))
                .padding(.horizontal, 22)
                .padding(.vertical, 16)
                .scrollContentBackground(.hidden)
                .background(Color(uiColor: .systemBackground))
                .accessibilityLabel("Textdokument")
            HStack {
                Text("\(content.split(whereSeparator: \.isWhitespace).count) Wörter")
                Spacer()
                Text("Lokal gespeichert")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 20)
            .padding(.vertical, 9)
            .background(Color(uiColor: .secondarySystemBackground))
        }
        .navigationTitle(notebook?.title ?? "Textdokument")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    dismiss()
                } label: {
                    Label("Startseite", systemImage: "house")
                }
            }
        }
        .onAppear { content = notebook?.textContent ?? "" }
        .onChange(of: content) { _, newText in
            saveTask?.cancel()
            saveTask = Task {
                do {
                    try await Task.sleep(for: .milliseconds(350))
                    guard !Task.isCancelled else { return }
                    store.updateTextContent(newText, in: notebookID)
                } catch is CancellationError {
                    return
                } catch {
                    store.errorMessage = "Text konnte nicht gespeichert werden: \(error.localizedDescription)"
                }
            }
        }
        .onDisappear {
            saveTask?.cancel()
            store.updateTextContent(content, in: notebookID)
        }
        .storeErrorAlert()
    }
}

private struct NativeWhiteboardView: View {
    @EnvironmentObject private var store: NotebookStore
    @Environment(\.dismiss) private var dismiss

    let notebookID: UUID
    @State private var selectedPageID: UUID?
    @State private var drawingData = PKDrawing().dataRepresentation()
    @State private var selectedTool: DrawingTool = .pen
    @State private var inkStyle = "ballpoint"
    @State private var colorHex = "#253044"
    @State private var lineWidth: CGFloat = 2.5
    @State private var zoom: CGFloat = 1
    @State private var saveTask: Task<Void, Never>?

    private let boardSize = CGSize(width: 1800, height: 1200)

    private var notebook: Notebook? {
        store.notebooks.first { $0.id == notebookID }
    }

    private var selectedPage: NotePage? {
        notebook?.pages.first(where: { $0.id == selectedPageID }) ?? notebook?.pages.first
    }

    var body: some View {
        VStack(spacing: 0) {
            boardTabs
            GeometryReader { _ in
                ScrollView([.horizontal, .vertical]) {
                    ZStack {
                        WhiteboardGridView()
                            .frame(width: boardSize.width, height: boardSize.height)
                        if let selectedPage {
                            PageShapesView(shapes: selectedPage.shapes)
                                .frame(width: boardSize.width, height: boardSize.height)
                        }
                        DrawingCanvas(
                            drawingData: $drawingData,
                            selectedTool: selectedTool,
                            inkStyle: inkStyle,
                            colorHex: colorHex,
                            width: lineWidth,
                            eraserStyle: "stroke",
                            onError: { store.errorMessage = $0 }
                        )
                        .frame(width: boardSize.width, height: boardSize.height)
                    }
                    .scaleEffect(zoom, anchor: .topLeading)
                    .frame(width: boardSize.width * zoom, height: boardSize.height * zoom, alignment: .topLeading)
                    .padding(24)
                }
                .background(Color(uiColor: .tertiarySystemBackground))
            }

            HStack(spacing: 14) {
                Picker("Werkzeug", selection: $selectedTool) {
                    Text("Stift").tag(DrawingTool.pen)
                    Text("Radierer").tag(DrawingTool.eraser)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 180)

                Picker("Stiftart", selection: $inkStyle) {
                    Text("Kugelschreiber").tag("ballpoint")
                    Text("Füller").tag("fountain")
                    Text("Pinsel").tag("brush")
                }
                .labelsHidden()
                .frame(maxWidth: 150)
                .disabled(selectedTool == .eraser)

                Slider(value: $lineWidth, in: 0.5...12, step: 0.5)
                    .frame(maxWidth: 130)
                ColorPicker(
                    "Farbe",
                    selection: Binding(
                        get: { Color(hex: colorHex) },
                        set: { colorHex = UIColor($0).hexString }
                    ),
                    supportsOpacity: false
                )
                .labelsHidden()
                .frame(width: 34)

                Slider(value: $zoom, in: 0.5...2.0, step: 0.05)
                    .frame(maxWidth: 130)
                Text("\(Int(zoom * 100))%")
                    .font(.caption.monospacedDigit())
                    .frame(width: 42)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color(uiColor: .secondarySystemBackground))
        }
        .navigationTitle(notebook?.title ?? "Whiteboard")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    dismiss()
                } label: {
                    Label("Startseite", systemImage: "house")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    guard let notebook else { return }
                    let oldIDs = Set(notebook.pages.map(\.id))
                    store.addPage(to: notebook.id, templateID: "blank")
                    let updated = store.notebooks.first(where: { $0.id == notebookID })
                    if let newPage = updated?.pages.first(where: { !oldIDs.contains($0.id) }) {
                        selectedPageID = newPage.id
                        drawingData = newPage.drawingData
                    }
                } label: {
                    Label("Board hinzufügen", systemImage: "plus")
                }
            }
        }
        .onAppear {
            if selectedPageID == nil { selectedPageID = notebook?.pages.first?.id }
            drawingData = selectedPage?.drawingData ?? PKDrawing().dataRepresentation()
        }
        .onChange(of: selectedPageID) { _, _ in
            drawingData = selectedPage?.drawingData ?? PKDrawing().dataRepresentation()
        }
        .onChange(of: drawingData) { _, newData in
            saveTask?.cancel()
            saveTask = Task {
                do {
                    try await Task.sleep(for: .milliseconds(350))
                    guard !Task.isCancelled, let selectedPageID else { return }
                    store.updatePage(selectedPageID, in: notebookID, drawingData: newData)
                } catch is CancellationError {
                    return
                } catch {
                    store.errorMessage = "Whiteboardänderungen konnten nicht gespeichert werden: \(error.localizedDescription)"
                }
            }
        }
        .onDisappear {
            saveTask?.cancel()
            if let selectedPageID {
                store.updatePage(selectedPageID, in: notebookID, drawingData: drawingData)
            }
        }
        .storeErrorAlert()
    }

    private var boardTabs: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array((notebook?.pages ?? []).enumerated()), id: \.element.id) { index, page in
                    Button("Board \(index + 1)") {
                        selectedPageID = page.id
                    }
                    .font(.caption.weight(page.id == selectedPageID ? .semibold : .regular))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        page.id == selectedPageID ? Color.accentColor.opacity(0.15) : Color(uiColor: .secondarySystemBackground),
                        in: Capsule()
                    )
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
    }
}

private struct WhiteboardGridView: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: "#FFFEFC")))
            let step: CGFloat = 24
            for x in stride(from: step, to: size.width, by: step) {
                for y in stride(from: step, to: size.height, by: step) {
                    context.fill(
                        Path(ellipseIn: CGRect(x: x - 1, y: y - 1, width: 2, height: 2)),
                        with: .color(Color(hex: "#B8C6D8").opacity(0.55))
                    )
                }
            }
        }
    }
}

private struct FlashcardEditRequest: Identifiable {
    let id: UUID
    let card: StudyCard?
}

private struct NativeFlashcardReaderView: View {
    @EnvironmentObject private var store: NotebookStore
    @Environment(\.dismiss) private var dismiss
    let notebookID: UUID

    @State private var cardIndex = 0
    @State private var isShowingAnswer = false
    @State private var editor: FlashcardEditRequest?
    @State private var showingImporter = false
    @State private var showingDeleteConfirmation = false

    private var notebook: Notebook? {
        store.notebooks.first { $0.id == notebookID }
    }

    private var cards: [StudyCard] {
        notebook?.studyCards ?? []
    }

    private var currentCard: StudyCard? {
        cards.indices.contains(cardIndex) ? cards[cardIndex] : nil
    }

    private var dueCount: Int {
        cards.filter { $0.dueAt.map { $0 <= Date() } ?? true }.count
    }

    var body: some View {
        VStack(spacing: 20) {
            HStack {
                Label("\(dueCount) fällig", systemImage: "calendar")
                Spacer()
                Text("\(cards.count) Karten")
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            if let currentCard {
                Button {
                    isShowingAnswer.toggle()
                } label: {
                    VStack(spacing: 20) {
                        Text(isShowingAnswer ? currentCard.back : currentCard.front)
                            .font(.title2.weight(.medium))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        Label(
                            isShowingAnswer ? "Antwort · Antippen für Frage" : "Frage · Antippen für Antwort",
                            systemImage: isShowingAnswer ? "arrow.uturn.backward" : "hand.tap"
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    .padding(28)
                    .frame(maxWidth: 720, minHeight: 350)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24))
                    .overlay {
                        RoundedRectangle(cornerRadius: 24)
                            .stroke(Color.accentColor.opacity(0.18), lineWidth: 1)
                    }
                }
                .buttonStyle(.plain)

                HStack {
                    Button("Nochmal") { gradeCurrentCard(.again) }
                        .buttonStyle(.bordered)
                        .disabled(!isShowingAnswer)
                    Button("Gewusst") { gradeCurrentCard(.good) }
                        .buttonStyle(.borderedProminent)
                        .disabled(!isShowingAnswer)
                    Button("Leicht") { gradeCurrentCard(.easy) }
                        .buttonStyle(.bordered)
                        .disabled(!isShowingAnswer)
                }
            } else {
                ContentUnavailableView(
                    "Noch keine Karteikarten",
                    systemImage: "rectangle.stack",
                    description: Text("Füge Karten hinzu oder importiere eine CSV-/TSV-Datei mit Frage und Antwort.")
                )
                .frame(maxWidth: 720, maxHeight: .infinity)
            }

            HStack {
                Button {
                    editor = FlashcardEditRequest(id: UUID(), card: currentCard)
                } label: {
                    Label(currentCard == nil ? "Karte hinzufügen" : "Bearbeiten", systemImage: currentCard == nil ? "plus" : "pencil")
                }
                Button {
                    showingImporter = true
                } label: {
                    Label("CSV/TSV importieren", systemImage: "square.and.arrow.down")
                }
                if currentCard != nil {
                    Button(role: .destructive) {
                        showingDeleteConfirmation = true
                    } label: {
                        Label("Löschen", systemImage: "trash")
                    }
                }
            }
            .buttonStyle(.bordered)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle(notebook?.title ?? "Karteikarten")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    dismiss()
                } label: {
                    Label("Startseite", systemImage: "house")
                }
            }
            ToolbarItem(placement: .principal) {
                Text("\(min(cardIndex + 1, max(cards.count, 1))) / \(max(cards.count, 1))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .sheet(item: $editor) { request in
            StudyCardEditorSheet(card: request.card) { front, back in
                if let card = request.card {
                    store.updateStudyCard(card.id, front: front, back: back, in: notebookID)
                } else {
                    store.addStudyCard(front: front, back: back, to: notebookID)
                    cardIndex = max(0, cards.count)
                }
                isShowingAnswer = false
            }
        }
        .fileImporter(
            isPresented: $showingImporter,
            allowedContentTypes: [.commaSeparatedText, .tabSeparatedText, .plainText],
            allowsMultipleSelection: false,
            onCompletion: importCards
        )
        .confirmationDialog("Karte löschen?", isPresented: $showingDeleteConfirmation, titleVisibility: .visible) {
            Button("Karte löschen", role: .destructive) {
                if let currentCard {
                    store.deleteStudyCard(currentCard.id, from: notebookID)
                    cardIndex = min(cardIndex, max(cards.count - 1, 0))
                    isShowingAnswer = false
                }
            }
            Button("Abbrechen", role: .cancel) {}
        }
        .storeErrorAlert()
    }

    private func gradeCurrentCard(_ grade: StudyCardGrade) {
        guard let currentCard else { return }
        store.gradeStudyCard(currentCard.id, grade: grade, in: notebookID)
        cardIndex = cards.isEmpty ? 0 : (cardIndex + 1) % cards.count
        isShowingAnswer = false
    }

    private func importCards(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let hasSecurityScope = url.startAccessingSecurityScopedResource()
            defer {
                if hasSecurityScope { url.stopAccessingSecurityScopedResource() }
            }
            do {
                let rawText = try String(contentsOf: url, encoding: .utf8)
                let delimiter: Character = url.pathExtension.lowercased() == "tsv" ? "\t" : ","
                let rows = try parseDelimitedCards(rawText, delimiter: delimiter)
                store.importStudyCards(rows, into: notebookID)
                cardIndex = max(cards.count - 1, 0)
                isShowingAnswer = false
            } catch {
                store.errorMessage = "Karteikarten konnten nicht importiert werden: \(error.localizedDescription)"
            }
        case .failure(let error):
            if (error as? CocoaError)?.code != .userCancelled {
                store.errorMessage = "Importdatei konnte nicht geöffnet werden: \(error.localizedDescription)"
            }
        }
    }

    private func parseDelimitedCards(_ rawText: String, delimiter: Character) throws -> [(front: String, back: String)] {
        var parsed: [(front: String, back: String)] = []
        for (lineIndex, line) in rawText.split(whereSeparator: \.isNewline).enumerated() {
            let fields = try parseDelimitedRow(String(line).trimmingCharacters(in: .newlines), delimiter: delimiter)
            if lineIndex == 0,
               fields.count >= 2,
               ["frage", "question", "front", "vorderseite"].contains(fields[0].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()) {
                continue
            }
            guard fields.count == 2 else {
                throw NSError(domain: "NotizraumStudyCards", code: lineIndex + 1, userInfo: [
                    NSLocalizedDescriptionKey: "Zeile \(lineIndex + 1) muss genau zwei Spalten enthalten."
                ])
            }
            parsed.append((fields[0], fields[1]))
        }
        guard !parsed.isEmpty else {
            throw NSError(domain: "NotizraumStudyCards", code: 0, userInfo: [
                NSLocalizedDescriptionKey: "Die Datei enthält keine Karten."
            ])
        }
        return parsed
    }

    private func parseDelimitedRow(_ line: String, delimiter: Character) throws -> [String] {
        var fields: [String] = []
        var field = ""
        var quoted = false
        let characters = Array(line)
        var index = 0
        while index < characters.count {
            let character = characters[index]
            if character == "\"" {
                if quoted && index + 1 < characters.count && characters[index + 1] == "\"" {
                    field.append("\"")
                    index += 1
                } else {
                    quoted.toggle()
                }
            } else if character == delimiter && !quoted {
                fields.append(field)
                field = ""
            } else {
                field.append(character)
            }
            index += 1
        }
        guard !quoted else {
            throw NSError(domain: "NotizraumStudyCards", code: 0, userInfo: [
                NSLocalizedDescriptionKey: "Eine CSV-Zeile enthält ein nicht geschlossenes Anführungszeichen."
            ])
        }
        fields.append(field)
        return fields
    }
}

private struct StudyCardEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    let card: StudyCard?
    let onSave: (String, String) -> Void

    @State private var front: String
    @State private var back: String

    init(card: StudyCard?, onSave: @escaping (String, String) -> Void) {
        self.card = card
        self.onSave = onSave
        _front = State(initialValue: card?.front ?? "")
        _back = State(initialValue: card?.back ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Vorderseite") {
                    TextField("Frage oder Begriff", text: $front, axis: .vertical)
                        .lineLimit(2...6)
                }
                Section("Rückseite") {
                    TextField("Antwort oder Erklärung", text: $back, axis: .vertical)
                        .lineLimit(3...8)
                }
            }
            .navigationTitle(card == nil ? "Neue Karte" : "Karte bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") {
                        onSave(front, back)
                        dismiss()
                    }
                    .disabled(front.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        || back.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

private struct FolderRow: View {
    let folder: NotebookFolder

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: folder.symbol)
                .font(.title3)
                .foregroundStyle(Color(hex: folder.colorHex))
                .frame(width: 34)
            Text(folder.name)
                .font(.body.weight(.medium))
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }
}

private struct NotebookRow: View {
    let notebook: Notebook

    var body: some View {
        HStack(spacing: 12) {
            NotebookCover(notebook: notebook)
                .frame(width: 48, height: 62)
            VStack(alignment: .leading, spacing: 5) {
                Text(notebook.title)
                    .font(.body.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.vertical, 4)
    }

    private var detail: String {
        switch notebook.documentKind {
        case "text":
            let count = notebook.textContent?.split(whereSeparator: \.isWhitespace).count ?? 0
            return "Textdokument · \(count) Wörter"
        case "whiteboard":
            return "\(notebook.pages.count) Boards"
        case "flashcards":
            return "\(notebook.studyCards?.count ?? 0) Karten"
        default:
            return "\(notebook.pages.count) Seiten · \(notebook.pages.first?.paperFormatID ?? "A4")"
        }
    }
}

private struct NotebookCover: View {
    let notebook: Notebook

    var body: some View {
        RoundedRectangle(cornerRadius: 7)
            .fill(coverGradient)
            .overlay {
                Image(systemName: coverSymbol)
                    .font(.title3)
                    .foregroundStyle(.white.opacity(0.9))
            }
            .clipShape(RoundedRectangle(cornerRadius: 7))
            .shadow(color: .black.opacity(0.12), radius: 3, y: 2)
    }

    private var coverGradient: LinearGradient {
        let color = Color(hex: notebook.colorHex ?? "#8797D5")
        let colors: [Color]
        switch notebook.coverID {
        case "night", "stars":
            colors = [Color(red: 0.1, green: 0.14, blue: 0.25), color]
        case "waves", "ocean":
            colors = [Color(red: 0.15, green: 0.57, blue: 0.68), color]
        case "mountains", "forest":
            colors = [Color(red: 0.24, green: 0.43, blue: 0.36), color]
        case "sunset":
            colors = [Color(red: 0.96, green: 0.49, blue: 0.39), Color(red: 0.61, green: 0.34, blue: 0.62)]
        case "marble", "paper", "linen":
            colors = [Color.white.opacity(0.94), color]
        case "terrazzo", "geometry", "grid":
            colors = [color.opacity(0.55), color]
        default:
            colors = [color.opacity(0.65), color]
        }
        return LinearGradient(
            colors: colors,
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var coverSymbol: String {
        switch notebook.coverID {
        case "botanical": "leaf"
        case "linen": "text.justify"
        case "minimal": "book.closed"
        case "night": "moon.stars"
        case "waves", "ocean": "water.waves"
        case "mountains": "mountain.2"
        case "grid", "geometry": "square.grid.3x3"
        case "terrazzo", "marble": "circle.hexagongrid"
        case "sunset": "sun.horizon"
        case "forest": "tree"
        case "stars": "sparkles"
        case "paper": "doc.text"
        default: "sparkles"
        }
    }
}

private struct FolderEditorSheet: View {
    @EnvironmentObject private var store: NotebookStore
    @Environment(\.dismiss) private var dismiss

    let folder: NotebookFolder?
    let parentFolderID: UUID?
    @State private var name: String
    @State private var colorHex: String
    @State private var symbol: String

    init(folder: NotebookFolder?, parentFolderID: UUID?) {
        self.folder = folder
        self.parentFolderID = parentFolderID
        _name = State(initialValue: folder?.name ?? "")
        _colorHex = State(initialValue: folder?.colorHex ?? "#8296D5")
        _symbol = State(initialValue: folder?.symbol ?? "folder")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Ordner") {
                    TextField("Name", text: $name)
                        .textInputAutocapitalization(.words)
                    ColorPicker("Ordnerfarbe", selection: colorSelection, supportsOpacity: false)
                    Picker("Symbol", selection: $symbol) {
                        ForEach(NotebookStore.folderSymbols, id: \.self) { symbol in
                            Label(symbol, systemImage: symbol).tag(symbol)
                        }
                    }
                }
                Section {
                    HStack {
                        Image(systemName: symbol)
                            .foregroundStyle(Color(hex: colorHex))
                        Text(name.isEmpty ? "Neuer Ordner" : name)
                    }
                } header: {
                    Text("Vorschau")
                }
            }
            .navigationTitle(folder == nil ? "Neuer Ordner" : "Ordner anpassen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") {
                        if let folder {
                            store.updateFolder(folder.id, name: name, colorHex: colorHex, symbol: symbol)
                        } else {
                            store.addFolder(name: name, colorHex: colorHex, symbol: symbol, parentFolderID: parentFolderID)
                        }
                        dismiss()
                    }
                }
            }
        }
    }

    private var colorSelection: Binding<Color> {
        Binding(
            get: { Color(hex: colorHex) },
            set: { colorHex = UIColor($0).hexString }
        )
    }
}

private struct NotebookEditorSheet: View {
    @EnvironmentObject private var store: NotebookStore
    @Environment(\.dismiss) private var dismiss

    let notebook: Notebook?
    @State private var title: String
    @State private var colorHex: String
    @State private var coverID: String
    @State private var folderSelection: String
    @State private var templateID: String
    @State private var documentKind: String

    init(notebook: Notebook?, folderID: UUID?, kind: String = "notebook") {
        self.notebook = notebook
        _title = State(initialValue: notebook?.title ?? "")
        _colorHex = State(initialValue: notebook?.colorHex ?? "#8797D5")
        _coverID = State(initialValue: notebook?.coverID ?? "gradient")
        _folderSelection = State(initialValue: (notebook?.folderID ?? folderID)?.uuidString ?? "root")
        _templateID = State(initialValue: notebook?.pages.first?.templateID ?? "ruled")
        _documentKind = State(initialValue: notebook?.documentKind ?? kind)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Notizbuch") {
                    TextField("Name", text: $title)
                        .textInputAutocapitalization(.words)
                    ColorPicker("Coverfarbe", selection: colorSelection, supportsOpacity: false)
                    if notebook == nil {
                        Picker("Dokumenttyp", selection: $documentKind) {
                            Text("Notizbuch").tag("notebook")
                            Text("Textdokument").tag("text")
                            Text("Whiteboard").tag("whiteboard")
                            Text("Karteikarten").tag("flashcards")
                        }
                    }
                }
                Section("Cover-Vorlage") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 12)], spacing: 12) {
                        ForEach(NotebookStore.coverIDs, id: \.self) { cover in
                            Button {
                                coverID = cover
                            } label: {
                                VStack(spacing: 5) {
                                    NotebookCover(notebook: Notebook(title: title, colorHex: colorHex, coverID: cover))
                                        .frame(width: 42, height: 56)
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 7)
                                                .stroke(coverID == cover ? Color.accentColor : .clear, lineWidth: 2)
                                        }
                                    Text(coverTitle(cover))
                                        .font(.caption2)
                                        .lineLimit(1)
                                        .foregroundStyle(.primary)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(6)
                                .background(
                                    coverID == cover ? Color.accentColor.opacity(0.1) : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 10)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                Section("Ablage") {
                    Picker("Ordner", selection: $folderSelection) {
                        Text("Meine Notizen").tag("root")
                        ForEach(store.folders) { folder in
                            Text(folderPath(for: folder).map(\.name).joined(separator: " / "))
                                .tag(folder.id.uuidString)
                        }
                    }
                    if notebook == nil {
                        Text("Erstes Blatt")
                            .font(.headline)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 78), spacing: 10)], spacing: 10) {
                            ForEach(PaperTemplate.all) { template in
                                Button {
                                    templateID = template.id
                                } label: {
                                    VStack(spacing: 5) {
                                        PaperBackgroundView(page: NotePage(templateID: template.id))
                                            .aspectRatio(0.72, contentMode: .fit)
                                            .clipShape(RoundedRectangle(cornerRadius: 6))
                                            .overlay {
                                                RoundedRectangle(cornerRadius: 6)
                                                    .stroke(
                                                        templateID == template.id ? Color.accentColor : Color.primary.opacity(0.1),
                                                        lineWidth: templateID == template.id ? 2 : 1
                                                    )
                                            }
                                        Text(template.title)
                                            .font(.caption2)
                                            .lineLimit(1)
                                            .foregroundStyle(.primary)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .navigationTitle(notebook == nil ? "Neues Notizbuch" : "Notizbuch anpassen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") {
                        let selectedFolder = folderSelection == "root" ? nil : UUID(uuidString: folderSelection)
                        if let notebook {
                            store.updateNotebook(
                                notebook.id,
                                title: title,
                                colorHex: colorHex,
                                coverID: coverID,
                                folderID: selectedFolder
                            )
                        } else {
                            store.addNotebook(
                                title: title,
                                templateID: templateID,
                                folderID: selectedFolder,
                                colorHex: colorHex,
                                coverID: coverID,
                                kind: documentKind
                            )
                        }
                        dismiss()
                    }
                }
            }
        }
    }

    private func folderPath(for folder: NotebookFolder) -> [NotebookFolder] {
        var path = [folder]
        var parentID = folder.parentFolderID
        while let id = parentID,
              let parent = store.folders.first(where: { $0.id == id }),
              path.count <= store.folders.count {
            path.append(parent)
            parentID = parent.parentFolderID
        }
        return path.reversed()
    }

    private var colorSelection: Binding<Color> {
        Binding(
            get: { Color(hex: colorHex) },
            set: { colorHex = UIColor($0).hexString }
        )
    }

    private func coverTitle(_ id: String) -> String {
        switch id {
        case "gradient": "Verlauf"
        case "linen": "Leinen"
        case "botanical": "Botanik"
        case "minimal": "Minimal"
        case "night": "Nacht"
        case "waves": "Wellen"
        case "mountains": "Berge"
        case "grid": "Raster"
        case "terrazzo": "Terrazzo"
        case "marble": "Marmor"
        case "sunset": "Abendrot"
        case "ocean": "Ozean"
        case "forest": "Wald"
        case "geometry": "Geometrie"
        case "stars": "Sterne"
        default: "Papier"
        }
    }
}

private struct NotebookReaderView: View {
    @EnvironmentObject private var store: NotebookStore
    @Environment(\.dismiss) private var dismiss
    @State private var selectedNotebookID: UUID
    @State private var selectedPageID: UUID?
    @State private var activeSheet: ReaderSheet?
    @AppStorage("verticalPageNavigation") private var verticalPageNavigation = false

    init(notebookID: UUID) {
        _selectedNotebookID = State(initialValue: notebookID)
    }

    private var notebook: Notebook? {
        store.notebooks.first { $0.id == selectedNotebookID }
    }

    var body: some View {
        Group {
            if let notebook {
                VStack(spacing: 0) {
                    notebookTabs
                    if notebook.pages.isEmpty {
                        ContentUnavailableView(
                            "Noch keine Seiten",
                            systemImage: "doc.plaintext",
                            description: Text("Füge mit + ein neues Blatt hinzu.")
                        )
                    } else {
                        Group {
                            if verticalPageNavigation {
                                ScrollView(.vertical) {
                                    LazyVStack(spacing: 0) {
                                        ForEach(notebook.pages) { page in
                                            PageEditorView(notebookID: notebook.id, page: page)
                                                .containerRelativeFrame([.horizontal, .vertical])
                                                .id(page.id)
                                        }
                                    }
                                    .scrollTargetLayout()
                                }
                                .scrollTargetBehavior(.paging)
                                .scrollPosition(id: $selectedPageID)
                            } else {
                                TabView(selection: $selectedPageID) {
                                    ForEach(notebook.pages) { page in
                                        PageEditorView(notebookID: notebook.id, page: page)
                                            .tag(Optional(page.id))
                                    }
                                }
                                .tabViewStyle(.page(indexDisplayMode: .never))
                            }
                        }
                        .overlay(alignment: .bottomTrailing) {
                            Text(pageCounter(in: notebook))
                                .font(.caption)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(.regularMaterial, in: Capsule())
                                .padding()
                                .allowsHitTesting(false)
                        }
                    }
                }
                .navigationTitle(notebook.title)
                .navigationBarTitleDisplayMode(.inline)
                .navigationBarBackButtonHidden()
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            dismiss()
                        } label: {
                            Label("Startseite", systemImage: "house")
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            activeSheet = .pages
                        } label: {
                            Label("Seitenübersicht", systemImage: "square.grid.2x2")
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            activeSheet = .addPage
                        } label: {
                            Label("Seite hinzufügen", systemImage: "plus")
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Toggle("Vertikal blättern", isOn: $verticalPageNavigation)
                            if let selectedPageID {
                                Button("Seite duplizieren", systemImage: "plus.square.on.square") {
                                    self.selectedPageID = store.duplicatePage(selectedPageID, in: notebook.id)
                                }
                                Button("Blatt anpassen", systemImage: "doc.badge.gearshape") {
                                    activeSheet = .paperSettings(selectedPageID)
                                }
                            }
                            Button("Gliederung", systemImage: "list.bullet.indent") {
                                activeSheet = .outline
                            }
                            Button("Lesezeichen", systemImage: "bookmark") {
                                activeSheet = .bookmarks
                            }
                            if let selectedPageID {
                                let isBookmarked = notebook.pages.first(where: { $0.id == selectedPageID })?.isBookmarked == true
                                Button(
                                    isBookmarked ? "Lesezeichen entfernen" : "Seite merken",
                                    systemImage: isBookmarked ? "bookmark.slash" : "bookmark.fill"
                                ) {
                                    store.togglePageBookmark(selectedPageID, in: notebook.id)
                                }
                                Button("Kommentare", systemImage: "text.bubble") {
                                    activeSheet = .comments(selectedPageID)
                                }
                                Button("Audioaufnahmen", systemImage: "waveform") {
                                    activeSheet = .audio(selectedPageID)
                                }
                            }
                            Button("Lern-Timer", systemImage: "timer") {
                                activeSheet = .timer
                            }
                            Button("Dokument scannen", systemImage: "doc.viewfinder") {
                                activeSheet = .scanner
                            }
                            .disabled(!VNDocumentCameraViewController.isSupported)
                            Button(
                                recognizingHandwriting ? "Handschrift wird erkannt …" : "Handschrift erkennen und durchsuchen",
                                systemImage: "text.viewfinder"
                            ) {
                                Task {
                                    recognizingHandwriting = true
                                    await store.recognizeHandwriting(in: notebook.id)
                                    recognizingHandwriting = false
                                }
                            }
                            .disabled(recognizingHandwriting)
                            Button("Aktuelle Seite als PDF", systemImage: "doc") {
                                if let pageID = selectedPageID,
                                   let url = store.exportPDF(for: notebook.id, pageID: pageID) {
                                    activeSheet = .export(ExportedFile(url: url))
                                }
                            }
                            Button("Gesamtes Heft als PDF", systemImage: "square.and.arrow.up") {
                                if let url = store.exportPDF(for: notebook.id) {
                                    activeSheet = .export(ExportedFile(url: url))
                                }
                            }
                        } label: {
                            Label("Aktionen", systemImage: "ellipsis.circle")
                        }
                    }
                }
                .sheet(item: $activeSheet) { sheet in
                    switch sheet {
                    case .export(let file):
                        ShareSheet(url: file.url)
                    case .outline:
                        NotebookOutlineSheet(notebookID: notebook.id, pages: notebook.pages) { pageID in
                            selectedPageID = pageID
                            activeSheet = nil
                        }
                        .environmentObject(store)
                    case .bookmarks:
                        PageBookmarksSheet(pages: notebook.pages) { pageID in
                            selectedPageID = pageID
                            activeSheet = nil
                        }
                        .environmentObject(store)
                    case .pages:
                        PageOverviewSheet(
                            notebookID: notebook.id,
                            pages: notebook.pages,
                            selectedPageID: selectedPageID
                        ) { pageID in
                            selectedPageID = pageID
                            activeSheet = nil
                        }
                        .environmentObject(store)
                    case .addPage:
                        PageInsertSheet { templateID, insertAtEnd in
                            let oldPageIDs = Set(notebook.pages.map(\.id))
                            let currentIndex = notebook.pages.firstIndex(where: { $0.id == selectedPageID }) ?? (notebook.pages.count - 1)
                            let insertionIndex = insertAtEnd ? notebook.pages.count : currentIndex + 1
                            store.addPage(to: notebook.id, templateID: templateID, at: insertionIndex)
                            let updatedNotebook = store.notebooks.first(where: { $0.id == notebook.id })
                            if let newPage = updatedNotebook?.pages.first(where: { !oldPageIDs.contains($0.id) }) {
                                selectedPageID = newPage.id
                            }
                            activeSheet = nil
                        }
                        .environmentObject(store)
                    case .paperSettings(let pageID):
                        if let page = notebook.pages.first(where: { $0.id == pageID }) {
                            PaperSettingsSheet(notebookID: notebook.id, page: page)
                                .environmentObject(store)
                        }
                    case .comments(let pageID):
                        if let page = notebook.pages.first(where: { $0.id == pageID }) {
                            PageCommentsSheet(notebookID: notebook.id, page: page)
                                .environmentObject(store)
                        }
                    case .timer:
                        StudyTimerSheet()
                    case .audio(let pageID):
                        if let page = notebook.pages.first(where: { $0.id == pageID }) {
                            PageAudioSheet(notebookID: notebook.id, page: page)
                                .environmentObject(store)
                        }
                    case .scanner:
                        DocumentScannerSheet { result in
                            guard let result else { return }
                            switch result {
                            case .success(let pages):
                                selectedPageID = store.addScannedPages(pages, to: notebook.id)
                            case .failure(let error):
                                store.errorMessage = "Dokumentscan fehlgeschlagen: \(error.localizedDescription)"
                            }
                        }
                        .environmentObject(store)
                    }
                }
                .onAppear {
                    store.openNotebook(notebook.id)
                    if selectedPageID == nil { selectedPageID = notebook.pages.first?.id }
                }
                .onChange(of: selectedNotebookID) { _, newID in
                    store.openNotebook(newID)
                    selectedPageID = store.notebooks.first(where: { $0.id == newID })?.pages.first?.id
                }
            } else {
                ContentUnavailableView("Notizbuch nicht gefunden", systemImage: "exclamationmark.triangle")
            }
        }
        .storeErrorAlert()
    }

    private var notebookTabs: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(store.openNotebookIDs, id: \.self) { id in
                    if let tab = store.notebooks.first(where: { $0.id == id }) {
                        HStack(spacing: 5) {
                            Button(tab.title) { selectedNotebookID = id }
                                .font(.caption.weight(id == selectedNotebookID ? .semibold : .regular))
                                .lineLimit(1)
                            Button {
                                closeTab(id)
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 9, weight: .semibold))
                            }
                            .accessibilityLabel("Tab \(tab.title) schließen")
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(
                            id == selectedNotebookID ? Color.accentColor.opacity(0.13) : Color(uiColor: .secondarySystemBackground),
                            in: Capsule()
                        )
                    }
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 7)
        }
        .background(Color(uiColor: .systemBackground))
    }

    private func closeTab(_ id: UUID) {
        let remainingIDs = store.openNotebookIDs.filter { $0 != id }
        store.closeNotebook(id)
        guard id == selectedNotebookID else { return }
        if let nextID = remainingIDs.last {
            selectedNotebookID = nextID
        } else {
            dismiss()
        }
    }

    private func pageCounter(in notebook: Notebook) -> String {
        guard let index = notebook.pages.firstIndex(where: { $0.id == selectedPageID }) else {
            return "\(notebook.pages.count) Seiten"
        }
        return "Seite \(index + 1) von \(notebook.pages.count) · \(notebook.pages[index].paperFormatID)"
    }
}

private struct PageOverviewSheet: View {
    @EnvironmentObject private var store: NotebookStore
    @Environment(\.dismiss) private var dismiss

    let notebookID: UUID
    let pages: [NotePage]
    let selectedPageID: UUID?
    let onSelect: (UUID) -> Void

    @State private var pageToDelete: UUID?
    @State private var selectedPageIDs: Set<UUID> = []
    @State private var isSelectingPages = false
    @State private var showingBulkDeleteConfirmation = false
    @State private var exportedFile: ExportedFile?

    private let columns = [GridItem(.adaptive(minimum: 130), spacing: 16)]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 18) {
                    ForEach(Array(pages.enumerated()), id: \.element.id) { index, page in
                        Button {
                            if isSelectingPages {
                                if !selectedPageIDs.insert(page.id).inserted {
                                    selectedPageIDs.remove(page.id)
                                }
                            } else {
                                onSelect(page.id)
                            }
                        } label: {
                            VStack(spacing: 8) {
                                PageThumbnailView(page: page)
                                    .aspectRatio(0.72, contentMode: .fit)
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(
                                                page.id == selectedPageID ? Color.accentColor : Color.primary.opacity(0.08),
                                                lineWidth: page.id == selectedPageID ? 2 : 1
                                            )
                                    }
                                    .overlay(alignment: .topTrailing) {
                                        if isSelectingPages {
                                            Image(systemName: selectedPageIDs.contains(page.id) ? "checkmark.circle.fill" : "circle")
                                                .font(.title3)
                                                .symbolRenderingMode(.palette)
                                                .foregroundStyle(.white, selectedPageIDs.contains(page.id) ? Color.accentColor : Color.gray.opacity(0.65))
                                                .padding(6)
                                        }
                                    }
                                    .shadow(color: .black.opacity(0.08), radius: 5, y: 2)
                                Text(page.outlineTitle ?? "Seite \(index + 1)")
                                    .font(.caption.weight(page.id == selectedPageID ? .semibold : .regular))
                                    .lineLimit(1)
                                    .foregroundStyle(.primary)
                            }
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("Duplizieren", systemImage: "plus.square.on.square") {
                                _ = store.duplicatePage(page.id, in: notebookID)
                            }
                            if index > 0 {
                                Button("Eine Position nach vorn", systemImage: "arrow.up") {
                                    store.movePages(in: notebookID, from: IndexSet(integer: index), to: index - 1)
                                }
                            }
                            if index < pages.count - 1 {
                                Button("Eine Position nach hinten", systemImage: "arrow.down") {
                                    store.movePages(in: notebookID, from: IndexSet(integer: index), to: index + 2)
                                }
                            }
                            Button("In Gliederung aufnehmen", systemImage: "bookmark") {
                                store.updatePageOutlineTitle(page.id, in: notebookID, title: page.outlineTitle ?? "Seite \(index + 1)")
                            }
                            Button(
                                page.isBookmarked ? "Lesezeichen entfernen" : "Lesezeichen setzen",
                                systemImage: page.isBookmarked ? "bookmark.slash" : "bookmark.fill"
                            ) {
                                store.togglePageBookmark(page.id, in: notebookID)
                            }
                            if pages.count > 1 {
                                Button("Löschen", systemImage: "trash", role: .destructive) {
                                    pageToDelete = page.id
                                }
                            }
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Seiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(isSelectingPages ? "Abbrechen" : "Auswählen") {
                        isSelectingPages.toggle()
                        selectedPageIDs.removeAll()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if isSelectingPages {
                        Menu {
                            Button("Duplizieren (\(selectedPageIDs.count))", systemImage: "plus.square.on.square") {
                                let orderedIDs = pages.filter { selectedPageIDs.contains($0.id) }.map(\.id)
                                selectedPageIDs = Set(store.duplicatePages(orderedIDs, in: notebookID))
                            }
                            .disabled(selectedPageIDs.isEmpty)
                            Button("Als PDF exportieren", systemImage: "doc.richtext") {
                                let orderedIDs = pages.filter { selectedPageIDs.contains($0.id) }.map(\.id)
                                if let url = store.exportPDF(for: notebookID, pageIDs: orderedIDs) {
                                    exportedFile = ExportedFile(url: url)
                                }
                            }
                            .disabled(selectedPageIDs.isEmpty)
                            Button("Löschen (\(selectedPageIDs.count))", systemImage: "trash", role: .destructive) {
                                showingBulkDeleteConfirmation = true
                            }
                            .disabled(selectedPageIDs.isEmpty)
                        } label: {
                            Label("Auswahlaktionen", systemImage: "ellipsis.circle")
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fertig") { dismiss() }
                }
            }
            .confirmationDialog(
                "Ausgewählte Seiten löschen?",
                isPresented: $showingBulkDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("Seiten löschen", role: .destructive) {
                    let deletingCurrent = selectedPageID.map(selectedPageIDs.contains) ?? false
                    store.deletePages(selectedPageIDs, in: notebookID)
                    selectedPageIDs.removeAll()
                    if deletingCurrent,
                       let nextPage = store.notebooks.first(where: { $0.id == notebookID })?.pages.first {
                        onSelect(nextPage.id)
                    }
                }
                Button("Abbrechen", role: .cancel) {}
            }
            .sheet(item: $exportedFile) { file in
                ShareSheet(url: file.url)
            }
            .confirmationDialog(
                "Seite löschen?",
                isPresented: Binding(
                    get: { pageToDelete != nil },
                    set: { if !$0 { pageToDelete = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Seite löschen", role: .destructive) {
                    if let pageToDelete {
                        store.deletePage(pageToDelete, in: notebookID)
                        if pageToDelete == selectedPageID,
                           let nextPage = store.notebooks.first(where: { $0.id == notebookID })?.pages.first {
                            onSelect(nextPage.id)
                        }
                    }
                    self.pageToDelete = nil
                }
                Button("Abbrechen", role: .cancel) { pageToDelete = nil }
            }
        }
    }
}

private struct BookmarkedPageRow: Identifiable {
    let index: Int
    let page: NotePage
    var id: UUID { page.id }
}

private struct PageBookmarksSheet: View {
    @Environment(\.dismiss) private var dismiss
    let pages: [NotePage]
    let onSelect: (UUID) -> Void

    private var bookmarkedPages: [BookmarkedPageRow] {
        pages.enumerated().compactMap { index, page in
            page.isBookmarked ? BookmarkedPageRow(index: index, page: page) : nil
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if bookmarkedPages.isEmpty {
                    ContentUnavailableView(
                        "Keine Lesezeichen",
                        systemImage: "bookmark",
                        description: Text("Markiere Seiten über das Aktionsmenü, um sie hier schnell zu öffnen.")
                    )
                } else {
                    ForEach(bookmarkedPages) { item in
                        Button {
                            onSelect(item.page.id)
                        } label: {
                            HStack(spacing: 12) {
                                PageThumbnailView(page: item.page)
                                    .frame(width: 48, height: 66)
                                    .clipShape(RoundedRectangle(cornerRadius: 5))
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.page.outlineTitle ?? "Seite \(item.index + 1)")
                                        .font(.headline)
                                        .foregroundStyle(.primary)
                                    Text("Seite \(item.index + 1) · \(item.page.paperFormatID)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "bookmark.fill")
                                    .foregroundStyle(.tint)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .navigationTitle("Lesezeichen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fertig") { dismiss() }
                }
            }
        }
    }
}

private struct PageInsertSheet: View {
    @EnvironmentObject private var store: NotebookStore
    @Environment(\.dismiss) private var dismiss
    let onInsert: (String, Bool) -> Void
    @State private var insertionPosition = "after"
    private let columns = [GridItem(.adaptive(minimum: 145), spacing: 14)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Picker("Einfügen", selection: $insertionPosition) {
                        Text("Nach aktueller Seite").tag("after")
                        Text("Am Ende").tag("end")
                    }
                    .pickerStyle(.segmented)

                    if !recentTemplates.isEmpty {
                        Text("Zuletzt verwendet")
                            .font(.headline)
                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(recentTemplates) { template in
                                templateButton(template)
                            }
                        }
                    }

                    Text("Alle Vorlagen")
                        .font(.headline)
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(PaperTemplate.all.filter { !store.recentTemplateIDs.contains($0.id) }) { template in
                            templateButton(template)
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Seite hinzufügen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Abbrechen") { dismiss() }
                }
            }
        }
    }

    private var recentTemplates: [PaperTemplate] {
        store.recentTemplateIDs.compactMap { PaperTemplate.find($0) }
    }

    private func templateButton(_ template: PaperTemplate) -> some View {
        Button {
            dismiss()
            onInsert(template.id, insertionPosition == "end")
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                PageThumbnailView(page: NotePage(templateID: template.id))
                    .aspectRatio(0.72, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 7))
                    .overlay {
                        RoundedRectangle(cornerRadius: 7)
                            .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                    }
                Text(template.title)
                    .font(.caption.weight(.medium))
                    .lineLimit(1)
                    .foregroundStyle(.primary)
            }
            .padding(8)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}

private struct PageThumbnailView: View {
    let page: NotePage

    private var drawingImage: UIImage? {
        let visibleLayers = page.inkLayers.filter(\.isVisible)
        let drawing: PKDrawing
        if page.inkLayers.isEmpty {
            guard let legacyDrawing = try? PKDrawing(data: page.drawingData) else { return nil }
            drawing = legacyDrawing
        } else if visibleLayers.isEmpty {
            drawing = PKDrawing()
        } else {
            let strokes = visibleLayers.flatMap { layer in
                (try? PKDrawing(data: layer.drawingData).strokes) ?? []
            }
            drawing = PKDrawing(strokes: strokes)
        }
        return drawing.image(from: CGRect(x: 0, y: 0, width: 420, height: 594), scale: 1)
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .topLeading) {
                PaperBackgroundView(page: page)
                if let drawingImage {
                    Image(uiImage: drawingImage)
                        .resizable()
                        .scaledToFit()
                }
                PageShapesView(shapes: page.shapes)
                ForEach(page.stickyNotes) { note in
                    Text(note.text)
                        .font(.system(size: max(5, geometry.size.width * 0.045)))
                        .lineLimit(3)
                        .foregroundStyle(Color(hex: "#40371F"))
                        .padding(geometry.size.width * 0.025)
                        .frame(width: geometry.size.width * 0.28, height: geometry.size.height * 0.14, alignment: .topLeading)
                        .background(Color(hex: note.colorHex))
                        .position(x: geometry.size.width * note.x, y: geometry.size.height * note.y)
                }
                ForEach(page.learningTapes) { tape in
                    Text(tape.isRevealed ? tape.text : "•••")
                        .font(.system(size: max(5, geometry.size.width * 0.04)))
                        .lineLimit(2)
                        .frame(width: geometry.size.width * tape.width, height: max(8, geometry.size.height * tape.height))
                        .background(Color(hex: tape.isRevealed ? "#FFF8DF" : tape.colorHex))
                        .position(x: geometry.size.width * tape.x, y: geometry.size.height * tape.y)
                }
                ForEach(page.stickers) { sticker in
                    Image(systemName: sticker.symbol)
                        .font(.system(size: max(8, geometry.size.width * 0.12)))
                        .foregroundStyle(Color(hex: sticker.colorHex))
                        .position(x: geometry.size.width * sticker.x, y: geometry.size.height * sticker.y)
                }
                ForEach(Array((page.imageData ?? []).enumerated()), id: \.offset) { index, imageData in
                    if let image = UIImage(data: imageData) {
                        let layout = page.imageLayouts.indices.contains(index)
                            ? page.imageLayouts[index]
                            : PageImageLayout(x: 0.32, y: 0.58 + CGFloat(index % 3) * 0.08)
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(
                                width: geometry.size.width * 0.42 * layout.scale,
                                height: geometry.size.height * 0.3 * layout.scale
                            )
                            .rotationEffect(.degrees(layout.rotationDegrees))
                            .position(x: geometry.size.width * layout.x, y: geometry.size.height * layout.y)
                    }
                }
                if let text = page.textBoxes.first?.text, !text.isEmpty {
                    Text(text)
                        .font(.system(size: max(5, geometry.size.width * 0.055)))
                        .lineLimit(2)
                        .foregroundStyle(Color(hex: page.textBoxes[0].colorHex))
                        .padding(geometry.size.width * 0.08)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .clipped()
        }
    }
}

private struct PageCommentsSheet: View {
    @EnvironmentObject private var store: NotebookStore
    @Environment(\.dismiss) private var dismiss

    let notebookID: UUID
    let page: NotePage

    @State private var draft = ""
    @State private var editingCommentID: UUID?
    @State private var editingDraft = ""
    @State private var showingEditor = false

    var body: some View {
        NavigationStack {
            List {
                Section("Neuer Kommentar") {
                    TextField("Kommentar schreiben", text: $draft, axis: .vertical)
                        .lineLimit(2...5)
                    Button("Kommentar hinzufügen", systemImage: "plus.bubble") {
                        store.addComment(draft, to: page.id, in: notebookID)
                        draft = ""
                    }
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                Section("Kommentare") {
                    if page.comments.isEmpty {
                        Text("Noch keine Kommentare auf dieser Seite.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(page.comments.sorted(by: { $0.createdAt < $1.createdAt })) { comment in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(comment.text)
                                .strikethrough(comment.isResolved)
                                .foregroundStyle(comment.isResolved ? .secondary : .primary)
                            HStack {
                                Text(comment.createdAt, style: .date)
                                Text(comment.isResolved ? "Erledigt" : "Offen")
                            }
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            HStack {
                                Button("Bearbeiten", systemImage: "pencil") {
                                    editingCommentID = comment.id
                                    editingDraft = comment.text
                                    showingEditor = true
                                }
                                Button(comment.isResolved ? "Wieder öffnen" : "Erledigen", systemImage: comment.isResolved ? "arrow.uturn.backward" : "checkmark") {
                                    store.updateComment(
                                        comment.id,
                                        text: comment.text,
                                        resolved: !comment.isResolved,
                                        in: page.id,
                                        notebookID: notebookID
                                    )
                                }
                                Spacer()
                                Button(role: .destructive) {
                                    store.deleteComment(comment.id, from: page.id, in: notebookID)
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .accessibilityLabel("Kommentar löschen")
                            }
                            .buttonStyle(.borderless)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle("Seitenkommentare")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fertig") { dismiss() }
                }
            }
            .alert("Kommentar bearbeiten", isPresented: $showingEditor) {
                TextField("Kommentar", text: $editingDraft)
                Button("Speichern") {
                    if let editingCommentID {
                        store.updateComment(
                            editingCommentID,
                            text: editingDraft,
                            in: page.id,
                            notebookID: notebookID
                        )
                    }
                }
                Button("Abbrechen", role: .cancel) {}
            }
        }
    }
}

private struct StudyTimerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selectedMinutes = 25
    @State private var deadline: Date?

    private let presets = [5, 15, 25, 45, 60]

    var body: some View {
        NavigationStack {
            VStack(spacing: 28) {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let remaining = deadline.map {
                        max(Int(ceil($0.timeIntervalSince(context.date))), 0)
                    } ?? selectedMinutes * 60
                    VStack(spacing: 10) {
                        Text(String(format: "%02d:%02d", remaining / 60, remaining % 60))
                            .font(.system(size: 58, weight: .light, design: .rounded).monospacedDigit())
                        Text(deadline == nil ? "Bereit zum Lernen" : (remaining == 0 ? "Zeit ist um" : "Lernzeit"))
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }
                }

                Picker("Dauer", selection: $selectedMinutes) {
                    ForEach(presets, id: \.self) { minutes in
                        Text("\(minutes) Minuten").tag(minutes)
                    }
                }
                .pickerStyle(.segmented)
                .disabled(deadline != nil)

                HStack(spacing: 12) {
                    Button {
                        deadline = Date().addingTimeInterval(TimeInterval(selectedMinutes * 60))
                    } label: {
                        Label("Start", systemImage: "play.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(deadline != nil)

                    Button {
                        deadline = nil
                    } label: {
                        Label("Zurücksetzen", systemImage: "arrow.counterclockwise")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle("Lern-Timer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fertig") { dismiss() }
                }
            }
        }
    }
}

private struct PageAudioSheet: View {
    @EnvironmentObject private var store: NotebookStore
    @Environment(\.dismiss) private var dismiss
    let notebookID: UUID
    let page: NotePage

    @State private var title = "Audioaufnahme"
    @State private var recorder: AVAudioRecorder?
    @State private var recordingURL: URL?
    @State private var audioPlayer: AVAudioPlayer?
    @State private var playingClipID: UUID?
    @State private var isRecording = false

    private var clips: [PageAudioClip] {
        store.notebooks.first(where: { $0.id == notebookID })?
            .pages.first(where: { $0.id == page.id })?.audioClips ?? []
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Neue Aufnahme") {
                    TextField("Titel", text: $title)
                        .disabled(isRecording)
                    Button {
                        isRecording ? finishRecording() : requestRecordingPermission()
                    } label: {
                        Label(
                            isRecording ? "Aufnahme beenden" : "Aufnahme starten",
                            systemImage: isRecording ? "stop.circle.fill" : "record.circle"
                        )
                        .foregroundStyle(isRecording ? .red : .primary)
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                Section("Aufnahmen auf dieser Seite") {
                    if clips.isEmpty {
                        ContentUnavailableView(
                            "Noch keine Aufnahmen",
                            systemImage: "waveform",
                            description: Text("Nimm Audio auf, um es zusammen mit dieser Seite zu speichern.")
                        )
                    } else {
                        ForEach(clips) { clip in
                            HStack(spacing: 12) {
                                Button {
                                    togglePlayback(of: clip)
                                } label: {
                                    Image(systemName: playingClipID == clip.id ? "stop.fill" : "play.fill")
                                        .frame(width: 32, height: 32)
                                }
                                .buttonStyle(.bordered)
                                .accessibilityLabel(playingClipID == clip.id ? "Wiedergabe stoppen" : "Aufnahme abspielen")

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(clip.title)
                                        .font(.headline)
                                    Text("\(formattedDuration(clip.duration)) · \(clip.createdAt.formatted(date: .abbreviated, time: .shortened))")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                            }
                            .swipeActions {
                                Button("Löschen", systemImage: "trash", role: .destructive) {
                                    stopPlayback()
                                    store.deleteAudioClip(clip.id, from: page.id, in: notebookID)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Audioaufnahmen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fertig") {
                        if isRecording { finishRecording() }
                        dismiss()
                    }
                }
            }
            .onDisappear {
                if isRecording { finishRecording() }
                stopPlayback()
            }
        }
        .storeErrorAlert()
    }

    private func requestRecordingPermission() {
        AVAudioSession.sharedInstance().requestRecordPermission { allowed in
            DispatchQueue.main.async {
                if allowed {
                    startRecording()
                } else {
                    store.errorMessage = "Für Audioaufnahmen ist der Mikrofonzugriff erforderlich."
                }
            }
        }
    }

    private func startRecording() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth])
            try session.setActive(true)
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("\(UUID().uuidString).m4a", isDirectory: false)
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
            ]
            let newRecorder = try AVAudioRecorder(url: url, settings: settings)
            guard newRecorder.prepareToRecord(), newRecorder.record() else {
                throw NSError(domain: "NotizraumAudio", code: 1, userInfo: [
                    NSLocalizedDescriptionKey: "Die Audioaufnahme konnte nicht gestartet werden."
                ])
            }
            recorder = newRecorder
            recordingURL = url
            isRecording = true
        } catch {
            store.errorMessage = "Audioaufnahme konnte nicht gestartet werden: \(error.localizedDescription)"
        }
    }

    private func finishRecording() {
        guard let recorder, let recordingURL else { return }
        let duration = recorder.currentTime
        recorder.stop()
        self.recorder = nil
        self.recordingURL = nil
        isRecording = false

        store.addAudioClip(
            from: recordingURL,
            title: title,
            duration: duration,
            to: page.id,
            in: notebookID
        )
        do {
            try FileManager.default.removeItem(at: recordingURL)
        } catch {
            store.errorMessage = "Temporäre Audioaufnahme konnte nicht entfernt werden: \(error.localizedDescription)"
        }
        do {
            try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
            store.errorMessage = "Audio-Sitzung konnte nicht beendet werden: \(error.localizedDescription)"
        }
    }

    private func togglePlayback(of clip: PageAudioClip) {
        if playingClipID == clip.id {
            stopPlayback()
            return
        }
        guard let url = store.audioURL(for: clip) else {
            store.errorMessage = "Die Audiodatei „\(clip.title)“ wurde nicht gefunden."
            return
        }
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            guard player.prepareToPlay(), player.play() else {
                throw NSError(domain: "NotizraumAudio", code: 2, userInfo: [
                    NSLocalizedDescriptionKey: "Die Audioaufnahme konnte nicht abgespielt werden."
                ])
            }
            audioPlayer = player
            playingClipID = clip.id
        } catch {
            store.errorMessage = "Wiedergabe fehlgeschlagen: \(error.localizedDescription)"
        }
    }

    private func stopPlayback() {
        audioPlayer?.stop()
        audioPlayer = nil
        playingClipID = nil
    }

    private func formattedDuration(_ duration: TimeInterval) -> String {
        let seconds = Int(duration)
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

private struct NotebookOutlineSheet: View {
    @EnvironmentObject private var store: NotebookStore
    @Environment(\.dismiss) private var dismiss
    let notebookID: UUID
    let pages: [NotePage]
    let onSelect: (UUID) -> Void

    @State private var editingPageID: UUID?
    @State private var titleDraft = ""
    @State private var showingTitleEditor = false

    var body: some View {
        NavigationStack {
            List(Array(pages.enumerated()), id: \.element.id) { index, page in
                HStack {
                    Button {
                        onSelect(page.id)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(page.outlineTitle ?? "Seite \(index + 1)")
                                .foregroundStyle(.primary)
                            if page.outlineTitle == nil {
                                Text("Nicht in der Gliederung")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    Button {
                        editingPageID = page.id
                        titleDraft = page.outlineTitle ?? ""
                        showingTitleEditor = true
                    } label: {
                        Image(systemName: page.outlineTitle == nil ? "bookmark" : "bookmark.fill")
                    }
                    .accessibilityLabel(page.outlineTitle == nil ? "Zur Gliederung hinzufügen" : "Gliederungstitel bearbeiten")
                }
            }
            .navigationTitle("Gliederung")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fertig") { dismiss() }
                }
            }
            .alert("Gliederungstitel", isPresented: $showingTitleEditor) {
                TextField("Titel", text: $titleDraft)
                Button("Speichern") {
                    if let editingPageID {
                        store.updatePageOutlineTitle(editingPageID, in: notebookID, title: titleDraft)
                    }
                }
                if pages.first(where: { $0.id == editingPageID })?.outlineTitle != nil {
                    Button("Entfernen", role: .destructive) {
                        if let editingPageID {
                            store.updatePageOutlineTitle(editingPageID, in: notebookID, title: nil)
                        }
                    }
                }
                Button("Abbrechen", role: .cancel) {}
            }
        }
    }
}

private enum PageObjectKind: String, Identifiable {
    case sticky
    case tape

    var id: String { rawValue }
    var title: String { self == .sticky ? "Haftnotiz" : "Lern-Tape" }
    var defaultText: String { self == .sticky ? "Merke dir das!" : "Antwort oder Lerninhalt" }
    var defaultColor: String { self == .sticky ? "#FFF1AD" : "#C9DBF2" }
}

private struct PageObjectComposerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let kind: PageObjectKind
    let onAdd: (String, String) -> Void

    @State private var text: String
    @State private var colorHex: String

    init(kind: PageObjectKind, onAdd: @escaping (String, String) -> Void) {
        self.kind = kind
        self.onAdd = onAdd
        _text = State(initialValue: kind.defaultText)
        _colorHex = State(initialValue: kind.defaultColor)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(kind.title) {
                    TextField("Text", text: $text, axis: .vertical)
                        .lineLimit(3...8)
                    ColorPicker("Farbe", selection: colorSelection, supportsOpacity: false)
                }
                Section("Vorschau") {
                    Text(text.isEmpty ? kind.defaultText : text)
                        .font(.body)
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(hex: colorHex), in: RoundedRectangle(cornerRadius: 8))
                }
            }
            .navigationTitle(kind.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Einfügen") {
                        onAdd(text.trimmingCharacters(in: .whitespacesAndNewlines), colorHex)
                        dismiss()
                    }
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private var colorSelection: Binding<Color> {
        Binding(get: { Color(hex: colorHex) }, set: { colorHex = UIColor($0).hexString })
    }
}

private struct StickerPreset: Identifiable {
    let symbol: String
    let title: String
    let colorHex: String
    var id: String { symbol }
}

private struct StickerPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let onSelect: (String, String) -> Void

    private let stickers = [
        StickerPreset(symbol: "heart.fill", title: "Herz", colorHex: "#E16B84"),
        StickerPreset(symbol: "sun.max.fill", title: "Sonne", colorHex: "#E9A832"),
        StickerPreset(symbol: "cloud.fill", title: "Wolke", colorHex: "#6AADD3"),
        StickerPreset(symbol: "star.fill", title: "Stern", colorHex: "#DBAF38"),
        StickerPreset(symbol: "leaf.fill", title: "Blatt", colorHex: "#4D9A69"),
        StickerPreset(symbol: "sparkles", title: "Glitzer", colorHex: "#8B68C7"),
        StickerPreset(symbol: "cup.and.saucer.fill", title: "Kaffeepause", colorHex: "#9A684A"),
        StickerPreset(symbol: "flower", title: "Blume", colorHex: "#D57A9F"),
        StickerPreset(symbol: "rainbow", title: "Regenbogen", colorHex: "#6D8DD2")
    ]

    private let columns = [GridItem(.adaptive(minimum: 95), spacing: 12)]

    var body: some View {
        NavigationStack {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(stickers) { sticker in
                    Button {
                        onSelect(sticker.symbol, sticker.colorHex)
                        dismiss()
                    } label: {
                        VStack(spacing: 10) {
                            Image(systemName: sticker.symbol)
                                .font(.system(size: 34))
                                .foregroundStyle(Color(hex: sticker.colorHex))
                                .frame(height: 44)
                            Text(sticker.title)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.primary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 96)
                        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding()
            .navigationTitle("Sticker")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fertig") { dismiss() }
                }
            }
        }
    }
}

private struct PageEditorView: View {
    @EnvironmentObject private var store: NotebookStore
    let notebookID: UUID
    let page: NotePage

    @State private var activeGroup: EditorToolGroup = .pen
    @State private var inkStyle = "fountain"
    @State private var penColorHex = "#253044"
    @State private var penWidth: CGFloat = 2.5
    @State private var eraserStyle = "precision"
    @State private var eraserWidth: CGFloat = 18
    @State private var textFont = "Georgia"
    @State private var textSize: CGFloat = 20
    @State private var textColorHex = "#253044"
    @State private var textBold = false
    @State private var textItalic = false
    @State private var textUnderlined = false
    @State private var textStrikethrough = false
    @State private var textAlignment = "leading"
    @State private var draftText = ""
    @State private var showingTextEntry = false
    @State private var shapeKind = "rectangle"
    @State private var selectedLayerID: UUID?
    @State private var drawingData: Data
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var showingPaperSettings = false
    @State private var showingStickerPicker = false
    @State private var objectComposer: PageObjectKind?
    @State private var objectOffsets: [UUID: CGSize] = [:]
    @State private var imageScaleFactors: [UUID: CGFloat] = [:]
    @State private var imageRotationAngles: [UUID: Angle] = [:]
    @State private var saveTask: Task<Void, Never>?

    init(notebookID: UUID, page: NotePage) {
        self.notebookID = notebookID
        self.page = page
        let initialLayer = page.inkLayers.first
        _selectedLayerID = State(initialValue: initialLayer?.id)
        _drawingData = State(initialValue: initialLayer?.drawingData ?? page.drawingData)
    }

    private var currentLayers: [PageInkLayer] {
        store.notebooks.first(where: { $0.id == notebookID })?
            .pages.first(where: { $0.id == page.id })?.inkLayers ?? page.inkLayers
    }

    private var selectedLayer: PageInkLayer? {
        currentLayers.first(where: { $0.id == selectedLayerID })
    }

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geometry in
                let format = PaperFormat.find(page.paperFormatID) ?? PaperFormat(
                    id: "A4",
                    widthMM: 210,
                    heightMM: 297
                )
                let dimensions = format.dimensions(landscape: page.isLandscape)
                let aspectRatio = dimensions.width / dimensions.height
                let pageWidth = min(geometry.size.width, geometry.size.height * aspectRatio)
                let pageHeight = pageWidth / aspectRatio

                ZStack {
                    if let imageData = page.backgroundImageData,
                       let image = UIImage(data: imageData) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                    } else {
                        PaperBackgroundView(page: page)
                    }

                    ForEach(Array((page.imageData ?? []).enumerated()), id: \.offset) { index, imageData in
                        if let image = UIImage(data: imageData),
                           page.imageLayouts.indices.contains(index) {
                            let layout = page.imageLayouts[index]
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFit()
                                .frame(
                                    width: pageWidth * 0.42 * layout.scale * (imageScaleFactors[layout.id] ?? 1),
                                    height: pageHeight * 0.3 * layout.scale * (imageScaleFactors[layout.id] ?? 1)
                                )
                                .rotationEffect(.degrees(layout.rotationDegrees + (imageRotationAngles[layout.id]?.degrees ?? 0)))
                                .position(
                                    x: pageWidth * layout.x,
                                    y: pageHeight * layout.y
                                )
                                .offset(objectOffsets[layout.id] ?? .zero)
                                .gesture(
                                    DragGesture()
                                        .onChanged { objectOffsets[layout.id] = $0.translation }
                                        .onEnded { value in
                                            store.updateImageLayout(
                                                layout.id,
                                                x: layout.x + value.translation.width / pageWidth,
                                                y: layout.y + value.translation.height / pageHeight,
                                                scale: layout.scale,
                                                rotationDegrees: layout.rotationDegrees,
                                                on: page.id,
                                                in: notebookID
                                            )
                                            objectOffsets[layout.id] = nil
                                        }
                                )
                                .simultaneousGesture(
                                    MagnificationGesture()
                                        .onChanged { imageScaleFactors[layout.id] = $0 }
                                        .onEnded { value in
                                            store.updateImageLayout(
                                                layout.id,
                                                x: layout.x,
                                                y: layout.y,
                                                scale: min(max(layout.scale * value, 0.15), 2.5),
                                                rotationDegrees: layout.rotationDegrees,
                                                on: page.id,
                                                in: notebookID
                                            )
                                            imageScaleFactors[layout.id] = nil
                                        }
                                )
                                .simultaneousGesture(
                                    RotationGesture()
                                        .onChanged { imageRotationAngles[layout.id] = $0 }
                                        .onEnded { value in
                                            let degrees = (layout.rotationDegrees + value.degrees)
                                                .truncatingRemainder(dividingBy: 360)
                                            store.updateImageLayout(
                                                layout.id,
                                                x: layout.x,
                                                y: layout.y,
                                                scale: layout.scale,
                                                rotationDegrees: degrees,
                                                on: page.id,
                                                in: notebookID
                                            )
                                            imageRotationAngles[layout.id] = nil
                                        }
                                )
                                .contextMenu {
                                    Button("90° drehen", systemImage: "rotate.right") {
                                        let degrees = (layout.rotationDegrees + 90).truncatingRemainder(dividingBy: 360)
                                        store.updateImageLayout(
                                            layout.id,
                                            x: layout.x,
                                            y: layout.y,
                                            scale: layout.scale,
                                            rotationDegrees: degrees,
                                            on: page.id,
                                            in: notebookID
                                        )
                                    }
                                    Button("Bild löschen", systemImage: "trash", role: .destructive) {
                                        store.deleteImage(layout.id, from: page.id, in: notebookID)
                                    }
                                }
                                .allowsHitTesting(activeGroup == .image)
                        }
                    }

                    ForEach(page.textBoxes) { textBox in
                        Text(textBox.text)
                            .font(.custom(textBox.fontName, size: textBox.fontSize))
                            .foregroundStyle(Color(hex: textBox.colorHex))
                            .bold(textBox.isBold)
                            .italic(textBox.isItalic)
                            .underline(textBox.isUnderlined)
                            .strikethrough(textBox.isStrikethrough)
                            .multilineTextAlignment(resolvedTextAlignment(for: textBox.alignment))
                            .frame(width: pageWidth * 0.75, alignment: resolvedFrameAlignment(for: textBox.alignment))
                            .position(x: pageWidth * (textBox.x + 0.35), y: pageHeight * textBox.y)
                    }

                    ForEach(page.stickyNotes) { note in
                        Text(note.text)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Color(hex: "#40371F"))
                            .multilineTextAlignment(.leading)
                            .padding(10)
                            .frame(width: pageWidth * 0.25, height: pageHeight * 0.14, alignment: .topLeading)
                            .background(Color(hex: note.colorHex), in: RoundedRectangle(cornerRadius: 4))
                            .shadow(color: .black.opacity(0.13), radius: 5, y: 3)
                            .position(x: pageWidth * note.x, y: pageHeight * note.y)
                            .offset(objectOffsets[note.id] ?? .zero)
                            .gesture(
                                DragGesture()
                                    .onChanged { objectOffsets[note.id] = $0.translation }
                                    .onEnded { value in
                                        store.moveStickyNote(
                                            note.id,
                                            x: note.x + value.translation.width / pageWidth,
                                            y: note.y + value.translation.height / pageHeight,
                                            on: page.id,
                                            in: notebookID
                                        )
                                        objectOffsets[note.id] = nil
                                    }
                            )
                    }

                    ForEach(page.learningTapes) { tape in
                        Button {
                            store.toggleLearningTape(tape.id, on: page.id, in: notebookID)
                        } label: {
                            Text(tape.isRevealed ? tape.text : "Antippen zum Aufdecken")
                                .font(.system(size: 12, weight: .medium))
                                .lineLimit(3)
                                .foregroundStyle(Color(hex: tape.isRevealed ? "#40371F" : "#334257"))
                                .frame(width: pageWidth * tape.width, height: max(26, pageHeight * tape.height))
                                .background(
                                    Color(hex: tape.isRevealed ? "#FFF8DF" : tape.colorHex),
                                    in: RoundedRectangle(cornerRadius: 4)
                                )
                                .shadow(color: .black.opacity(0.1), radius: 3, y: 2)
                        }
                        .buttonStyle(.plain)
                        .position(x: pageWidth * tape.x, y: pageHeight * tape.y)
                    }

                    ForEach(page.stickers) { sticker in
                        Image(systemName: sticker.symbol)
                            .font(.system(size: sticker.size, weight: .medium))
                            .foregroundStyle(Color(hex: sticker.colorHex))
                            .shadow(color: .black.opacity(0.1), radius: 2, y: 1)
                            .position(x: pageWidth * sticker.x, y: pageHeight * sticker.y)
                            .offset(objectOffsets[sticker.id] ?? .zero)
                            .gesture(
                                DragGesture()
                                    .onChanged { objectOffsets[sticker.id] = $0.translation }
                                    .onEnded { value in
                                        store.moveSticker(
                                            sticker.id,
                                            x: sticker.x + value.translation.width / pageWidth,
                                            y: sticker.y + value.translation.height / pageHeight,
                                            on: page.id,
                                            in: notebookID
                                        )
                                        objectOffsets[sticker.id] = nil
                                    }
                            )
                    }

                    PageShapesView(shapes: page.shapes)

                    ForEach(currentLayers.filter { $0.isVisible && $0.id != selectedLayerID }) { layer in
                        if let drawing = try? PKDrawing(data: layer.drawingData) {
                            Image(uiImage: drawing.image(
                                from: CGRect(x: 0, y: 0, width: 768, height: 1024),
                                scale: 1
                            ))
                            .resizable()
                            .scaledToFit()
                            .frame(width: pageWidth, height: pageHeight)
                            .allowsHitTesting(false)
                        }
                    }

                    DrawingCanvas(
                        drawingData: $drawingData,
                        selectedTool: drawingTool,
                        inkStyle: inkStyle,
                        colorHex: penColorHex,
                        width: activeGroup == .eraser ? eraserWidth : penWidth,
                        eraserStyle: eraserStyle,
                        onError: { store.errorMessage = $0 }
                    )
                    .opacity(selectedLayer?.isVisible == false ? 0 : 1)
                    .allowsHitTesting(
                        (activeGroup == .pen || activeGroup == .eraser || activeGroup == .lasso)
                            && selectedLayer?.isVisible != false
                            && selectedLayer?.isLocked != true
                    )

                    if activeGroup == .shapes {
                        ShapeDrawingLayer(kind: shapeKind, colorHex: penColorHex, lineWidth: penWidth) { shape in
                            store.addShape(shape, to: page.id, in: notebookID)
                        }
                    }
                    if activeGroup == .laser {
                        LaserPointerLayer(colorHex: penColorHex)
                    }
                }
                .frame(width: pageWidth, height: pageHeight)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Color.black.opacity(0.06), lineWidth: 1)
                        .allowsHitTesting(false)
                }
                .shadow(color: .black.opacity(0.12), radius: 18, y: 8)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(Color(uiColor: .tertiarySystemBackground))
            .accessibilityLabel("Zeichenfläche")

            toolGroups
            toolOptions
        }
        .onChange(of: drawingData) { _, newData in
            updateDrawing(newData)
        }
        .onChange(of: selectedLayerID) { _, newID in
            guard let newID,
                  let layer = currentLayers.first(where: { $0.id == newID }) else { return }
            drawingData = layer.drawingData
        }
        .onChange(of: selectedPhoto) { _, photo in
            guard let photo else { return }
            Task {
                do {
                    if let data = try await photo.loadTransferable(type: Data.self) {
                        store.addImage(data, to: page.id, in: notebookID)
                    }
                    selectedPhoto = nil
                } catch {
                    store.errorMessage = "Bild konnte nicht geladen werden: \(error.localizedDescription)"
                }
            }
        }
        .onDisappear {
            saveTask?.cancel()
            if let selectedLayerID, selectedLayer?.isLocked != true {
                store.updateInkLayerDrawing(
                    selectedLayerID,
                    drawingData: drawingData,
                    on: page.id,
                    in: notebookID
                )
            }
        }
        .alert("Text einfügen", isPresented: $showingTextEntry) {
            TextField("Text", text: $draftText)
            Button("Einfügen") {
                let text = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty {
                    store.addTextBox(
                        NoteTextBox(
                            text: text,
                            fontName: textFont,
                            fontSize: textSize,
                            colorHex: textColorHex,
                            isBold: textBold,
                            isItalic: textItalic,
                            isUnderlined: textUnderlined,
                            isStrikethrough: textStrikethrough,
                            alignment: textAlignment
                        ),
                        to: page.id,
                        in: notebookID
                    )
                }
                draftText = ""
            }
            Button("Abbrechen", role: .cancel) { draftText = "" }
        } message: {
            Text("Der Text wird auf dem Blatt abgelegt.")
        }
        .sheet(isPresented: $showingPaperSettings) {
            PaperSettingsSheet(notebookID: notebookID, page: page)
                .environmentObject(store)
                .presentationDetents([.medium, .large])
        }
        .sheet(item: $objectComposer) { kind in
            PageObjectComposerSheet(kind: kind) { text, colorHex in
                switch kind {
                case .sticky:
                    store.addStickyNote(PageStickyNote(text: text, colorHex: colorHex), to: page.id, in: notebookID)
                case .tape:
                    store.addLearningTape(PageLearningTape(text: text, colorHex: colorHex), to: page.id, in: notebookID)
                }
            }
        }
        .sheet(isPresented: $showingStickerPicker) {
            StickerPickerSheet { symbol, colorHex in
                store.addSticker(
                    PageSticker(symbol: symbol, colorHex: colorHex),
                    to: page.id,
                    in: notebookID
                )
            }
        }
        .storeErrorAlert()
    }

    private var drawingTool: DrawingTool {
        if activeGroup == .eraser { return .eraser }
        if activeGroup == .lasso { return .lasso }
        if inkStyle == "marker" { return .highlighter }
        return .pen
    }

    private var toolGroups: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(EditorToolGroup.allCases) { group in
                    Button {
                        activeGroup = group
                        if group == .text { showingTextEntry = true }
                        if group == .sticky { objectComposer = .sticky }
                        if group == .tape { objectComposer = .tape }
                        if group == .sticker { showingStickerPicker = true }
                    } label: {
                        Label(group.title, systemImage: group.symbol)
                            .font(.caption.weight(activeGroup == group ? .semibold : .regular))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(
                                activeGroup == group ? Color.accentColor.opacity(0.14) : Color.clear,
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(activeGroup == group ? .isSelected : [])
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 6)
        }
        .background(Color(uiColor: .systemBackground))
    }

    @ViewBuilder
    private var toolOptions: some View {
        HStack(spacing: 12) {
            switch activeGroup {
            case .text:
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        Picker("Schrift", selection: $textFont) {
                            Text("Serif").tag("Georgia")
                            Text("System").tag("HelveticaNeue")
                            Text("Monospace").tag("Menlo")
                        }
                        .labelsHidden()
                        .frame(width: 115)
                        Slider(value: $textSize, in: 12...48, step: 1)
                            .frame(width: 120)
                        Text("\(Int(textSize)) pt")
                            .font(.caption)
                        formatButton("Fett", systemImage: "bold", isSelected: $textBold)
                        formatButton("Kursiv", systemImage: "italic", isSelected: $textItalic)
                        formatButton("Unterstrichen", systemImage: "underline", isSelected: $textUnderlined)
                        formatButton("Durchgestrichen", systemImage: "strikethrough", isSelected: $textStrikethrough)
                        Picker("Ausrichtung", selection: $textAlignment) {
                            Label("Linksbündig", systemImage: "text.alignleft").tag("leading")
                            Label("Zentriert", systemImage: "text.aligncenter").tag("center")
                            Label("Rechtsbündig", systemImage: "text.alignright").tag("trailing")
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        colorPickerField
                        Button {
                            showingTextEntry = true
                        } label: {
                            Label("Text einfügen", systemImage: "plus")
                        }
                        .font(.caption)
                        Button {
                            Task {
                                await store.recognizeHandwriting(in: notebookID, pageID: page.id)
                            }
                        } label: {
                            Label("Handschrift erkennen", systemImage: "text.viewfinder")
                        }
                        .font(.caption)
                        if let recognizedText = page.recognizedText, !recognizedText.isEmpty {
                            Button {
                                store.addTextBox(
                                    NoteTextBox(
                                        text: recognizedText,
                                        fontName: textFont,
                                        fontSize: textSize,
                                        colorHex: textColorHex,
                                        isBold: textBold,
                                        isItalic: textItalic,
                                        isUnderlined: textUnderlined,
                                        isStrikethrough: textStrikethrough,
                                        alignment: textAlignment
                                    ),
                                    to: page.id,
                                    in: notebookID
                                )
                            } label: {
                                Label("Erkannte Handschrift einfügen", systemImage: "text.badge.plus")
                            }
                            .font(.caption)
                        }
                    }
                }
            case .pen:
                Picker("Stift", selection: $inkStyle) {
                    Text("Kugelschreiber").tag("ballpoint")
                    Text("Füller").tag("fountain")
                    Text("Pinsel").tag("brush")
                    Text("Marker").tag("marker")
                    Text("Bleistift").tag("pencil")
                }
                .labelsHidden()
                Slider(value: $penWidth, in: 0.5...12, step: 0.5)
                    .frame(maxWidth: 120)
                colorPickerField
                Button("Papier") { showingPaperSettings = true }
                    .font(.caption)
            case .eraser:
                Picker("Radierer", selection: $eraserStyle) {
                    Text("Präzise").tag("precision")
                    Text("Strich").tag("stroke")
                }
                .labelsHidden()
                Slider(value: $eraserWidth, in: 6...48, step: 2)
                    .frame(maxWidth: 130)
                Text("\(Int(eraserWidth)) pt").font(.caption)
            case .image:
                PhotosPicker(selection: $selectedPhoto, matching: .images) {
                    Label("Bild auswählen", systemImage: "photo")
                }
                .font(.caption)
            case .laser:
                Text("Laserpointer · wird nicht gespeichert")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                colorPickerField
            case .shapes:
                Picker("Form", selection: $shapeKind) {
                    Section("Linien und Formen") {
                        Text("Linie").tag("line")
                        Text("Pfeil").tag("arrow")
                        Text("Rechteck").tag("rectangle")
                        Text("Kreis").tag("ellipse")
                        Text("Dreieck").tag("triangle")
                        Text("Raute").tag("diamond")
                        Text("Fünfeck").tag("pentagon")
                        Text("Sechseck").tag("hexagon")
                    }
                    Section("3D-Formen") {
                        Text("Würfel").tag("cube")
                        Text("Zylinder").tag("cylinder")
                        Text("Kegel").tag("cone")
                        Text("Pyramide").tag("pyramid")
                    }
                }
                .labelsHidden()
                Text("Auf dem Blatt ziehen")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            case .sticky:
                Label("Notizfeld auf dem Blatt verschieben", systemImage: "note.text")
                    .font(.caption)
            case .tape:
                Label("Lerninhalt wird durch Antippen aufgedeckt", systemImage: "rectangle.dashed")
                    .font(.caption)
            case .sticker:
                Label("Motiv auswählen und auf dem Blatt platzieren", systemImage: "face.smiling")
                    .font(.caption)
            case .lasso:
                Label("Handschrift mit dem Lasso umkreisen und verschieben oder skalieren", systemImage: "lasso")
                    .font(.caption)
            case .layers:
                layerOptions
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color(uiColor: .secondarySystemBackground))
    }

    private var colorPickerField: some View {
        let selectedColor = activeGroup == .text ? $textColorHex : $penColorHex
        HStack(spacing: 5) {
            ForEach(["#20242B", "#D84A4A", "#2B70CC", "#27865B", "#E29A32", "#8B58B4"], id: \.self) { color in
                Button {
                    selectedColor.wrappedValue = color
                } label: {
                    Circle()
                        .fill(Color(hex: color))
                        .frame(width: 19, height: 19)
                        .overlay {
                            Circle().stroke(Color.primary.opacity(0.18), lineWidth: 0.7)
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Farbe \(color)")
            }
            ColorPicker(
                "Eigene Farbe",
                selection: Binding(
                    get: { Color(hex: selectedColor.wrappedValue) },
                    set: { selectedColor.wrappedValue = UIColor($0).hexString }
                ),
                supportsOpacity: false
            )
            .labelsHidden()
            .frame(width: 30)
        }
    }

    private var layerOptions: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(currentLayers) { layer in
                    HStack(spacing: 5) {
                        Button {
                            selectedLayerID = layer.id
                        } label: {
                            VStack(spacing: 3) {
                                Text(layer.name)
                                    .font(.caption)
                                    .lineLimit(1)
                                Image(systemName: selectedLayerID == layer.id ? "checkmark.circle.fill" : "circle")
                            }
                            .frame(minWidth: 56)
                        }
                        .buttonStyle(.plain)
                        .disabled(!layer.isVisible)

                        Button {
                            let willBeVisible = !layer.isVisible
                            store.updateInkLayer(
                                layer.id,
                                isVisible: willBeVisible,
                                on: page.id,
                                in: notebookID
                            )
                            if !willBeVisible, selectedLayerID == layer.id {
                                selectedLayerID = currentLayers.first(where: { $0.id != layer.id && $0.isVisible })?.id
                            }
                        } label: {
                            Image(systemName: layer.isVisible ? "eye" : "eye.slash")
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(layer.isVisible ? "Ebene ausblenden" : "Ebene einblenden")

                        Button {
                            store.updateInkLayer(
                                layer.id,
                                isLocked: !layer.isLocked,
                                on: page.id,
                                in: notebookID
                            )
                        } label: {
                            Image(systemName: layer.isLocked ? "lock.fill" : "lock.open")
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(layer.isLocked ? "Ebene entsperren" : "Ebene sperren")

                        Button(role: .destructive) {
                            guard currentLayers.count > 1 else {
                                store.errorMessage = "Mindestens eine Ebene muss erhalten bleiben."
                                return
                            }
                            if selectedLayerID == layer.id {
                                selectedLayerID = currentLayers.first(where: { $0.id != layer.id })?.id
                            }
                            store.deleteInkLayer(layer.id, on: page.id, in: notebookID)
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Ebene löschen")
                    }
                    .padding(8)
                    .background(
                        selectedLayerID == layer.id ? Color.accentColor.opacity(0.12) : Color(uiColor: .tertiarySystemBackground),
                        in: RoundedRectangle(cornerRadius: 9)
                    )
                }

                Button {
                    if let id = store.addInkLayer(to: page.id, in: notebookID) {
                        selectedLayerID = id
                    }
                } label: {
                    Label("Ebene", systemImage: "plus")
                        .font(.caption)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private func formatButton(_ title: String, systemImage: String, isSelected: Binding<Bool>) -> some View {
        Button {
            isSelected.wrappedValue.toggle()
        } label: {
            Image(systemName: systemImage)
                .frame(width: 32, height: 32)
                .background(
                    isSelected.wrappedValue ? Color.accentColor.opacity(0.18) : Color.clear,
                    in: RoundedRectangle(cornerRadius: 7)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected.wrappedValue ? .isSelected : [])
    }

    private func resolvedTextAlignment(for value: String) -> TextAlignment {
        switch value {
        case "center": .center
        case "trailing": .trailing
        default: .leading
        }
    }

    private func resolvedFrameAlignment(for value: String) -> Alignment {
        switch value {
        case "center": .center
        case "trailing": .trailing
        default: .leading
        }
    }

    private func updateDrawing(_ drawing: Data) {
        saveTask?.cancel()
        saveTask = Task {
            do {
                try await Task.sleep(for: .milliseconds(500))
                guard !Task.isCancelled else { return }
                guard let selectedLayerID, selectedLayer?.isLocked != true else { return }
                store.updateInkLayerDrawing(
                    selectedLayerID,
                    drawingData: drawing,
                    on: page.id,
                    in: notebookID
                )
            } catch is CancellationError {
                return
            } catch {
                store.errorMessage = "Änderungen konnten nicht gespeichert werden: \(error.localizedDescription)"
            }
        }
    }
}

private enum EditorToolGroup: String, CaseIterable, Identifiable {
    case text
    case pen
    case eraser
    case image
    case laser
    case shapes
    case sticky
    case tape
    case sticker
    case layers
    case lasso

    var id: Self { self }
    var title: String {
        switch self {
        case .text: "Text"
        case .pen: "Stift"
        case .eraser: "Radierer"
        case .image: "Bild"
        case .laser: "Laser"
        case .shapes: "Formen"
        case .sticky: "Haftnotiz"
        case .tape: "Lern-Tape"
        case .sticker: "Sticker"
        case .layers: "Ebenen"
        case .lasso: "Lasso"
        }
    }
    var symbol: String {
        switch self {
        case .text: "textformat"
        case .pen: "pencil.tip"
        case .eraser: "eraser"
        case .image: "photo"
        case .laser: "laser.burst"
        case .shapes: "shapes"
        case .sticky: "note.text"
        case .tape: "rectangle.dashed"
        case .sticker: "face.smiling"
        case .layers: "square.3.layers.3d"
        case .lasso: "lasso"
        }
    }
}

private enum DrawingTool: Hashable {
    case pen
    case highlighter
    case eraser
    case lasso
}

private struct PaperSettingsSheet: View {
    @EnvironmentObject private var store: NotebookStore
    @Environment(\.dismiss) private var dismiss

    let notebookID: UUID
    let page: NotePage
    @State private var templateID: String
    @State private var formatID: String
    @State private var isLandscape: Bool
    @State private var paperColorHex: String
    @State private var lineColorHex: String
    @State private var lineStyle: String
    @State private var lineWidth: Float
    @State private var numberLineMinimum: Double
    @State private var numberLineMaximum: Double
    @State private var numberLineStep: Double
    @State private var numberLineSubdivisions: Int

    init(notebookID: UUID, page: NotePage) {
        self.notebookID = notebookID
        self.page = page
        _templateID = State(initialValue: page.templateID)
        _formatID = State(initialValue: page.paperFormatID)
        _isLandscape = State(initialValue: page.isLandscape)
        _paperColorHex = State(initialValue: page.paperColorHex)
        _lineColorHex = State(initialValue: page.lineColorHex)
        _lineStyle = State(initialValue: page.lineStyle)
        _lineWidth = State(initialValue: page.lineWidth)
        _numberLineMinimum = State(initialValue: page.numberLineMinimum)
        _numberLineMaximum = State(initialValue: page.numberLineMaximum)
        _numberLineStep = State(initialValue: page.numberLineStep)
        _numberLineSubdivisions = State(initialValue: page.numberLineSubdivisions)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Papier") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: 10)], spacing: 10) {
                        ForEach(PaperTemplate.all) { template in
                            Button {
                                templateID = template.id
                            } label: {
                                VStack(spacing: 5) {
                                    PaperBackgroundView(page: NotePage(templateID: template.id, paperColorHex: paperColorHex, lineColorHex: lineColorHex))
                                        .aspectRatio(0.72, contentMode: .fit)
                                        .clipShape(RoundedRectangle(cornerRadius: 6))
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 6)
                                                .stroke(
                                                    templateID == template.id ? Color.accentColor : Color.primary.opacity(0.1),
                                                    lineWidth: templateID == template.id ? 2 : 1
                                                )
                                        }
                                    Text(template.title)
                                        .font(.caption2)
                                        .lineLimit(1)
                                        .foregroundStyle(.primary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Picker("Blattgröße", selection: $formatID) {
                        ForEach(PaperFormat.all) { format in
                            Text(format.id).tag(format.id)
                        }
                    }
                    Toggle("Querformat", isOn: $isLandscape)
                    ColorPicker("Papierfarbe", selection: paperColorSelection, supportsOpacity: false)
                    ColorPicker("Linienfarbe", selection: lineColorSelection, supportsOpacity: false)
                    Picker("Linienart", selection: $lineStyle) {
                        Text("Durchgezogen").tag("solid")
                        Text("Gestrichelt").tag("dashed")
                        Text("Gepunktet").tag("dotted")
                        Text("Fließend").tag("flowing")
                    }
                    HStack {
                        Text("Linienstärke")
                        Slider(
                            value: Binding(
                                get: { Double(lineWidth) },
                                set: { lineWidth = Float($0) }
                            ),
                            in: 0.1...2.0,
                            step: 0.1
                        )
                        Text("\(lineWidth, specifier: "%.1f")")
                            .monospacedDigit()
                    }
                }
                if templateID == "number-line" {
                    Section("Zahlenstrahl") {
                        TextField("Von", value: $numberLineMinimum, format: .number)
                            .keyboardType(.numbersAndPunctuation)
                        TextField("Bis", value: $numberLineMaximum, format: .number)
                            .keyboardType(.numbersAndPunctuation)
                        TextField("Schrittweite", value: $numberLineStep, format: .number)
                            .keyboardType(.numbersAndPunctuation)
                        Stepper("Unterteilungen: \(numberLineSubdivisions)", value: $numberLineSubdivisions, in: 1...20)
                    }
                }
                Section {
                    VStack(spacing: 10) {
                        PaperBackgroundView(page: previewPage)
                            .aspectRatio(isLandscape ? 1.41 : 0.71, contentMode: .fit)
                            .frame(maxWidth: 180)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .overlay {
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                            }
                        Text("\(formatID) · \(isLandscape ? "Querformat" : "Hochformat")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .navigationTitle("Blatt anpassen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") {
                        store.updatePageSettings(
                            page.id,
                            in: notebookID,
                            templateID: templateID,
                            paperFormatID: formatID,
                            isLandscape: isLandscape,
                            paperColorHex: paperColorHex,
                            lineColorHex: lineColorHex,
                            lineStyle: lineStyle,
                            lineWidth: lineWidth,
                            numberLineMinimum: numberLineMinimum,
                            numberLineMaximum: numberLineMaximum,
                            numberLineStep: numberLineStep,
                            numberLineSubdivisions: numberLineSubdivisions
                        )
                        dismiss()
                    }
                }
            }
        }
    }

    private var paperColorSelection: Binding<Color> {
        Binding(get: { Color(hex: paperColorHex) }, set: { paperColorHex = UIColor($0).hexString })
    }

    private var lineColorSelection: Binding<Color> {
        Binding(get: { Color(hex: lineColorHex) }, set: { lineColorHex = UIColor($0).hexString })
    }

    private var previewPage: NotePage {
        var preview = page
        preview.templateID = templateID
        preview.paperFormatID = formatID
        preview.isLandscape = isLandscape
        preview.paperColorHex = paperColorHex
        preview.lineColorHex = lineColorHex
        preview.lineStyle = lineStyle
        preview.lineWidth = lineWidth
        preview.numberLineMinimum = numberLineMinimum
        preview.numberLineMaximum = numberLineMaximum
        preview.numberLineStep = numberLineStep
        preview.numberLineSubdivisions = numberLineSubdivisions
        return preview
    }
}

private struct PaperBackgroundView: View {
    let page: NotePage

    var body: some View {
        Canvas { context, size in
            context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .color(Color(hex: page.paperColorHex))
            )
            guard let template = PaperTemplate.find(page.templateID), template.spacingMM > 0 else { return }
            let format = PaperFormat.find(page.paperFormatID) ?? PaperFormat(
                id: "A4",
                widthMM: 210,
                heightMM: 297
            )
            let dimensions = format.dimensions(landscape: page.isLandscape)
            let spacing = size.height * template.spacingMM / dimensions.height
            guard spacing.isFinite, spacing > 0 else { return }

            let lineColor = Color(hex: page.lineColorHex)
            let dash: [CGFloat]
            switch page.lineStyle {
            case "dashed": dash = [6, 4]
            case "dotted": dash = [1, 4]
            case "flowing": dash = [10, 3, 2, 3]
            default: dash = []
            }

            func horizontalLines(start: CGFloat, step: CGFloat) {
                var y = start
                while y < size.height {
                    var path = Path()
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: size.width, y: y))
                    context.stroke(
                        path,
                        with: .color(lineColor),
                        style: StrokeStyle(lineWidth: CGFloat(page.lineWidth), lineCap: .round, dash: dash)
                    )
                    y += step
                }
            }

            switch template.style {
            case 1, 5:
                horizontalLines(start: spacing, step: spacing)
            case 2, 7:
                horizontalLines(start: spacing, step: spacing)
                var x = spacing
                while x < size.width {
                    var path = Path()
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: size.height))
                    context.stroke(path, with: .color(lineColor), lineWidth: CGFloat(page.lineWidth))
                    x += spacing
                }
            case 6:
                horizontalLines(start: spacing, step: spacing)
                var rightMargin = Path()
                rightMargin.move(to: CGPoint(x: size.width * 0.88, y: 0))
                rightMargin.addLine(to: CGPoint(x: size.width * 0.88, y: size.height))
                context.stroke(rightMargin, with: .color(lineColor), lineWidth: CGFloat(page.lineWidth))
            case 8:
                horizontalLines(start: spacing, step: spacing)
                let diagonalSpacing = spacing * 2
                var offset = -size.height
                while offset < size.width {
                    var downRight = Path()
                    downRight.move(to: CGPoint(x: offset, y: size.height))
                    downRight.addLine(to: CGPoint(x: offset + size.height * 0.577, y: 0))
                    context.stroke(downRight, with: .color(lineColor), lineWidth: CGFloat(page.lineWidth))
                    var upRight = Path()
                    upRight.move(to: CGPoint(x: offset, y: 0))
                    upRight.addLine(to: CGPoint(x: offset + size.height * 0.577, y: size.height))
                    context.stroke(upRight, with: .color(lineColor), lineWidth: CGFloat(page.lineWidth))
                    offset += diagonalSpacing
                }
            case 9, 10:
                if template.style == 10 {
                    horizontalLines(start: spacing, step: spacing)
                }
                for decade in 0..<4 {
                    for subdivision in 1...9 {
                        let fraction = (CGFloat(decade) + log10(CGFloat(subdivision))) / 4
                        let x = size.width * fraction
                        var vertical = Path()
                        vertical.move(to: CGPoint(x: x, y: 0))
                        vertical.addLine(to: CGPoint(x: x, y: size.height))
                        context.stroke(
                            vertical,
                            with: .color(lineColor.opacity(subdivision == 1 ? 0.85 : 0.45)),
                            lineWidth: CGFloat(page.lineWidth)
                        )
                        if template.style == 9 {
                            let y = size.height * fraction
                            var horizontal = Path()
                            horizontal.move(to: CGPoint(x: 0, y: y))
                            horizontal.addLine(to: CGPoint(x: size.width, y: y))
                            context.stroke(
                                horizontal,
                                with: .color(lineColor.opacity(subdivision == 1 ? 0.85 : 0.45)),
                                lineWidth: CGFloat(page.lineWidth)
                            )
                        }
                    }
                }
            case 11:
                let minimum = page.numberLineMinimum
                let maximum = page.numberLineMaximum
                let stepValue = page.numberLineStep
                guard minimum.isFinite, maximum.isFinite, stepValue.isFinite,
                      maximum > minimum, stepValue > 0,
                      (maximum - minimum) / stepValue <= 500 else { return }
                let left = size.width * 0.06
                let right = size.width * 0.94
                let baselineY = size.height * 0.5
                var baseline = Path()
                baseline.move(to: CGPoint(x: left, y: baselineY))
                baseline.addLine(to: CGPoint(x: right, y: baselineY))
                context.stroke(baseline, with: .color(lineColor), lineWidth: CGFloat(page.lineWidth) * 1.5)
                let intervalCount = Int((maximum - minimum) / stepValue)
                let subdivisionCount = min(max(page.numberLineSubdivisions, 1), 20)
                for interval in 0...intervalCount {
                    let value = minimum + Double(interval) * stepValue
                    let x = left + CGFloat((value - minimum) / (maximum - minimum)) * (right - left)
                    var tick = Path()
                    tick.move(to: CGPoint(x: x, y: baselineY - 7))
                    tick.addLine(to: CGPoint(x: x, y: baselineY + 7))
                    context.stroke(tick, with: .color(lineColor), lineWidth: CGFloat(page.lineWidth) * 1.3)
                    context.draw(
                        Text(String(format: "%g", value))
                            .font(.system(size: max(8, size.width * 0.018)))
                            .foregroundColor(lineColor),
                        at: CGPoint(x: x, y: baselineY + 22)
                    )
                    if interval < intervalCount {
                        for subdivision in 1..<subdivisionCount {
                            let fraction = CGFloat(subdivision) / CGFloat(subdivisionCount)
                            var minorTick = Path()
                            let minorX = x + (right - left) * CGFloat(stepValue / (maximum - minimum)) * fraction
                            minorTick.move(to: CGPoint(x: minorX, y: baselineY - 3))
                            minorTick.addLine(to: CGPoint(x: minorX, y: baselineY + 3))
                            context.stroke(minorTick, with: .color(lineColor.opacity(0.7)), lineWidth: CGFloat(page.lineWidth))
                        }
                    }
                }
            case 12:
                for row in 0..<7 {
                    let y = CGFloat(row + 1) * size.height / 8
                    var line = Path()
                    line.move(to: CGPoint(x: 0, y: y))
                    line.addLine(to: CGPoint(x: size.width, y: y))
                    context.stroke(line, with: .color(lineColor.opacity(row == 0 ? 0.9 : 0.6)), lineWidth: CGFloat(page.lineWidth))
                }
                for column in 1...3 {
                    let x = CGFloat(column) * size.width / 4
                    var divider = Path()
                    divider.move(to: CGPoint(x: x, y: size.height / 8))
                    divider.addLine(to: CGPoint(x: x, y: size.height))
                    context.stroke(divider, with: .color(lineColor.opacity(0.65)), lineWidth: CGFloat(page.lineWidth))
                }
            case 3:
                var x = spacing
                while x < size.width {
                    var y = spacing
                    while y < size.height {
                        context.fill(
                            Path(ellipseIn: CGRect(x: x - 1, y: y - 1, width: 2, height: 2)),
                            with: .color(lineColor)
                        )
                        y += spacing
                    }
                    x += spacing
                }
            case 4:
                var startY = spacing
                while startY < size.height {
                    for line in 0..<5 {
                        let y = startY + CGFloat(line) * spacing
                        var path = Path()
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: size.width, y: y))
                        context.stroke(path, with: .color(lineColor), lineWidth: CGFloat(page.lineWidth))
                    }
                    startY += spacing * 6
                }
            default:
                break
            }

            if template.leftMarginMM > 0 {
                var margin = Path()
                let x = size.width * template.leftMarginMM / dimensions.width
                margin.move(to: CGPoint(x: x, y: 0))
                margin.addLine(to: CGPoint(x: x, y: size.height))
                context.stroke(margin, with: .color(lineColor), lineWidth: CGFloat(page.lineWidth))
            }
            if template.style == 5 {
                var summaryDivider = Path()
                let y = size.height * 0.76
                summaryDivider.move(to: CGPoint(x: 0, y: y))
                summaryDivider.addLine(to: CGPoint(x: size.width, y: y))
                context.stroke(
                    summaryDivider,
                    with: .color(lineColor.opacity(0.7)),
                    style: StrokeStyle(lineWidth: CGFloat(page.lineWidth), dash: [4, 4])
                )
            }
        }
    }
}

private struct PageShapesView: View {
    let shapes: [NoteShape]

    var body: some View {
        Canvas { context, size in
            for shape in shapes {
                let rect = CGRect(
                    x: shape.rect.minX * size.width,
                    y: shape.rect.minY * size.height,
                    width: shape.rect.width * size.width,
                    height: shape.rect.height * size.height
                )
                var path = Path()
                switch shape.kind {
                case "line", "arrow":
                    path.move(to: rect.origin)
                    path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
                    if shape.kind == "arrow" {
                        path.move(to: CGPoint(x: rect.maxX - 10, y: rect.maxY - 5))
                        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
                        path.addLine(to: CGPoint(x: rect.maxX - 5, y: rect.maxY - 10))
                    }
                case "ellipse": path.addEllipse(in: rect)
                case "triangle", "pyramid":
                    path.move(to: CGPoint(x: rect.midX, y: rect.minY))
                    path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
                    path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
                    path.closeSubpath()
                    if shape.kind == "pyramid" {
                        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
                        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
                        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
                        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
                    }
                case "diamond":
                    path.move(to: CGPoint(x: rect.midX, y: rect.minY))
                    path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
                    path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
                    path.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
                    path.closeSubpath()
                case "pentagon", "hexagon":
                    let sides = shape.kind == "pentagon" ? 5 : 6
                    for index in 0..<sides {
                        let angle = CGFloat(index) * 2 * .pi / CGFloat(sides) - .pi / 2
                        let point = CGPoint(
                            x: rect.midX + cos(angle) * rect.width / 2,
                            y: rect.midY + sin(angle) * rect.height / 2
                        )
                        if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
                    }
                    path.closeSubpath()
                case "cube":
                    let offset = min(rect.width, rect.height) * 0.22
                    let front = rect.insetBy(dx: offset, dy: offset)
                    path.addRect(front)
                    path.addRect(CGRect(x: rect.minX, y: rect.minY, width: front.width, height: front.height))
                    path.move(to: CGPoint(x: front.minX, y: front.minY))
                    path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
                    path.move(to: CGPoint(x: front.maxX, y: front.minY))
                    path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
                    path.move(to: CGPoint(x: front.minX, y: front.maxY))
                    path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
                    path.move(to: CGPoint(x: front.maxX, y: front.maxY))
                    path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
                case "cylinder":
                    let capHeight = rect.height * 0.2
                    path.addEllipse(in: CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: capHeight * 2))
                    path.move(to: CGPoint(x: rect.minX, y: rect.minY + capHeight))
                    path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - capHeight))
                    path.move(to: CGPoint(x: rect.maxX, y: rect.minY + capHeight))
                    path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - capHeight))
                    path.addEllipse(in: CGRect(x: rect.minX, y: rect.maxY - capHeight * 2, width: rect.width, height: capHeight * 2))
                case "cone":
                    path.move(to: CGPoint(x: rect.midX, y: rect.minY))
                    path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - rect.height * 0.15))
                    path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - rect.height * 0.15))
                    path.closeSubpath()
                    path.addEllipse(in: CGRect(x: rect.minX, y: rect.maxY - rect.height * 0.3, width: rect.width, height: rect.height * 0.3))
                default: path.addRect(rect)
                }
                context.stroke(
                    path,
                    with: .color(Color(hex: shape.colorHex)),
                    lineWidth: shape.lineWidth
                )
            }
        }
        .allowsHitTesting(false)
    }
}

private struct ShapeDrawingLayer: View {
    let kind: String
    let colorHex: String
    let lineWidth: CGFloat
    let onCommit: (NoteShape) -> Void
    @State private var dragRect: CGRect?

    var body: some View {
        GeometryReader { geometry in
            Color.clear
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 1)
                        .onChanged { value in
                            dragRect = normalizedRect(value.startLocation, value.location, size: geometry.size)
                        }
                        .onEnded { value in
                            onCommit(NoteShape(
                                kind: kind,
                                rect: normalizedRect(value.startLocation, value.location, size: geometry.size),
                                colorHex: colorHex,
                                lineWidth: lineWidth
                            ))
                            dragRect = nil
                        }
                )
                .overlay {
                    if let rect = dragRect {
                        PageShapesView(shapes: [NoteShape(kind: kind, rect: rect, colorHex: colorHex, lineWidth: lineWidth)])
                    }
                }
        }
    }

    private func normalizedRect(_ start: CGPoint, _ end: CGPoint, size: CGSize) -> CGRect {
        let x = min(start.x, end.x) / size.width
        let y = min(start.y, end.y) / size.height
        return CGRect(
            x: x,
            y: y,
            width: max(abs(end.x - start.x) / size.width, 0.005),
            height: max(abs(end.y - start.y) / size.height, 0.005)
        )
    }
}

private struct LaserPointerLayer: View {
    let colorHex: String
    @State private var point: CGPoint?
    @State private var fadeTask: Task<Void, Never>?

    var body: some View {
        GeometryReader { _ in
            Color.clear
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            fadeTask?.cancel()
                            point = value.location
                        }
                        .onEnded { _ in
                            fadeTask = Task {
                                try? await Task.sleep(for: .milliseconds(750))
                                point = nil
                            }
                        }
                )
                .overlay {
                    if let point {
                        Circle()
                            .fill(Color(hex: colorHex).opacity(0.78))
                            .frame(width: 14, height: 14)
                            .shadow(color: Color(hex: colorHex).opacity(0.6), radius: 8)
                            .position(point)
                    }
                }
        }
    }
}

private struct DrawingCanvas: UIViewRepresentable {
    @Binding var drawingData: Data
    let selectedTool: DrawingTool
    let inkStyle: String
    let colorHex: String
    let width: CGFloat
    let eraserStyle: String
    let onError: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> PKCanvasView {
        let canvas = PKCanvasView()
        canvas.delegate = context.coordinator
        canvas.drawingPolicy = selectedTool == .lasso ? .anyInput : .pencilOnly
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.minimumZoomScale = 1
        canvas.maximumZoomScale = 1
        canvas.tool = makeTool()
        loadDrawing(into: canvas)
        return canvas
    }

    func updateUIView(_ canvas: PKCanvasView, context: Context) {
        context.coordinator.parent = self
        canvas.tool = makeTool()
        canvas.drawingPolicy = selectedTool == .lasso ? .anyInput : .pencilOnly
        if canvas.drawing.dataRepresentation() != drawingData {
            loadDrawing(into: canvas)
        }
    }

    private func makeTool() -> PKTool {
        switch selectedTool {
        case .lasso:
            PKLassoTool()
        case .eraser:
            PKEraserTool(eraserStyle == "stroke" ? .vector : .bitmap)
        case .highlighter:
            PKInkingTool(.marker, color: UIColor(hex: colorHex).withAlphaComponent(0.38), width: max(width, 10))
        case .pen:
            let type: PKInkingTool.InkType
            switch inkStyle {
            case "pencil": type = .pencil
            case "fountain": type = .fountainPen
            case "brush": type = .watercolor
            case "marker": type = .marker
            default: type = .pen
            }
            PKInkingTool(type, color: UIColor(hex: colorHex), width: width)
        }
    }

    private func loadDrawing(into canvas: PKCanvasView) {
        do {
            canvas.drawing = try PKDrawing(data: drawingData)
        } catch {
            DispatchQueue.main.async {
                self.onError("Die gespeicherte Zeichnung konnte nicht gelesen werden: \(error.localizedDescription)")
            }
        }
    }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        var parent: DrawingCanvas

        init(_ parent: DrawingCanvas) {
            self.parent = parent
        }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            parent.drawingData = canvasView.drawing.dataRepresentation()
        }
    }
}

private struct ExportedFile: Identifiable {
    let id = UUID()
    let url: URL
}

private enum ReaderSheet: Identifiable {
    case outline
    case bookmarks
    case export(ExportedFile)
    case pages
    case addPage
    case paperSettings(UUID)
    case comments(UUID)
    case timer
    case audio(UUID)
    case scanner

    var id: String {
        switch self {
        case .outline:
            return "outline"
        case .bookmarks:
            return "bookmarks"
        case .export(let file):
            return "export-\(file.id.uuidString)"
        case .pages:
            return "pages"
        case .addPage:
            return "add-page"
        case .paperSettings(let pageID):
            return "paper-\(pageID.uuidString)"
        case .comments(let pageID):
            return "comments-\(pageID.uuidString)"
        case .timer:
            return "timer"
        case .audio(let pageID):
            return "audio-\(pageID.uuidString)"
        case .scanner:
            return "scanner"
        }
    }
}

private struct ShareSheet: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

private struct DocumentScannerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let onFinish: (Result<[Data], Error>?) -> Void

    var body: some View {
        DocumentScannerController { result in
            onFinish(result)
            dismiss()
        }
        .ignoresSafeArea()
        .storeErrorAlert()
    }
}

private struct DocumentScannerController: UIViewControllerRepresentable {
    let onFinish: (Result<[Data], Error>?) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onFinish: onFinish)
    }

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {}

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        private let onFinish: (Result<[Data], Error>?) -> Void

        init(onFinish: @escaping (Result<[Data], Error>?) -> Void) {
            self.onFinish = onFinish
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            onFinish(nil)
        }

        func documentCameraViewController(
            _ controller: VNDocumentCameraViewController,
            didFailWithError error: Error
        ) {
            onFinish(.failure(error))
        }

        func documentCameraViewController(
            _ controller: VNDocumentCameraViewController,
            didFinishWith scan: VNDocumentCameraScan
        ) {
            guard scan.pageCount > 0 else {
                onFinish(.failure(NSError(domain: "NotizraumScan", code: 1, userInfo: [
                    NSLocalizedDescriptionKey: "Der Scan enthält keine Seiten."
                ])))
                return
            }

            do {
                let pages = try (0..<scan.pageCount).map { index -> Data in
                    guard let data = scan.imageOfPage(at: index).jpegData(compressionQuality: 0.9) else {
                        throw NSError(domain: "NotizraumScan", code: index + 1, userInfo: [
                            NSLocalizedDescriptionKey: "Scan-Seite \(index + 1) konnte nicht codiert werden."
                        ])
                    }
                    return data
                }
                onFinish(.success(pages))
            } catch {
                onFinish(.failure(error))
            }
        }
    }
}

private extension View {
    func storeErrorAlert() -> some View {
        modifier(StoreErrorAlertModifier())
    }
}

private struct StoreErrorAlertModifier: ViewModifier {
    @EnvironmentObject private var store: NotebookStore

    func body(content: Content) -> some View {
        content.alert(
            "Speicherhinweis",
            isPresented: Binding(
                get: { store.errorMessage != nil },
                set: { if !$0 { store.errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {
                store.errorMessage = nil
            }
        } message: {
            Text(store.errorMessage ?? "")
        }
    }
}

private extension Color {
    init(hex: String) {
        let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        let value = UInt32(digits, radix: 16) ?? 0x8797D5
        self.init(
            .sRGB,
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255,
            opacity: 1
        )
    }
}

private extension UIColor {
    convenience init(hex: String) {
        let color = Color(hex: hex)
        let uiColor = UIColor(color)
        self.init(
            red: uiColor.cgColor.components?[0] ?? 0,
            green: uiColor.cgColor.components?[1] ?? 0,
            blue: uiColor.cgColor.components?[2] ?? 0,
            alpha: 1
        )
    }

    var hexString: String {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        guard getRed(&red, green: &green, blue: &blue, alpha: nil) else { return "#8797D5" }
        return String(
            format: "#%02X%02X%02X",
            Int((red * 255).rounded()),
            Int((green * 255).rounded()),
            Int((blue * 255).rounded())
        )
    }
}
