Yala
# Web 2.4: proteger «Adelantar cuotas» y la pantalla Cuotas ante fallos pasajeros de lectura
escrito: 2026-12-21
cierre: cierra-sola
esfuerzo: medium
card: YAL-675
toca: webapp/src/worker/escrituraCuotas.ts, webapp/src/worker/lecturas/cuotas.ts, webapp/test/cuotas-adelanto-fallo-lectura
release: no

## Contexto
Hallazgo del revisor de YAL-615 (PR #1645, recién mergeado a 2.4), card **YAL-675**:
Al adelantar, editar o quitar cuotas en Yala web, el worker lee cuántas cuotas ya se adelantaron (installment_prepaid_count). Si esa lectura falla por un corte momentáneo de red o base, la relectura actual cae al fallback sin esa columna y toma cero: con 3 adelantadas, adelantar 1 más guardaría 1 en vez de 4. La pantalla Cuotas (lecturas/cuotas.ts) tiene la misma relectura y mostraría la compra como sin adelanto.

En origin/2.4, conAdelantadas ya está exportada en webapp/src/worker/lecturas/registros.ts y solo relee sin la columna cuando el error es «columna inexistente» o «sin permiso», propagando cualquier error pasajero.

Rama base: 2.4. No esperar CI ni merge de ningún otro PR.

## Qué hay que hacer
1. Usar conAdelantadas (importada desde ./lecturas/registros o ./registros) en compraEditable de webapp/src/worker/escrituraCuotas.ts para que un corte pasajero aborte la operación con error en vez de asumir 0 cuotas adelantadas.
2. Usar conAdelantadas en filasDeCompras de webapp/src/worker/lecturas/cuotas.ts para que un fallo pasajero no pinte la compra como sin adelanto.
3. Añadir pruebas en la subcarpeta nueva webapp/test/cuotas-adelanto-fallo-lectura/ cubriendo:
   - fallo pasajero al adelantar/editar/quitar cuotas (no guarda un total menor y propaga el error),
   - fallo pasajero en la lectura de Cuotas (no devuelve adelanto en 0),
   - fallback limpio cuando la nube realmente no tiene la columna installment_prepaid_count.

## Qué NO hay que tocar
- No desplegar webapp/ ni tocar migraciones SQL/D1.
- No tocar Yala/ ni gateway/.

## Cómo se sabe que está bien
- npm test y npm run typecheck en webapp/ en verde, y los casos nuevos fallan si se revierte el cambio.
- Commits y PR sin firma de IA.
- Abrir PR hacia 2.4 y dejarlo en auto-merge apenas queda abierto con el CI en marcha (sin esperar CI ni merge).
- Terminar con /cerrar-total.

## Paso 0 — decisiones

> Resueltas en autónomo (bypass, nocturno): las recomendaciones se dan por buenas. Se discuten en el PR.

**D1 · ¿Qué ve la persona si la lectura se corta al adelantar, editar o quitar?** → el 503 «no disponible» con reintento que ya da la ruta ante cualquier corte.
Por qué: la ruta ya convierte el error en eso y no se escribe nada. Alternativa descartada: reintentar dentro del Worker; suma otra política de reintento sin que nadie la pida.

**D2 · ¿Y en la pantalla Cuotas?** → la parte «compras» llega como no leída (`null`) con el aviso de incompleto; préstamos y ventas salen igual.
Por qué: es el contrato que la pantalla ya tiene para una parte que falla. Alternativa descartada: enseñar las compras con el adelanto en duda.

**D3 · ¿Dónde vive `conAdelantadas`?** → se queda en `lecturas/registros.ts` y se importa.
Por qué: lo pide el encargo y no crea ciclo de imports. Alternativa descartada: moverla a otro módulo; toca tres ficheros más.
