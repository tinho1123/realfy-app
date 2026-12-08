// Páginas públicas exigidas pela Google Play, servidas pelo próprio servidor do coach (grátis):
// - GET /privacidade    política de privacidade (URL vai na Play Console e no app)
// - GET /excluir-conta  como pedir a exclusão da conta e dos dados (URL vai na Play Console, em Data safety)
// - GET /termos         termos de uso (URL vai na Play Console, em Conteúdo do app > status de comerciante)
// O e-mail de contato vem da variável CONTATO_EMAIL do wrangler.toml.

const ATUALIZADA = "8 de dezembro de 2026";

const esc = (s: string) => s.replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]!);

function pagina(titulo: string, corpo: string): Response {
  const html = `<!DOCTYPE html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${esc(titulo)} · Realfy</title>
<style>
  body { font: 16px/1.6 system-ui, -apple-system, "Segoe UI", Roboto, sans-serif; color: #1a1f1c; background: #fff; margin: 0; }
  main { max-width: 720px; margin: 0 auto; padding: 32px 20px 64px; }
  h1 { font-size: 28px; margin: 0 0 4px; color: #0f5132; }
  h2 { font-size: 19px; margin: 28px 0 8px; }
  .data { color: #5b665f; margin: 0 0 24px; }
  li { margin: 4px 0; }
  a { color: #0f7a46; }
  @media (prefers-color-scheme: dark) { body { background: #111613; color: #e7ece9; } h1 { color: #6fd39d; } .data { color: #9aa59f; } a { color: #6fd39d; } }
</style>
</head>
<body><main>${corpo}</main></body>
</html>`;
  return new Response(html, {
    headers: {
      "content-type": "text/html; charset=utf-8",
      "cache-control": "public, max-age=3600",
      "content-security-policy": "default-src 'none'; style-src 'unsafe-inline'",
      "x-content-type-options": "nosniff",
    },
  });
}

function contato(email: string | undefined) {
  const e = (email || "").trim();
  return e ? `<a href="mailto:${esc(e)}">${esc(e)}</a>` : "o e-mail de contato informado na página do Realfy na Google Play";
}

export function paginaPrivacidade(email: string | undefined): Response {
  return pagina(
    "Política de privacidade",
    `<h1>Política de privacidade do Realfy</h1>
<p class="data">Atualizada em ${ATUALIZADA}</p>

<p>O Realfy é um app de treino, alimentação e saúde. Esta página explica quais dados o app usa, para quê, com quem eles são compartilhados e como você pode apagá-los. Dúvidas: ${contato(email)}.</p>

<h2>Dados que ficam só no seu celular</h2>
<p>Tudo o que você registra fica guardado no próprio celular: avaliação inicial, treinos e cargas, refeições, água, sono, peso, medidas, check-ins, fotos de progresso e a conversa com o coach. Sem login, esses dados não saem do aparelho, a não ser nos casos descritos abaixo. As fotos de progresso nunca são enviadas para a internet.</p>

<h2>Dados enviados para a internet</h2>
<ul>
  <li><strong>Coach de IA e Monte sua nutrição (Premium):</strong> a mensagem que você escreve e um resumo dos seus registros (treinos, alimentação, sono, peso e objetivo) vão para o servidor do Realfy e para a Anthropic, empresa que fornece a IA, só para gerar a resposta. O servidor do Realfy não guarda as conversas.</li>
  <li><strong>Foto do prato com IA (Premium):</strong> a foto vai para o servidor do Realfy e para a Anthropic só para reconhecer os alimentos. Ela não fica guardada no servidor.</li>
  <li><strong>Login com Google e backup na nuvem (opcional):</strong> se você entrar com a conta Google, guardamos seu e-mail, um identificador da conta e uma cópia dos seus registros (exceto as fotos de progresso) no servidor do Realfy, para fazer backup e levar os dados para outro celular. Não recebemos a sua senha.</li>
  <li><strong>Compras e assinatura:</strong> o pagamento é feito pela Google Play. O Realfy recebe só um código da compra, que é conferido com a Google. Não temos acesso a dados de cartão.</li>
  <li><strong>Código de barras:</strong> ao escanear um produto, só o número do código de barras é enviado ao Open Food Facts para buscar os dados nutricionais.</li>
  <li><strong>Vídeos dos exercícios:</strong> são exibidos pelo player do YouTube, que segue a política de privacidade do Google.</li>
  <li><strong>Denúncias:</strong> se você denunciar uma resposta da IA, guardamos a resposta, a sua pergunta e o motivo para revisar e melhorar o app.</li>
</ul>
<p>O servidor também guarda contadores de uso (quantas mensagens e fotos por dia e o custo do mês) para limitar abusos. Eles não têm seu nome nem seu e-mail.</p>

<h2>Com quem compartilhamos</h2>
<p>Só com os prestadores de serviço necessários para o app funcionar: Cloudflare (hospedagem do servidor), Anthropic (IA do coach, da nutrição e da foto), Google (login, pagamentos e vídeos) e Open Food Facts (busca por código de barras). Não vendemos seus dados, não mostramos anúncios e não usamos ferramentas de rastreamento ou publicidade.</p>

<h2>Segurança</h2>
<p>Toda comunicação com o servidor usa conexão criptografada (HTTPS). As chaves e códigos de acesso ficam no servidor ou numa área do celular fora do backup automático.</p>

<h2>Por quanto tempo guardamos</h2>
<ul>
  <li>Dados no celular: até você apagar no app ou desinstalar o Realfy.</li>
  <li>Backup na nuvem: até você apagar a conta. Uma sessão sem uso por 180 dias expira.</li>
  <li>Denúncias: guardamos as 500 mais recentes.</li>
</ul>

<h2>Seus direitos e como apagar seus dados</h2>
<p>Você pode ver, corrigir e apagar seus registros a qualquer momento no app. Para apagar a conta e todo o backup na nuvem, use <strong>Perfil &gt; Seus dados &gt; Apagar conta e dados da nuvem</strong> no app, ou veja <a href="/excluir-conta">como pedir a exclusão</a>. Pela LGPD, você também pode pedir informações sobre seus dados pelo contato acima.</p>

<h2>Saúde</h2>
<p>O Realfy dá orientações gerais de treino e alimentação e não substitui médico, nutricionista ou fisioterapeuta. O app não é direcionado a crianças.</p>

<h2>Mudanças nesta política</h2>
<p>Se esta política mudar, a data no topo será atualizada e as mudanças importantes serão avisadas no app.</p>`,
  );
}

export function paginaExcluirConta(email: string | undefined): Response {
  return pagina(
    "Excluir conta e dados",
    `<h1>Como excluir sua conta do Realfy</h1>
<p class="data">Atualizada em ${ATUALIZADA}</p>

<h2>Pelo app (na hora)</h2>
<ol>
  <li>Abra o Realfy e vá em <strong>Perfil</strong>.</li>
  <li>Em <strong>Seus dados</strong>, no cartão <strong>Backup automático ligado</strong>, toque em <strong>Apagar conta e dados da nuvem</strong> e confirme.</li>
</ol>
<p>Isso apaga para sempre a sua conta e todo o backup guardado na nuvem (registros, configurações, e-mail e sessões).</p>

<h2>Sem o app</h2>
<p>Mande um e-mail para ${contato(email)} com o assunto <strong>Excluir conta</strong>, usando o mesmo e-mail da conta Google com que você entrou no Realfy. A exclusão é feita em até 30 dias e você recebe a confirmação por e-mail.</p>

<h2>O que é apagado e o que fica</h2>
<ul>
  <li><strong>Apagado:</strong> conta, e-mail, identificador da conta Google, backup dos registros e sessões abertas.</li>
  <li><strong>Fica no celular:</strong> os dados guardados no aparelho continuam lá até você desinstalar o app.</li>
  <li><strong>Fica por obrigação ou segurança:</strong> denúncias de respostas da IA (sem nome nem e-mail) e contadores de uso anônimos, que somem sozinhos com o tempo. Os registros de compra ficam com a Google Play, conforme as regras dela.</li>
</ul>
<p>Assinatura ativa não é cancelada ao apagar a conta: cancele na Google Play em <strong>Pagamentos e assinaturas</strong>.</p>
<p><a href="/privacidade">Política de privacidade</a></p>`,
  );
}

export function paginaTermos(email: string | undefined): Response {
  return pagina(
    "Termos de uso",
    `<h1>Termos de uso do Realfy</h1>
<p class="data">Atualizados em ${ATUALIZADA}</p>

<p>Ao usar o Realfy você concorda com estes termos. Se não concordar, não use o app. Dúvidas: ${contato(email)}.</p>

<h2>1. O que é o Realfy</h2>
<p>O Realfy é um app de treino, alimentação e acompanhamento da evolução. Ele dá orientações <strong>gerais e educativas</strong>. Não é serviço médico, nutricional ou de fisioterapia e não substitui esses profissionais.</p>

<h2>2. Saúde e segurança</h2>
<ul>
  <li>Antes de começar exercícios ou mudar a alimentação, principalmente se você tem alguma condição de saúde, está grávida ou toma remédios, procure um médico.</li>
  <li>Pare o exercício e procure ajuda se sentir dor, tontura, falta de ar ou qualquer sintoma estranho.</li>
  <li>Você é responsável por executar os exercícios com segurança e respeitar seus limites.</li>
  <li>O app é destinado a maiores de 18 anos.</li>
</ul>

<h2>3. Inteligência artificial</h2>
<p>O coach, a análise da foto do prato e os planos gerados usam inteligência artificial e <strong>podem errar</strong>. Confira as informações e use o bom senso. Se uma resposta parecer errada ou inadequada, use o botão Denunciar. Não use a IA para assuntos fora de treino, alimentação e saúde, nem tente burlar os limites de uso.</p>

<h2>4. Premium e compras</h2>
<ul>
  <li>Os recursos Premium e as compras avulsas são pagos pela Google Play, com o preço mostrado na hora da compra.</li>
  <li>A assinatura renova automaticamente até você cancelar na Google Play, em <strong>Pagamentos e assinaturas</strong>. O cancelamento vale a partir do próximo período.</li>
  <li>Reembolsos seguem as regras da Google Play e o Código de Defesa do Consumidor.</li>
  <li>Os recursos com IA têm limites de uso por dia e por mês para manter o serviço funcionando para todos.</li>
</ul>

<h2>5. Seus dados</h2>
<p>O uso dos seus dados está explicado na <a href="/privacidade">política de privacidade</a>. Você pode apagar sua conta a qualquer momento: veja <a href="/excluir-conta">como excluir</a>.</p>

<h2>6. Uso proibido</h2>
<p>Não é permitido copiar, revender ou fazer engenharia reversa do app, atacar o servidor, automatizar pedidos à IA ou usar o Realfy para qualquer fim ilegal. Contas que fizerem isso podem ser bloqueadas.</p>

<h2>7. Disponibilidade e responsabilidade</h2>
<p>Fazemos o possível para o app funcionar bem, mas ele é oferecido "como está" e pode ter falhas ou ficar fora do ar. Na medida permitida pela lei, o Realfy não se responsabiliza por lesões, danos ou perdas causados pelo uso das orientações do app.</p>

<h2>8. Mudanças</h2>
<p>Estes termos podem mudar. A data no topo será atualizada e mudanças importantes serão avisadas no app.</p>

<h2>9. Lei aplicável</h2>
<p>Estes termos seguem as leis do Brasil.</p>

<p><a href="/privacidade">Política de privacidade</a> · <a href="/excluir-conta">Excluir conta</a></p>`,
  );
}
