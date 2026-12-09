---
name: llavero-bloqueado-cuelga-el-build
description: Con el llavero de la Max bloqueado, xcodebuild se queda en «GatherProvisioningInputs» sin error; para simulador, firma ad-hoc (CODE_SIGN_IDENTITY=-), nunca CODE_SIGNING_ALLOWED=NO
metadata:
  type: reference
  indice: entorno
  titulo: Llavero bloqueado cuelga el build
---

Medido el 2026-12-06 en la Max (sesión «Claridad en Salud financiera y pagos»): a mitad de sesión `xcodebuild build` /
`build-for-testing` / `test` empezaron a quedarse en `GatherProvisioningInputs` a 0 % CPU hasta el `timeout`, con
`** BUILD INTERRUPTED **` y nada más. La pista: varios `security find-generic-password …` de otras sesiones esperando
desde hacía hasta una hora (`ps -eo pid,etime,command | grep "security find"`): el llavero de inicio se había bloqueado.
Una hora antes los mismos builds pasaban.

**Qué funcionó, para simulador:** firma ad-hoc, que embebe los entitlements sin consultar el llavero:
`CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= PROVISIONING_PROFILE_SPECIFIER=` en `build-for-testing`,
y después `test-without-building`. Unit y XCUITest pasaron así.

**Lo que NO sirve:** `CODE_SIGNING_ALLOWED=NO`. Compila y los unit pasan, pero sin entitlements la app muere al arrancar
en cada XCUITest (`CKContainer(identifier:)` en `GroupICloudIdentitySeed`, `EXC_BREAKPOINT`): parece una regresión
masiva y no lo es.

Para subir a TestFlight el llavero tiene que estar abierto: eso es de Jürgen. Relacionado: [[gate-en-disco-local-no-extdev]].
