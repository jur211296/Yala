//
//  AudioYaGrabadoTests.swift
//  YalaTests
//
//  Usar un audio ya grabado (NUEVO-49, card YAL-941): qué se reconoce como audio, qué se rechaza y con qué mensaje, y que
//  lo elegido en la hoja de voz y lo compartido desde otra app llegan al mismo punto.
//

import AVFoundation
import Foundation
import Testing
@testable import Yala

@Suite("Audio ya grabado")
struct AudioYaGrabadoTests {

    /// Un tono sintético de 1 s en OGG con Opus, el formato de las notas de voz de WhatsApp.
    private static let opus = "T2dnUwACAAAAAAAAAAAPlNuYAAAAAPk7nDMBE09wdXNIZWFkAQE4AYC7AAAAAABPZ2dTAAAAAAAAAAAAAA+U25gBAAAA7RGhCAE8T3B1c1RhZ3MMAAAATGF2ZjYzLjEuMTAyAQAAABwAAABlbmNvZGVyPUxhdmM2My4xLjEwMiBsaWJvcHVzT2dnUwAAgLsAAAAAAAAPlNuYAgAAAB1P+zgyGRUUEhISEhISExIVERMSExIREBIQEBMPExITExEREREREREREhIREREREhERERESERIIgogz96Hqh//ZcUfUxeGN8ZL+GiGoQZigCKCyOyY0PzmSK3JByZSuW3ptg+BACJyMPlC/NlCHIAy5XX+iRAt1ioAInIw+UL82UIhmjAf3R8KezjAInIw+UL82UIm0YFA4WVEzvlsInI+rMAvSEfChkUnvpUCQnoAInI+rMAvSEfChg3ush/klzoAInI+rMAvSEgd9KXAnVxxK0rgInI+rMAvSEgd+HtgNI0jAirAInIw+UL9fqj9CWeLBmDTo2qMwCJyMPlC/X6o+t1SQ9/JGk1zoCJyMPlC/X6o/zZsq2/xQiChG0bGACJyPqzAL0hIHfSQfDdtW4FwInIw+UL9fqj/Neo5eea3vgIFQCJyMPlC/X6o+qQI8wTSuNezACJyMPlC/X6o+uBmWXU3i90AMrAicj6swC9ISB3s+nhT/4iusIAicjD5Qv1+qP780uQcN1PPMCJyPqzAL0hHwoYFfze8ghgicjD5QvzZQibRcVNLhScTQ8Aicj6swC9ISB30fLbyWAsAInIw+UL/JtiQxInDSQ49KCJyMPlC/X6o/zYtHjwnwpQEInAicjJbMnWD6RfcCKasGIAidVegbMTCQM0mjGhyzlixrqLgInVXoGzEwkDNJjJYfn3m82IIInVXoGzEwkDNMI9fEg5gB6aQwCJ1V6BsxMJAzSa2wxKkUxKnmwAg4HshhPjGnIkdj1CtZF37QCDgeyGE+FyunfFDvjG8vNq8IOB7IYT4XK6d8UO+Mby82rwg4HshhPhcrp3xQ74xvLzavCDgeyGE+FyunfFDvjG8vNq8IOB7IYT4XK6d8UO+Mby82rwg4HshhPhcrp3xQ74xvLzavCDgeyGE+FyunfFDvjG8vNq8IOB7IYT4XK6d8UO+Mby825+AIOB7IYT4ZI28BSw7QjsLTQ8AIOB7IYT5otAFYxEYA+0l7+Ag4HshhPf42G0of+KOogrWBCDgeyGE+GFxlfGVh3zcGYCwIOB7IYT41I9uMit4OemXWkQg4HshhPjFPzuhdLtAkXl6yrAg4HshhPmi0AVjERgD7SXv4CDgeyGE9/jYbSh/4o6iCtYEIOB7IYTzsP7cE2nwzwM79QAg4HshhPhhZqPA9FM8uRzJBCDgeyGE9yoCQ6tgigFlPsxJVCDgeyGE+GF7rm5LMZTYvO+AIOB7IYT4xT87oXS7QJF5esqxPZ2dTAAS4vAAAAAAAAA+U25gDAAAAAMvS/AESCAYDcKRnkIVGPA7Ohg/bqBWA"

    private func carpetaTemporal() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("audio-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func tono(_ segundos: TimeInterval, en carpeta: URL, nombre: String = "tono.wav") throws -> URL {
        let url = carpeta.appendingPathComponent(nombre)
        try UITestSharedAudioStage.escribirTono(en: url, segundos: segundos, frecuencia: 44100)
        return url
    }

    private static let raiz = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private static func codigo(_ ruta: String) throws -> String {
        try String(contentsOf: raiz.appendingPathComponent(ruta), encoding: .utf8)
    }

    // MARK: - Reconocer

    @Test(arguments: ["m4a", "MP3", "wav", "aac", "ogg", "opus", "caf", "flac"])
    func porExtension_esAudio(_ ext: String) {
        #expect(AudioCompartidoLogic.esAudio(URL(fileURLWithPath: "/tmp/nota.\(ext)")))
    }

    @Test(arguments: ["jpg", "pdf", "docx", "txt", "mov", ""])
    func porExtension_noEsAudio(_ ext: String) {
        #expect(!AudioCompartidoLogic.esAudio(URL(fileURLWithPath: "/tmp/nota.\(ext)")))
    }

    @Test func porTipo_eligeElDeAudioEntreLosQueOfreceElAdjunto() {
        #expect(AudioCompartidoLogic.tipoDeAudio(entre: ["public.file-url", "com.apple.m4a-audio"]) == "com.apple.m4a-audio")
        #expect(AudioCompartidoLogic.tipoDeAudio(entre: ["org.xiph.ogg-audio"]) == "org.xiph.ogg-audio")
        #expect(AudioCompartidoLogic.tipoDeAudio(entre: ["public.jpeg", "com.adobe.pdf", "public.plain-text"]) == nil)
    }

    // MARK: - Convertir

    @Test func unWav_saleEnM4aComoLoGrabado_conSuDuracionYSuOnda() throws {
        let carpeta = try carpetaTemporal()
        defer { AudioCompartidoLogic.borrar(carpeta) }
        let listo = try AudioCompartidoLogic.convertir(tono(3, en: carpeta))
        #expect(abs(listo.duracion - 3) < 0.2)
        #expect(listo.niveles.count == AudioCompartidoLogic.barras)
        #expect((listo.niveles.max() ?? 0) > 0.3, "La onda sale plana")

        let salida = carpeta.appendingPathComponent("salida.m4a")
        try listo.datos.write(to: salida)
        let leido = try AVAudioFile(forReading: salida)
        #expect(leido.fileFormat.sampleRate == 16000)
        #expect(leido.fileFormat.channelCount == 1)
        #expect(abs(Double(leido.length) / 16000 - 3) < 0.3)
    }

    @Test func unaNotaDeWhatsApp_oggConOpus_seLee() throws {
        let carpeta = try carpetaTemporal()
        defer { AudioCompartidoLogic.borrar(carpeta) }
        let url = carpeta.appendingPathComponent("PTT-20261230-WA0001.opus")
        try #require(Data(base64Encoded: Self.opus)).write(to: url)
        let listo = try AudioCompartidoLogic.convertir(url)
        #expect(abs(listo.duracion - 1) < 0.2)
        #expect(!listo.datos.isEmpty)
    }

    @Test func unAudioConLaExtensionEquivocada_seLeeIgual() throws {
        let carpeta = try carpetaTemporal()
        defer { AudioCompartidoLogic.borrar(carpeta) }
        let malNombrado = carpeta.appendingPathComponent("nota.ogg")
        try FileManager.default.copyItem(at: tono(2, en: carpeta), to: malNombrado)
        let listo = try AudioCompartidoLogic.convertir(malNombrado)
        #expect(abs(listo.duracion - 2) < 0.2)
    }

    // MARK: - Rechazar, con su mensaje

    @Test func loQueNoEsUnAudio_seRechaza() throws {
        let carpeta = try carpetaTemporal()
        defer { AudioCompartidoLogic.borrar(carpeta) }
        let falso = carpeta.appendingPathComponent("nota.m4a")
        try Data("esto no es un audio".utf8).write(to: falso)
        #expect(throws: AudioCompartidoError.noSeLee) { try AudioCompartidoLogic.convertir(falso) }
        let vacio = carpeta.appendingPathComponent("vacio.ogg")
        try Data().write(to: vacio)
        #expect(throws: AudioCompartidoError.noSeLee) { try AudioCompartidoLogic.convertir(vacio) }
        #expect(throws: AudioCompartidoError.noSeLee) {
            try AudioCompartidoLogic.convertir(carpeta.appendingPathComponent("no-existe.mp3"))
        }
    }

    @Test func demasiadoLargoOCorto_seRechaza() throws {
        let carpeta = try carpetaTemporal()
        defer { AudioCompartidoLogic.borrar(carpeta) }
        let largo = try tono(AudioCompartidoLogic.duracionMaxima + 5, en: carpeta, nombre: "largo.wav")
        #expect(throws: AudioCompartidoError.muyLargo) { try AudioCompartidoLogic.convertir(largo) }
        let corto = try tono(0.2, en: carpeta, nombre: "corto.wav")
        #expect(throws: AudioCompartidoError.muyCorto) { try AudioCompartidoLogic.convertir(corto) }
    }

    @Test func cadaRechazo_tieneSuFallo_yNoReintentaElMismoAudio() {
        #expect(VoiceEntryFlowLogic.failure(for: AudioCompartidoError.noSeLee) == .audioUnreadable)
        #expect(VoiceEntryFlowLogic.failure(for: AudioCompartidoError.muyLargo) == .audioTooLong)
        #expect(VoiceEntryFlowLogic.failure(for: AudioCompartidoError.muyCorto) == .noVoice)
        #expect(!VoiceEntryFailure.audioUnreadable.retriesSameAudio)
        #expect(!VoiceEntryFailure.audioTooLong.retriesSameAudio)
    }

    // MARK: - La cola de lo compartido

    @Test func loCompartido_conservaSuNombre_yLoUltimoVaPrimero() throws {
        let contenedor = try carpetaTemporal()
        defer { AudioCompartidoLogic.borrar(contenedor) }
        let origen = try tono(1, en: contenedor)
        #expect(AudioCompartidoCola.pendientes(en: contenedor).isEmpty)
        let primero = try AudioCompartidoCola.guardar(origen, nombre: "Nota de voz.ogg", en: contenedor)
        Thread.sleep(forTimeInterval: 1.1)
        let segundo = try AudioCompartidoCola.guardar(origen, nombre: "a/b:c.m4a", en: contenedor)
        #expect(AudioCompartidoCola.nombreOriginal(primero) == "Nota de voz.ogg")
        #expect(AudioCompartidoCola.nombreOriginal(segundo) == "a-b-c.m4a")
        #expect(AudioCompartidoCola.pendientes(en: contenedor).map(\.lastPathComponent)
                == [segundo.lastPathComponent, primero.lastPathComponent])
    }

    /// Copiar conserva la fecha en que se grabó: una nota vieja recién compartida no puede darse por caducada.
    @Test func unaNotaGrabadaHaceDias_recienCompartida_noCaduca() throws {
        let contenedor = try carpetaTemporal()
        defer { AudioCompartidoLogic.borrar(contenedor) }
        let origen = try tono(1, en: contenedor)
        try FileManager.default.setAttributes(
            [.creationDate: Date.now.addingTimeInterval(-5 * 86400)], ofItemAtPath: origen.path)
        try AudioCompartidoCola.guardar(origen, nombre: "vieja.m4a", en: contenedor)
        AudioCompartidoCola.vaciar(en: contenedor, masViejoQue: 86400)
        #expect(AudioCompartidoCola.pendientes(en: contenedor).count == 1)
        AudioCompartidoCola.vaciar(en: contenedor, masViejoQue: 86400, ahora: .now.addingTimeInterval(2 * 86400))
        #expect(AudioCompartidoCola.pendientes(en: contenedor).isEmpty)
    }

    @Test func unAudioAMedioCopiar_noSeVe() throws {
        let contenedor = try carpetaTemporal()
        defer { AudioCompartidoLogic.borrar(contenedor) }
        let carpeta = AudioCompartidoCola.carpeta(en: contenedor)
        try FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
        try Data("x".utf8).write(to: carpeta.appendingPathComponent("id__nota.ogg.part"))
        #expect(AudioCompartidoCola.pendientes(en: contenedor).isEmpty)
        AudioCompartidoCola.vaciar(en: contenedor)
        #expect(try FileManager.default.contentsOfDirectory(atPath: carpeta.path).isEmpty)
    }

    @Test func unNombreLargo_seCortaPorElMedio_yConservaLaExtension() {
        let corto = AudioCompartidoLogic.nombreCorto("Grabación de la reunión del martes por la tarde.m4a")
        #expect(corto.count == 30)
        #expect(corto.hasSuffix(".m4a"))
        #expect(AudioCompartidoLogic.nombreCorto("Nota.ogg") == "Nota.ogg")
    }

    // MARK: - Los dos caminos llegan al mismo punto

    /// Elegido y compartido pasan por `leerCopia`, y de ahí a `processAudio`, el camino de lo grabado en vivo.
    @Test func elegidoYCompartido_siguenElMismoCaminoQueLoGrabado() throws {
        let hoja = try Self.codigo("Yala/App/Views/Voice/VoiceRecordingView.swift")
        #expect(hoja.components(separatedBy: "leerCopia(de: url").count == 3, "Dos entradas: la elegida y la compartida")
        #expect(hoja.contains("await processAudio(listo.datos)"))
        #expect(hoja.contains(".onAppear(perform: leerLoCompartido)"))
    }

    @Test func elAvisoDelAudioCompartido_vaAlPanel_sobreviveAlArranque_yNoSeRepite() throws {
        let url = URL(fileURLWithPath: "/tmp/PendingAudio/id__nota.ogg")
        let intent = RouterIntent.presentSharedAudio(url)
        #expect(intent.handler == .panel)
        #expect(intent.id == "sharedAudio:id__nota.ogg")
        let guardado = try #require(DeferredIntentBufferLogic.serialize(intent))
        #expect(DeferredIntentBufferLogic.deserialize(guardado, fileExists: { _ in true }) == intent)
        #expect(DeferredIntentBufferLogic.deserialize(guardado, fileExists: { _ in false }) == nil)
        #expect(EntryReadinessLogic.waitsForBootstrap(host: "shared-audio", isInitialized: false))
    }

    // MARK: - La puerta Pro

    @MainActor
    @Test func retenidoEnLaPuertaPro_comprarLoEntrega_yCerrarLoDescarta() throws {
        let carpeta = try carpetaTemporal()
        defer { AudioCompartidoLogic.borrar(carpeta) }
        let nota = try tono(1, en: carpeta)
        SharedAudioProGateHold.hold(nota)
        #expect(SharedAudioProGateHold.takeForUnlock() == nota)
        #expect(!SharedAudioProGateHold.isHolding)
        #expect(FileManager.default.fileExists(atPath: nota.path))

        SharedAudioProGateHold.hold(nota)
        SharedAudioProGateHold.discard()
        #expect(!SharedAudioProGateHold.isHolding)
        #expect(!FileManager.default.fileExists(atPath: nota.path))
    }

    // MARK: - La extensión

    @Test func laExtension_apareceConAudio_sinDejarFotosNiPDF() throws {
        let datos = try Data(contentsOf: Self.raiz.appendingPathComponent("YalaShare/Info.plist"))
        let plist = try #require(try PropertyListSerialization.propertyList(from: datos, format: nil) as? [String: Any])
        let atributos = (plist["NSExtension"] as? [String: Any])?["NSExtensionAttributes"] as? [String: Any]
        let regla = try #require(atributos?["NSExtensionActivationRule"] as? String)
        for tipo in ["public.audio", "org.xiph.ogg-audio", "public.image", "com.adobe.pdf"] {
            #expect(regla.contains("UTI-CONFORMS-TO \"\(tipo)\""), "\(tipo) no está en la regla")
        }

        func activa(_ tipos: [[String]]) -> Bool {
            let adjuntos = tipos.map { ["registeredTypeIdentifiers": $0] }
            return NSPredicate(format: regla).evaluate(with: ["extensionItems": [["attachments": adjuntos]]])
        }
        #expect(activa([["com.apple.m4a-audio"]]))
        #expect(activa([["org.xiph.ogg-audio"]]))
        #expect(activa([["public.jpeg"]]))
        #expect(activa([["com.adobe.pdf"]]))
        #expect(!activa([["org.openxmlformats.wordprocessingml.document"]]))
        #expect(!activa([["public.plain-text"]]))
    }

    // MARK: - Textos

    @Test func losTextos_estanEnLosDieciseisIdiomas() throws {
        let recursos = Self.raiz.appendingPathComponent("Yala/Resources")
        let idiomas = try FileManager.default.contentsOfDirectory(atPath: recursos.path).filter { $0.hasSuffix(".lproj") }
        #expect(idiomas.count == 16)
        let claves = Set(["elegir", "elegirOtro", "grabar", "leyendo", "noSeLee.titulo", "noSeLee.mensaje",
                          "muyLargo.titulo", "muyLargo.mensaje"].map { "audioYaGrabado.\($0)" })
        for idioma in idiomas {
            let tabla = recursos.appendingPathComponent(idioma).appendingPathComponent("AudioYaGrabado.strings")
            let datos = try #require(NSDictionary(contentsOf: tabla) as? [String: String], "\(idioma) sin tabla")
            #expect(Set(datos.keys) == claves, "\(idioma)")
            #expect(datos["audioYaGrabado.leyendo"]?.contains("%@") == true, "\(idioma)")
            #expect(datos["audioYaGrabado.muyLargo.mensaje"]?.contains("%d") == true, "\(idioma)")
        }
        #expect(!AudioYaGrabadoTexto.elegir.hasPrefix("audioYaGrabado."), "La tabla no se carga en la app.")
        #expect(AudioYaGrabadoTexto.leyendo("Nota.ogg").contains("Nota.ogg"))
    }
}
