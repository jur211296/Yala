//
//  AsociacionLecturaSinEscribirTests.swift
//  YalaTests · lote L24a (card ajjb)
//
//  `GroupsAccountAssociation.read()` lo llama el `body` de Ajustes. Con el espejo local ilegible, la lectura lo
//  BORRABA: escribir `UserDefaults` desde un `body` (ticket `association-read-writes-defaults-from-a-view-body`).
//  Ahora leer no escribe: el espejo ilegible se lee como ausente y lo retira la escritura siguiente.
//

import Foundation
import Testing

@testable import Yala

private final class KVDeLectura: BeaconKeyValueStore, @unchecked Sendable {
    var bools: [String: Bool] = [:]
    var strings: [String: String] = [:]
    private(set) var escrituras = 0
    func setBool(_ value: Bool, forKey key: String) { escrituras += 1; bools[key] = value }
    func setString(_ value: String, forKey key: String) { escrituras += 1; strings[key] = value }
    func setDouble(_ value: Double, forKey key: String) { escrituras += 1 }
    func bool(forKey key: String) -> Bool { bools[key] ?? false }
    func string(forKey key: String) -> String? { strings[key] }
    func double(forKey key: String) -> Double { 0 }
    func removeObject(forKey key: String) { escrituras += 1 }
    @discardableResult func synchronize() -> Bool { true }
}

@Suite("Lote L24a · ajjb · leer la asociación no escribe")
@MainActor
struct AsociacionLecturaSinEscribirTests {

    private let ilegible = Data("{ no es json".utf8)

    private func defaultsAislados() -> UserDefaults {
        testDefaults(suiteName: "test.l24a.assoc.\(UUID().uuidString)")!
    }

    @Test("Espejo ilegible y sin iCloud-KV: read() da nil y el espejo sigue en disco")
    func ilegibleSinRemoto() {
        let defaults = defaultsAislados()
        defaults.set(ilegible, forKey: GroupsAccountAssociation.localKey)
        let kv = KVDeLectura()
        let sut = GroupsAccountAssociation(iKV: kv, defaults: defaults)

        #expect(sut.read() == nil)
        #expect(sut.read() == nil, "la segunda lectura ve lo mismo: nada se reparó a escondidas")
        #expect(defaults.data(forKey: GroupsAccountAssociation.localKey) == ilegible)
        #expect(kv.escrituras == 0)
    }

    @Test("Espejo ilegible con iCloud-KV: read() cae al KV sin tocar el espejo")
    func ilegibleConRemoto() {
        let defaults = defaultsAislados()
        defaults.set(ilegible, forKey: GroupsAccountAssociation.localKey)
        let kv = KVDeLectura()
        kv.bools[GroupsAccountAssociation.Keys.associated] = true
        kv.strings[GroupsAccountAssociation.Keys.sub] = "sub-remoto"
        let sut = GroupsAccountAssociation(iKV: kv, defaults: defaults)

        #expect(sut.read()?.sub == "sub-remoto")
        #expect(defaults.data(forKey: GroupsAccountAssociation.localKey) == ilegible)
        #expect(kv.escrituras == 0)
    }
}
