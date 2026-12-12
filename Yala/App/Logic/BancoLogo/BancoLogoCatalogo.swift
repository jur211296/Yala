//
//  BancoLogoCatalogo.swift
//  Yala
//
//  El logo del banco de un préstamo (YAL-395, 12-dic-2026): qué bancos ofrece el selector, en qué orden y cuál se
//  sugiere. Solo decide; la hoja (`BancoLogoPickerSheet`) pinta.
//
//  El préstamo guarda su logo en los mismos campos que cualquier pago planificado (`ScheduledPayment.brandLogoID` y,
//  con foto propia, `customLogoData`): no hay campo nuevo ni esquema nuevo de iCloud. Los bancos son las entradas de
//  `MerchantCatalog` con categoría `banks`, agrupadas por los países de `Merchant.countries`.
//
//  Orden de los países: el de la región de la persona (si tiene bancos), Perú, el resto de Latinoamérica y después el
//  mundo, cada tramo por su nombre en el idioma de la app.
//

import Foundation

enum BancoLogoCatalogo {

    /// La categoría de `MerchantCatalog.json` que cuenta como banco.
    static let categoria = "banks"

    /// Latinoamérica y el Caribe hispano y lusohablante: el segundo tramo del orden, tras la región propia y Perú.
    static let latinoamerica: Set<String> = [
        "AR", "BO", "BR", "CL", "CO", "CR", "CU", "DO", "EC", "GT", "HN", "MX", "NI", "PA", "PE", "PR", "PY", "SV",
        "UY", "VE",
    ]

    /// Perú va siempre delante del resto (Yala nace allí), aunque la región de la persona sea otra.
    static let paisPrimero = "PE"

    /// Un país del selector con sus bancos, por nombre.
    struct Seccion: Identifiable, Equatable {
        let pais: String
        let bancos: [Merchant]
        var id: String { pais }
    }

    static func esBanco(_ merchant: Merchant) -> Bool { merchant.category == categoria }

    /// Todos los bancos del catálogo, por nombre.
    static let bancos: [Merchant] = MerchantCatalog.sortedForPicking.filter { esBanco($0) }

    /// Los bancos agrupados por país, en el orden de arriba. Un banco que presta en varios países sale en cada uno; uno
    /// sin país (no debería haberlo: lo vigila `BancoLogoCatalogoTests`) cae en una sección sin código al final.
    static func secciones(_ bancos: [Merchant], region: String?, nombrePais: (String) -> String) -> [Seccion] {
        var porPais: [String: [Merchant]] = [:]
        for banco in bancos {
            for pais in banco.countries.isEmpty ? [""] : banco.countries {
                porPais[pais, default: []].append(banco)
            }
        }
        let paises = ordenDePaises(Array(porPais.keys), region: region, nombrePais: nombrePais)
        return paises.map { pais in
            let lista = porPais[pais, default: []]
                .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            return Seccion(pais: pais, bancos: lista)
        }
    }

    /// Región propia, Perú, Latinoamérica por nombre, el resto por nombre y, al final, lo que no tiene país.
    static func ordenDePaises(_ paises: [String], region: String?, nombrePais: (String) -> String) -> [String] {
        let porNombre: (String, String) -> Bool = {
            nombrePais($0).localizedCaseInsensitiveCompare(nombrePais($1)) == .orderedAscending
        }
        let presentes = Set(paises)
        var orden: [String] = []
        if let region = region?.uppercased(), presentes.contains(region) { orden.append(region) }
        if presentes.contains(paisPrimero), !orden.contains(paisPrimero) { orden.append(paisPrimero) }
        let resto = presentes.subtracting(orden).subtracting([""])
        orden += resto.filter { latinoamerica.contains($0) }.sorted(by: porNombre)
        orden += resto.filter { !latinoamerica.contains($0) }.sorted(by: porNombre)
        if presentes.contains("") { orden.append("") }
        return orden
    }

    /// Lo que encuentra el buscador: primero los bancos; si lo escrito casa con otros comercios del catálogo (una
    /// financiera de una tienda, una app de préstamos), van aparte y con techo, para no tapar a los bancos.
    struct Busqueda: Equatable {
        let bancos: [Merchant]
        let otros: [Merchant]
    }

    static let techoDeOtros = 20

    static func buscar(_ query: String, en catalogo: [Merchant]) -> Busqueda {
        let encontrados = MerchantLogoSearch.filter(catalogo, query: query)
        return Busqueda(bancos: encontrados.filter { esBanco($0) },
                        otros: Array(encontrados.filter { !esBanco($0) }.prefix(techoDeOtros)))
    }

    /// El índice del casado automático, solo con bancos.
    private static let indiceBancos = MerchantCatalog.makeIndex(MerchantCatalog.all.filter { esBanco($0) })

    /// El banco que se sugiere arriba del selector: el que nombra el préstamo («Préstamo BCP») o, si no, el de la
    /// cuenta de la que sale la cuota («BCP Soles»). Solo se sugiere: no se guarda hasta que la persona lo elige.
    static func sugerido(nombre: String, cuenta: String?) -> Merchant? {
        sugerido(nombre: nombre, cuenta: cuenta, indice: indiceBancos)
    }

    static func sugerido(nombre: String, cuenta: String?,
                         indice: [(key: String, merchant: Merchant)]) -> Merchant? {
        if let porNombre = MerchantCatalog.match(name: nombre, in: indice) { return porNombre }
        guard let cuenta else { return nil }
        return MerchantCatalog.match(name: cuenta, in: indice)
    }

    /// El valor de la fila «Logo del banco» del formulario y del resumen del asistente. Igual que la fila «Logo» de
    /// cualquier pago (`MerchantLogoRowValue`), salvo que sin nada elegido ni casado por el nombre dice «Elegir»: un
    /// préstamo casi siempre es de un banco, y «Ninguno» invitaba a dejarlo así.
    static func valorFila(brandLogoID: String?, tieneFoto: Bool, nombre: String) -> String {
        if brandLogoID == nil, !tieneFoto, PaymentLogoResolver.automatic(name: nombre) == nil {
            return BancoLogoText.elegir
        }
        return MerchantLogoRowValue.text(brandLogoID: brandLogoID, hasCustomPhoto: tieneFoto, paymentName: nombre)
    }
}
