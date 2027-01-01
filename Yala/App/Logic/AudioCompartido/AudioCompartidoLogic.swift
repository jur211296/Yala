//
//  AudioCompartidoLogic.swift
//  Yala
//
//  Usar un audio ya grabado (NUEVO-49, card YAL-941): elegido en la hoja de voz o compartido desde otra app. Aquí vive lo
//  que los dos caminos comparten: reconocer un audio, la cola del App Group por la que llega lo compartido, y pasar el
//  archivo a lo mismo que graba `AudioRecorderService` (AAC, 16 kHz, mono) para que la transcripción reciba siempre igual.
//
//  Membership: Yala + YalaShare (exception set en el pbxproj). Sin textos ni tipos de la app: la extensión no los tiene.
//

import AVFoundation
import Foundation
import UniformTypeIdentifiers

/// Por qué un audio no se pudo usar.
nonisolated enum AudioCompartidoError: Error, Equatable {
    /// Dañado, vacío de pistas o en un formato que iOS no abre.
    case noSeLee
    case muyLargo
    /// Menos de lo mínimo que acepta una grabación en vivo.
    case muyCorto
}

/// Un audio listo para transcribir.
nonisolated struct AudioListo: Equatable, Sendable {
    /// M4A (AAC, 16 kHz, mono), como lo que graba la hoja de voz.
    let datos: Data
    let duracion: TimeInterval
    /// La onda del audio entero, de 0 a 1.
    let niveles: [Double]
}

nonisolated enum AudioCompartidoLogic {

    /// El tope de una nota de voz en Yala web (`VOZ_MAX_SEGUNDOS`): la grabación del iPhone no tiene uno propio.
    static let duracionMaxima: TimeInterval = 120
    /// El mínimo de `AudioRecorderService`.
    static let duracionMinima: TimeInterval = 0.5
    /// Dos minutos de WAV sin comprimir ocupan ~23 MB: por encima de esto no es una nota de voz.
    static let bytesMaximos = 50 * 1024 * 1024
    /// Las barras que caben en la onda de la hoja.
    static let barras = 56

    // MARK: - Reconocer

    /// Los que iOS no siempre declara como `public.audio` (las notas de WhatsApp son OGG con Opus dentro).
    private static let identificadoresExtra = ["org.xiph.ogg-audio", "org.xiph.opus", "public.opus-audio"]
    private static let extensiones: Set<String> = [
        "m4a", "mp3", "wav", "aac", "ogg", "oga", "opus", "caf", "aif", "aiff", "flac", "amr",
    ]

    /// Lo que se puede elegir en Archivos.
    static var tiposElegibles: [UTType] {
        [.audio] + identificadoresExtra.compactMap { UTType($0) }.filter { !$0.conforms(to: .audio) }
    }

    static func esAudio(identificador: String) -> Bool {
        if identificadoresExtra.contains(identificador) { return true }
        return UTType(identificador)?.conforms(to: .audio) ?? false
    }

    static func esAudio(_ url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        if extensiones.contains(ext) { return true }
        return UTType(filenameExtension: ext)?.conforms(to: .audio) ?? false
    }

    /// El tipo de audio que ofrece un adjunto compartido, o `nil` si no trae ninguno.
    static func tipoDeAudio(entre identificadores: [String]) -> String? {
        identificadores.first(where: esAudio(identificador:))
    }

    // MARK: - El nombre que se enseña

    /// Un nombre larguísimo no empuja la hoja: se corta por el medio y conserva la extensión.
    static func nombreCorto(_ nombre: String, maximo: Int = 30) -> String {
        guard nombre.count > maximo, maximo > 4 else { return nombre }
        let cola = maximo / 3
        return "\(nombre.prefix(maximo - cola - 1))…\(nombre.suffix(cola))"
    }

    // MARK: - Pasar a lo que espera la transcripción

    /// Abre el archivo, comprueba su tamaño y su duración y lo convierte. Trabaja en disco y tarda: fuera del hilo principal.
    @concurrent
    static func preparar(_ url: URL) async throws -> AudioListo {
        try convertir(url)
    }

    static func convertir(_ url: URL) throws -> AudioListo {
        let bytes: Int
        do {
            bytes = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        } catch {
            throw AudioCompartidoError.noSeLee
        }
        guard bytes > 0 else { throw AudioCompartidoError.noSeLee }
        guard bytes <= bytesMaximos else { throw AudioCompartidoError.muyLargo }

        let entrada: AVAudioFile
        do {
            entrada = try abrir(url)
        } catch {
            #if DEBUG
            print("AudioCompartidoLogic: Error opening audio: \(error)")
            #endif
            throw AudioCompartidoError.noSeLee
        }
        let origen = entrada.processingFormat
        // La duración declarada corta pronto lo que ya se sabe largo; algún OGG declara cero, así que no decide sola.
        guard Double(entrada.length) / origen.sampleRate <= duracionMaxima + 0.5 else { throw AudioCompartidoError.muyLargo }

        let salida = FileManager.default.temporaryDirectory.appendingPathComponent("audio_\(UUID().uuidString).m4a")
        defer { borrar(salida) }
        let medido: (segundos: TimeInterval, niveles: [Double])
        do {
            medido = try escribir(entrada, en: salida)
        } catch let error as AudioCompartidoError {
            throw error
        } catch {
            #if DEBUG
            print("AudioCompartidoLogic: Error converting audio: \(error)")
            #endif
            throw AudioCompartidoError.noSeLee
        }
        guard medido.segundos > 0 else { throw AudioCompartidoError.noSeLee }
        guard medido.segundos >= duracionMinima else { throw AudioCompartidoError.muyCorto }
        do {
            return AudioListo(
                datos: try Data(contentsOf: salida), duracion: medido.segundos,
                niveles: resumir(medido.niveles, en: barras))
        } catch {
            throw AudioCompartidoError.noSeLee
        }
    }

    /// iOS se fía de la extensión: un WAV llamado «.ogg» no abre, y el mismo archivo sin extensión sí. Un audio reenviado
    /// llega mal nombrado, así que si falla se prueba sin ella.
    private static func abrir(_ url: URL) throws -> AVAudioFile {
        do {
            return try AVAudioFile(forReading: url)
        } catch {
            let sinExtension = FileManager.default.temporaryDirectory.appendingPathComponent("audio_\(UUID().uuidString)")
            try FileManager.default.copyItem(at: url, to: sinExtension)
            // Borrarlo con el archivo abierto no corta la lectura.
            defer { borrar(sinExtension) }
            return try AVAudioFile(forReading: sinExtension)
        }
    }

    /// El archivo de salida se cierra al volver (`AVAudioFile` escribe su cabecera al soltarse): leerlo antes daría un M4A
    /// a medias.
    private static func escribir(_ entrada: AVAudioFile, en salida: URL) throws -> (segundos: TimeInterval, niveles: [Double]) {
        let origen = entrada.processingFormat
        let archivo = try AVAudioFile(forWriting: salida, settings: [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 16000,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
        ])
        let destino = archivo.processingFormat
        guard let conversor = AVAudioConverter(from: origen, to: destino),
              let leido = AVAudioPCMBuffer(pcmFormat: origen, frameCapacity: 8192),
              let convertido = AVAudioPCMBuffer(pcmFormat: destino, frameCapacity: 1600)
        else { throw AudioCompartidoError.noSeLee }
        conversor.downmix = true

        var niveles: [Double] = []
        var tramas: AVAudioFramePosition = 0
        var falloDeLectura: Error?
        while true {
            var falloDeConversion: NSError?
            let estado = conversor.convert(to: convertido, error: &falloDeConversion) { _, senal in
                do {
                    leido.frameLength = 0
                    try entrada.read(into: leido)
                } catch {
                    // Al final de un archivo con la duración mal declarada, leer lanza en vez de devolver cero: se decide
                    // abajo, según lo ya leído.
                    falloDeLectura = error
                }
                guard falloDeLectura == nil, leido.frameLength > 0 else {
                    senal.pointee = .endOfStream
                    return nil
                }
                senal.pointee = .haveData
                return leido
            }
            if let falloDeConversion { throw falloDeConversion }
            if convertido.frameLength > 0 {
                tramas += AVAudioFramePosition(convertido.frameLength)
                guard Double(tramas) / destino.sampleRate <= duracionMaxima + 0.5 else { throw AudioCompartidoError.muyLargo }
                niveles.append(nivel(convertido))
                try archivo.write(from: convertido)
            }
            if estado == .endOfStream || estado == .error { break }
        }
        if tramas == 0, let falloDeLectura { throw falloDeLectura }
        return (Double(tramas) / destino.sampleRate, niveles)
    }

    /// La fuerza media de un tramo, con la misma escala que el medidor del micro (-50 dB es silencio de sala).
    private static func nivel(_ buffer: AVAudioPCMBuffer) -> Double {
        guard let muestras = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return 0 }
        var suma: Float = 0
        for i in 0..<Int(buffer.frameLength) { suma += muestras[i] * muestras[i] }
        let media = (suma / Float(buffer.frameLength)).squareRoot()
        guard media > 0 else { return 0 }
        return Double(min(1, max(0, (20 * log10(media) + 50) / 50)))
    }

    /// Los niveles de todo el audio en `cuantos` barras (el más alto de cada tramo). Con menos niveles que barras, se repiten.
    static func resumir(_ niveles: [Double], en cuantos: Int) -> [Double] {
        guard !niveles.isEmpty, cuantos > 0 else { return [] }
        return (0..<cuantos).map { barra in
            let desde = barra * niveles.count / cuantos
            let hasta = max(desde + 1, (barra + 1) * niveles.count / cuantos)
            return niveles[desde..<min(hasta, niveles.count)].max() ?? 0
        }
    }

    static func borrar(_ url: URL) {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            #if DEBUG
            print("AudioCompartidoLogic: Error removing file: \(error)")
            #endif
        }
    }
}

// MARK: - La cola de lo compartido

/// Los audios que la extensión de compartir deja para la app, en `PendingAudio/` del App Group. Aparte de `PendingImages/`
/// a propósito: la recuperación de fotos y PDF no se entera. El nombre original va dentro del nombre del fichero, porque la
/// hoja lo enseña.
nonisolated enum AudioCompartidoCola {

    private static let separador = "__"
    /// Sin esto a la vista, la app no lee un audio a medio copiar.
    private static let sufijoParcial = ".part"

    static func carpeta(en contenedor: URL) -> URL {
        contenedor.appendingPathComponent("PendingAudio", isDirectory: true)
    }

    static func nombreEnCola(original: String, id: String = UUID().uuidString) -> String {
        let limpio = original.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        // Un nombre de fichero admite 255 bytes, y un emoji ocupa varios.
        return id + separador + AudioCompartidoLogic.nombreCorto(limpio, maximo: 50)
    }

    /// El nombre con el que se compartió.
    static func nombreOriginal(_ url: URL) -> String {
        let nombre = url.lastPathComponent
        guard let corte = nombre.range(of: separador) else { return nombre }
        return String(nombre[corte.upperBound...])
    }

    @discardableResult
    static func guardar(_ origen: URL, nombre: String, en contenedor: URL) throws -> URL {
        let directorio = carpeta(en: contenedor)
        let final = directorio.appendingPathComponent(nombreEnCola(original: nombre))
        let parcial = directorio.appendingPathComponent(final.lastPathComponent + sufijoParcial)
        try FileManager.default.createDirectory(at: directorio, withIntermediateDirectories: true)
        do {
            try FileManager.default.copyItem(at: origen, to: parcial)
            try FileManager.default.moveItem(at: parcial, to: final)
        } catch {
            AudioCompartidoLogic.borrar(parcial)
            throw error
        }
        return final
    }

    /// Lo que espera, lo último compartido primero.
    static func pendientes(en contenedor: URL) -> [URL] {
        fechados(en: contenedor).filter { $0.url.pathExtension != "part" }.sorted { $0.fecha > $1.fecha }.map(\.url)
    }

    /// Retira todo, o solo lo que lleva más de `edad` segundos esperando.
    static func vaciar(en contenedor: URL, masViejoQue edad: TimeInterval? = nil, ahora: Date = .now) {
        for item in fechados(en: contenedor) {
            if let edad, ahora.timeIntervalSince(item.fecha) < edad { continue }
            AudioCompartidoLogic.borrar(item.url)
        }
    }

    private static func fechados(en contenedor: URL) -> [(url: URL, fecha: Date)] {
        let directorio = carpeta(en: contenedor)
        guard FileManager.default.fileExists(atPath: directorio.path) else { return [] }
        do {
            // `addedToDirectoryDateKey` y no la de creación: copiar un archivo conserva la fecha en que se grabó, y una nota
            // de voz de ayer parecería caducada al llegar.
            return try FileManager.default.contentsOfDirectory(
                at: directorio, includingPropertiesForKeys: [.addedToDirectoryDateKey], options: .skipsHiddenFiles
            ).map { url in
                let fecha = try url.resourceValues(forKeys: [.addedToDirectoryDateKey]).addedToDirectoryDate
                return (url, fecha ?? .now)
            }
        } catch {
            #if DEBUG
            print("AudioCompartidoCola: Error listing pending audio: \(error)")
            #endif
            return []
        }
    }
}
