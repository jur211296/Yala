---
id: dividir-boleta-dictation-and-photo-cost-two-receipts
status: backlog
priority: medium
area: groups
created: 2026-11-29
updated: 2026-11-29
---
# Dictar el reparto y leer la foto gastan dos recibos del cupo diario

Hallazgo del encargo «Dividir una boleta: Personalizado y voz» (29-nov-2026). En «Dividir una boleta», «O dinos cómo
lo dividimos» transcribe con la tarea `receipt.transcribe` (cubo `receipt`, `notePairing: "grant"`) y después
«Repartir» lee la foto con `receipt.photo`, que no consume la nota abierta: son **dos** recibos del día. Con el cupo
Free de 5 al día, quien dicta el reparto puede dividir dos boletas y media.

## Propuesta

Que `receipt.photo` consuma la nota abierta por `receipt.transcribe` en los 10 minutos siguientes, como ya hace
`receipt.voice` (`notePairing: "consume"` en `gateway/src/ai/tasks.ts`, con su caso en
`gateway/test/ai.receipt-split.test.ts`). Es del gateway: se despliega el Worker, sin release de la app.

## Cómo se sabe que está bien

Dictar y leer la foto en la misma boleta gasta un recibo; leer una foto sin dictar sigue gastando uno.
