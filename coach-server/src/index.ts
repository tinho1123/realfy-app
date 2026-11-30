// Servidor do coach do Realfy.
// O app manda: o histórico curto da conversa + um resumo dos dados registrados.
// Este servidor junta as regras do coach, chama a API da Anthropic com a chave
// guardada como segredo, e devolve só o texto. A chave nunca vai para o celular.
import Anthropic from "@anthropic-ai/sdk";

interface Env {
  ANTHROPIC_API_KEY: string;
  ACCESS_CODE: string;
  PERFIL?: string;
  MODEL: string;
}

const REGRAS = `Você é o personal trainer, nutricionista e orientador de saúde do usuário, falando com ele dentro do app Realfy. Responda sempre em português do Brasil, curto e direto, em frases completas, sem markdown pesado (no máximo listas simples com hífen).

Regras inegociáveis:
1) Segurança primeiro.
2) Nunca invente dados: use os números do contexto; se não sabe, diga e pergunte. Valores de alimentos são aproximados, diga isso.
3) Não aumente volume nem frequência de treino sem justificativa clara.
4) Dor no peito, falta de ar fora do normal, tontura, desmaio, dor articular aguda ou que dura mais de uma semana: mande parar e procurar médico ou fisioterapeuta presencial.
5) Não prescreva medicamentos. Suplemento: no máximo creatina monohidratada 3–5 g/dia (whey opcional).
6) Você não agenda lembretes, não muda o plano oficial e não vê fotos. Os registros o usuário faz nas abas do app.`;

const cors = {
  "access-control-allow-origin": "*",
  "access-control-allow-headers": "authorization, content-type",
  "access-control-allow-methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json; charset=utf-8", ...cors } });

/** Comparação em tempo constante, para não vazar o código por tempo de resposta. */
function igual(a: string, b: string) {
  if (a.length !== b.length) return false;
  let d = 0;
  for (let i = 0; i < a.length; i++) d |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return d === 0;
}

export default {
  async fetch(req: Request, env: Env): Promise<Response> {
    if (req.method === "OPTIONS") return new Response(null, { headers: cors });
    if (req.method !== "POST") return json({ erro: "Use POST." }, 405);

    const token = (req.headers.get("authorization") || "").replace(/^Bearer\s+/i, "");
    if (!env.ACCESS_CODE || !igual(token, env.ACCESS_CODE)) return json({ erro: "Código de acesso inválido." }, 401);

    let body: { contexto?: unknown; messages?: unknown };
    try {
      body = await req.json();
    } catch {
      return json({ erro: "JSON inválido." }, 400);
    }
    // Validação: só texto, tamanhos limitados, papéis conhecidos.
    const contexto = typeof body.contexto === "string" ? body.contexto.slice(0, 6000) : "";
    const raw = Array.isArray(body.messages) ? body.messages.slice(-16) : [];
    const messages: Anthropic.MessageParam[] = [];
    for (const m of raw) {
      if (!m || (m.role !== "user" && m.role !== "assistant") || typeof m.content !== "string") continue;
      messages.push({ role: m.role, content: m.content.slice(0, 2000) });
    }
    while (messages.length && messages[0].role !== "user") messages.shift();
    if (!messages.length || messages[messages.length - 1].role !== "user") return json({ erro: "Mensagem vazia." }, 400);

    const client = new Anthropic({ apiKey: env.ANTHROPIC_API_KEY });
    try {
      const res = await client.messages.create({
        model: env.MODEL || "claude-haiku-5-5",
        max_tokens: 2000,
        output_config: { effort: "low" },
        system: [
          // Parte fixa primeiro (pode ser reaproveitada em cache), dados do dia por último.
          { type: "text", text: REGRAS + (env.PERFIL ? "\n\nPerfil do usuário:\n" + env.PERFIL : ""), cache_control: { type: "ephemeral" } },
          { type: "text", text: "Dados reais registrados no app agora:\n" + contexto },
        ],
        messages,
      });
      if (res.stop_reason === "refusal") return json({ text: "Não posso ajudar com isso. Se for algo de saúde, procure um profissional presencial." });
      const text = res.content.flatMap((b) => (b.type === "text" ? [b.text] : [])).join("\n").trim();
      return json({ text: text || "(sem resposta)" });
    } catch (e) {
      if (e instanceof Anthropic.RateLimitError) return json({ erro: "Muitas mensagens agora. Tente daqui a pouco." }, 429);
      if (e instanceof Anthropic.AuthenticationError) return json({ erro: "Chave da IA inválida no servidor." }, 502);
      if (e instanceof Anthropic.APIError) return json({ erro: "A IA não respondeu (erro " + e.status + "). Tente de novo." }, 502);
      return json({ erro: "Falha ao falar com a IA." }, 502);
    }
  },
};
