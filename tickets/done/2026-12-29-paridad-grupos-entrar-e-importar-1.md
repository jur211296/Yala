---
id: 2026-12-29-paridad-grupos-entrar-e-importar-1
status: done
priority: medium
area: "web, groups"
created: 2026-12-29
updated: 2026-12-31
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - gateway/src/web/groupsWriter.ts
  - webapp/src/client/app/GrupoGestion.tsx
---
# Paridad app y web: Grupos: invitar, entrar e importar (1 de 2)

**Qué gana la persona.** Correo, entrar con una invitación e importar de Splitwise o Tricount.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-grupos-entrar-e-importar-1`: ahí está cada diferencia con su captura.

## Arreglos

### Importar un grupo de Splitwise o Tricount (GRU-19, media)

- **En el iPhone:** Lee el archivo exportado y crea el grupo con su historial.
- **En la web:** No existe.
- **Ejemplo, y prueba de cierre:** Tienes un CSV de Splitwise con 80 gastos: solo entra desde el iPhone.
- **Arreglo:** Llevar el lector de archivos a la web; en ordenador es donde más útil resulta.
- **Nota:** Búsqueda de «splitwise|tricount» en la web y el gateway: sin resultados.
- **Código iPhone:** `Yala/App/Views/Groups/GroupFormView.swift:105`, `Yala/App/Views/Groups/ImportarGrupo/ImportarGrupoHoja.swift:1`
- **Código Web:** `webapp/src/client/app/GrupoGestion.tsx:172`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Avance (2026-12-30, YAL-878, primera parte)

La lectura del archivo queda probada; **falta la pantalla** en la web, que va en la continuación.

- **GRU-19** — hecho el lector de Splitwise y Tricount y su paso a saldos iniciales (`webapp/src/client/app/importarGrupo.ts`), con los casos del iPhone; falta la pantalla.

## Resolución (2026-12-31, YAL-934)

- **GRU-19** — en «Nuevo grupo», «Traer un grupo de Splitwise o Tricount»: archivo, vista previa, quién eres y usar sus saldos. Los de quien aún no se une esperan en ese navegador, con un aviso en el grupo, hasta emparejarlos. Trae saldos, no los gastos uno a uno, como el iPhone.

Pruebas: `webapp/test/paridad3-grupos-administrar/`. En producción funciona cuando Dan aplique `web9_27` y despliegue el gateway y la web; hasta entonces la web contesta que todavía no se puede.
