---
id: 2026-12-14-bandeja-retoques
status: done
priority: medium
area: inbox
created: 2026-12-14
updated: 2026-12-14
card: YAL-434
source: Encargo «Retoques de la Bandeja» (14-dic-2026, lanzado 17:40 Lima). Cards YAL-434, YAL-436, YAL-437, YAL-105 y YAL-56.
---
# Retoques de la Bandeja (lote de cinco)

## Qué cambia para quien usa Yala

1. **«X te pagó S/ N» llega como lo que es** (YAL-434). El aviso local de un grupo cuando alguien te paga se guardaba
   en la Bandeja en gris, como «Para tu registro». Ahora sale con el tipo `grupoTePagaron`: «Para saber», sin sonido,
   apagable con el interruptor de Grupos y fuera de Pendientes; el mismo tipo que ya usa el recordatorio de deuda
   saldada.
2. **El chip «Avisos» ya no se esconde en el iPhone SE** (YAL-436). Con texto grande y «De tu IA» encendido, el chip
   empezaba fuera de la pantalla. Ahora, si hay avisos sin leer, la fila se desliza lo justo para que se vea con su
   número, al abrir la Bandeja y cada vez que el número sube.
3. **Las pruebas del chip pasan en el SE** (YAL-437): cuentan las filas por su identificador, bajando la lista.
4. **Comentario de los borradores de ejemplo corregido** (YAL-105): las notas sí están localizadas.
5. **Apple Pay en pausa no avisa de nada** (YAL-56). Con la pausa puesta en Integraciones, la acción de Atajos ya no
   manda «Pago de S/ … por revisar» (ni tarjeta, ni registro en el servidor). Si no se pudo guardar sin pausa, sale el
   aviso de error del atajo en vez de prometer algo que no está en la Bandeja.

## Qué se probó

- Tres suites nuevas en `YalaTests/BandejaRetoques1412/` y la hermana `AvisosDeGrupoConTipoTests`: 27 casos verdes.
- Mutantes: devolver la liquidación a `grupoActividad`, el «por revisar» sin condición y traer el chip aunque esté
  elegido ponen rojas las tres suites (verificado).
- `Avisos24UITests` (lista por día y deslizar para descartar) verdes en el iPhone SE (iOS 27.2).
- Capturas en el SE, texto XXXL y a tamaño normal, en la evidencia del lote.

## Guion pendiente para el iPhone 14 (no frena el merge)

Apple Pay en pausa con una automatización real de Cartera:
1. En Yala Dev, Ajustes › Integraciones › Apple Pay: pausa encendida.
2. Lanza la automatización de Atajos a mano con un importe pequeño.
3. Esperado: ninguna notificación «por revisar», nada nuevo en la Bandeja.
4. Quita la pausa y repite: sale «por revisar» y el pago en la Bandeja. Borra el borrador de prueba.

## Saltado o asumido sin preguntar

- Construí sobre el PR del chip «Avisos» con avisos de grupo (YAL-432), aún sin mergear, mergeando su rama: el arreglo
  de YAL-434 vive en su `GroupNoticeTypeLogic`. Entre el que entre primero, no chocan.
- El toca se amplió con tres archivos: `InboxView.swift` (la fila de chips vive ahí, no en `Avisos24ChipLista.swift`),
  `Avisos24UITests.swift` (YAL-437) y `AvisosDeGrupoConTipoTests.swift` (fijaba la liquidación como actividad).
- `TipoAviso24.swift` y `ApplePayDraftService.swift`, que estaban en el toca, no necesitaron cambios.
- La prueba con una automatización real de Cartera queda como guion: el simulador no tiene Apple Pay.
- La decisión pendiente de la vuelta a iCloud (14-dic 17:32) no es de este lote; no se incorporó aquí.

## Decidido sin consultar

- **Apple Pay en pausa: silencio**, no un aviso «está en pausa». La persona pausó a propósito; un aviso por pago
  repetiría lo que ya sabe y pedía texto nuevo en 16 idiomas.
- **Chip fuera de pantalla: deslizar la fila lo mínimo**, no compactar los chips. Compactar cambia el diseño; deslizar
  no. El costo: en el SE con texto XXXL el chip elegido queda casi fuera (asoma su número). Compactar los chips no
  elegidos queda como alternativa en el artifact, sin construir.

## Lección

Una prueba de interfaz que baja una lista dentro de una hoja no puede volver arriba arrastrando: un arrastre de más
cierra la hoja y el test pierde la fila sin un error útil. Volver a montar la lista (cambiar de chip y regresar) es
determinista.
