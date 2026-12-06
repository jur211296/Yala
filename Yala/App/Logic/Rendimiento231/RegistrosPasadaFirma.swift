//
//  RegistrosPasadaFirma.swift
//  Yala
//
//  Tirones 2.3.1 · 7. Volver a Registros rehacía la pasada entera de filtros, agrupación y resumen (~165 ms por tramos en
//  el iPhone 14 con 3.100 registros) aunque nada hubiera cambiado. La firma junta todo lo que lee esa pasada; con la
//  misma firma que la última publicada, `RecordsViewModel.applyFiltersInSteps` no la repite.
//

import Foundation
import SwiftData

/// Todo lo que lee la pasada de Registros (`RecordsViewModel.applyFiltersInSteps`). Si algo de lo que lee no está aquí, la
/// lista se quedaría vieja al volver: por eso lo que no se puede comparar barato (los propios registros, las tasas, el
/// enlace de grupos, archivar una cuenta) entra por los dos contadores que suben con cualquier cambio guardado o llegado
/// de fuera.
struct RegistrosPasadaFirma: Equatable {
    /// Los filtros de la persona, con el período ya resuelto a su intervalo (anclado al día, no a la hora).
    let criteria: FilterCriteria
    /// Cambios llegados de fuera (otro dispositivo, la nube, un borrado): `SessionState.dataVersion`.
    let dataVersion: Int
    /// Cualquier guardado de SwiftData en el proceso (`StoreSaveCounter`): una edición, una tasa nueva, archivar una cuenta.
    let storeSaves: Int
    let registros: Int
    let etiquetas: Int
    /// Lo que espera su borrado con «Deshacer» se oculta (`RecordPendingDeletion`).
    let borradoPendiente: Set<PersistentIdentifier>
    let borradoPendienteParejas: Set<String>
    /// «Incluir transacciones de grupos en el feed».
    let incluyeGrupos: Bool
    let comercio: RecordsMerchantFilter?
    let repetidosActivo: Bool
    let repetidosCriterio: RecordsDuplicateLogic.Criteria
    let currencyCode: String

    /// Con la misma firma que la última publicada, lo que se ve ya es lo que saldría. No se salta si nunca se publicó o si
    /// hay cambios sin guardar (no los cuenta ningún contador).
    static func puedeSaltar(
        ultima: RegistrosPasadaFirma?,
        actual: RegistrosPasadaFirma,
        yaPublicada: Bool,
        hayCambiosSinGuardar: Bool
    ) -> Bool {
        guard yaPublicada, !hayCambiosSinGuardar, let ultima else { return false }
        return ultima == actual
    }
}
