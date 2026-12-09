// Login com Google e dados na nuvem (backup automático e troca de celular).
//
// Como funciona:
// 1) O app faz o login com a conta Google no próprio celular e manda o "ID token" para POST /conta/entrar.
// 2) O servidor confere a assinatura do token com as chaves públicas da Google e cria uma sessão
//    (um código aleatório que o app guarda). O e-mail e a senha da pessoa nunca passam por aqui.
// 3) Com a sessão ("Authorization: Conta <sessão>") o app envia e baixa os registros:
//    cada registro é uma chave (ex.: "dia:2026-12-07", "cfg:perfil") com o JSON e a hora em que mudou.
//    Vale o mais novo (hora da mudança no celular). Cada gravação aceita ganha um número de revisão,
//    e o app baixa só o que mudou depois da última revisão que ele viu.
// 4) POST /conta/apagar apaga a conta e todos os dados (exigência da Google Play).
//
// Tudo fica num Durable Object com SQLite, um por pessoa (incluído no plano grátis da Cloudflare).
import { DurableObject } from "cloudflare:workers";
import { json, lerJson } from "./comum";

export interface EnvNuvem {
  /** ID do cliente OAuth do tipo "Aplicativo da Web" no Google Cloud (o mesmo que vai no app). */
  GOOGLE_CLIENT_ID?: string;
  NUVEM: DurableObjectNamespace<Nuvem>;
}

/** Confere uma sessão ("Conta <usuario>.<segredo>") e devolve o id da conta, ou null. */
export async function contaDaSessao(cabecalho: string, env: EnvNuvem): Promise<string | null> {
  const m = cabecalho.trim().match(/^Conta\s+([0-9a-f]{32})\.([A-Za-z0-9_-]{20,100})$/);
  if (!m) return null;
  const ok = await env.NUVEM.get(env.NUVEM.idFromName(m[1])).sessaoValida(await sha256hex(m[2]));
  return ok ? m[1] : null;
}

/** Compras da Play ligadas à conta (a conferência com a Google fica em index.ts). */
export interface ComprasDaConta {
  /** Produtos ligados à conta que estão valendo agora. */
  ativos(conta: string): Promise<string[]>;
  /** Liga uma compra à conta, conferindo com a Google e que não é de outra conta. */
  vincular(conta: string, produto: string, token: string): Promise<{ ok: true } | { ok: false; erro: string; status: number }>;
}

export interface Registro {
  chave: string;
  valor: string | null; // null = apagado
  t: number; // hora da mudança no celular (ms)
}

const MAX_CORPO = 3_000_000; // bytes por envio
const MAX_VALOR = 300_000; // caracteres por registro
const MAX_REGISTROS = 20_000; // por pessoa
const MAX_POR_ENVIO = 500;
const MAX_POR_DOWNLOAD = 400;
const SESSOES_POR_PESSOA = 10;
/** Sessão sem uso por 180 dias expira (a pessoa entra com o Google de novo). */
const SESSAO_PARADA_MS = 180 * 86_400_000;
const CHAVE_OK = /^(dia:\d{4}-\d{2}-\d{2}|chat|cfg:[a-z_]{1,40})$/;

/** Dados de uma pessoa: registros, sessões abertas e contador de revisão. */
export class Nuvem extends DurableObject {
  constructor(ctx: DurableObjectState, env: unknown) {
    super(ctx, env as never);
    ctx.storage.sql.exec(`CREATE TABLE IF NOT EXISTS reg (chave TEXT PRIMARY KEY, valor TEXT, t INTEGER NOT NULL, rev INTEGER NOT NULL)`);
    ctx.storage.sql.exec(`CREATE INDEX IF NOT EXISTS reg_rev ON reg (rev)`);
    ctx.storage.sql.exec(`CREATE TABLE IF NOT EXISTS sessao (hash TEXT PRIMARY KEY, criada INTEGER NOT NULL)`);
    ctx.storage.sql.exec(`CREATE TABLE IF NOT EXISTS info (k TEXT PRIMARY KEY, v TEXT NOT NULL)`);
    // Compras da Google Play ligadas a esta conta (produto → token).
    ctx.storage.sql.exec(`CREATE TABLE IF NOT EXISTS compra (produto TEXT PRIMARY KEY, token TEXT NOT NULL)`);
  }

  private info(k: string): string | null {
    const r = this.ctx.storage.sql.exec<{ v: string }>(`SELECT v FROM info WHERE k = ?`, k).toArray();
    return r.length ? r[0].v : null;
  }

  private setInfo(k: string, v: string) {
    this.ctx.storage.sql.exec(`INSERT INTO info (k, v) VALUES (?, ?) ON CONFLICT(k) DO UPDATE SET v = excluded.v`, k, v);
  }

  private rev(): number {
    return Number(this.info("rev") || "0");
  }

  /** Abre uma sessão nova (guarda só o hash) e fecha as mais antigas se passar do limite. */
  novaSessao(hash: string, email: string) {
    this.ctx.storage.sql.exec(`INSERT OR REPLACE INTO sessao (hash, criada) VALUES (?, ?)`, hash, Date.now());
    this.ctx.storage.sql.exec(
      `DELETE FROM sessao WHERE hash NOT IN (SELECT hash FROM sessao ORDER BY criada DESC LIMIT ?)`,
      SESSOES_POR_PESSOA,
    );
    this.setInfo("email", email);
  }

  /**
   * Sessão vale enquanto for usada: 180 dias parada e ela expira (celular perdido ou esquecido).
   * A coluna "criada" guarda o último uso (atualizada no máximo 1 vez por dia, para gravar pouco).
   */
  sessaoValida(hash: string, agora = Date.now()): boolean {
    const r = this.ctx.storage.sql.exec<{ criada: number }>(`SELECT criada FROM sessao WHERE hash = ?`, hash).toArray();
    if (!r.length) return false;
    if (agora - r[0].criada > SESSAO_PARADA_MS) {
      this.fecharSessao(hash);
      return false;
    }
    if (agora - r[0].criada > 86_400_000) this.ctx.storage.sql.exec(`UPDATE sessao SET criada = ? WHERE hash = ?`, agora, hash);
    return true;
  }

  /** Liga uma compra da Play a esta conta (a mais nova do mesmo produto vale). */
  vincularCompra(produto: string, token: string) {
    this.ctx.storage.sql.exec(
      `INSERT INTO compra (produto, token) VALUES (?, ?) ON CONFLICT(produto) DO UPDATE SET token = excluded.token`,
      produto,
      token,
    );
  }

  comprasDaConta(): { produto: string; token: string }[] {
    return this.ctx.storage.sql.exec<{ produto: string; token: string }>(`SELECT produto, token FROM compra`).toArray();
  }

  /**
   * Usado no objeto de um TOKEN de compra (não de uma pessoa): marca a primeira conta que ligou
   * esta compra e devolve quem é a dona. Assim uma compra não vira Premium em duas contas.
   */
  reivindicar(conta: string): string {
    const dona = this.info("dona");
    if (dona) return dona;
    this.setInfo("dona", conta);
    return conta;
  }

  fecharSessao(hash: string) {
    this.ctx.storage.sql.exec(`DELETE FROM sessao WHERE hash = ?`, hash);
  }

  /** Grava os registros mais novos que os guardados. Devolve a revisão atual e quantos entraram. */
  enviar(regs: Registro[]): { rev: number; aceitos: number } | { erro: string } {
    let rev = this.rev();
    let aceitos = 0;
    const total = this.ctx.storage.sql.exec<{ n: number }>(`SELECT COUNT(*) AS n FROM reg`).one().n;
    let novos = 0;
    for (const r of regs) {
      const atual = this.ctx.storage.sql.exec<{ t: number }>(`SELECT t FROM reg WHERE chave = ?`, r.chave).toArray();
      if (atual.length && atual[0].t >= r.t) continue;
      if (!atual.length && total + ++novos > MAX_REGISTROS) return { erro: "Limite de registros da conta atingido." };
      rev++;
      aceitos++;
      this.ctx.storage.sql.exec(
        `INSERT INTO reg (chave, valor, t, rev) VALUES (?, ?, ?, ?) ON CONFLICT(chave) DO UPDATE SET valor = excluded.valor, t = excluded.t, rev = excluded.rev`,
        r.chave,
        r.valor,
        r.t,
        rev,
      );
    }
    this.setInfo("rev", String(rev));
    return { rev, aceitos };
  }

  /** Registros que mudaram depois da revisão [desde], em páginas. */
  baixar(desde: number): { registros: Registro[]; rev: number; mais: boolean } {
    const linhas = this.ctx.storage.sql
      .exec<{ chave: string; valor: string | null; t: number; rev: number }>(
        `SELECT chave, valor, t, rev FROM reg WHERE rev > ? ORDER BY rev LIMIT ?`,
        desde,
        MAX_POR_DOWNLOAD + 1,
      )
      .toArray();
    const mais = linhas.length > MAX_POR_DOWNLOAD;
    const pagina = linhas.slice(0, MAX_POR_DOWNLOAD);
    return {
      registros: pagina.map((l) => ({ chave: l.chave, valor: l.valor, t: l.t })),
      rev: mais ? pagina[pagina.length - 1].rev : this.rev(),
      mais,
    };
  }

  /** Apaga tudo desta pessoa: registros, sessões e o próprio objeto. */
  async apagarTudo() {
    await this.ctx.storage.deleteAll();
  }
}

// ---------- Conferência do login Google (ID token, assinado com RS256) ----------

interface Jwk {
  kid: string;
  n: string;
  e: string;
  kty: string;
  alg?: string;
}
let chavesGoogle: { ate: number; chaves: Jwk[] } | null = null;

async function lerChavesGoogle(forcar = false): Promise<Jwk[]> {
  if (!forcar && chavesGoogle && chavesGoogle.ate > Date.now()) return chavesGoogle.chaves;
  const r = await fetch("https://www.googleapis.com/oauth2/v3/certs");
  if (!r.ok) throw new Error("certs " + r.status);
  const idade = Number((r.headers.get("cache-control") || "").match(/max-age=(\d+)/)?.[1] || "3600");
  const j = (await r.json()) as { keys: Jwk[] };
  chavesGoogle = { ate: Date.now() + Math.min(idade, 86400) * 1000, chaves: j.keys };
  return j.keys;
}

function b64url(s: string): Uint8Array {
  const b = atob(s.replace(/-/g, "+").replace(/_/g, "/") + "===".slice((s.length + 3) % 4));
  return Uint8Array.from(b, (c) => c.charCodeAt(0));
}

export interface Identidade {
  sub: string;
  email: string;
  nome: string;
}

/** Confere o ID token da Google. Devolve quem é, ou null se o token não vale. */
export async function conferirTokenGoogle(token: string, clientId: string, agoraMs = Date.now(), chaves?: Jwk[]): Promise<Identidade | null> {
  const partes = token.split(".");
  if (partes.length !== 3) return null;
  let cab: { alg?: string; kid?: string };
  let dados: { iss?: string; aud?: string; exp?: number; iat?: number; sub?: string; email?: string; email_verified?: boolean; name?: string };
  try {
    cab = JSON.parse(new TextDecoder().decode(b64url(partes[0])));
    dados = JSON.parse(new TextDecoder().decode(b64url(partes[1])));
  } catch {
    return null;
  }
  if (cab.alg !== "RS256" || !cab.kid) return null;
  if (dados.iss !== "accounts.google.com" && dados.iss !== "https://accounts.google.com") return null;
  if (dados.aud !== clientId) return null;
  const agora = Math.floor(agoraMs / 1000);
  if (!dados.exp || dados.exp < agora - 60 || (dados.iat && dados.iat > agora + 300)) return null;
  if (!dados.sub || !dados.email || dados.email_verified === false) return null;

  let lista = chaves ?? (await lerChavesGoogle());
  let jwk = lista.find((k) => k.kid === cab.kid);
  if (!jwk && !chaves) {
    lista = await lerChavesGoogle(true); // a Google troca as chaves de tempos em tempos
    jwk = lista.find((k) => k.kid === cab.kid);
  }
  if (!jwk) return null;
  const chave = await crypto.subtle.importKey("jwk", { kty: "RSA", n: jwk.n, e: jwk.e, alg: "RS256", ext: true }, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["verify"]);
  const ok = await crypto.subtle.verify("RSASSA-PKCS1-v1_5", chave, b64url(partes[2]), new TextEncoder().encode(partes[0] + "." + partes[1]));
  return ok ? { sub: dados.sub, email: dados.email, nome: dados.name || "" } : null;
}

// ---------- Rotas /conta/* ----------

async function sha256hex(s: string) {
  const h = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s));
  return [...new Uint8Array(h)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

function aleatorio(bytes = 32) {
  const a = crypto.getRandomValues(new Uint8Array(bytes));
  return btoa(String.fromCharCode(...a)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

/** Valida e limpa a lista de registros que veio do app. */
export function validarRegistros(x: unknown, agoraMs = Date.now()): Registro[] | null {
  if (!Array.isArray(x) || x.length > MAX_POR_ENVIO) return null;
  const out: Registro[] = [];
  for (const r of x) {
    if (!r || typeof r.chave !== "string" || !CHAVE_OK.test(r.chave)) return null;
    if (r.valor !== null && (typeof r.valor !== "string" || r.valor.length > MAX_VALOR)) return null;
    const t = Number(r.t);
    if (!Number.isFinite(t) || t <= 0) return null;
    // Relógio do celular adiantado não pode "ganhar para sempre": limita a 1 dia no futuro.
    out.push({ chave: r.chave, valor: r.valor, t: Math.min(Math.trunc(t), agoraMs + 86_400_000) });
  }
  return out;
}

/**
 * Atende /conta/entrar, /conta/baixar, /conta/enviar, /conta/sair e /conta/apagar.
 * [erroDeLogin] conta tentativas inválidas por IP (o mesmo bloqueio de força bruta do coach).
 */
export async function rotaConta(
  rota: string,
  req: Request,
  env: EnvNuvem,
  erroDeLogin: () => Promise<unknown>,
  limitar: (usuario: string) => Promise<string | null>,
  compras: ComprasDaConta,
): Promise<Response> {
  if (!env.GOOGLE_CLIENT_ID) return json({ erro: "O login ainda não foi ativado no servidor." }, 503);
  const lido = await lerJson<Record<string, unknown>>(req, MAX_CORPO);
  if (!lido.ok) return json({ erro: lido.grande ? "Dados grandes demais para enviar de uma vez." : "JSON inválido." }, lido.grande ? 413 : 400);
  const body = lido.valor && typeof lido.valor === "object" ? lido.valor : {};

  if (rota === "/conta/entrar") {
    const token = typeof body.idToken === "string" ? body.idToken : "";
    let id: Identidade | null = null;
    try {
      id = token.length < 4000 ? await conferirTokenGoogle(token, env.GOOGLE_CLIENT_ID) : null;
    } catch {
      return json({ erro: "Não consegui falar com a Google agora. Tente de novo." }, 503);
    }
    if (!id) {
      await erroDeLogin();
      return json({ erro: "Login inválido. Tente entrar de novo." }, 401);
    }
    const usuario = (await sha256hex("google:" + id.sub)).slice(0, 32);
    const segredo = aleatorio();
    await env.NUVEM.get(env.NUVEM.idFromName(usuario)).novaSessao(await sha256hex(segredo), id.email);
    return json({ sessao: usuario + "." + segredo, email: id.email, nome: id.nome });
  }

  // Demais rotas: precisa da sessão.
  const m = (req.headers.get("authorization") || "").trim().match(/^Conta\s+([0-9a-f]{32})\.([A-Za-z0-9_-]{20,100})$/);
  if (!m) {
    await erroDeLogin();
    return json({ erro: "Entre com a sua conta Google de novo." }, 401);
  }
  const nuvem = env.NUVEM.get(env.NUVEM.idFromName(m[1]));
  const hash = await sha256hex(m[2]);
  if (!(await nuvem.sessaoValida(hash))) {
    await erroDeLogin();
    return json({ erro: "Sua sessão terminou. Entre com a sua conta Google de novo." }, 401);
  }
  const estourou = await limitar(m[1]);
  if (estourou) return json({ erro: estourou }, 429);

  switch (rota) {
    case "/conta/baixar": {
      const desde = Math.max(0, Math.trunc(Number(body.desde) || 0));
      // Junto vão os produtos comprados que estão ligados a esta conta e valem agora.
      return json({ ...(await nuvem.baixar(desde)), produtos: await compras.ativos(m[1]) });
    }
    case "/conta/vincular": {
      const produto = typeof body.produto === "string" ? body.produto : "";
      const token = typeof body.token === "string" ? body.token : "";
      if (!/^[a-z0-9_.]{1,64}$/.test(produto) || !/^[A-Za-z0-9._\-]{10,600}$/.test(token)) return json({ erro: "Compra inválida." }, 400);
      const r = await compras.vincular(m[1], produto, token);
      return r.ok ? json({ ok: true, produtos: await compras.ativos(m[1]) }) : json({ erro: r.erro }, r.status);
    }
    case "/conta/enviar": {
      const regs = validarRegistros(body.registros);
      if (!regs) return json({ erro: "Registros inválidos." }, 400);
      const r = await nuvem.enviar(regs);
      return "erro" in r ? json(r, 413) : json(r);
    }
    case "/conta/sair":
      await nuvem.fecharSessao(hash);
      return json({ ok: true });
    case "/conta/apagar":
      await nuvem.apagarTudo();
      return json({ ok: true });
    default:
      return json({ erro: "Rota desconhecida." }, 404);
  }
}
