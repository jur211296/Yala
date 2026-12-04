---
id: 2026-12-04-hallazgos-limpieza-tecnica-dos
status: done
priority: low
area: "concurrencia, gateway, web"
created: 2026-12-04
updated: 2026-12-04
source: "Encargo «Limpieza técnica 2.3.1, segunda tanda» (Jürgen, 4-dic: «Encola lo que recomiendes»)"
cards:
  - tablero-limpieza-tecnica-2-3-1-segunda-tanda-tex-z6s0
  - tablero-borrar-los-dos-textos-de-importacion-sin-8nyg
---
# Limpieza técnica 2.3.1, segunda tanda

Sin cambio visible para quien usa la app. Cinco hallazgos de los cierres de 2.3.1, cada uno comprobado contra
`origin/2.3.1` antes de tocarlo.

## Resultado por punto

1. **Textos de importación sin uso (h-6c45821dee): fuera, con card.** La vista de resultado del import
   (`ImportResultOverlay`) sigue en 2.3.1: el PR del lote C que la retira está en conflicto. Medido en esa rama: al
   retirarla quedan sin uso `import.completed` e `import.error`; `import.continue` sigue en uso (botón de una alerta).
   Card «Borrar los dos textos de importación sin uso cuando entre el lote C».
2. **Avisos de Swift 6 en seis tipos (h-6b7eafcd72): arreglado.** `ChatAttachment`, `ChatTransactionDraft`,
   `PendingJoinEntry`, `OnboardingAccountChoice`, `CloudSessionSignOut.Phase` y `CompleteAccountAdoptPending.ttl` pasan
   a `nonisolated`, y con ellos `InviteLinkService.BrandedMetadata`, que viaja dentro de `PendingJoinEntry` y era el
   único aviso nuevo que abría el cambio. Son valores y una constante: el comportamiento no cambia. El resto de la
   familia (~170 tipos con el mismo aviso, medidos en `build-for-testing`) queda fuera de este lote.
3. **Runbook del gateway (h-9cce4eed91): arreglado con evidencia.** Salen de «pendiente» Grupos v4, recibos de grupo,
   correo del banco, registro de tokens y `paymentHint`: los dos entornos corren el código de 2.3 del 1-dic (medido el
   3-dic), `/config` anuncia `groupsManifestVersion: 4`, producción tiene las columnas de v4, no hay migraciones D1
   pendientes en ningún entorno y Email Routing ya entregó correos reales al Worker de producción. Sigue pendiente la
   IA de la Bandeja (2.3.1): `/config` no publica `bandejaIA`.
4. **Comentarios de Yala web (h-0b7ec7a062): arreglado, en `webapp/wrangler.toml`.** Es la config de app.yala-app.pe;
   decía «producción no desplegada» y «Grupos solo en staging», falso desde el 16-nov. Los comentarios de
   `Web/wrangler.jsonc` (la web pública) siguen siendo ciertos: yala-app.pe la sirve aún Vercel. Solo comentarios.
5. **Topes de tiempo del CI (h-1a7de9ce4b): ya resuelto.** `changes` y `coverage-index` llevan `timeout-minutes: 10`
   desde el 21-nov.

## Prueba

`YalaTests/HallazgosLimpiezaDos/HallazgosLimpiezaDosTests.swift`: compara y codifica los siete tipos desde un contexto
nonisolated (con el aislamiento de vuelta, el aviso reaparece) y un source-scan de cada declaración.
