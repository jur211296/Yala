# Notas para la revisión de Apple — 2.3 (propuesta, 30-nov-2026)

Pendiente del visto bueno de Jürgen. Sin cuenta demo: Yala entra con Apple o Google. Si nadie graba el flujo del conector, se borra la frase del adjunto.

```text
No demo account is needed. Yala works without an account: data stays on the device and in the user's private iCloud.

Yala cloud account (optional): Settings › Where your data lives, or from the welcome screen. Sign in with Apple or Google. Shared, Bank emails and Your AI need it; the reviewer can use their own Apple ID.

NEW IN 2.3
1. Your AI (free, needs the Yala cloud account). Settings › Your account › Your AI shows the connector address. In Claude: Settings › Connectors › Add custom connector, name it "Yala", paste the address, sign in with Apple or Google and accept Yala's permission. ChatGPT needs a paid plan with developer mode; Grok accepts a custom MCP connector. Then tell the AI "log 25 for lunch": the entry waits in Yala's Inbox (filter "From your AI") until the user confirms it. The AI can read accounts, transactions, budgets and recurring payments; it can't edit or delete anything or see groups. "Disconnect" on the same screen stops it at once. A screen recording of the whole flow is attached.
2. Bank emails (free, needs the Yala cloud account). Settings › Preferences › Bank emails shows a personal address (auto+…@yalainbox.com). To test without a bank, send an email to that address from any mailbox with a text like: "Purchase alert: you paid USD 25.40 at Starbucks with your card ending 1234 on 30/11/2026." A notification arrives and the expense waits in the Inbox with a suggested category and account. Yala reads each email to extract the transaction and does not keep the email.
3. Shared › People and Split a bill (free). Add a person by name (they don't need Yala) or split a bill from the Shared tab. Seeing a balance from both sides needs two Apple or Google identities.
4. Duplicates: if the same purchase arrives from Apple Pay, a bank notification and a bank email, Yala merges it in the Inbox; "Separate" splits it again.

Account deletion: Settings › Your account › Your Yala account › Delete account. It deletes the data on our servers and revokes Sign in with Apple / Google.

Pro: the sandbox purchase unlocks Pro (voice, photo, Yala AI, unlimited accounts and budgets, themes and icons). Shared, Bank emails and Your AI are free.
```
