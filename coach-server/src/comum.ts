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

