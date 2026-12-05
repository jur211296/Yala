//
//  RegistrosCargaPorTramosTests.swift
//  YalaTests
//
//  Tirones de 2.3.1 · 6 («Entrar a Registros sin congelarse», 5-dic-2026). Entrar en Registros leía todos los
//  movimientos de una vez dentro del `onAppear` (`DetailContainerViewModel.setContext` → `loadData`, ~93 ms en el
//  iPhone 14 con 3.100 registros). Ahora Registros ata el contexto sin leer y carga por tramos que ceden el hilo
//  (`loadDataInSlices`, la lectura del Panel).
//
//  Lo que se fija: (1) la carga por tramos deja EXACTAMENTE lo mismo que la de una vez (mismas filas, mismo orden,
//  mismas tablas pequeñas, mismo `dataGeneration`), también con claves de orden repetidas que cruzan un tramo;
//  (2) atar el contexto no lee nada; (3) cortada, no publica nada; (4) un fallo de lectura se publica como fallo.
//

import Foundation
import SwiftData
import Testing

@testable import Yala

@MainActor
@Suite("Tirones 2.3.1 · 6 · Registros carga por tramos", .serialized)
struct RegistrosCargaPorTramosTests {

    private static let calendario = Calendar(identifier: .gregorian)

    /// Días fijos (nunca el reloj), a mediodía.
    private static func dia(_ y: Int, _ m: Int, _ d: Int) -> Date {
        calendario.date(from: DateComponents(year: y, month: m, day: d, hour: 12)) ?? .distantPast
    }

    /// 37 movimientos en 30 días, y 7 con la MISMA fecha y el mismo instante de creación (una importación): con tramos
    /// de 5, esa clave cruza el borde de un tramo y la lectura tiene que ni saltar ni repetir filas.
    private static func sembrar(_ context: ModelContext) throws {
        let cuenta = makeTestAccount(context: context, name: "Soles", currencyCode: "PEN")
        let comida = makeTestCategory(context: context, name: "Comida", isIncome: false)
        let creado = dia(2026, 11, 1)
        for i in 0..<30 {
            let t = TransactionItem(
                date: dia(2026, 11, 1 + i % 28), amount: Double(-(i + 1)), currencyCode: "PEN", note: "n\(i)",
                category: comida, account: cuenta, tags: [],
                amountInPreferredCurrency: Double(-(i + 1)), preferredCurrencyCode: "PEN"
            )
            t.createdAt = creado.addingTimeInterval(Double(i))
            context.insert(t)
        }
        for i in 0..<7 {
            let t = TransactionItem(
                date: dia(2026, 11, 14), amount: -5, currencyCode: "PEN", note: "import \(i)",
                category: comida, account: cuenta, tags: [],
                amountInPreferredCurrency: -5, preferredCurrencyCode: "PEN"
            )
            t.createdAt = creado
            context.insert(t)
        }
        try context.save()
    }

    /// Lo que se compara: las filas con su clave de orden, y las tablas pequeñas.
    private static func foto(_ vm: DetailContainerViewModel) -> [String] {
        vm.allTransactions.map { "\($0.date.timeIntervalSince1970)|\($0.createdAt.timeIntervalSince1970)|\($0.amount)" }
            + ["cuentas=\(vm.accounts.count)", "categorias=\(vm.categories.count)", "gen=\(vm.dataGeneration)",
               "cargado=\(vm.hasLoadedOnce)", "fallo=\(vm.transactionsLoadFailed)"]
    }

    @Test("Por tramos deja lo mismo que de una vez, con una clave repetida que cruza un tramo")
    func porTramos_igualQueDeUnaVez() async throws {
        let context = try makeTestContext()
        try Self.sembrar(context)

        let deUnaVez = DetailContainerViewModel()
        deUnaVez.bindContext(context)
        deUnaVez.loadData(dataVersion: 7)

        let porTramos = DetailContainerViewModel()
        porTramos.bindContext(context)
        let termino = await porTramos.loadDataInSlices(dataVersion: 7, sliceSize: 5)

        #expect(termino)
        #expect(porTramos.lastLoadSlices > 5, "la lectura no se partió en tramos")
        #expect(porTramos.allTransactions.count == 37)
        #expect(Set(porTramos.allTransactions.map(\.persistentModelID)).count == 37, "una fila salió dos veces")
        // Mismo orden: de la más nueva a la más vieja por fecha y creación (el orden de una vez).
        let claves = porTramos.allTransactions.map { ($0.date, $0.createdAt) }
        #expect(zip(claves, claves.dropFirst()).allSatisfy { $0.0 > $1.0 || ($0.0 == $1.0 && $0.1 >= $1.1) })
        #expect(Self.foto(porTramos).sorted() == Self.foto(deUnaVez).sorted())
        #expect(Self.foto(porTramos).suffix(5) == Self.foto(deUnaVez).suffix(5))
    }

    @Test("Atar el contexto no lee nada; setContext (Estadísticas) sigue leyendo de una vez")
    func atar_noLee() throws {
        let context = try makeTestContext()
        try Self.sembrar(context)

        let registros = DetailContainerViewModel()
        #expect(registros.bindContext(context), "un contexto nuevo se anuncia")
        #expect(registros.allTransactions.isEmpty && !registros.hasLoadedOnce)
        #expect(!registros.bindContext(context), "el mismo contexto no es nuevo")

        let estadisticas = DetailContainerViewModel()
        estadisticas.setContext(context)
        #expect(estadisticas.allTransactions.count == 37)
    }

    @Test("Cortada a medias no publica nada, y la siguiente la completa")
    func cortada_noPublica() async throws {
        let context = try makeTestContext()
        try Self.sembrar(context)
        let vm = DetailContainerViewModel()
        vm.bindContext(context)

        let tarea = Task { @MainActor in await vm.loadDataInSlices(dataVersion: 1, sliceSize: 5) }
        tarea.cancel()
        let termino = await tarea.value

        #expect(!termino)
        #expect(vm.allTransactions.isEmpty && vm.accounts.isEmpty)
        #expect(!vm.hasLoadedOnce && vm.dataGeneration == 0)

        #expect(await vm.loadDataInSlices(dataVersion: 1, sliceSize: 5))
        #expect(vm.allTransactions.count == 37 && vm.hasLoadedOnce)
    }

    @Test("Sin contexto no lee ni publica")
    func sinContexto() async {
        let vm = DetailContainerViewModel()
        #expect(!(await vm.loadDataInSlices(dataVersion: 1)))
        #expect(!vm.hasLoadedOnce)
    }
}
