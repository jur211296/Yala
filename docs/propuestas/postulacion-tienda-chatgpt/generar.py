#!/usr/bin/env python3
"""Uso: python3 docs/propuestas/postulacion-tienda-chatgpt/generar.py

Genera docs/propuestas/postulacion-tienda-chatgpt/index.html desde mcp/openai-plugin/plugin.json."""
import base64, json, sys, pathlib

here = pathlib.Path(__file__).resolve().parent
root = here.parents[2]
plugin = json.loads((root / "mcp/openai-plugin/plugin.json").read_text())
mcpcfg = (root / "mcp/openai-plugin/mcp.json").read_text()
icon = base64.b64encode((root / "mcp/openai-plugin/assets/icon.png").read_bytes()).decode()
oa = plugin["extensions"]["com.openai"]
itf = oa["interface"]

ficha = [
    ["Display name", itf["displayName"], 30],
    ["Short description (subtitle)", itf["shortDescription"], 30],
    ["Long description", itf["longDescription"], 4000],
    ["Description (manifest)", plugin["description"], 1024],
    ["Developer name", itf["developerName"], 80],
    ["Category", itf["category"], None],
    ["Capabilities", "\n".join(itf["capabilities"]), None],
    ["Starter prompts", "\n".join(itf["defaultPrompt"]), None],
    ["Website", itf["websiteURL"], None],
    ["Support", itf["supportURL"] + "  ·  admin@yala-app.pe", None],
    ["Privacy policy", itf["privacyPolicyURL"], None],
    ["Terms of service", itf["termsOfServiceURL"], None],
    ["MCP server URL", "https://mcp.yala-app.pe/mcp", None],
    ["Brand colors", itf["brandColor"] + " (light) · " + itf["brandColorDark"] + " (dark)", None],
]

annot = """Read tools (listar_cuentas, listar_categorias, buscar_movimientos, resumen_periodo, estado_presupuestos, listar_recurrentes, ver_bandeja)
- readOnlyHint = true: Only reads the signed-in user's own Yala data. It changes nothing.
- destructiveHint = false: It cannot modify, overwrite or delete anything.
- openWorldHint = false: Confined to the user's private Yala account. It does not reach external systems or the public internet.

apuntar_movimiento (the only write tool)
- readOnlyHint = false: It creates a new pending draft in the user's own Yala Inbox.
- destructiveHint = false: It never edits, overwrites or deletes existing records and never moves money. The draft has no effect on balances or budgets until the user confirms it in the Yala app, where the user can also discard it.
- openWorldHint = false: It writes only to the user's private Yala Inbox, not to any external or public system."""

reviewer = """Test account (sample data only, no MFA):
- Login URL: https://mcp.yala-app.pe/authorize (opens when you connect the plugin in ChatGPT)
- Sign-in method: [to be filled once the demo-account option is chosen]
- Email: [to be filled]
- Password: [to be filled]

Instructions:
1. In ChatGPT, connect the Yala plugin. Yala's consent screen opens: press "Continue".
2. Sign in with the test account above. You return to ChatGPT already connected.
3. The account holds sample data: several accounts in PEN and USD, three months of transactions, budgets (one over, one at risk) and recurring subscriptions.
4. The only write tool, apuntar_movimiento, creates a draft in the Yala Inbox. Drafts never count toward balances or budgets until confirmed in the iPhone app; reviewers do not need the app.
Tool names and descriptions are in Spanish because our main market is Peru."""

data = {
    "ficha": ficha,
    "pos": oa["review"]["test_cases"]["positive"],
    "neg": oa["review"]["test_cases"]["negative"],
    "notes": oa["publication"]["release_notes"],
    "annot": annot,
    "reviewer": reviewer,
    "mcp": mcpcfg,
    "cases": json.dumps(oa["review"]["test_cases"], ensure_ascii=False, indent=2),
}
js = json.dumps(data, ensure_ascii=False).replace("</", "<\\/")
tpl = (here / "plantilla.html").read_text()
out = tpl.replace("__DATA__", js).replace("__ICON__", icon)
(root / "docs/propuestas/postulacion-tienda-chatgpt/index.html").write_text(out)
print("ok", len(out))
