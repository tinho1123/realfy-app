// Conferência de compras e assinaturas na Google Play (Google Play Developer API).
// O app manda o "purchase token" que a Play entregou na compra; o servidor pergunta à Google
// se aquela compra existe e está ativa. Assim ninguém libera a IA só mexendo no app.
//
// Precisa de uma conta de serviço do Google Cloud com acesso à Play Console
// (Usuários e permissões > convidar o e-mail da conta de serviço > "Ver dados financeiros").
// O JSON da chave dessa conta vai como segredo: `npx wrangler secret put GOOGLE_PLAY_CONTA`.
// Sem esse segredo, as compras pela Play ficam recusadas e só o código de acesso funciona.

export interface ContaServico {
  client_email: string;
  private_key: string;
}

export interface Conferencia {
  /** A compra/assinatura existe e dá direito agora. */
  ok: boolean;
  /** Até quando vale guardar este resultado sem perguntar de novo (ms desde 1970). */
  validoAte: number;
  /** Motivo curto quando não vale (para mostrar no app). */
  motivo?: string;
  /** Conta do app gravada na compra (obfuscatedExternalAccountId), quando o app mandou. */
  contaDaCompra?: string;
}

const ESCOPO = "https://www.googleapis.com/auth/androidpublisher";
const URL_TOKEN = "https://oauth2.googleapis.com/token";
const API = "https://androidpublisher.googleapis.com/androidpublisher/v3/applications";

let cacheToken: { token: string; expira: number; email: string } | null = null;

const b64url = (b: ArrayBuffer | Uint8Array | string) => {
  const bytes = typeof b === "string" ? new TextEncoder().encode(b) : new Uint8Array(b);
  let s = "";
  for (const x of bytes) s += String.fromCharCode(x);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
};

/** Lê o JSON da conta de serviço (o arquivo baixado do Google Cloud). */
export function lerConta(json: string | undefined): ContaServico | null {
  if (!json) return null;
  try {
    const c = JSON.parse(json);
    return typeof c.client_email === "string" && typeof c.private_key === "string" ? c : null;
  } catch {
    return null;
  }
}

/** Token de acesso OAuth da conta de serviço (assina um JWT com a chave privada). Guardado por ~50 min. */
async function tokenGoogle(conta: ContaServico, fetcher: typeof fetch): Promise<string> {
  const agora = Math.floor(Date.now() / 1000);
  if (cacheToken && cacheToken.email === conta.client_email && cacheToken.expira > agora + 60) return cacheToken.token;
  const pem = conta.private_key.replace(/-----[^-]+-----/g, "").replace(/\s/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const chave = await crypto.subtle.importKey("pkcs8", der, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
  const cabeca = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const corpo = b64url(JSON.stringify({ iss: conta.client_email, scope: ESCOPO, aud: URL_TOKEN, iat: agora, exp: agora + 3600 }));
  const assinatura = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", chave, new TextEncoder().encode(`${cabeca}.${corpo}`));
  const r = await fetcher(URL_TOKEN, {
    method: "POST",
    headers: { "content-type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion: `${cabeca}.${corpo}.${b64url(assinatura)}` }),
  });
  if (!r.ok) throw new Error("Google recusou a conta de serviço (" + r.status + ")");
  const j = (await r.json()) as { access_token: string; expires_in: number };
  cacheToken = { token: j.access_token, expira: agora + Math.min(j.expires_in, 3000), email: conta.client_email };
  return j.access_token;
}

/**
 * Pergunta à Google se a compra vale.
 * - assinatura: purchases.subscriptionsv2 (ativa ou em período de carência).
 * - compra única: purchases.products (purchaseState 0 = paga).
 */
export async function conferirCompra(
  conta: ContaServico,
  pacote: string,
  produto: string,
  token: string,
  assinatura: boolean,
  fetcher: typeof fetch = fetch,
): Promise<Conferencia> {
  const agora = Date.now();
  const acesso = await tokenGoogle(conta, fetcher);
  const url = assinatura
    ? `${API}/${encodeURIComponent(pacote)}/purchases/subscriptionsv2/tokens/${encodeURIComponent(token)}`
    : `${API}/${encodeURIComponent(pacote)}/purchases/products/${encodeURIComponent(produto)}/tokens/${encodeURIComponent(token)}`;
  const r = await fetcher(url, { headers: { authorization: `Bearer ${acesso}` } });
  // Token que a Google não conhece: compra inexistente (ou de outro app).
  if (r.status === 400 || r.status === 404 || r.status === 410) return { ok: false, validoAte: agora + 10 * 60_000, motivo: "Compra não encontrada na Google Play." };
  if (!r.ok) throw new Error("Google Play respondeu " + r.status);
  const j = (await r.json()) as any;

  if (assinatura) {
    const estado = String(j.subscriptionState || "");
    const item = (Array.isArray(j.lineItems) ? j.lineItems : []).find((l: any) => l?.productId === produto);
    const expira = item?.expiryTime ? Date.parse(item.expiryTime) : 0;
    const ativa = (estado === "SUBSCRIPTION_STATE_ACTIVE" || estado === "SUBSCRIPTION_STATE_IN_GRACE_PERIOD") && !!item;
    if (!ativa) {
      const motivo = estado === "SUBSCRIPTION_STATE_PENDING" ? "Pagamento da assinatura ainda pendente." : "Assinatura não está ativa.";
      return { ok: false, validoAte: agora + 10 * 60_000, motivo };
    }
    // Guarda por até 1 hora, nunca além do vencimento (+ 5 min de folga para a renovação aparecer).
    return {
      ok: true,
      validoAte: Math.min(agora + 3600_000, (expira || agora + 3600_000) + 5 * 60_000),
      contaDaCompra: j.externalAccountIdentifiers?.obfuscatedExternalAccountId || undefined,
    };
  }

  if (j.purchaseState === 0) return { ok: true, validoAte: agora + 24 * 3600_000, contaDaCompra: j.obfuscatedExternalAccountId || undefined };
  return { ok: false, validoAte: agora + 10 * 60_000, motivo: j.purchaseState === 2 ? "Pagamento ainda pendente." : "Compra cancelada ou reembolsada." };
}

/** Id curto e estável do usuário a partir do token da compra (o token em si não fica guardado). */
export async function idDoToken(token: string): Promise<string> {
  const h = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(token));
  return [...new Uint8Array(h)]
    .slice(0, 16)
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}
