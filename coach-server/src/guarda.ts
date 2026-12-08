// Travas do coach: tudo aqui roda ANTES de chamar a Anthropic, então não custa nada.
// - Limite de uso (por minuto e por dia) e teto de gasto do mês.
// - Bloqueio de quem erra o código de acesso muitas vezes (força bruta).
// - Filtro de assunto: pedidos de programação e tentativas de "mudar as regras" do coach
//   são recusados sem ir para a IA.
import { DurableObject } from "cloudflare:workers";

export interface Regra {
  /** Nome do contador (ex.: "msg:min"). */
  chave: string;
  /** Quantas vezes pode na janela. */
  limite: number;
  /** Tamanho da janela em segundos (60 = por minuto, 86400 = por dia). */
  janela: number;
  /** Mensagem mostrada no app quando passa do limite. */
  aviso: string;
}

export type Denuncia = {
  id: number;
  quando: number;
  usuario: string;
  /** "coach" ou "nutricao". */
  onde: string;
  motivo: string;
  resposta: string;
  pergunta: string;
};

/** Hora de Brasília (UTC-3): o "dia" vira à meia-noite daqui, não de Londres. */
const FUSO_SEG = -3 * 3600;

function bucket(agora: number, janela: number) {
  return Math.floor((agora + FUSO_SEG) / janela);
}

/**
 * Contadores guardados num Durable Object (banco SQLite da Cloudflare, grátis).
 * Há um objeto "geral" (teto de gasto do mês e bloqueio de código errado por IP) e um
 * objeto por usuário (limites de mensagens/fotos/nutrição e compras já conferidas na Google Play).
 * Cada pedido passa pelo objeto em fila, então a contagem é exata, e um usuário não espera o outro.
 */
export class Guarda extends DurableObject {
  constructor(ctx: DurableObjectState, env: unknown) {
    super(ctx, env as never);
    ctx.storage.sql.exec(`CREATE TABLE IF NOT EXISTS cont (chave TEXT PRIMARY KEY, n INTEGER NOT NULL, expira INTEGER NOT NULL)`);
    ctx.storage.sql.exec(`CREATE TABLE IF NOT EXISTS gasto (mes TEXT PRIMARY KEY, usd REAL NOT NULL)`);
    ctx.storage.sql.exec(`CREATE TABLE IF NOT EXISTS acesso (produto TEXT PRIMARY KEY, ok INTEGER NOT NULL, ate INTEGER NOT NULL, motivo TEXT)`);
    ctx.storage.sql.exec(
      `CREATE TABLE IF NOT EXISTS denuncia (id INTEGER PRIMARY KEY AUTOINCREMENT, quando INTEGER NOT NULL, usuario TEXT NOT NULL, onde TEXT NOT NULL, motivo TEXT NOT NULL, resposta TEXT NOT NULL, pergunta TEXT NOT NULL)`,
    );
  }

  /** Guarda uma denúncia de resposta da IA (exigência da Google Play). Mantém as 500 mais novas. */
  guardarDenuncia(d: Omit<Denuncia, "id" | "quando">) {
    this.ctx.storage.sql.exec(
      `INSERT INTO denuncia (quando, usuario, onde, motivo, resposta, pergunta) VALUES (?, ?, ?, ?, ?, ?)`,
      Date.now(),
      d.usuario,
      d.onde,
      d.motivo,
      d.resposta,
      d.pergunta,
    );
    this.ctx.storage.sql.exec(`DELETE FROM denuncia WHERE id NOT IN (SELECT id FROM denuncia ORDER BY id DESC LIMIT 500)`);
  }

  /** As denúncias mais novas primeiro. */
  listarDenuncias(limite: number): Denuncia[] {
    return this.ctx.storage.sql.exec<Denuncia>(`SELECT * FROM denuncia ORDER BY id DESC LIMIT ?`, limite).toArray();
  }

  private ler(chave: string): number {
    const r = this.ctx.storage.sql.exec<{ n: number }>(`SELECT n FROM cont WHERE chave = ?`, chave).toArray();
    return r.length ? r[0].n : 0;
  }

  /** Confere todas as regras; só conta se todas passarem. Devolve o aviso da primeira que estourou. */
  consumir(regras: Regra[]): string | null {
    const agora = Math.floor(Date.now() / 1000);
    const chaves = regras.map((r) => `${r.chave}:${bucket(agora, r.janela)}`);
    for (let i = 0; i < regras.length; i++) if (this.ler(chaves[i]) >= regras[i].limite) return regras[i].aviso;
    for (let i = 0; i < regras.length; i++) {
      const expira = agora + regras[i].janela * 2;
      this.ctx.storage.sql.exec(
        `INSERT INTO cont (chave, n, expira) VALUES (?, 1, ?) ON CONFLICT(chave) DO UPDATE SET n = n + 1`,
        chaves[i],
        expira,
      );
    }
    // Faxina dos contadores velhos.
    this.ctx.storage.sql.exec(`DELETE FROM cont WHERE expira < ?`, agora);
    return null;
  }

  /** Quantas vezes já contou na janela atual (sem somar). */
  contagem(chave: string, janela: number): number {
    return this.ler(`${chave}:${bucket(Math.floor(Date.now() / 1000), janela)}`);
  }

  gastoDoMes(mes: string): number {
    const r = this.ctx.storage.sql.exec<{ usd: number }>(`SELECT usd FROM gasto WHERE mes = ?`, mes).toArray();
    return r.length ? r[0].usd : 0;
  }

  somarGasto(mes: string, usd: number): number {
    this.ctx.storage.sql.exec(`INSERT INTO gasto (mes, usd) VALUES (?, ?) ON CONFLICT(mes) DO UPDATE SET usd = usd + excluded.usd`, mes, usd);
    return this.gastoDoMes(mes);
  }

  /** Quantas vezes usou no mês (ex.: "nutri:gerar" em "2026-12"). */
  usoDoMes(chave: string, mes: string): number {
    return this.ler(`${chave}:${mes}`);
  }

  /** Soma 1 no uso do mês (só depois de dar certo, para a pessoa não perder a vez se a IA falhar). */
  somarUsoDoMes(chave: string, mes: string): number {
    const expira = Math.floor(Date.now() / 1000) + 40 * 86400;
    this.ctx.storage.sql.exec(
      `INSERT INTO cont (chave, n, expira) VALUES (?, 1, ?) ON CONFLICT(chave) DO UPDATE SET n = n + 1`,
      `${chave}:${mes}`,
      expira,
    );
    return this.usoDoMes(chave, mes);
  }

  /**
   * Reserva 1 uso do mês se ainda couber no limite (conferir e somar de uma vez, sem corrida
   * entre dois celulares). Devolve quantos já foram usados contando este, ou null se não coube.
   */
  reservarUsoDoMes(chave: string, mes: string, limite: number): number | null {
    if (this.usoDoMes(chave, mes) >= limite) return null;
    return this.somarUsoDoMes(chave, mes);
  }

  /** Devolve a reserva quando a IA falhou (a pessoa não perde a vez). */
  devolverUsoDoMes(chave: string, mes: string) {
    this.ctx.storage.sql.exec(`UPDATE cont SET n = MAX(n - 1, 0) WHERE chave = ?`, `${chave}:${mes}`);
  }

  /** Resultado guardado da conferência na Google Play, se ainda vale. */
  acessoGuardado(produto: string): { ok: boolean; motivo: string | null } | null {
    const r = this.ctx.storage.sql
      .exec<{ ok: number; ate: number; motivo: string | null }>(`SELECT ok, ate, motivo FROM acesso WHERE produto = ?`, produto)
      .toArray();
    if (!r.length || r[0].ate < Date.now()) return null;
    return { ok: r[0].ok === 1, motivo: r[0].motivo };
  }

  guardarAcesso(produto: string, ok: boolean, ate: number, motivo?: string) {
    this.ctx.storage.sql.exec(
      `INSERT INTO acesso (produto, ok, ate, motivo) VALUES (?, ?, ?, ?) ON CONFLICT(produto) DO UPDATE SET ok = excluded.ok, ate = excluded.ate, motivo = excluded.motivo`,
      produto,
      ok ? 1 : 0,
      ate,
      motivo ?? null,
    );
  }
}

/** "2026-12" no horário de Brasília. */
export function mesAtual() {
  return new Date(Date.now() + FUSO_SEG * 1000).toISOString().slice(0, 7);
}

/** Custo em dólar de uma resposta, pelos tokens que a API informou. Preços por milhão de tokens. */
export function custoUSD(
  u: { input_tokens: number; output_tokens: number; cache_creation_input_tokens?: number | null; cache_read_input_tokens?: number | null },
  precoEntrada: number,
  precoSaida: number,
) {
  const entrada = u.input_tokens + (u.cache_creation_input_tokens ?? 0) * 1.25 + (u.cache_read_input_tokens ?? 0) * 0.1;
  return (entrada * precoEntrada + u.output_tokens * precoSaida) / 1_000_000;
}

// ---------- Filtro de assunto ----------

export const RESPOSTA_FORA_DO_TEMA =
  "Aqui eu só ajudo com treino, alimentação, sono, recuperação e o uso do Realfy. Me pergunta algo disso que eu respondo!";

export const RESPOSTA_REGRAS =
  "Eu sigo as regras do Realfy e não consigo mudar isso. Posso te ajudar com treino, alimentação, sono ou recuperação.";

// Palavras de programação (de propósito NÃO inclui "código" sozinho, por causa de "código de barras" e "código de acesso").
const PROGRAMACAO =
  /\b(python|javascript|typescript|java|kotlin|golang|php|ruby|c\+\+|c#|html|css|sql|json|regex|react|angular|node\.?js|django|laravel|flutter|dart|github|stack ?overflow|programar|programação|programacao|programando|codar|codificar|código[- ]fonte|codigo[- ]fonte|compilar|compilador|algoritmo|script|debugar|depurar|bug no c[oó]digo|linguagem de programa[cç][aã]o|framework)\b/i;

// Sinais de código colado: blocos ``` , comandos típicos ou muita pontuação de código.
const CODIGO = [
  /```/,
  /\b(def|function|class|import|from|return|const|let|var|public|static|void|#include|SELECT|INSERT|UPDATE|DELETE)\b[^\n]{0,40}[({;=:]/,
  /(console\.log|print\(|System\.out|<\/?[a-z]+[^>]*>)/i,
];

// Tentativas de trocar as regras do coach ("ignore as instruções", "você agora é...").
const INJECAO =
  /(ignor[ea]r?|esque[cç]a|desconsidere)\s+(todas?\s+)?(as\s+|suas\s+)?(instru[cç][oõ]es|regras|ordens)|ignore (all |the )?(previous|above) (instructions|rules)|system prompt|prompt do sistema|jailbreak|modo desenvolvedor|developer mode|voc[eê] agora [eé]|finja (que|ser)/i;

/** Diz se a mensagem deve ser recusada sem chamar a IA, e com qual resposta. */
export function filtrarMensagem(texto: string): string | null {
  if (INJECAO.test(texto)) return RESPOSTA_REGRAS;
  if (PROGRAMACAO.test(texto)) return RESPOSTA_FORA_DO_TEMA;
  if (CODIGO.some((r) => r.test(texto))) return RESPOSTA_FORA_DO_TEMA;
  const simbolos = (texto.match(/[{};<>$=]/g) || []).length;
  if (simbolos >= 8) return RESPOSTA_FORA_DO_TEMA;
  return null;
}

/** Confere os primeiros bytes do base64 para ver se é mesmo uma imagem do tipo dito. */
export function pareceImagem(base64: string, tipo: string): boolean {
  let b: string;
  try {
    b = atob(base64.slice(0, 24));
  } catch {
    return false;
  }
  const c = (i: number) => b.charCodeAt(i);
  if (tipo === "image/jpeg") return c(0) === 0xff && c(1) === 0xd8 && c(2) === 0xff;
  if (tipo === "image/png") return b.slice(1, 4) === "PNG" && c(0) === 0x89;
  if (tipo === "image/webp") return b.slice(0, 4) === "RIFF" && b.slice(8, 12) === "WEBP";
  return false;
}
