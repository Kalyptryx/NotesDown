import Combine
import Foundation
import GoodnotesCore
import PDFKit
import PencilKit
import UIKit
import Vision

struct PaperTemplate: Identifiable {
    let id: String
    let title: String
    let spacingMM: CGFloat
    let leftMarginMM: CGFloat
    let style: UInt32

    static let all: [PaperTemplate] = (0..<goodnotes_template_count()).compactMap { index in
        var info = PaperTemplateInfo()
        guard goodnotes_template_info(index, &info) else { return nil }
        return PaperTemplate(
            id: String(cString: info.identifier),
            title: String(cString: info.display_name),
            spacingMM: CGFloat(info.spacing_mm),
            leftMarginMM: CGFloat(info.left_margin_mm),
            style: info.style
        )
    }

    static func find(_ id: String?) -> PaperTemplate? {
        all.first { $0.id == id }
    }
}

struct PaperFormat: Identifiable {
    let id: String
    let widthMM: CGFloat
    let heightMM: CGFloat

    static let all: [PaperFormat] = (0..<goodnotes_paper_size_count()).compactMap { index in
        var info = PaperSizeInfo()
        guard goodnotes_paper_size_info(index, false, &info) else { return nil }
        return PaperFormat(
            id: String(cString: info.identifier),
            widthMM: CGFloat(info.width_mm),
            heightMM: CGFloat(info.height_mm)
        )
    }

    static func find(_ id: String?) -> PaperFormat? {
        all.first { $0.id == id }
    }

    func dimensions(landscape: Bool) -> CGSize {
        landscape
            ? CGSize(width: heightMM, height: widthMM)
            : CGSize(width: widthMM, height: heightMM)
    }
}

struct NotePage: Identifiable, Codable {
    var id: UUID
    var drawingData: Data
    var backgroundImageData: Data?
    var templateID: String
    var paperFormatID: String
    var isLandscape: Bool
    var paperColorHex: String
    var lineColorHex: String
    var lineStyle: String
    var lineWidth: Float
    var textBoxes: [NoteTextBox]
    var shapes: [NoteShape]
    var imageData: [Data]?
    var imageLayouts: [PageImageLayout]
    var outlineTitle: String?
    var numberLineMinimum: Double
    var numberLineMaximum: Double
    var numberLineStep: Double
    var numberLineSubdivisions: Int
    var comments: [NoteComment]
    var stickyNotes: [PageStickyNote]
    var learningTapes: [PageLearningTape]
    var stickers: [PageSticker]
    var audioClips: [PageAudioClip]
    var inkLayers: [PageInkLayer]
    var recognizedText: String?
    var isBookmarked: Bool

    init(
        id: UUID = UUID(),
        drawingData: Data = PKDrawing().dataRepresentation(),
        backgroundImageData: Data? = nil,
        templateID: String = "ruled",
        paperFormatID: String = "A4",
        isLandscape: Bool = false,
        paperColorHex: String = "#FFFFFF",
        lineColorHex: String = "#D5DCE5",
        lineStyle: String = "solid",
        lineWidth: Float = 0.5,
        textBoxes: [NoteTextBox] = [],
        shapes: [NoteShape] = [],
        imageData: [Data]? = nil,
        imageLayouts: [PageImageLayout]? = nil,
        outlineTitle: String? = nil,
        numberLineMinimum: Double = -10,
        numberLineMaximum: Double = 10,
        numberLineStep: Double = 1,
        numberLineSubdivisions: Int = 5,
        comments: [NoteComment] = [],
        stickyNotes: [PageStickyNote] = [],
        learningTapes: [PageLearningTape] = [],
        stickers: [PageSticker] = [],
        audioClips: [PageAudioClip] = [],
        inkLayers: [PageInkLayer]? = nil,
        recognizedText: String? = nil,
        isBookmarked: Bool = false
    ) {
        self.id = id
        self.drawingData = drawingData
        self.backgroundImageData = backgroundImageData
        self.templateID = templateID
        self.paperFormatID = paperFormatID
        self.isLandscape = isLandscape
        self.paperColorHex = paperColorHex
        self.lineColorHex = lineColorHex
        self.lineStyle = lineStyle
        self.lineWidth = lineWidth
        self.textBoxes = textBoxes
        self.shapes = shapes
        self.imageData = imageData
        self.imageLayouts = imageLayouts ?? Self.defaultImageLayouts(for: imageData ?? [])
        self.outlineTitle = outlineTitle
        self.numberLineMinimum = numberLineMinimum
        self.numberLineMaximum = numberLineMaximum
        self.numberLineStep = numberLineStep
        self.numberLineSubdivisions = numberLineSubdivisions
        self.comments = comments
        self.stickyNotes = stickyNotes
        self.learningTapes = learningTapes
        self.stickers = stickers
        self.audioClips = audioClips
        self.inkLayers = inkLayers ?? [PageInkLayer(name: "Ebene 1", drawingData: drawingData)]
        self.recognizedText = recognizedText
        self.isBookmarked = isBookmarked
    }

    private enum CodingKeys: String, CodingKey {
        case id, drawingData, backgroundImageData, templateID
        case paperFormatID, isLandscape, paperColorHex, lineColorHex, lineStyle, lineWidth
        case textBoxes, shapes, imageData, imageLayouts, outlineTitle
        case numberLineMinimum, numberLineMaximum, numberLineStep, numberLineSubdivisions
        case comments, stickyNotes, learningTapes, stickers, audioClips, inkLayers, recognizedText, isBookmarked
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        drawingData = try container.decode(Data.self, forKey: .drawingData)
        backgroundImageData = try container.decodeIfPresent(Data.self, forKey: .backgroundImageData)
        templateID = try container.decodeIfPresent(String.self, forKey: .templateID) ?? "ruled"
        paperFormatID = try container.decodeIfPresent(String.self, forKey: .paperFormatID) ?? "A4"
        isLandscape = try container.decodeIfPresent(Bool.self, forKey: .isLandscape) ?? false
        paperColorHex = try container.decodeIfPresent(String.self, forKey: .paperColorHex) ?? "#FFFFFF"
        lineColorHex = try container.decodeIfPresent(String.self, forKey: .lineColorHex) ?? "#D5DCE5"
        lineStyle = try container.decodeIfPresent(String.self, forKey: .lineStyle) ?? "solid"
        lineWidth = try container.decodeIfPresent(Float.self, forKey: .lineWidth) ?? 0.5
        textBoxes = try container.decodeIfPresent([NoteTextBox].self, forKey: .textBoxes) ?? []
        shapes = try container.decodeIfPresent([NoteShape].self, forKey: .shapes) ?? []
        imageData = try container.decodeIfPresent([Data].self, forKey: .imageData)
        let decodedImageLayouts = try container.decodeIfPresent([PageImageLayout].self, forKey: .imageLayouts) ?? []
        imageLayouts = decodedImageLayouts.isEmpty
            ? Self.defaultImageLayouts(for: imageData ?? [])
            : decodedImageLayouts
        outlineTitle = try container.decodeIfPresent(String.self, forKey: .outlineTitle)
        numberLineMinimum = try container.decodeIfPresent(Double.self, forKey: .numberLineMinimum) ?? -10
        numberLineMaximum = try container.decodeIfPresent(Double.self, forKey: .numberLineMaximum) ?? 10
        numberLineStep = try container.decodeIfPresent(Double.self, forKey: .numberLineStep) ?? 1
        numberLineSubdivisions = try container.decodeIfPresent(Int.self, forKey: .numberLineSubdivisions) ?? 5
        comments = try container.decodeIfPresent([NoteComment].self, forKey: .comments) ?? []
        stickyNotes = try container.decodeIfPresent([PageStickyNote].self, forKey: .stickyNotes) ?? []
        learningTapes = try container.decodeIfPresent([PageLearningTape].self, forKey: .learningTapes) ?? []
        stickers = try container.decodeIfPresent([PageSticker].self, forKey: .stickers) ?? []
        audioClips = try container.decodeIfPresent([PageAudioClip].self, forKey: .audioClips) ?? []
        let decodedLayers = try container.decodeIfPresent([PageInkLayer].self, forKey: .inkLayers) ?? []
        inkLayers = decodedLayers.isEmpty
            ? [PageInkLayer(name: "Ebene 1", drawingData: drawingData)]
            : decodedLayers
        recognizedText = try container.decodeIfPresent(String.self, forKey: .recognizedText)
        isBookmarked = try container.decodeIfPresent(Bool.self, forKey: .isBookmarked) ?? false
    }

    private static func defaultImageLayouts(for images: [Data]) -> [PageImageLayout] {
        images.enumerated().map { index, _ in
            PageImageLayout(x: 0.32, y: 0.58 + CGFloat(index % 3) * 0.08)
        }
    }
}

struct PageStickyNote: Identifiable, Codable {
    var id: UUID
    var text: String
    var x: CGFloat
    var y: CGFloat
    var colorHex: String

    init(id: UUID = UUID(), text: String, x: CGFloat = 0.5, y: CGFloat = 0.4, colorHex: String = "#FFF1AD") {
        self.id = id
        self.text = text
        self.x = x
        self.y = y
        self.colorHex = colorHex
    }
}

struct PageLearningTape: Identifiable, Codable {
    var id: UUID
    var text: String
    var x: CGFloat
    var y: CGFloat
    var width: CGFloat
    var height: CGFloat
    var isRevealed: Bool
    var colorHex: String

    init(
        id: UUID = UUID(),
        text: String,
        x: CGFloat = 0.5,
        y: CGFloat = 0.5,
        width: CGFloat = 0.28,
        height: CGFloat = 0.045,
        isRevealed: Bool = false,
        colorHex: String = "#C9DBF2"
    ) {
        self.id = id
        self.text = text
        self.x = x
        self.y = y
        self.width = width
        self.height = height
        self.isRevealed = isRevealed
        self.colorHex = colorHex
    }
}

struct PageSticker: Identifiable, Codable {
    var id: UUID
    var symbol: String
    var x: CGFloat
    var y: CGFloat
    var colorHex: String
    var size: CGFloat

    init(id: UUID = UUID(), symbol: String, x: CGFloat = 0.5, y: CGFloat = 0.5, colorHex: String = "#E16B84", size: CGFloat = 40) {
        self.id = id
        self.symbol = symbol
        self.x = x
        self.y = y
        self.colorHex = colorHex
        self.size = size
    }
}

struct PageAudioClip: Identifiable, Codable {
    var id: UUID
    var title: String
    var fileName: String
    var duration: TimeInterval
    var createdAt: Date

    init(id: UUID = UUID(), title: String, fileName: String, duration: TimeInterval, createdAt: Date = Date()) {
        self.id = id
        self.title = title
        self.fileName = fileName
        self.duration = duration
        self.createdAt = createdAt
    }
}

struct PageInkLayer: Identifiable, Codable {
    var id: UUID
    var name: String
    var drawingData: Data
    var isVisible: Bool
    var isLocked: Bool

    init(
        id: UUID = UUID(),
        name: String,
        drawingData: Data = PKDrawing().dataRepresentation(),
        isVisible: Bool = true,
        isLocked: Bool = false
    ) {
        self.id = id
        self.name = name
        self.drawingData = drawingData
        self.isVisible = isVisible
        self.isLocked = isLocked
    }
}

struct NoteComment: Identifiable, Codable {
    var id: UUID
    var text: String
    var createdAt: Date
    var isResolved: Bool

    init(id: UUID = UUID(), text: String, createdAt: Date = Date(), isResolved: Bool = false) {
        self.id = id
        self.text = text
        self.createdAt = createdAt
        self.isResolved = isResolved
    }
}

struct NoteTextBox: Identifiable, Codable {
    var id: UUID
    var text: String
    var x: CGFloat
    var y: CGFloat
    var fontName: String
    var fontSize: CGFloat
    var colorHex: String
    var isBold: Bool
    var isItalic: Bool
    var isUnderlined: Bool
    var isStrikethrough: Bool
    var alignment: String

    init(
        id: UUID = UUID(),
        text: String,
        x: CGFloat = 0.12,
        y: CGFloat = 0.12,
        fontName: String = "Georgia",
        fontSize: CGFloat = 20,
        colorHex: String = "#253044",
        isBold: Bool = false,
        isItalic: Bool = false,
        isUnderlined: Bool = false,
        isStrikethrough: Bool = false,
        alignment: String = "leading"
    ) {
        self.id = id
        self.text = text
        self.x = x
        self.y = y
        self.fontName = fontName
        self.fontSize = fontSize
        self.colorHex = colorHex
        self.isBold = isBold
        self.isItalic = isItalic
        self.isUnderlined = isUnderlined
        self.isStrikethrough = isStrikethrough
        self.alignment = alignment
    }

    private enum CodingKeys: String, CodingKey {
        case id, text, x, y, fontName, fontSize, colorHex
        case isBold, isItalic, isUnderlined, isStrikethrough, alignment
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        text = try container.decode(String.self, forKey: .text)
        x = try container.decodeIfPresent(CGFloat.self, forKey: .x) ?? 0.12
        y = try container.decodeIfPresent(CGFloat.self, forKey: .y) ?? 0.12
        fontName = try container.decodeIfPresent(String.self, forKey: .fontName) ?? "Georgia"
        fontSize = try container.decodeIfPresent(CGFloat.self, forKey: .fontSize) ?? 20
        colorHex = try container.decodeIfPresent(String.self, forKey: .colorHex) ?? "#253044"
        isBold = try container.decodeIfPresent(Bool.self, forKey: .isBold) ?? false
        isItalic = try container.decodeIfPresent(Bool.self, forKey: .isItalic) ?? false
        isUnderlined = try container.decodeIfPresent(Bool.self, forKey: .isUnderlined) ?? false
        isStrikethrough = try container.decodeIfPresent(Bool.self, forKey: .isStrikethrough) ?? false
        alignment = try container.decodeIfPresent(String.self, forKey: .alignment) ?? "leading"
    }
}

struct NoteShape: Identifiable, Codable {
    var id: UUID
    var kind: String
    var rect: CGRect
    var colorHex: String
    var lineWidth: CGFloat

    init(
        id: UUID = UUID(),
        kind: String,
        rect: CGRect,
        colorHex: String = "#253044",
        lineWidth: CGFloat = 2
    ) {
        self.id = id
        self.kind = kind
        self.rect = rect
        self.colorHex = colorHex
        self.lineWidth = lineWidth
    }
}

struct PageImageLayout: Identifiable, Codable {
    var id: UUID
    var x: CGFloat
    var y: CGFloat
    var scale: CGFloat
    var rotationDegrees: CGFloat

    init(id: UUID = UUID(), x: CGFloat, y: CGFloat, scale: CGFloat = 1, rotationDegrees: CGFloat = 0) {
        self.id = id
        self.x = x
        self.y = y
        self.scale = scale
        self.rotationDegrees = rotationDegrees
    }
}

struct Notebook: Identifiable, Codable {
    var id: UUID
    var title: String
    var pages: [NotePage]
    var folderID: UUID?
    var colorHex: String?
    var coverID: String?
    var kind: String?
    var textContent: String?
    var studyCards: [StudyCard]?

    init(
        id: UUID = UUID(),
        title: String,
        pages: [NotePage] = [NotePage()],
        folderID: UUID? = nil,
        colorHex: String = "#8797D5",
        coverID: String = "gradient",
        kind: String = "notebook",
        textContent: String? = nil,
        studyCards: [StudyCard]? = nil
    ) {
        self.id = id
        self.title = title
        self.pages = pages
        self.folderID = folderID
        self.colorHex = colorHex
        self.coverID = coverID
        self.kind = kind
        self.textContent = textContent
        self.studyCards = studyCards
    }

    var documentKind: String { kind ?? "notebook" }
}

struct StudyCard: Identifiable, Codable {
    var id: UUID
    var front: String
    var back: String
    var intervalDays: Int
    var dueAt: Date?

    init(id: UUID = UUID(), front: String, back: String, intervalDays: Int = 0, dueAt: Date? = nil) {
        self.id = id
        self.front = front
        self.back = back
        self.intervalDays = intervalDays
        self.dueAt = dueAt
    }
}

enum StudyCardGrade {
    case again
    case good
    case easy
}

struct NotebookFolder: Identifiable, Codable {
    var id: UUID
    var name: String
    var colorHex: String
    var symbol: String
    var parentFolderID: UUID?

    init(
        id: UUID = UUID(),
        name: String,
        colorHex: String = "#8296D5",
        symbol: String = "folder",
        parentFolderID: UUID? = nil
    ) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.symbol = symbol
        self.parentFolderID = parentFolderID
    }
}

private struct NotebookLibrary: Codable {
    var folders: [NotebookFolder] = []
    var notebooks: [Notebook] = []
}

private struct NotebookBackup: Codable {
    let version: Int
    let folders: [NotebookFolder]
    let notebooks: [Notebook]
    let favoriteFolderIDs: [UUID]
    let favoriteNotebookIDs: [UUID]
    let recentTemplateIDs: [String]
    let audioAttachments: [BackupAudioAttachment]?
}

private struct BackupAudioAttachment: Codable {
    let fileName: String
    let data: Data
}

@MainActor
final class NotebookStore: ObservableObject {
    static let folderSymbols = ["folder", "folder.fill", "tray.full", "book.closed", "graduationcap", "star"]
    static let coverIDs = [
        "gradient", "linen", "botanical", "minimal", "night",
        "waves", "mountains", "grid", "terrazzo", "marble",
        "sunset", "ocean", "forest", "geometry", "stars", "paper"
    ]
    static let lineStyles = ["solid", "dashed", "dotted", "flowing"]

    @Published private(set) var notebooks: [Notebook] = []
    @Published private(set) var folders: [NotebookFolder] = []
    @Published private(set) var openNotebookIDs: [UUID] = []
    @Published private(set) var favoriteNotebookIDs: Set<UUID> = []
    @Published private(set) var favoriteFolderIDs: Set<UUID> = []
    @Published private(set) var recentTemplateIDs: [String] = []
    @Published var errorMessage: String?

    private let fileURL: URL
    private let audioDirectory: URL
    private let defaults = UserDefaults.standard

    init() {
        favoriteNotebookIDs = Self.loadIDs(forKey: "favoriteNotebookIDs")
        favoriteFolderIDs = Self.loadIDs(forKey: "favoriteFolderIDs")
        recentTemplateIDs = UserDefaults.standard.stringArray(forKey: "recentTemplateIDs") ?? []
        let supportDirectory = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        )[0]
        let appDirectory = supportDirectory.appendingPathComponent("Goodnotes2", isDirectory: true)
        fileURL = appDirectory.appendingPathComponent("notebooks.json")
        audioDirectory = appDirectory.appendingPathComponent("Audio", isDirectory: true)

        do {
            try FileManager.default.createDirectory(
                at: audioDirectory,
                withIntermediateDirectories: true
            )
            if FileManager.default.fileExists(atPath: fileURL.path) {
                let savedData = try Data(contentsOf: fileURL)
                do {
                    let library = try JSONDecoder().decode(NotebookLibrary.self, from: savedData)
                    folders = library.folders
                    notebooks = library.notebooks
                } catch {
                    notebooks = try JSONDecoder().decode([Notebook].self, from: savedData)
                }
            }
        } catch {
            errorMessage = "Notizbücher konnten nicht geladen werden: \(error.localizedDescription)"
        }
    }

    func addFolder(
        name: String,
        colorHex: String,
        symbol: String,
        parentFolderID: UUID?
    ) {
        let cleanedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isValidName(cleanedName), isValidColor(colorHex) else {
            errorMessage = "Ordnername oder Ordnerfarbe ist ungültig."
            return
        }
        guard parentFolderID == nil || folders.contains(where: { $0.id == parentFolderID }) else {
            errorMessage = "Der übergeordnete Ordner wurde nicht gefunden."
            return
        }
        guard Self.folderSymbols.contains(symbol) else {
            errorMessage = "Das gewählte Ordnersymbol ist nicht verfügbar."
            return
        }
        folders.append(NotebookFolder(
            name: cleanedName,
            colorHex: colorHex.uppercased(),
            symbol: symbol,
            parentFolderID: parentFolderID
        ))
        save()
    }

    func updateFolder(_ folderID: UUID, name: String, colorHex: String, symbol: String) {
        let cleanedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard
            isValidName(cleanedName),
            isValidColor(colorHex),
            Self.folderSymbols.contains(symbol),
            let index = folders.firstIndex(where: { $0.id == folderID })
        else {
            errorMessage = "Ordnerdaten sind ungültig."
            return
        }
        folders[index].name = cleanedName
        folders[index].colorHex = colorHex.uppercased()
        folders[index].symbol = symbol
        save()
    }

    func deleteFolder(_ folderID: UUID) {
        guard let index = folders.firstIndex(where: { $0.id == folderID }) else { return }
        let hasContents = folders.contains(where: { $0.parentFolderID == folderID })
            || notebooks.contains(where: { $0.folderID == folderID })
        guard !hasContents else {
            errorMessage = "Verschiebe zuerst die enthaltenen Ordner und Notizbücher."
            return
        }
        folders.remove(at: index)
        favoriteFolderIDs.remove(folderID)
        persistFavorites()
        save()
    }

    func addNotebook(
        title: String,
        templateID: String = "ruled",
        pages: [NotePage]? = nil,
        folderID: UUID? = nil,
        colorHex: String = "#8797D5",
        coverID: String = "gradient",
        kind: String = "notebook"
    ) {
        let cleanedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isValidName(cleanedTitle) else {
            errorMessage = "Bitte gib einen Namen mit höchstens 80 Zeichen ein."
            return
        }
        guard isValidColor(colorHex), Self.coverIDs.contains(coverID),
              ["notebook", "text", "whiteboard", "flashcards"].contains(kind) else {
            errorMessage = "Notizbuchfarbe oder Cover ist ungültig."
            return
        }
        guard folderID == nil || folders.contains(where: { $0.id == folderID }) else {
            errorMessage = "Der Zielordner wurde nicht gefunden."
            return
        }
        let initialPages = pages ?? [NotePage(templateID: kind == "whiteboard" ? "blank" : templateID)]
        notebooks.append(Notebook(
            title: cleanedTitle,
            pages: initialPages,
            folderID: folderID,
            colorHex: colorHex.uppercased(),
            coverID: coverID,
            kind: kind,
            textContent: kind == "text" ? "" : nil,
            studyCards: kind == "flashcards" ? [] : nil
        ))
        rememberTemplate(templateID)
        save()
    }

    func updateNotebook(
        _ notebookID: UUID,
        title: String,
        colorHex: String,
        coverID: String,
        folderID: UUID?
    ) {
        let cleanedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard
            isValidName(cleanedTitle),
            isValidColor(colorHex),
            Self.coverIDs.contains(coverID),
            folderID == nil || folders.contains(where: { $0.id == folderID }),
            let index = notebooks.firstIndex(where: { $0.id == notebookID })
        else {
            errorMessage = "Notizbuchname, Farbe oder Cover ist ungültig."
            return
        }
        notebooks[index].title = cleanedTitle
        notebooks[index].colorHex = colorHex.uppercased()
        notebooks[index].coverID = coverID
        notebooks[index].folderID = folderID
        save()
    }

    func moveNotebook(_ notebookID: UUID, to folderID: UUID?) {
        guard
            folderID == nil || folders.contains(where: { $0.id == folderID }),
            let index = notebooks.firstIndex(where: { $0.id == notebookID })
        else {
            errorMessage = "Notizbuch oder Zielordner wurde nicht gefunden."
            return
        }
        notebooks[index].folderID = folderID
        save()
    }

    func updateTextContent(_ text: String, in notebookID: UUID) {
        guard let index = notebooks.firstIndex(where: { $0.id == notebookID }),
              notebooks[index].documentKind == "text" else {
            errorMessage = "Das Textdokument wurde nicht gefunden."
            return
        }
        notebooks[index].textContent = text
        save()
    }

    func addStudyCard(front: String, back: String, to notebookID: UUID) {
        let question = front.trimmingCharacters(in: .whitespacesAndNewlines)
        let answer = back.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !answer.isEmpty,
              question.count <= 2000, answer.count <= 4000,
              let index = notebooks.firstIndex(where: { $0.id == notebookID }),
              notebooks[index].documentKind == "flashcards" else {
            errorMessage = "Karte ist ungültig oder der Kartenstapel wurde nicht gefunden."
            return
        }
        notebooks[index].studyCards = (notebooks[index].studyCards ?? []) + [StudyCard(front: question, back: answer)]
        save()
    }

    func importStudyCards(_ rows: [(front: String, back: String)], into notebookID: UUID) {
        guard !rows.isEmpty,
              rows.allSatisfy({
                  !$0.front.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                      && !$0.back.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                      && $0.front.count <= 2000
                      && $0.back.count <= 4000
              }),
              let index = notebooks.firstIndex(where: { $0.id == notebookID }),
              notebooks[index].documentKind == "flashcards" else {
            errorMessage = "Der Kartenimport enthält ungültige Zeilen oder der Stapel wurde nicht gefunden."
            return
        }
        let importedCards = rows.map {
            StudyCard(
                front: $0.front.trimmingCharacters(in: .whitespacesAndNewlines),
                back: $0.back.trimmingCharacters(in: .whitespacesAndNewlines)
            )
        }
        notebooks[index].studyCards = (notebooks[index].studyCards ?? []) + importedCards
        save()
    }

    func updateStudyCard(_ cardID: UUID, front: String, back: String, in notebookID: UUID) {
        let question = front.trimmingCharacters(in: .whitespacesAndNewlines)
        let answer = back.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !answer.isEmpty,
              let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
              let cardIndex = notebooks[notebookIndex].studyCards?.firstIndex(where: { $0.id == cardID }) else {
            errorMessage = "Karte konnte nicht aktualisiert werden."
            return
        }
        notebooks[notebookIndex].studyCards?[cardIndex].front = question
        notebooks[notebookIndex].studyCards?[cardIndex].back = answer
        save()
    }

    func gradeStudyCard(_ cardID: UUID, grade: StudyCardGrade, in notebookID: UUID) {
        guard let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
              let cardIndex = notebooks[notebookIndex].studyCards?.firstIndex(where: { $0.id == cardID }) else {
            errorMessage = "Karte zum Bewerten wurde nicht gefunden."
            return
        }
        let previous = notebooks[notebookIndex].studyCards?[cardIndex].intervalDays ?? 0
        let interval: Int
        switch grade {
        case .again: interval = 0
        case .good: interval = max(1, previous * 2)
        case .easy: interval = max(3, previous * 3)
        }
        notebooks[notebookIndex].studyCards?[cardIndex].intervalDays = interval
        notebooks[notebookIndex].studyCards?[cardIndex].dueAt = Calendar.current.date(byAdding: .day, value: interval, to: Date())
        save()
    }

    func deleteStudyCard(_ cardID: UUID, from notebookID: UUID) {
        guard let index = notebooks.firstIndex(where: { $0.id == notebookID }) else {
            errorMessage = "Kartenstapel wurde nicht gefunden."
            return
        }
        notebooks[index].studyCards?.removeAll { $0.id == cardID }
        save()
    }

    func openNotebook(_ notebookID: UUID) {
        guard notebooks.contains(where: { $0.id == notebookID }) else { return }
        if !openNotebookIDs.contains(notebookID) {
            openNotebookIDs.append(notebookID)
        }
    }

    func closeNotebook(_ notebookID: UUID) {
        openNotebookIDs.removeAll { $0 == notebookID }
    }

    func deleteNotebook(_ notebookID: UUID) {
        notebooks.removeAll { $0.id == notebookID }
        closeNotebook(notebookID)
        favoriteNotebookIDs.remove(notebookID)
        persistFavorites()
        save()
    }

    func isFavorite(_ notebookID: UUID) -> Bool {
        favoriteNotebookIDs.contains(notebookID)
    }

    func isFavoriteFolder(_ folderID: UUID) -> Bool {
        favoriteFolderIDs.contains(folderID)
    }

    func rememberTemplate(_ templateID: String) {
        guard PaperTemplate.find(templateID) != nil else {
            errorMessage = "Die Papiervorlage ist nicht verfügbar."
            return
        }
        recentTemplateIDs.removeAll { $0 == templateID }
        recentTemplateIDs.insert(templateID, at: 0)
        recentTemplateIDs = Array(recentTemplateIDs.prefix(5))
        defaults.set(recentTemplateIDs, forKey: "recentTemplateIDs")
    }

    func toggleFavorite(_ notebookID: UUID) {
        guard notebooks.contains(where: { $0.id == notebookID }) else { return }
        if !favoriteNotebookIDs.insert(notebookID).inserted {
            favoriteNotebookIDs.remove(notebookID)
        }
        persistFavorites()
    }

    func toggleFavoriteFolder(_ folderID: UUID) {
        guard folders.contains(where: { $0.id == folderID }) else { return }
        if !favoriteFolderIDs.insert(folderID).inserted {
            favoriteFolderIDs.remove(folderID)
        }
        persistFavorites()
    }

    func importPDF(from url: URL, folderID: UUID? = nil) {
        let hasSecurityScope = url.startAccessingSecurityScopedResource()
        defer {
            if hasSecurityScope {
                url.stopAccessingSecurityScopedResource()
            }
        }

        guard let document = PDFDocument(url: url), document.pageCount > 0 else {
            errorMessage = "Die PDF-Datei konnte nicht gelesen werden oder enthält keine Seiten."
            return
        }

        do {
            let pageSize = CGSize(width: 768, height: 1024)
            let renderer = UIGraphicsImageRenderer(size: pageSize)
            var pages: [NotePage] = []

            for index in 0..<document.pageCount {
                guard let pdfPage = document.page(at: index) else {
                    throw PDFImportError.unreadablePage(index + 1)
                }
                let bounds = pdfPage.bounds(for: .mediaBox)
                guard
                    bounds.width.isFinite,
                    bounds.height.isFinite,
                    bounds.width > 0,
                    bounds.height > 0
                else {
                    throw PDFImportError.invalidPageSize(index + 1)
                }

                let image = renderer.image { context in
                    UIColor.white.setFill()
                    context.fill(CGRect(origin: .zero, size: pageSize))

                    let scale = min(pageSize.width / bounds.width, pageSize.height / bounds.height)
                    let xOffset = (pageSize.width - bounds.width * scale) / 2
                    let yOffset = (pageSize.height - bounds.height * scale) / 2
                    context.cgContext.translateBy(x: xOffset, y: yOffset)
                    context.cgContext.scaleBy(x: scale, y: scale)
                    context.cgContext.translateBy(x: -bounds.minX, y: -bounds.minY)
                    pdfPage.draw(with: .mediaBox, to: context.cgContext)
                }

                guard let imageData = image.pngData() else {
                    throw PDFImportError.imageEncodingFailed(index + 1)
                }
                pages.append(NotePage(backgroundImageData: imageData, templateID: "blank"))
            }

            let importedTitle = url.deletingPathExtension().lastPathComponent
            addNotebook(
                title: importedTitle.isEmpty ? "Importiertes PDF" : importedTitle,
                templateID: "blank",
                pages: pages,
                folderID: folderID
            )
        } catch {
            errorMessage = "PDF-Import fehlgeschlagen: \(error.localizedDescription)"
        }
    }

    func exportBackup() -> URL? {
        do {
            var audioAttachments: [BackupAudioAttachment] = []
            for clip in notebooks.flatMap(\.pages).flatMap(\.audioClips) {
                guard let url = audioURL(for: clip) else {
                    throw NSError(domain: "NotizraumBackup", code: 1, userInfo: [
                        NSLocalizedDescriptionKey: "Audioaufnahme „\(clip.title)“ fehlt."
                    ])
                }
                audioAttachments.append(BackupAudioAttachment(fileName: clip.fileName, data: try Data(contentsOf: url)))
            }
            let backup = NotebookBackup(
                version: 1,
                folders: folders,
                notebooks: notebooks,
                favoriteFolderIDs: Array(favoriteFolderIDs),
                favoriteNotebookIDs: Array(favoriteNotebookIDs),
                recentTemplateIDs: recentTemplateIDs,
                audioAttachments: audioAttachments
            )
            let encoder = PropertyListEncoder()
            encoder.outputFormat = .binary
            let data = try encoder.encode(backup)
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("Notizraum-\(UUID().uuidString).nrbackup")
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            errorMessage = "Bibliothek konnte nicht gesichert werden: \(error.localizedDescription)"
            return nil
        }
    }

    func importBackup(from url: URL) {
        let hasSecurityScope = url.startAccessingSecurityScopedResource()
        defer {
            if hasSecurityScope { url.stopAccessingSecurityScopedResource() }
        }

        do {
            let data = try Data(contentsOf: url)
            let backup = try PropertyListDecoder().decode(NotebookBackup.self, from: data)
            let folderIDs = Set(backup.folders.map(\.id))
            let notebookIDs = Set(backup.notebooks.map(\.id))
            let audioAttachments = backup.audioAttachments ?? []
            let audioFileNames = Set(audioAttachments.map(\.fileName))
            guard backup.version == 1,
                  folderIDs.count == backup.folders.count,
                  notebookIDs.count == backup.notebooks.count,
                  audioFileNames.count == audioAttachments.count,
                  audioAttachments.allSatisfy({ Self.isValidAudioFileName($0.fileName) }),
                  backup.folders.allSatisfy({ $0.parentFolderID.map(folderIDs.contains) ?? true }),
                  backup.notebooks.allSatisfy({ $0.folderID.map(folderIDs.contains) ?? true }),
                  backup.notebooks.flatMap(\.pages).flatMap(\.audioClips).allSatisfy({ audioFileNames.contains($0.fileName) }) else {
                errorMessage = "Die Sicherungsdatei ist ungültig oder stammt aus einer nicht unterstützten Version."
                return
            }

            for attachment in audioAttachments {
                try attachment.data.write(
                    to: audioDirectory.appendingPathComponent(attachment.fileName, isDirectory: false),
                    options: .atomic
                )
            }
            let libraryData = try JSONEncoder().encode(
                NotebookLibrary(folders: backup.folders, notebooks: backup.notebooks)
            )
            try libraryData.write(to: fileURL, options: .atomic)
            folders = backup.folders
            notebooks = backup.notebooks
            openNotebookIDs = []
            favoriteFolderIDs = Set(backup.favoriteFolderIDs.filter(folderIDs.contains))
            favoriteNotebookIDs = Set(backup.favoriteNotebookIDs.filter(notebookIDs.contains))
            recentTemplateIDs = Array(backup.recentTemplateIDs.filter { PaperTemplate.find($0) != nil }.prefix(5))
            persistFavorites()
            defaults.set(recentTemplateIDs, forKey: "recentTemplateIDs")
        } catch {
            errorMessage = "Bibliothek konnte nicht wiederhergestellt werden: \(error.localizedDescription)"
        }
    }

    func addAudioClip(
        from recordingURL: URL,
        title: String,
        duration: TimeInterval,
        to pageID: UUID,
        in notebookID: UUID
    ) {
        let cleanedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard duration.isFinite, duration > 0, duration <= 86_400,
              !cleanedTitle.isEmpty,
              FileManager.default.fileExists(atPath: recordingURL.path),
              let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
              let pageIndex = notebooks[notebookIndex].pages.firstIndex(where: { $0.id == pageID }) else {
            errorMessage = "Audioaufnahme ist ungültig oder die Seite wurde nicht gefunden."
            return
        }

        let fileName = "\(UUID().uuidString).m4a"
        let destination = audioDirectory.appendingPathComponent(fileName, isDirectory: false)
        do {
            try FileManager.default.copyItem(at: recordingURL, to: destination)
            notebooks[notebookIndex].pages[pageIndex].audioClips.append(
                PageAudioClip(title: cleanedTitle, fileName: fileName, duration: duration)
            )
            save()
        } catch {
            errorMessage = "Audioaufnahme konnte nicht gespeichert werden: \(error.localizedDescription)"
        }
    }

    func audioURL(for clip: PageAudioClip) -> URL? {
        guard Self.isValidAudioFileName(clip.fileName) else { return nil }
        let url = audioDirectory.appendingPathComponent(clip.fileName, isDirectory: false)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    func deleteAudioClip(_ clipID: UUID, from pageID: UUID, in notebookID: UUID) {
        guard let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
              let pageIndex = notebooks[notebookIndex].pages.firstIndex(where: { $0.id == pageID }),
              let clipIndex = notebooks[notebookIndex].pages[pageIndex].audioClips.firstIndex(where: { $0.id == clipID }) else {
            errorMessage = "Audioaufnahme wurde nicht gefunden."
            return
        }
        let clip = notebooks[notebookIndex].pages[pageIndex].audioClips[clipIndex]
        if let url = audioURL(for: clip) {
            do {
                try FileManager.default.removeItem(at: url)
            } catch {
                errorMessage = "Audioaufnahme konnte nicht gelöscht werden: \(error.localizedDescription)"
                return
            }
        }
        notebooks[notebookIndex].pages[pageIndex].audioClips.remove(at: clipIndex)
        save()
    }

    func exportPDF(for notebookID: UUID, pageID: UUID? = nil) -> URL? {
        exportPDF(for: notebookID, pageIDs: pageID.map { [$0] })
    }

    func exportPDF(for notebookID: UUID, pageIDs: [UUID]?) -> URL? {
        guard let notebook = notebooks.first(where: { $0.id == notebookID }) else {
            errorMessage = "Das Notizbuch wurde nicht gefunden."
            return nil
        }

        let pagesToExport: [NotePage]
        if let pageIDs {
            let selectedIDs = Set(pageIDs)
            guard !selectedIDs.isEmpty, selectedIDs.count == pageIDs.count else {
                errorMessage = "Bitte wähle mindestens eine Seite ohne doppelte Einträge aus."
                return nil
            }
            pagesToExport = notebook.pages.filter { selectedIDs.contains($0.id) }
            guard pagesToExport.count == selectedIDs.count else {
                errorMessage = "Mindestens eine ausgewählte Seite wurde nicht gefunden."
                return nil
            }
        } else {
            pagesToExport = notebook.pages
        }

        let drawings: [PKDrawing]
        do {
            drawings = try pagesToExport.map { page in
                let visibleLayers = page.inkLayers.filter(\.isVisible)
                if page.inkLayers.isEmpty {
                    return try PKDrawing(data: page.drawingData)
                }
                guard !visibleLayers.isEmpty else { return PKDrawing() }
                let strokes = try visibleLayers.flatMap { try PKDrawing(data: $0.drawingData).strokes }
                return PKDrawing(strokes: strokes)
            }
        } catch {
            errorMessage = "Eine Zeichnung konnte nicht gelesen werden: \(error.localizedDescription)"
            return nil
        }

        guard let firstPage = pagesToExport.first else {
            errorMessage = "Das Notizbuch enthält keine Seiten zum Exportieren."
            return nil
        }
        let renderer = UIGraphicsPDFRenderer(bounds: paperRect(for: firstPage))
        let pdfData = renderer.pdfData { context in
            for (index, page) in pagesToExport.enumerated() {
                let pageRect = paperRect(for: page)
                context.beginPage(withBounds: pageRect, pageInfo: [:])
                paperColor(page.paperColorHex).setFill()
                context.fill(pageRect)

                if let backgroundData = page.backgroundImageData,
                   let backgroundImage = UIImage(data: backgroundData) {
                    backgroundImage.draw(in: aspectFit(backgroundImage.size, inside: pageRect))
                } else if let template = PaperTemplate.find(page.templateID) {
                    drawPaperTemplate(template, page: page, in: pageRect, context: context.cgContext)
                }

                let drawingImage = drawings[index].image(
                    from: CGRect(x: 0, y: 0, width: 768, height: 1024),
                    scale: 1
                )
                drawingImage.draw(in: aspectFit(drawingImage.size, inside: pageRect))

                for (imageIndex, imageData) in (page.imageData ?? []).enumerated() {
                    guard let image = UIImage(data: imageData) else { continue }
                    let layout = page.imageLayouts.indices.contains(imageIndex)
                        ? page.imageLayouts[imageIndex]
                        : PageImageLayout(x: 0.32, y: 0.58 + CGFloat(imageIndex % 3) * 0.08)
                    let width = pageRect.width * 0.42 * layout.scale
                    let height = pageRect.height * 0.3 * layout.scale
                    let centeredRect = CGRect(x: -width / 2, y: -height / 2, width: width, height: height)
                    context.cgContext.saveGState()
                    context.cgContext.translateBy(x: pageRect.width * layout.x, y: pageRect.height * layout.y)
                    context.cgContext.rotate(by: layout.rotationDegrees * .pi / 180)
                    image.draw(in: aspectFit(image.size, inside: centeredRect))
                    context.cgContext.restoreGState()
                }

                for shape in page.shapes {
                    drawShape(shape, in: pageRect, context: context.cgContext)
                }
                for note in page.stickyNotes {
                    let noteRect = CGRect(
                        x: pageRect.width * note.x - pageRect.width * 0.125,
                        y: pageRect.height * note.y - pageRect.height * 0.07,
                        width: pageRect.width * 0.25,
                        height: pageRect.height * 0.14
                    )
                    paperColor(note.colorHex).setFill()
                    context.cgContext.fill(noteRect)
                    let attributes: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: max(9, pageRect.width * 0.018)),
                        .foregroundColor: paperColor("#40371F")
                    ]
                    (note.text as NSString).draw(in: noteRect.insetBy(dx: 6, dy: 6), withAttributes: attributes)
                }
                for tape in page.learningTapes {
                    let tapeRect = CGRect(
                        x: pageRect.width * tape.x - pageRect.width * tape.width / 2,
                        y: pageRect.height * tape.y - pageRect.height * tape.height / 2,
                        width: pageRect.width * tape.width,
                        height: max(24, pageRect.height * tape.height)
                    )
                    paperColor(tape.isRevealed ? "#FFF8DF" : tape.colorHex).setFill()
                    context.cgContext.fill(tapeRect)
                    let visibleText = tape.isRevealed ? tape.text : "Antippen zum Aufdecken"
                    let attributes: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: max(8, pageRect.width * 0.014)),
                        .foregroundColor: paperColor("#334257")
                    ]
                    (visibleText as NSString).draw(in: tapeRect.insetBy(dx: 4, dy: 3), withAttributes: attributes)
                }
                for sticker in page.stickers {
                    let stickerRect = CGRect(
                        x: pageRect.width * sticker.x - sticker.size / 2,
                        y: pageRect.height * sticker.y - sticker.size / 2,
                        width: sticker.size,
                        height: sticker.size
                    )
                    UIImage(systemName: sticker.symbol)?
                        .withTintColor(paperColor(sticker.colorHex), renderingMode: .alwaysOriginal)
                        .draw(in: stickerRect)
                }
                for textBox in page.textBoxes {
                    let baseFont = UIFont(name: textBox.fontName, size: textBox.fontSize)
                        ?? UIFont.systemFont(ofSize: textBox.fontSize)
                    var traits = baseFont.fontDescriptor.symbolicTraits
                    if textBox.isBold { traits.insert(.traitBold) }
                    if textBox.isItalic { traits.insert(.traitItalic) }
                    let descriptor = baseFont.fontDescriptor.withSymbolicTraits(traits) ?? baseFont.fontDescriptor
                    let font = UIFont(descriptor: descriptor, size: textBox.fontSize)
                    let paragraph = NSMutableParagraphStyle()
                    switch textBox.alignment {
                    case "center": paragraph.alignment = .center
                    case "trailing": paragraph.alignment = .right
                    default: paragraph.alignment = .left
                    }
                    let attributes: [NSAttributedString.Key: Any] = [
                        .font: font,
                        .foregroundColor: paperColor(textBox.colorHex),
                        .paragraphStyle: paragraph,
                        .underlineStyle: textBox.isUnderlined ? NSUnderlineStyle.single.rawValue : 0,
                        .strikethroughStyle: textBox.isStrikethrough ? NSUnderlineStyle.single.rawValue : 0
                    ]
                    let textRect = CGRect(
                        x: pageRect.width * textBox.x,
                        y: pageRect.height * textBox.y,
                        width: pageRect.width * 0.75,
                        height: pageRect.height * 0.2
                    )
                    (textBox.text as NSString).draw(in: textRect, withAttributes: attributes)
                }
            }
        }

        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(UUID().uuidString).pdf")
        do {
            try pdfData.write(to: outputURL, options: .atomic)
            return outputURL
        } catch {
            errorMessage = "PDF-Export fehlgeschlagen: \(error.localizedDescription)"
            return nil
        }
    }

    func addPage(to notebookID: UUID, templateID: String? = nil, at requestedIndex: Int? = nil) {
        guard let index = notebooks.firstIndex(where: { $0.id == notebookID }) else { return }
        let currentPageCount = UInt32(clamping: notebooks[index].pages.count)
        guard goodnotes_next_page_number(currentPageCount) > currentPageCount else {
            errorMessage = "Dieses Notizbuch hat die maximal unterstützte Seitenzahl erreicht."
            return
        }
        let lastPage = notebooks[index].pages.last
        let pageTemplate = templateID ?? lastPage?.templateID ?? "ruled"
        let page = NotePage(
            templateID: pageTemplate,
            paperFormatID: lastPage?.paperFormatID ?? "A4",
            isLandscape: lastPage?.isLandscape ?? false,
            paperColorHex: lastPage?.paperColorHex ?? "#FFFFFF",
            lineColorHex: lastPage?.lineColorHex ?? "#D5DCE5",
            lineStyle: lastPage?.lineStyle ?? "solid",
            lineWidth: lastPage?.lineWidth ?? 0.5,
            numberLineMinimum: lastPage?.numberLineMinimum ?? -10,
            numberLineMaximum: lastPage?.numberLineMaximum ?? 10,
            numberLineStep: lastPage?.numberLineStep ?? 1,
            numberLineSubdivisions: lastPage?.numberLineSubdivisions ?? 5
        )
        rememberTemplate(pageTemplate)
        let insertionIndex = min(max(requestedIndex ?? notebooks[index].pages.count, 0), notebooks[index].pages.count)
        notebooks[index].pages.insert(page, at: insertionIndex)
        save()
    }

    func duplicatePage(_ pageID: UUID, in notebookID: UUID) -> UUID? {
        guard
            let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
            let pageIndex = notebooks[notebookIndex].pages.firstIndex(where: { $0.id == pageID })
        else {
            errorMessage = "Die Seite zum Duplizieren wurde nicht gefunden."
            return nil
        }
        let copy = duplicatedPage(from: notebooks[notebookIndex].pages[pageIndex])
        notebooks[notebookIndex].pages.insert(copy, at: pageIndex + 1)
        save()
        return copy.id
    }

    func duplicatePages(_ pageIDs: [UUID], in notebookID: UUID) -> [UUID] {
        guard let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }) else {
            errorMessage = "Das Notizbuch wurde für das Duplizieren nicht gefunden."
            return []
        }
        let selectedIDs = Set(pageIDs)
        let copies = notebooks[notebookIndex].pages
            .filter { selectedIDs.contains($0.id) }
            .map { duplicatedPage(from: $0) }
        guard !copies.isEmpty else {
            errorMessage = "Keine ausgewählten Seiten konnten gefunden werden."
            return []
        }
        notebooks[notebookIndex].pages.append(contentsOf: copies)
        save()
        return copies.map(\.id)
    }

    func deletePage(_ pageID: UUID, in notebookID: UUID) {
        guard
            let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
            let pageIndex = notebooks[notebookIndex].pages.firstIndex(where: { $0.id == pageID })
        else {
            errorMessage = "Die Seite konnte nicht gefunden werden."
            return
        }
        guard notebooks[notebookIndex].pages.count > 1 else {
            errorMessage = "Ein Notizbuch muss mindestens eine Seite enthalten."
            return
        }
        notebooks[notebookIndex].pages.remove(at: pageIndex)
        save()
    }

    func deletePages(_ pageIDs: Set<UUID>, in notebookID: UUID) {
        guard let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }) else {
            errorMessage = "Das Notizbuch wurde zum Löschen nicht gefunden."
            return
        }
        let existingIDs = Set(notebooks[notebookIndex].pages.map(\.id))
        let idsToDelete = pageIDs.intersection(existingIDs)
        guard !idsToDelete.isEmpty else {
            errorMessage = "Keine ausgewählten Seiten konnten gefunden werden."
            return
        }
        guard notebooks[notebookIndex].pages.count > idsToDelete.count else {
            errorMessage = "Ein Notizbuch muss mindestens eine Seite enthalten."
            return
        }
        notebooks[notebookIndex].pages.removeAll { idsToDelete.contains($0.id) }
        save()
    }

    func movePages(in notebookID: UUID, from source: IndexSet, to destination: Int) {
        guard let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }) else { return }
        var pages = notebooks[notebookIndex].pages
        let movingPages = source.sorted().compactMap { index in
            pages.indices.contains(index) ? pages[index] : nil
        }
        pages = pages.enumerated().compactMap { source.contains($0.offset) ? nil : $0.element }
        let adjustedDestination = destination - source.filter { $0 < destination }.count
        pages.insert(contentsOf: movingPages, at: min(max(adjustedDestination, 0), pages.count))
        notebooks[notebookIndex].pages = pages
        save()
    }

    func updatePageTemplate(_ pageID: UUID, in notebookID: UUID, templateID: String) {
        guard let page = findPage(pageID, in: notebookID) else {
            errorMessage = "Die Seite wurde nicht gefunden."
            return
        }
        updatePageSettings(
            pageID,
            in: notebookID,
            templateID: templateID,
            paperFormatID: page.paperFormatID,
            isLandscape: page.isLandscape,
            paperColorHex: page.paperColorHex,
            lineColorHex: page.lineColorHex,
            lineStyle: page.lineStyle,
            lineWidth: page.lineWidth
        )
    }

    func updatePageSettings(
        _ pageID: UUID,
        in notebookID: UUID,
        templateID: String,
        paperFormatID: String,
        isLandscape: Bool,
        paperColorHex: String,
        lineColorHex: String,
        lineStyle: String,
        lineWidth: Float,
        numberLineMinimum: Double? = nil,
        numberLineMaximum: Double? = nil,
        numberLineStep: Double? = nil,
        numberLineSubdivisions: Int? = nil
    ) {
        let validNumberLineSettings: Bool
        if let minimum = numberLineMinimum,
           let maximum = numberLineMaximum,
           let step = numberLineStep,
           let subdivisions = numberLineSubdivisions {
            validNumberLineSettings = minimum.isFinite
                && maximum.isFinite
                && step.isFinite
                && minimum >= -1_000_000
                && maximum <= 1_000_000
                && maximum > minimum
                && step > 0
                && (maximum - minimum) / step <= 500
                && (1...20).contains(subdivisions)
        } else {
            validNumberLineSettings = numberLineMinimum == nil
                && numberLineMaximum == nil
                && numberLineStep == nil
                && numberLineSubdivisions == nil
        }
        guard
            PaperTemplate.find(templateID) != nil,
            PaperFormat.find(paperFormatID) != nil,
            isValidColor(paperColorHex),
            isValidColor(lineColorHex),
            Self.lineStyles.contains(lineStyle),
            lineWidth.isFinite,
            (0.1...2.0).contains(lineWidth),
            validNumberLineSettings,
            let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
            let pageIndex = notebooks[notebookIndex].pages.firstIndex(where: { $0.id == pageID })
        else {
            errorMessage = "Blattformat, Vorlage, Farbe oder Linienstärke ist ungültig."
            return
        }
        notebooks[notebookIndex].pages[pageIndex].templateID = templateID
        notebooks[notebookIndex].pages[pageIndex].paperFormatID = paperFormatID
        notebooks[notebookIndex].pages[pageIndex].isLandscape = isLandscape
        notebooks[notebookIndex].pages[pageIndex].paperColorHex = paperColorHex.uppercased()
        notebooks[notebookIndex].pages[pageIndex].lineColorHex = lineColorHex.uppercased()
        notebooks[notebookIndex].pages[pageIndex].lineStyle = lineStyle
        notebooks[notebookIndex].pages[pageIndex].lineWidth = lineWidth
        if let numberLineMinimum { notebooks[notebookIndex].pages[pageIndex].numberLineMinimum = numberLineMinimum }
        if let numberLineMaximum { notebooks[notebookIndex].pages[pageIndex].numberLineMaximum = numberLineMaximum }
        if let numberLineStep { notebooks[notebookIndex].pages[pageIndex].numberLineStep = numberLineStep }
        if let numberLineSubdivisions { notebooks[notebookIndex].pages[pageIndex].numberLineSubdivisions = numberLineSubdivisions }
        save()
    }

    func updatePage(_ pageID: UUID, in notebookID: UUID, drawingData: Data) {
        guard
            let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
            let pageIndex = notebooks[notebookIndex].pages.firstIndex(where: { $0.id == pageID })
        else {
            return
        }
        notebooks[notebookIndex].pages[pageIndex].drawingData = drawingData
        notebooks[notebookIndex].pages[pageIndex].recognizedText = nil
        if !notebooks[notebookIndex].pages[pageIndex].inkLayers.isEmpty {
            notebooks[notebookIndex].pages[pageIndex].inkLayers[0].drawingData = drawingData
        }
        save()
    }

    @MainActor
    func recognizeHandwriting(in notebookID: UUID, pageID: UUID? = nil) async {
        guard let notebook = notebooks.first(where: { $0.id == notebookID }) else {
            errorMessage = "Das Notizbuch wurde für die Handschrifterkennung nicht gefunden."
            return
        }
        let pages = notebook.pages.filter { pageID == nil || $0.id == pageID }
        guard !pages.isEmpty else {
            errorMessage = "Die Seite für die Handschrifterkennung wurde nicht gefunden."
            return
        }

        let inputs = pages.map { page in
            let visibleLayers = page.inkLayers.filter(\.isVisible).map(\.drawingData)
            return (
                id: page.id,
                drawingLayers: visibleLayers.isEmpty && !page.inkLayers.isEmpty
                    ? []
                    : (visibleLayers.isEmpty ? [page.drawingData] : visibleLayers),
                backgroundImageData: page.backgroundImageData
            )
        }
        let results = await Task.detached(priority: .userInitiated) {
            inputs.map { input -> (UUID, String?, String?) in
                do {
                    let pageSize = CGSize(width: 1024, height: 1365)
                    let drawingImages = try input.drawingLayers.map { data -> UIImage in
                        let drawing = try PKDrawing(data: data)
                        return drawing.image(
                            from: CGRect(x: 0, y: 0, width: 768, height: 1024),
                            scale: 1
                        )
                    }
                    let renderer = UIGraphicsImageRenderer(size: pageSize)
                    let image = renderer.image { context in
                        UIColor.white.setFill()
                        context.cgContext.fill(CGRect(origin: .zero, size: pageSize))
                        if let backgroundData = input.backgroundImageData,
                           let background = UIImage(data: backgroundData) {
                            let scale = min(
                                pageSize.width / background.size.width,
                                pageSize.height / background.size.height
                            )
                            let rect = CGRect(
                                x: (pageSize.width - background.size.width * scale) / 2,
                                y: (pageSize.height - background.size.height * scale) / 2,
                                width: background.size.width * scale,
                                height: background.size.height * scale
                            )
                            background.draw(in: rect)
                        }
                        for drawingImage in drawingImages {
                            drawingImage.draw(in: CGRect(origin: .zero, size: pageSize))
                        }
                    }
                    guard let cgImage = image.cgImage else {
                        throw NSError(domain: "NotizraumOCR", code: 1, userInfo: [
                            NSLocalizedDescriptionKey: "Die Seite konnte nicht für die Erkennung vorbereitet werden."
                        ])
                    }
                    let request = VNRecognizeTextRequest()
                    request.recognitionLevel = .accurate
                    request.usesLanguageCorrection = true
                    request.recognitionLanguages = ["de-DE", "en-US"]
                    try VNImageRequestHandler(cgImage: cgImage).perform([request])
                    let text = (request.results ?? [])
                        .compactMap { $0.topCandidates(1).first?.string }
                        .joined(separator: "\n")
                    return (input.id, text, nil)
                } catch {
                    return (input.id, nil, error.localizedDescription)
                }
            }
        }.value

        guard let currentNotebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }) else { return }
        let inputByPageID = Dictionary(uniqueKeysWithValues: inputs.map { ($0.id, $0) })
        var failures: [String] = []
        for (pageID, text, error) in results {
            guard let pageIndex = notebooks[currentNotebookIndex].pages.firstIndex(where: { $0.id == pageID }) else {
                continue
            }
            guard let input = inputByPageID[pageID] else { continue }
            let currentPage = notebooks[currentNotebookIndex].pages[pageIndex]
            let currentLayers = currentPage.inkLayers.filter(\.isVisible).map(\.drawingData)
            let currentDrawingLayers = currentLayers.isEmpty && !currentPage.inkLayers.isEmpty
                ? []
                : (currentLayers.isEmpty ? [currentPage.drawingData] : currentLayers)
            guard currentPage.backgroundImageData == input.backgroundImageData,
                  currentDrawingLayers == input.drawingLayers else {
                continue
            }
            if let text {
                notebooks[currentNotebookIndex].pages[pageIndex].recognizedText = text
            } else if let error {
                failures.append(error)
            }
        }
        save()
        if !failures.isEmpty {
            errorMessage = "Handschrift konnte auf \(failures.count) Seite(n) nicht erkannt werden: \(failures[0])"
        }
    }

    @discardableResult
    func addInkLayer(to pageID: UUID, in notebookID: UUID) -> UUID? {
        guard let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
              let pageIndex = notebooks[notebookIndex].pages.firstIndex(where: { $0.id == pageID }) else {
            errorMessage = "Die Seite für die neue Ebene wurde nicht gefunden."
            return nil
        }
        let nextNumber = notebooks[notebookIndex].pages[pageIndex].inkLayers.count + 1
        let layer = PageInkLayer(name: "Ebene \(nextNumber)")
        notebooks[notebookIndex].pages[pageIndex].inkLayers.append(layer)
        save()
        return layer.id
    }

    func updateInkLayerDrawing(_ layerID: UUID, drawingData: Data, on pageID: UUID, in notebookID: UUID) {
        guard let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
              let pageIndex = notebooks[notebookIndex].pages.firstIndex(where: { $0.id == pageID }),
              let layerIndex = notebooks[notebookIndex].pages[pageIndex].inkLayers.firstIndex(where: { $0.id == layerID }),
              !notebooks[notebookIndex].pages[pageIndex].inkLayers[layerIndex].isLocked else {
            errorMessage = "Ebene wurde nicht gefunden oder ist gesperrt."
            return
        }
        notebooks[notebookIndex].pages[pageIndex].inkLayers[layerIndex].drawingData = drawingData
        notebooks[notebookIndex].pages[pageIndex].recognizedText = nil
        if layerIndex == 0 {
            notebooks[notebookIndex].pages[pageIndex].drawingData = drawingData
        }
        save()
    }

    func updateInkLayer(
        _ layerID: UUID,
        name: String? = nil,
        isVisible: Bool? = nil,
        isLocked: Bool? = nil,
        on pageID: UUID,
        in notebookID: UUID
    ) {
        guard let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
              let pageIndex = notebooks[notebookIndex].pages.firstIndex(where: { $0.id == pageID }),
              let layerIndex = notebooks[notebookIndex].pages[pageIndex].inkLayers.firstIndex(where: { $0.id == layerID }) else {
            errorMessage = "Ebene wurde nicht gefunden."
            return
        }
        if let name {
            let cleanedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleanedName.isEmpty, cleanedName.count <= 40 else {
                errorMessage = "Ebenennamen müssen zwischen 1 und 40 Zeichen lang sein."
                return
            }
            notebooks[notebookIndex].pages[pageIndex].inkLayers[layerIndex].name = cleanedName
        }
        if let isVisible {
            notebooks[notebookIndex].pages[pageIndex].inkLayers[layerIndex].isVisible = isVisible
            notebooks[notebookIndex].pages[pageIndex].recognizedText = nil
        }
        if let isLocked {
            notebooks[notebookIndex].pages[pageIndex].inkLayers[layerIndex].isLocked = isLocked
        }
        save()
    }

    func deleteInkLayer(_ layerID: UUID, on pageID: UUID, in notebookID: UUID) {
        guard let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
              let pageIndex = notebooks[notebookIndex].pages.firstIndex(where: { $0.id == pageID }),
              let layerIndex = notebooks[notebookIndex].pages[pageIndex].inkLayers.firstIndex(where: { $0.id == layerID }) else {
            errorMessage = "Ebene wurde nicht gefunden."
            return
        }
        guard notebooks[notebookIndex].pages[pageIndex].inkLayers.count > 1 else {
            errorMessage = "Mindestens eine Ebene muss erhalten bleiben."
            return
        }
        notebooks[notebookIndex].pages[pageIndex].inkLayers.remove(at: layerIndex)
        notebooks[notebookIndex].pages[pageIndex].drawingData = notebooks[notebookIndex].pages[pageIndex].inkLayers[0].drawingData
        notebooks[notebookIndex].pages[pageIndex].recognizedText = nil
        save()
    }

    func addStickyNote(_ note: PageStickyNote, to pageID: UUID, in notebookID: UUID) {
        guard isValidColor(note.colorHex),
              !note.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              note.text.count <= 1000,
              let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
              let pageIndex = notebooks[notebookIndex].pages.firstIndex(where: { $0.id == pageID }) else {
            errorMessage = "Haftnotiz ist ungültig oder die Seite wurde nicht gefunden."
            return
        }
        notebooks[notebookIndex].pages[pageIndex].stickyNotes.append(note)
        save()
    }

    func moveStickyNote(_ noteID: UUID, x: CGFloat, y: CGFloat, on pageID: UUID, in notebookID: UUID) {
        guard x.isFinite, y.isFinite,
              let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
              let pageIndex = notebooks[notebookIndex].pages.firstIndex(where: { $0.id == pageID }),
              let noteIndex = notebooks[notebookIndex].pages[pageIndex].stickyNotes.firstIndex(where: { $0.id == noteID }) else {
            errorMessage = "Haftnotiz konnte nicht verschoben werden."
            return
        }
        notebooks[notebookIndex].pages[pageIndex].stickyNotes[noteIndex].x = min(max(x, 0.1), 0.9)
        notebooks[notebookIndex].pages[pageIndex].stickyNotes[noteIndex].y = min(max(y, 0.08), 0.9)
        save()
    }

    func addLearningTape(_ tape: PageLearningTape, to pageID: UUID, in notebookID: UUID) {
        guard isValidColor(tape.colorHex),
              !tape.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              tape.text.count <= 1000,
              let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
              let pageIndex = notebooks[notebookIndex].pages.firstIndex(where: { $0.id == pageID }) else {
            errorMessage = "Lern-Tape ist ungültig oder die Seite wurde nicht gefunden."
            return
        }
        notebooks[notebookIndex].pages[pageIndex].learningTapes.append(tape)
        save()
    }

    func toggleLearningTape(_ tapeID: UUID, on pageID: UUID, in notebookID: UUID) {
        guard let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
              let pageIndex = notebooks[notebookIndex].pages.firstIndex(where: { $0.id == pageID }),
              let tapeIndex = notebooks[notebookIndex].pages[pageIndex].learningTapes.firstIndex(where: { $0.id == tapeID }) else {
            errorMessage = "Lern-Tape wurde nicht gefunden."
            return
        }
        notebooks[notebookIndex].pages[pageIndex].learningTapes[tapeIndex].isRevealed.toggle()
        save()
    }

    func addSticker(_ sticker: PageSticker, to pageID: UUID, in notebookID: UUID) {
        let allowedSymbols = ["heart.fill", "sun.max.fill", "cloud.fill", "star.fill", "leaf.fill", "sparkles", "cup.and.saucer.fill", "flower", "rainbow"]
        guard allowedSymbols.contains(sticker.symbol),
              isValidColor(sticker.colorHex),
              (18...120).contains(sticker.size),
              let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
              let pageIndex = notebooks[notebookIndex].pages.firstIndex(where: { $0.id == pageID }) else {
            errorMessage = "Sticker ist ungültig oder die Seite wurde nicht gefunden."
            return
        }
        notebooks[notebookIndex].pages[pageIndex].stickers.append(sticker)
        save()
    }

    func moveSticker(_ stickerID: UUID, x: CGFloat, y: CGFloat, on pageID: UUID, in notebookID: UUID) {
        guard x.isFinite, y.isFinite,
              let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
              let pageIndex = notebooks[notebookIndex].pages.firstIndex(where: { $0.id == pageID }),
              let stickerIndex = notebooks[notebookIndex].pages[pageIndex].stickers.firstIndex(where: { $0.id == stickerID }) else {
            errorMessage = "Sticker konnte nicht verschoben werden."
            return
        }
        notebooks[notebookIndex].pages[pageIndex].stickers[stickerIndex].x = min(max(x, 0.02), 0.98)
        notebooks[notebookIndex].pages[pageIndex].stickers[stickerIndex].y = min(max(y, 0.02), 0.98)
        save()
    }

    func addComment(_ text: String, to pageID: UUID, in notebookID: UUID) {
        let cleanedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedText.isEmpty,
              let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
              let pageIndex = notebooks[notebookIndex].pages.firstIndex(where: { $0.id == pageID }) else {
            errorMessage = "Kommentar ist leer oder die Seite wurde nicht gefunden."
            return
        }
        notebooks[notebookIndex].pages[pageIndex].comments.append(NoteComment(text: cleanedText))
        save()
    }

    func updateComment(_ commentID: UUID, text: String, resolved: Bool? = nil, in pageID: UUID, notebookID: UUID) {
        let cleanedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedText.isEmpty,
              let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
              let pageIndex = notebooks[notebookIndex].pages.firstIndex(where: { $0.id == pageID }),
              let commentIndex = notebooks[notebookIndex].pages[pageIndex].comments.firstIndex(where: { $0.id == commentID }) else {
            errorMessage = "Kommentar konnte nicht aktualisiert werden."
            return
        }
        notebooks[notebookIndex].pages[pageIndex].comments[commentIndex].text = cleanedText
        if let resolved {
            notebooks[notebookIndex].pages[pageIndex].comments[commentIndex].isResolved = resolved
        }
        save()
    }

    func deleteComment(_ commentID: UUID, from pageID: UUID, in notebookID: UUID) {
        guard
            let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
            let pageIndex = notebooks[notebookIndex].pages.firstIndex(where: { $0.id == pageID })
        else {
            errorMessage = "Kommentar-Seite wurde nicht gefunden."
            return
        }
        notebooks[notebookIndex].pages[pageIndex].comments.removeAll { $0.id == commentID }
        save()
    }

    func addTextBox(_ textBox: NoteTextBox, to pageID: UUID, in notebookID: UUID) {
        guard
            isValidColor(textBox.colorHex),
            let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
            let pageIndex = notebooks[notebookIndex].pages.firstIndex(where: { $0.id == pageID })
        else {
            errorMessage = "Text konnte nicht zur Seite hinzugefügt werden."
            return
        }
        notebooks[notebookIndex].pages[pageIndex].textBoxes.append(textBox)
        save()
    }

    func addShape(_ shape: NoteShape, to pageID: UUID, in notebookID: UUID) {
        guard
            ["line", "arrow", "rectangle", "ellipse", "triangle", "diamond", "pentagon", "hexagon", "cube", "cylinder", "cone", "pyramid"].contains(shape.kind),
            isValidColor(shape.colorHex),
            let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
            let pageIndex = notebooks[notebookIndex].pages.firstIndex(where: { $0.id == pageID })
        else {
            errorMessage = "Form konnte nicht zur Seite hinzugefügt werden."
            return
        }
        notebooks[notebookIndex].pages[pageIndex].shapes.append(shape)
        save()
    }

    func updatePageOutlineTitle(_ pageID: UUID, in notebookID: UUID, title: String?) {
        guard
            let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
            let pageIndex = notebooks[notebookIndex].pages.firstIndex(where: { $0.id == pageID })
        else {
            errorMessage = "Die Seite wurde nicht gefunden."
            return
        }
        let trimmedTitle = title?.trimmingCharacters(in: .whitespacesAndNewlines)
        notebooks[notebookIndex].pages[pageIndex].outlineTitle = trimmedTitle?.isEmpty == false ? trimmedTitle : nil
        save()
    }

    func togglePageBookmark(_ pageID: UUID, in notebookID: UUID) {
        guard let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
              let pageIndex = notebooks[notebookIndex].pages.firstIndex(where: { $0.id == pageID }) else {
            errorMessage = "Die Seite für das Lesezeichen wurde nicht gefunden."
            return
        }
        notebooks[notebookIndex].pages[pageIndex].isBookmarked.toggle()
        save()
    }

    func addImage(_ data: Data, to pageID: UUID, in notebookID: UUID) {
        guard
            !data.isEmpty,
            let image = UIImage(data: data),
            image.size.width > 0,
            image.size.height > 0,
            let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
            let pageIndex = notebooks[notebookIndex].pages.firstIndex(where: { $0.id == pageID })
        else {
            errorMessage = "Bild konnte nicht zur Seite hinzugefügt werden."
            return
        }
        var images = notebooks[notebookIndex].pages[pageIndex].imageData ?? []
        images.append(data)
        notebooks[notebookIndex].pages[pageIndex].imageData = images
        notebooks[notebookIndex].pages[pageIndex].imageLayouts.append(
            PageImageLayout(x: 0.32, y: 0.58 + CGFloat((images.count - 1) % 3) * 0.08)
        )
        save()
    }

    func updateImageLayout(
        _ layoutID: UUID,
        x: CGFloat,
        y: CGFloat,
        scale: CGFloat,
        rotationDegrees: CGFloat,
        on pageID: UUID,
        in notebookID: UUID
    ) {
        guard x.isFinite, y.isFinite, scale.isFinite, rotationDegrees.isFinite,
              (0.15...2.5).contains(scale),
              (-360...360).contains(rotationDegrees),
              let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
              let pageIndex = notebooks[notebookIndex].pages.firstIndex(where: { $0.id == pageID }),
              let layoutIndex = notebooks[notebookIndex].pages[pageIndex].imageLayouts.firstIndex(where: { $0.id == layoutID }) else {
            errorMessage = "Bildposition, Größe oder Drehung ist ungültig."
            return
        }
        var layout = notebooks[notebookIndex].pages[pageIndex].imageLayouts[layoutIndex]
        layout.x = min(max(x, 0), 1)
        layout.y = min(max(y, 0), 1)
        layout.scale = scale
        layout.rotationDegrees = rotationDegrees
        notebooks[notebookIndex].pages[pageIndex].imageLayouts[layoutIndex] = layout
        save()
    }

    func deleteImage(_ layoutID: UUID, from pageID: UUID, in notebookID: UUID) {
        guard let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }),
              let pageIndex = notebooks[notebookIndex].pages.firstIndex(where: { $0.id == pageID }),
              let layoutIndex = notebooks[notebookIndex].pages[pageIndex].imageLayouts.firstIndex(where: { $0.id == layoutID }),
              var images = notebooks[notebookIndex].pages[pageIndex].imageData,
              images.indices.contains(layoutIndex) else {
            errorMessage = "Das Bild wurde nicht gefunden."
            return
        }
        images.remove(at: layoutIndex)
        notebooks[notebookIndex].pages[pageIndex].imageData = images
        notebooks[notebookIndex].pages[pageIndex].imageLayouts.remove(at: layoutIndex)
        save()
    }

    @discardableResult
    func addScannedPages(_ images: [Data], to notebookID: UUID) -> UUID? {
        guard !images.isEmpty, images.count <= 100,
              let notebookIndex = notebooks.firstIndex(where: { $0.id == notebookID }) else {
            errorMessage = "Der Scan enthält keine Seiten, zu viele Seiten oder das Notizbuch wurde nicht gefunden."
            return nil
        }

        do {
            let pages = try images.enumerated().map { index, data -> NotePage in
                guard let image = UIImage(data: data), image.size.width > 0, image.size.height > 0 else {
                    throw NSError(domain: "NotizraumScan", code: index + 1, userInfo: [
                        NSLocalizedDescriptionKey: "Scan-Seite \(index + 1) ist kein gültiges Bild."
                    ])
                }
                let longestSide = max(image.size.width, image.size.height)
                let scale = min(1, 2048 / longestSide)
                let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
                let format = UIGraphicsImageRendererFormat()
                format.scale = 1
                format.opaque = true
                let renderer = UIGraphicsImageRenderer(size: size, format: format)
                let normalizedImage = renderer.image { _ in
                    UIColor.white.setFill()
                    UIRectFill(CGRect(origin: .zero, size: size))
                    image.draw(in: CGRect(origin: .zero, size: size))
                }
                guard let normalizedData = normalizedImage.jpegData(compressionQuality: 0.88) else {
                    throw NSError(domain: "NotizraumScan", code: index + 1, userInfo: [
                        NSLocalizedDescriptionKey: "Scan-Seite \(index + 1) konnte nicht verarbeitet werden."
                    ])
                }
                return NotePage(backgroundImageData: normalizedData, templateID: "blank")
            }
            notebooks[notebookIndex].pages.append(contentsOf: pages)
            save()
            return pages.first?.id
        } catch {
            errorMessage = "Gescannte Seiten konnten nicht hinzugefügt werden: \(error.localizedDescription)"
            return nil
        }
    }

    func deleteNotebooks(at offsets: IndexSet) {
        for index in offsets.sorted(by: >) {
            closeNotebook(notebooks[index].id)
            notebooks.remove(at: index)
        }
        save()
    }

    private func findPage(_ pageID: UUID, in notebookID: UUID) -> NotePage? {
        guard let notebook = notebooks.first(where: { $0.id == notebookID }) else { return nil }
        return notebook.pages.first(where: { $0.id == pageID })
    }

    private func duplicatedPage(from page: NotePage) -> NotePage {
        var copy = page
        copy.id = UUID()
        copy.outlineTitle = nil
        copy.comments = []
        copy.audioClips = []
        copy.isBookmarked = false
        return copy
    }

    private func isValidName(_ name: String) -> Bool {
        let bytes = Array(name.utf8)
        return bytes.withUnsafeBufferPointer {
            goodnotes_is_valid_notebook_title($0.baseAddress, $0.count)
        }
    }

    private func isValidColor(_ color: String) -> Bool {
        let bytes = Array(color.utf8)
        return bytes.withUnsafeBufferPointer {
            goodnotes_is_valid_color_hex($0.baseAddress, $0.count)
        }
    }

    private func paperRect(for page: NotePage) -> CGRect {
        let format = PaperFormat.find(page.paperFormatID) ?? PaperFormat(
            id: "A4",
            widthMM: 210,
            heightMM: 297
        )
        let dimensions = format.dimensions(landscape: page.isLandscape)
        let scale: CGFloat = 72 / 25.4
        return CGRect(
            x: 0,
            y: 0,
            width: dimensions.width * scale,
            height: dimensions.height * scale
        )
    }

    private func aspectFit(_ imageSize: CGSize, inside rect: CGRect) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0 else { return rect }
        let scale = min(rect.width / imageSize.width, rect.height / imageSize.height)
        let size = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        return CGRect(
            x: rect.midX - size.width / 2,
            y: rect.midY - size.height / 2,
            width: size.width,
            height: size.height
        )
    }

    private func drawShape(_ shape: NoteShape, in pageRect: CGRect, context: CGContext) {
        let rect = CGRect(
            x: pageRect.width * shape.rect.minX,
            y: pageRect.height * shape.rect.minY,
            width: pageRect.width * shape.rect.width,
            height: pageRect.height * shape.rect.height
        )
        context.saveGState()
        context.setStrokeColor(paperColor(shape.colorHex).cgColor)
        context.setLineWidth(shape.lineWidth)
        switch shape.kind {
        case "line":
            context.move(to: rect.origin)
            context.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        case "arrow":
            context.move(to: rect.origin)
            context.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            context.move(to: CGPoint(x: rect.maxX - 10, y: rect.maxY - 5))
            context.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            context.addLine(to: CGPoint(x: rect.maxX - 5, y: rect.maxY - 10))
        case "ellipse":
            context.addEllipse(in: rect)
        case "triangle", "pyramid":
            context.move(to: CGPoint(x: rect.midX, y: rect.minY))
            context.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            context.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            context.closePath()
            if shape.kind == "pyramid" {
                context.move(to: CGPoint(x: rect.midX, y: rect.minY))
                context.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
                context.move(to: CGPoint(x: rect.minX, y: rect.maxY))
                context.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            }
        case "diamond":
            context.move(to: CGPoint(x: rect.midX, y: rect.minY))
            context.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            context.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            context.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
            context.closePath()
        case "pentagon", "hexagon":
            let sides = shape.kind == "pentagon" ? 5 : 6
            for index in 0..<sides {
                let angle = CGFloat(index) * 2 * .pi / CGFloat(sides) - .pi / 2
                let point = CGPoint(
                    x: rect.midX + cos(angle) * rect.width / 2,
                    y: rect.midY + sin(angle) * rect.height / 2
                )
                if index == 0 { context.move(to: point) } else { context.addLine(to: point) }
            }
            context.closePath()
        case "cube":
            let offset = min(rect.width, rect.height) * 0.22
            let front = rect.insetBy(dx: offset, dy: offset)
            context.addRect(front)
            context.addRect(CGRect(x: rect.minX, y: rect.minY, width: front.width, height: front.height))
            context.move(to: CGPoint(x: front.minX, y: front.minY))
            context.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
            context.move(to: CGPoint(x: front.maxX, y: front.minY))
            context.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            context.move(to: CGPoint(x: front.minX, y: front.maxY))
            context.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            context.move(to: CGPoint(x: front.maxX, y: front.maxY))
            context.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        case "cylinder":
            let capHeight = rect.height * 0.2
            context.addEllipse(in: CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: capHeight * 2))
            context.move(to: CGPoint(x: rect.minX, y: rect.minY + capHeight))
            context.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - capHeight))
            context.move(to: CGPoint(x: rect.maxX, y: rect.minY + capHeight))
            context.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - capHeight))
            context.addEllipse(in: CGRect(x: rect.minX, y: rect.maxY - capHeight * 2, width: rect.width, height: capHeight * 2))
        case "cone":
            context.move(to: CGPoint(x: rect.midX, y: rect.minY))
            context.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - rect.height * 0.15))
            context.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - rect.height * 0.15))
            context.closePath()
            context.addEllipse(in: CGRect(x: rect.minX, y: rect.maxY - rect.height * 0.3, width: rect.width, height: rect.height * 0.3))
        default:
            context.addRect(rect)
        }
        context.strokePath()
        context.restoreGState()
    }

    private func paperColor(_ hex: String) -> UIColor {
        let value = UInt32(hex.dropFirst(), radix: 16) ?? 0xFFFFFF
        return UIColor(
            red: CGFloat((value >> 16) & 0xFF) / 255,
            green: CGFloat((value >> 8) & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255,
            alpha: 1
        )
    }

    private func save() {
        do {
            let data = try JSONEncoder().encode(NotebookLibrary(folders: folders, notebooks: notebooks))
            try data.write(to: fileURL, options: .atomic)
        } catch {
            errorMessage = "Notizbücher konnten nicht gespeichert werden: \(error.localizedDescription)"
        }
    }

    private static func loadIDs(forKey key: String) -> Set<UUID> {
        Set((UserDefaults.standard.stringArray(forKey: key) ?? []).compactMap { UUID(uuidString: $0) })
    }

    private static func isValidAudioFileName(_ fileName: String) -> Bool {
        guard fileName.hasSuffix(".m4a") else { return false }
        return UUID(uuidString: String(fileName.dropLast(4))) != nil
    }

    private func persistFavorites() {
        defaults.set(favoriteNotebookIDs.map(\.uuidString), forKey: "favoriteNotebookIDs")
        defaults.set(favoriteFolderIDs.map(\.uuidString), forKey: "favoriteFolderIDs")
    }

    private func drawPaperTemplate(
        _ template: PaperTemplate,
        page: NotePage,
        in rect: CGRect,
        context: CGContext
    ) {
        guard template.style != 0, template.spacingMM > 0 else { return }

        let dimensions = (PaperFormat.find(page.paperFormatID) ?? PaperFormat(
            id: "A4",
            widthMM: 210,
            heightMM: 297
        )).dimensions(landscape: page.isLandscape)
        let spacing = rect.height * template.spacingMM / dimensions.height
        guard spacing.isFinite, spacing > 0 else { return }

        context.saveGState()
        let lineColor = paperColor(page.lineColorHex)
        context.setLineWidth(CGFloat(page.lineWidth) * 72 / 25.4)
        context.setStrokeColor(lineColor.cgColor)
        context.setFillColor(lineColor.cgColor)
        switch page.lineStyle {
        case "dashed": context.setLineDash(phase: 0, lengths: [5, 3])
        case "dotted": context.setLineDash(phase: 0, lengths: [0, 3])
        case "flowing": context.setLineDash(phase: 0, lengths: [8, 2, 1, 2])
        default: context.setLineDash(phase: 0, lengths: [])
        }

        switch template.style {
        case 1, 5:
            for y in stride(from: spacing, to: rect.height, by: spacing) {
                context.move(to: CGPoint(x: 0, y: y))
                context.addLine(to: CGPoint(x: rect.width, y: y))
            }
            context.strokePath()
        case 2, 7:
            for x in stride(from: spacing, to: rect.width, by: spacing) {
                context.move(to: CGPoint(x: x, y: 0))
                context.addLine(to: CGPoint(x: x, y: rect.height))
            }
            for y in stride(from: spacing, to: rect.height, by: spacing) {
                context.move(to: CGPoint(x: 0, y: y))
                context.addLine(to: CGPoint(x: rect.width, y: y))
            }
            context.strokePath()
        case 6:
            for y in stride(from: spacing, to: rect.height, by: spacing) {
                context.move(to: CGPoint(x: 0, y: y))
                context.addLine(to: CGPoint(x: rect.width, y: y))
            }
            context.move(to: CGPoint(x: rect.width * 0.88, y: 0))
            context.addLine(to: CGPoint(x: rect.width * 0.88, y: rect.height))
            context.strokePath()
        case 8:
            for y in stride(from: spacing, to: rect.height, by: spacing) {
                context.move(to: CGPoint(x: 0, y: y))
                context.addLine(to: CGPoint(x: rect.width, y: y))
            }
            let diagonalSpacing = spacing * 2
            for offset in stride(from: -rect.height, to: rect.width, by: diagonalSpacing) {
                context.move(to: CGPoint(x: offset, y: rect.height))
                context.addLine(to: CGPoint(x: offset + rect.height * 0.577, y: 0))
                context.move(to: CGPoint(x: offset, y: 0))
                context.addLine(to: CGPoint(x: offset + rect.height * 0.577, y: rect.height))
            }
            context.strokePath()
        case 9, 10:
            if template.style == 10 {
                for y in stride(from: spacing, to: rect.height, by: spacing) {
                    context.move(to: CGPoint(x: 0, y: y))
                    context.addLine(to: CGPoint(x: rect.width, y: y))
                }
            }
            for decade in 0..<4 {
                for subdivision in 1...9 {
                    let fraction = (CGFloat(decade) + log10(CGFloat(subdivision))) / 4
                    let x = rect.width * fraction
                    context.move(to: CGPoint(x: x, y: 0))
                    context.addLine(to: CGPoint(x: x, y: rect.height))
                    if template.style == 9 {
                        let y = rect.height * fraction
                        context.move(to: CGPoint(x: 0, y: y))
                        context.addLine(to: CGPoint(x: rect.width, y: y))
                    }
                }
            }
            context.strokePath()
        case 11:
            let minimum = page.numberLineMinimum
            let maximum = page.numberLineMaximum
            let stepValue = page.numberLineStep
            guard minimum.isFinite, maximum.isFinite, stepValue.isFinite,
                  maximum > minimum, stepValue > 0,
                  (maximum - minimum) / stepValue <= 500 else {
                context.restoreGState()
                return
            }
            let left = rect.width * 0.06
            let right = rect.width * 0.94
            let baselineY = rect.height * 0.5
            context.move(to: CGPoint(x: left, y: baselineY))
            context.addLine(to: CGPoint(x: right, y: baselineY))
            context.strokePath()
            let intervalCount = Int((maximum - minimum) / stepValue)
            let subdivisions = min(max(page.numberLineSubdivisions, 1), 20)
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: max(6, rect.width * 0.014)),
                .foregroundColor: lineColor
            ]
            for interval in 0...intervalCount {
                let value = minimum + Double(interval) * stepValue
                let x = left + CGFloat((value - minimum) / (maximum - minimum)) * (right - left)
                context.move(to: CGPoint(x: x, y: baselineY - 5))
                context.addLine(to: CGPoint(x: x, y: baselineY + 5))
                (String(format: "%g", value) as NSString).draw(
                    at: CGPoint(x: x - 8, y: baselineY + 8),
                    withAttributes: attributes
                )
                if interval < intervalCount {
                    for part in 1..<subdivisions {
                        let minorX = x + (right - left) * CGFloat(stepValue / (maximum - minimum)) * CGFloat(part) / CGFloat(subdivisions)
                        context.move(to: CGPoint(x: minorX, y: baselineY - 2))
                        context.addLine(to: CGPoint(x: minorX, y: baselineY + 2))
                    }
                }
            }
            context.strokePath()
        case 12:
            for row in 0..<7 {
                let y = CGFloat(row + 1) * rect.height / 8
                context.move(to: CGPoint(x: 0, y: y))
                context.addLine(to: CGPoint(x: rect.width, y: y))
            }
            for column in 1...3 {
                let x = CGFloat(column) * rect.width / 4
                context.move(to: CGPoint(x: x, y: rect.height / 8))
                context.addLine(to: CGPoint(x: x, y: rect.height))
            }
            context.strokePath()
        case 3:
            let radius: CGFloat = 0.8
            for x in stride(from: spacing, to: rect.width, by: spacing) {
                for y in stride(from: spacing, to: rect.height, by: spacing) {
                    context.fillEllipse(in: CGRect(
                        x: x - radius,
                        y: y - radius,
                        width: radius * 2,
                        height: radius * 2
                    ))
                }
            }
        case 4:
            let staffGap = spacing * 6
            for startY in stride(from: spacing, to: rect.height, by: staffGap) {
                for line in 0..<5 {
                    let y = startY + CGFloat(line) * spacing
                    context.move(to: CGPoint(x: 0, y: y))
                    context.addLine(to: CGPoint(x: rect.width, y: y))
                }
            }
            context.strokePath()
        default:
            break
        }

        if template.leftMarginMM > 0 {
            context.setLineDash(phase: 0, lengths: [])
            context.setStrokeColor(lineColor.cgColor)
            let x = rect.width * template.leftMarginMM / dimensions.width
            context.move(to: CGPoint(x: x, y: 0))
            context.addLine(to: CGPoint(x: x, y: rect.height))
            context.strokePath()
        }

        context.restoreGState()
    }

    private enum PDFImportError: LocalizedError {
        case unreadablePage(Int)
        case imageEncodingFailed(Int)
        case invalidPageSize(Int)

        var errorDescription: String? {
            switch self {
            case .unreadablePage(let page):
                "PDF-Seite \(page) konnte nicht gelesen werden."
            case .imageEncodingFailed(let page):
                "PDF-Seite \(page) konnte nicht verarbeitet werden."
            case .invalidPageSize(let page):
                "PDF-Seite \(page) hat ein ungültiges Format."
            }
        }
    }
}
