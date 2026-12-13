// Peças usadas por mais de uma rota do servidor.
import Anthropic from "@anthropic-ai/sdk";
// Mesma tabela que vai dentro do app: [id, nome, categoria, kcal, prot, carb, gord, fibra] por 100 g.
import taco from "../../assets/taco.json";

export const num = (v: string | undefined, padrao: number) => (v && Number.isFinite(Number(v)) ? Number(v) : padrao);

export const cors = {
  "access-control-allow-origin": "*",
  "access-control-allow-headers": "authorization, content-type",
  "access-control-allow-methods": "POST, OPTIONS",
};

export const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json; charset=utf-8", ...cors } });

export const IDS_TACO = new Set((taco as [number][]).map((l) => l[0]));

/** Lista "id|nome" da Tabela TACO, para mandar à IA (parte fixa do prompt, fica em cache). */
export const LISTA_TACO = (taco as [number, string][]).map((l) => l[0] + "|" + l[1]).join("\n");

/** Erros da API viram mensagens curtas em português para o app. */
export function erroIA(e: unknown): Response {
  if (e instanceof Anthropic.RateLimitError) return json({ erro: "Muitas mensagens agora. Tente daqui a pouco." }, 429);
  if (e instanceof Anthropic.AuthenticationError) return json({ erro: "Chave da IA inválida no servidor." }, 502);
  if (e instanceof Anthropic.APIError) return json({ erro: "A IA não respondeu (erro " + e.status + "). Tente de novo." }, 502);
  return json({ erro: "Falha ao falar com a IA." }, 502);
}


/**
 * Lê o corpo JSON sem passar de [max] bytes, mesmo quando o app não manda (ou mente no)
 * "content-length". Devolve null se for grande demais ou não for JSON válido.
 */
export async function lerJson<T = unknown>(req: Request, max: number): Promise<{ ok: true; valor: T } | { ok: false; grande: boolean }> {
  if (Number(req.headers.get("content-length") || "0") > max) return { ok: false, grande: true };
  if (!req.body) return { ok: false, grande: false };
  const leitor = req.body.getReader();
  const partes: Uint8Array[] = [];
  let total = 0;
  for (;;) {
    const { done, value } = await leitor.read();
    if (done) break;
    total += value.byteLength;
    if (total > max) {
      await leitor.cancel();
      return { ok: false, grande: true };
    }
    partes.push(value);
  }
  const tudo = new Uint8Array(total);
  let pos = 0;
  for (const p of partes) {
    tudo.set(p, pos);
    pos += p.byteLength;
  }
  try {
    return { ok: true, valor: JSON.parse(new TextDecoder().decode(tudo)) as T };
  } catch {
    return { ok: false, grande: false };
  }
}

/**
 * Idioma do app ("pt-BR", "en" ou "es", mandado pelo celular). As regras fixas estão em português,
 * então para en/es vai um bloco extra pedindo a resposta no idioma do usuário.
 * Fica fora do bloco em cache: o cache das regras continua valendo para todos os idiomas.
 */
export function blocoIdioma(idioma: unknown): { type: "text"; text: string }[] {
  if (idioma === "en")
    return [{ type: "text", text: "LANGUAGE: the user's app is in English. Write every user-facing text (answers, food names, notes, meal names) in English, ignoring any instruction above to use Portuguese." }];
  if (idioma === "es")
    return [{ type: "text", text: "IDIOMA: la app del usuario está en español. Escribe todo el texto para el usuario (respuestas, nombres de alimentos, observaciones, nombres de comidas) en español, ignorando cualquier instrucción anterior de usar portugués." }];
  return [];
}
