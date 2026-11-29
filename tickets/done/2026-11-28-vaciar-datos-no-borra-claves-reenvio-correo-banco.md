---
id: 2026-11-28-vaciar-datos-no-borra-claves-reenvio-correo-banco
status: done
priority: medium
area: "ajustes, correo del banco"
created: 2026-11-28
updated: 2026-11-29
---
# «Vaciar datos» no borraba el reenvío del correo del banco

Hallazgo del PR del aviso del banco por push (28-nov-2026). Las claves del reenvío (`bankEmail.addressCreated`, la dirección
dada por preparada, y `bankEmail.createdDraftIDs`, los borradores ya creados) no estaban en la lista de borrado. Tras
vaciar, la app seguía dando el reenvío por preparado y preguntando al gateway por el correo de la vida anterior.

## Qué se hizo (29-nov-2026)

- `BankEmailLocalState.removeAll(from:)` (en `BankEmailDraftLogic.swift`) barre por PREFIJO todas las claves `bankEmail.*`
  y el avance de las tres guías del reenvío (`stepGuide.progress.bankEmailGmail/Outlook/ICloud`).
- Lo llama `DataWipeService.removeRowDerivedKeys`, que corren los dos borrados de filas («Vaciar datos» que conserva los
  ajustes y el que los resetea) y el cierre de sesión, por el que pasa «Eliminar cuenta».
- Fuera, a propósito: `avisoBanco.*` (localizador de avisos y huella del contexto de nombres), que no guardan la dirección
  ni el estado del reenvío.

## Pruebas

`YalaTests/ArreglosAvisosVaciarCorreoYCuentaLarga/VaciarDatosBorraReenvioCorreoBancoTests`: los dos borrados no dejan
ninguna clave `bankEmail.*` (incluida una futura con el prefijo) ni el avance de las guías; las otras guías se quedan.
