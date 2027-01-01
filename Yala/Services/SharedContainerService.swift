import Foundation

/// Service for accessing the shared App Group container
/// Used for communication between the main app and Share Extension
enum SharedContainerService {

    /// App Group identifier read from Info.plist (set via Build Settings)
    /// Falls back to production value for migration safety
    nonisolated static var appGroupIdentifier: String {
        Bundle.main.object(forInfoDictionaryKey: "APP_GROUP_IDENTIFIER") as? String
            ?? "group.com.jurgenschmidt.yala"
    }

    /// URL to the shared container directory
    static var containerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupIdentifier)
    }

    /// Directory for pending shared images
    static var pendingImagesURL: URL? {
        containerURL?.appendingPathComponent("PendingImages", isDirectory: true)
    }

    /// Creates the pending images directory if it doesn't exist
    static func ensurePendingImagesDirectory() {
        guard let url = pendingImagesURL else { return }
        do {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        } catch {
            #if DEBUG
            print("SharedContainerService: Error creating pending images directory: \(error)")
            #endif
        }
    }

    /// Returns all pending image URLs, ordenadas por fecha de creación DESCENDENTE
    /// (más reciente primero). `contentsOfDirectory` no garantiza orden, así que sin este
    /// sort `.first` elegiría una imagen arbitraria cuando hay 2+ pendientes — la
    /// recuperación debe presentar la ÚLTIMA compartida.
    static func pendingImageURLs() -> [URL] {
        guard let url = pendingImagesURL else { return [] }
        do {
            let contents = try FileManager.default.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: [.creationDateKey],
                options: .skipsHiddenFiles
            )
            // `.pdf`: un PDF soltado en el iPad se guarda tal cual y la hoja lo trocea (`ReceiptDropHandler`).
            let images = contents.filter { ["jpg", "png", "pdf"].contains($0.pathExtension.lowercased()) }
            let dated = images.map { imageURL -> (url: URL, date: Date) in
                let date = (try? imageURL.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
                return (imageURL, date)
            }
            return orderByCreationDescending(dated)
        } catch {
            #if DEBUG
            print("SharedContainerService: Error listing pending images: \(error)")
            #endif
            return []
        }
    }

    /// Pure-logic testeable del orden de `pendingImageURLs`: más reciente primero.
    static func orderByCreationDescending(_ items: [(url: URL, date: Date)]) -> [URL] {
        items.sorted { $0.date > $1.date }.map(\.url)
    }

    /// Las fotos de la tanda de `url` que siguen en `PendingImages/`, en su orden (`SharedImageBatch`). Un fichero sin
    /// tanda —un recibo soltado en el iPad, o lo guardado por una extensión anterior— es una tanda de uno.
    static func pendingImageBatch(containing url: URL) -> [URL] {
        SharedImageBatch.batch(containing: url, among: pendingImageURLs())
    }

    /// Retira la tanda entera de `url`. La usa la puerta Pro: si quedara alguna, la recuperación del arranque volvería a
    /// enseñar el aviso por ella.
    static func removePendingImageBatch(containing url: URL) {
        for member in pendingImageBatch(containing: url) where FileManager.default.fileExists(atPath: member.path) {
            removePendingImage(at: member)
        }
    }

    /// Removes a processed image
    static func removePendingImage(at url: URL) {
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            #if DEBUG
            print("SharedContainerService: Error removing pending image: \(error)")
            #endif
        }
    }

    /// Removes pending images older than the given age in seconds
    static func clearOldPendingImages(olderThan maxAge: TimeInterval) {
        guard let url = pendingImagesURL else { return }
        let contents: [URL]
        do {
            contents = try FileManager.default.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: [.creationDateKey],
                options: .skipsHiddenFiles
            )
        } catch {
            #if DEBUG
            print("SharedContainerService: Error listing pending images for cleanup: \(error)")
            #endif
            return
        }
        let cutoff = Date.now.addingTimeInterval(-maxAge)
        for fileURL in contents {
            guard let values = try? fileURL.resourceValues(forKeys: [.creationDateKey]),
                  let created = values.creationDate,
                  created < cutoff else { continue }
            do {
                try FileManager.default.removeItem(at: fileURL)
            } catch {
                #if DEBUG
                print("SharedContainerService: Error removing old image \(fileURL.lastPathComponent): \(error)")
                #endif
            }
        }
    }

    // MARK: - Audios compartidos (YAL-941)

    /// Los audios que dejó la extensión de compartir, el último primero.
    static func pendingAudioURLs() -> [URL] {
        guard let containerURL else { return [] }
        return AudioCompartidoCola.pendientes(en: containerURL)
    }

    static func emptyPendingAudio(olderThan maxAge: TimeInterval? = nil) {
        guard let containerURL else { return }
        AudioCompartidoCola.vaciar(en: containerURL, masViejoQue: maxAge)
    }
}
