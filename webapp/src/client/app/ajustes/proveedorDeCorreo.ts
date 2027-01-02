/** Dónde se configura el reenvío en cada correo (`BankEmailProvider.settingsURL` de la app). */
export type Proveedor = "gmail" | "outlook" | "icloud";

/** Con varias cuentas de Google abiertas, `u/0` abre siempre la primera: con el correo escrito se abre la suya. */
export function enlaceDelProveedor(p: Proveedor, cuentaDeGmail = ""): string {
  if (p === "outlook") return "https://outlook.live.com/mail/0/options/mail/rules";
  if (p === "icloud") return "https://www.icloud.com/mail";
  const cuenta = cuentaDeGmail.trim().toLowerCase();
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(cuenta) ? `https://mail.google.com/mail/?authuser=${encodeURIComponent(cuenta)}#settings/fwdandpop` : "https://mail.google.com/mail/u/0/#settings/fwdandpop";
}
