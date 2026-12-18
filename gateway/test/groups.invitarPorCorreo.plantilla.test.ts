/**
 * El HTML del correo de invitación con la identidad de Yala (YAL-562): logo PNG publicado, modo oscuro, botón que
 * aguanta Outlook y un solo destino clicable.
 */
import { describe, expect, it } from "vitest";
import { componerCorreo, TEXTOS } from "../src/groups/invitarPorCorreo/plantilla";

const ENLACE = "https://yala-app.pe/invite?g=1&t=2";
const correo = (idioma: string, quien: unknown = "Ana", grupo: unknown = "Casa") =>
  componerCorreo({ idioma, quien, grupo, enlace: ENLACE });

const escapar = (s: string) =>
  s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;").replace(/'/g, "&#39;");

/** El HTML sin los atributos que llevan URL a propósito: lo que queda no debe tener nada enlazable. */
const sinUrlsPermitidas = (html: string) =>
  html.replace(/(?:src|href)="[^"]*"/g, "").replace(/xmlns(?::\w+)?="[^"]*"/g, "");

describe("plantilla · identidad de Yala", () => {
  const { html } = correo("es");

  it("lleva el logo como PNG remoto de yala-app.pe, con medidas fijas y alt «Yala», en claro y en oscuro", () => {
    const imgs = html.match(/<img\b[^>]*>/g) ?? [];
    expect(imgs).toHaveLength(2);
    for (const img of imgs) {
      expect(img).toMatch(/src="https:\/\/yala-app\.pe\/images\/logo(-light)?\.png"/);
      expect(img).toMatch(/width="\d+" height="\d+"/);
      expect(img).toContain('alt="Yala"');
      // Con las imágenes bloqueadas, el alt se lee con la letra de la marca.
      expect(img).toMatch(/font-weight:800/);
    }
    expect(html).toContain('src="https://yala-app.pe/images/logo-light.png"');
    expect(html).toContain('src="https://yala-app.pe/images/logo.png"');
  });

  it("no lleva SVG ni imágenes en base64", () => {
    expect(html).not.toMatch(/<svg|\.svg/i);
    expect(html).not.toMatch(/data:image|base64/i);
  });

  it("el único destino clicable es el de la invitación, y el logo no es enlace", () => {
    const hrefs = [...html.matchAll(/href="([^"]*)"/g)].map((m) => m[1]);
    expect(hrefs.length).toBeGreaterThan(0);
    expect(new Set(hrefs)).toEqual(new Set([escapar(ENLACE)]));
    expect(html).not.toMatch(/<a\b[^>]*>(?:(?!<\/a>)[\s\S])*<img/);
    expect(sinUrlsPermitidas(html)).not.toMatch(/https?:\/\//);
  });

  it("declara modo claro y oscuro y cambia el logo por clase", () => {
    expect(html).toContain('<meta name="color-scheme" content="light dark">');
    expect(html).toContain('<meta name="supported-color-schemes" content="light dark">');
    const oscuro = html.slice(html.indexOf("@media (prefers-color-scheme: dark)"));
    expect(oscuro).toMatch(/\.y-logo-claro \{ display:none !important; \}/);
    expect(oscuro).toMatch(/\.y-logo-oscuro \{ display:block !important;/);
    expect(html).toMatch(/class="y-logo-oscuro" style="display:none;/);
  });

  it("botón a prueba de Outlook: celda con fondo de acento y roundrect para Word", () => {
    expect(html).toMatch(/<td align="center" bgcolor="#6063F1"/);
    expect(html).toMatch(/<!--\[if mso\]><v:roundrect[^>]*href="https:\/\/yala-app\.pe\/invite\?g=1&amp;t=2"/);
    expect(html).toContain('role="presentation"');
    expect(html).toMatch(/max-width:520px/);
  });

  it("el texto de vista previa es la primera frase del cuerpo, oculto y antes de lo visible", () => {
    for (const idioma of Object.keys(TEXTOS)) {
      const h = correo(idioma).html;
      const pre = h.match(/<div style="display:none;[^"]*mso-hide:all;">([^<]*)/);
      expect(pre?.[1], idioma).toContain(escapar(TEXTOS[idioma]!.cuerpo));
      expect(h.indexOf(pre![0]), idioma).toBeLessThan(h.indexOf("<h1"));
    }
  });
});

describe("plantilla · los 16 idiomas", () => {
  it("cada idioma pinta su título, su botón (también el de Outlook), su ayuda y su lang", () => {
    expect(Object.keys(TEXTOS)).toHaveLength(16);
    for (const [idioma, t] of Object.entries(TEXTOS)) {
      const c = correo(idioma, "Ana", "Casa");
      const titulo = t.titulo.replace("{quien}", "Ana").replace("{grupo}", "Casa");
      expect(c.html, idioma).toContain(`<html lang="${idioma}"`);
      expect(c.html, idioma).toContain(`>${escapar(titulo)}</h1>`);
      expect(c.html.split(`>${escapar(t.boton)}</`).length - 1, idioma).toBe(2);
      expect(c.html, idioma).toContain(escapar(t.ayuda));
      expect(c.html, idioma).toContain(escapar(t.vence));
    }
  });

  it("el texto plano sigue entero: cuerpo, botón con enlace, ayuda, vencimiento y pie", () => {
    for (const [idioma, t] of Object.entries(TEXTOS)) {
      const c = correo(idioma);
      for (const trozo of [t.cuerpo, `${t.boton}:`, ENLACE, t.ayuda, t.vence]) expect(c.texto, idioma).toContain(trozo);
      expect(c.texto, idioma).toContain(t.pie.replace("{quien}", "Ana"));
      expect(c.texto, idioma).not.toContain("<");
    }
  });
});

describe("plantilla · nombres raros", () => {
  it("siguen escapados en el título, la insignia y el título de la página", () => {
    const { html } = correo("es", `<img src=x onerror=alert(1)>"'`, `<script>x</script>`);
    expect(html).not.toMatch(/<script|onerror=alert\(1\)>/);
    expect(html).not.toContain("<img src=x");
    expect(html).toContain("&lt;img src=x onerror=alert(1)&gt;&quot;&#39;");
    expect(html).toMatch(/class="y-insignia"[^>]*>&lt;<\/td>/);
  });

  it("la insignia toma el emoji entero y, sin grupo, la Y de Yala", () => {
    // Una bandera son dos códigos y un solo grafema. (Los emoji con ZWJ ya los separa `nombreSeguro`.)
    expect(correo("es", "Ana", "🇵🇪 Perú").html).toMatch(/class="y-insignia"[^>]*>🇵🇪<\/td>/);
    expect(correo("es", "Ana", "ñandú").html).toMatch(/class="y-insignia"[^>]*>Ñ<\/td>/);
    expect(correo("es", "Ana", "   ").html).toMatch(/class="y-insignia"[^>]*>Y<\/td>/);
  });

  it("un dominio en el nombre no se vuelve URL", () => {
    const { html } = correo("en", "evil.com", "http://phish.io");
    expect(sinUrlsPermitidas(html)).not.toMatch(/https?:\/\/|evil\.com|phish\.io/);
  });
});
