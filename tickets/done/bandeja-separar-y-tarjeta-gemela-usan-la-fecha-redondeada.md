---
id: bandeja-separar-y-tarjeta-gemela-usan-la-fecha-redondeada
status: done
card: YAL-722
priority: low
area: "bandeja, live-activities"
created: 2026-12-23
updated: 2026-12-25
source: "hallazgo de YAL-716, leído en el código; el redondeo, medido el 2026-12-22"
---

# Dos sitios más buscan el aviso de un gasto unido con una fecha que ya no es exacta

Al unir dos gastos, Yala guarda la fecha del que se absorbe en milisegundos. En cerca de la mitad de los casos (48 %,
medido) la fecha vuelve con un último dígito distinto, y la clave que identifica sus avisos ya no coincide. YAL-716 lo
cubrió al guardar, descartar y borrar. Quedan dos sitios, leídos en el código y sin reproducir en la app:

- **«Separar»** (`Yala/App/Services/InboxArrivalJoin.swift`, `separated.createdAt = member.createdAt`): el gasto recreado
  puede quedar con otra clave que la de su aviso o su tarjeta. Al resolverlo, ese aviso no se iría.
- **La tarjeta gemela** (`LiveActivities24Puente.borradoresRecientes`): busca al absorbido con la clave sin sus vecinas. La
  tarjeta puede no reconocer que su gasto ya está unido.

**Salida barata:** usar `ClavesDeAbsorbidos` (`Yala/Services/DraftService.swift`) en la segunda. En la primera, guardar los
bits de la fecha en el registro de unión, con el campo opcional para leer los registros de antes.

## Resolución (2026-12-25)

Los dos casos se reprodujeron con una prueba (4 fallos con el código de antes) y quedan cerrados. El registro de una unión
guarda además la fecha exacta (`InboxJoinRecord.Member.createdAtBits`, opcional) y «Separar» recrea el gasto con ella; la
tarjeta gemela busca con `ClavesDeAbsorbidos`. Un registro de antes no trae el campo: se lee igual y conserva la fecha en
milisegundos. Pruebas: `YalaTests/LoteChicoBandejaPrestamosWidget/SepararConFechaExactaTests.swift`.
