//
//  SpikeS2PurgeGateTests.swift
//  YalaTests
//
//  Lote de arreglos internos 2.4, pieza 4: la opción de depuración `-spike-s2-purge-history`
//  solo purga el historial si el interruptor de la purga (`CloudSyncFlags.historyPurgeEnabled`)
//  está encendido. Mutante: devolver `.purge` sin mirar el interruptor pone en rojo
//  `conArgumentoYInterruptorApagadoNoPurga`.
//

#if DEBUG
import Testing
@testable import Yala

@Suite("Spike S2: la purga respeta su interruptor")
struct SpikeS2PurgeGateTests {

    @Test func sinArgumentoNoHaceNada() {
        #expect(SpikeS2PurgeGate.decide(arguments: ["Yala"], historyPurgeEnabled: true) == .notRequested)
        #expect(SpikeS2PurgeGate.decide(arguments: [], historyPurgeEnabled: false) == .notRequested)
    }

    @Test func conArgumentoYInterruptorApagadoNoPurga() {
        let args = ["Yala", "-spike-s2-purge-history"]
        #expect(SpikeS2PurgeGate.decide(arguments: args, historyPurgeEnabled: false) == .skippedPurgeDisabled)
    }

    @Test func conArgumentoEInterruptorEncendidoPurga() {
        let args = ["Yala", "-spike-s2-purge-history"]
        #expect(SpikeS2PurgeGate.decide(arguments: args, historyPurgeEnabled: true) == .purge)
    }

    @Test func elArgumentoTieneQueSerExacto() {
        let args = ["Yala", "-spike-s2-purge-history-x", "spike-s2-purge-history"]
        #expect(SpikeS2PurgeGate.decide(arguments: args, historyPurgeEnabled: true) == .notRequested)
    }
}
#endif
