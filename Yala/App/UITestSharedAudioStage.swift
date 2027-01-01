//
//  UITestSharedAudioStage.swift
//  Yala
//
//  El gemelo de `UITestSharedImageStage` para una nota de voz compartida (YAL-941): XCUITest no conduce la extensión, así
//  que `<scheme>://shared-audio?uitest-stage=<readable|unreadable|long>` deja en `PendingAudio/` lo que ella dejaría, por
//  su misma función (`AudioCompartidoCola.guardar`), y el resto del camino es el real.
//  Fuera de `-uitest` no hace nada, y en release no existe.
//

#if DEBUG
import AVFoundation
import Foundation

enum UITestSharedAudioStage {

    static func stageIfRequested(by url: URL) {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        guard UITestHooks.isActive,
              let modo = items.first(where: { $0.name == "uitest-stage" })?.value,
              let contenedor = SharedContainerService.containerURL
        else { return }
        let origen = FileManager.default.temporaryDirectory.appendingPathComponent("uitest_\(UUID().uuidString).wav")
        defer { AudioCompartidoLogic.borrar(origen) }
        do {
            switch modo {
            case "unreadable": try Data("esto no es un audio".utf8).write(to: origen)
            case "long": try escribirTono(en: origen, segundos: AudioCompartidoLogic.duracionMaxima + 10)
            default: try escribirTono(en: origen, segundos: 4)
            }
            try AudioCompartidoCola.guardar(origen, nombre: "Nota de voz.ogg", en: contenedor)
        } catch {
            print("UITestSharedAudioStage: Error: \(error)")
        }
    }

    /// Un tono que sube y baja, para que la onda de la hoja tenga forma.
    static func escribirTono(en url: URL, segundos: TimeInterval, frecuencia: Double = 16000) throws {
        let archivo = try AVAudioFile(forWriting: url, settings: [
            AVFormatIDKey: Int(kAudioFormatLinearPCM), AVSampleRateKey: frecuencia, AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false,
        ])
        let total = AVAudioFrameCount(segundos * frecuencia)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: archivo.processingFormat, frameCapacity: total),
              let muestras = buffer.floatChannelData?[0] else { return }
        buffer.frameLength = total
        for i in 0..<Int(total) {
            let t = Double(i) / frecuencia
            let silaba = abs(sin(t * 7)) * (0.35 + 0.65 * abs(sin(t * 1.7)))
            muestras[i] = Float(0.6 * silaba * silaba * sin(2 * .pi * 220 * t))
        }
        try archivo.write(from: buffer)
    }
}
#endif
