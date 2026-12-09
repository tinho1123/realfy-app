# Realfy

App Android de treino, alimentação, sono e evolução, com coach de IA. Feito em **Flutter** (Dart).

## O que já faz (versão 1)

O app tem 4 abas (Hoje, Treino, Comida, Progresso) e o coach num botão flutuante. Perfil, lembretes e Premium ficam no círculo com a inicial, no canto da tela Hoje.

- **Hoje**: o próximo passo em destaque (treino, proteína, água ou sono), a lista "Seu dia" com uma ação de um toque em cada item e os primeiros passos para quem acabou de chegar.
- **Treino**: treino de hoje (o botão já abre a sessão), outros treinos, cardio e alongamento; em "Organizar": Minha semana, Monte seu treino e catálogo. Na sessão: registro de séries (kg e repetições), sugestão de carga com base na última vez.
- **Comida**: proteína do dia, botão único "Registrar refeição" (foto, toque rápido ou escrever), refeições de hoje, plano alimentar e gráfico da semana.
- **Refeição com foto**, de dois jeitos (a pessoa escolhe):
  - *Marcar alimentos* (grátis, sem internet): foto do prato, lista rápida (os mais usados sobem), medida caseira ou gramas. Calorias, proteína, carboidrato e gordura vêm da **Tabela TACO** (`assets/taco.json`, gerada por `tool/gerar_taco.py`). Código de barras pelo **Open Food Facts** (gratuito, precisa de internet).
  - *IA analisa a foto* (só com o coach ligado): o servidor do coach pede ao Claude Haiku os alimentos e as gramas; a pessoa revisa antes de salvar.
  - Barra com a meta do dia ("faltam X g de proteína") e dá para somar outra foto depois na mesma refeição.
- **Progresso**: resumo da semana, peso com gráfico, sono, fotos de evolução, recordes e histórico de cargas, check-in de domingo.
- **Coach** (botão flutuante): chat com IA (precisa do servidor, veja abaixo).

Os dados ficam **salvos no próprio celular** por enquanto. Quando o login entrar, a troca para banco de dados é feita em um lugar só: `lib/data/repositorio.dart`.

## Como baixar o APK (sem instalar nada)

Cada APK sai com versão: o nome vem de `version:` no `pubspec.yaml` (ex.: `1.2.0`) e o número do build é o número da execução do GitHub Actions, que sempre aumenta. A versão aparece no app em **Perfil > Sobre**.

- **Versões da main**: aba **Releases** do repositório, arquivo `realfy-v<versão>-build<n>.apk`.
- **Pull requests**: aba **Actions** > execução de **Android APK** > **Artifacts** > `realfy-v<versão>-build<n>` (vem um .zip com o APK).

Passe o APK para o celular e abra. O Android vai pedir para permitir "instalar apps de fontes desconhecidas".

Para lançar uma versão nova (ex.: 1.3.0), mude `version:` no `pubspec.yaml`. O número do build não precisa ser mexido.

### Chave de assinatura

Para cada APK novo instalar por cima do anterior (sem perder os dados), todos precisam ser assinados com a mesma chave. Gere uma vez no seu computador (precisa do Java):

```bash
keytool -genkeypair -v -keystore realfy-release.jks -storetype PKCS12 -keyalg RSA -keysize 2048 -validity 10000 -alias realfy
base64 -w0 realfy-release.jks   # no macOS: base64 -i realfy-release.jks
```

E cadastre em **Settings > Secrets and variables > Actions > Secrets**:

| Secret | Conteúdo |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | a saída do comando `base64` |
| `ANDROID_KEYSTORE_PASSWORD` | a senha que você escolheu |
| `ANDROID_KEY_ALIAS` | `realfy` |
| `ANDROID_KEY_PASSWORD` | a mesma senha |

Guarde o `.jks` e a senha num lugar seguro: sem eles não dá para atualizar o app (nem na Play Store). Sem os Secrets, o build usa uma chave de debug e avisa.

## Como rodar no computador (para desenvolver)

1. Instale o Flutter: https://docs.flutter.dev/get-started/install (escolha Android).
2. No terminal, dentro da pasta do projeto:
   ```
   flutter pub get
   flutter run
   ```
3. Testes: `flutter test`.

## Estrutura

```
lib/
  main.dart              abas e inicialização
  screens/               uma tela por aba (hoje, comida, corpo, historico, coach) + check-in
  logic/regras.dart      regras do plano (séries por semana, progressão de carga, resumos)
  data/plano.dart        lê assets/plano.json (ficha de treino e cardápio)
  data/repositorio.dart  onde os dados são salvos (celular + backup na nuvem)
  models/dia.dart        formato de cada dia registrado
  widgets/               cores, cartões, desenhos dos exercícios e gráficos
assets/
  plano.json             ficha de treino do ciclo 1, atalhos e cardápio (edite aqui)
  poses.json             desenhos dos exercícios
coach-server/            servidor do coach de IA (Cloudflare Workers)
```

## Coach de IA: como funciona e como ligar

A chave da API da IA **nunca** vai dentro do app (qualquer pessoa conseguiria extrair). O caminho é:

```
celular (Realfy)  →  servidor do coach (Cloudflare, grátis)  →  API da Anthropic
                     guarda a chave como segredo
```

O app envia a conversa e um resumo dos seus registros; o servidor junta as regras do coach, chama a IA e devolve só o texto. Um **código de acesso** (digitado no app) impede que outras pessoas usem o seu servidor.

Para ligar (custa dinheiro na API, por isso está desligado):

1. Crie uma conta em https://console.anthropic.com, gere uma chave de API e **defina um limite de gasto mensal** (Billing > Limits).
2. Crie uma conta grátis em https://dash.cloudflare.com.
3. No computador, dentro de `coach-server/`:
   ```
   npm install
   npx wrangler login
   npx wrangler secret put ANTHROPIC_API_KEY
   npx wrangler secret put ACCESS_CODE
   npx wrangler secret put PERFIL
   npx wrangler deploy
   ```
   O deploy mostra um endereço tipo `https://realfy-coach.SEU-USUARIO.workers.dev`.
4. No GitHub: Settings > Secrets and variables > Actions > Variables > `COACH_URL` = esse endereço. O próximo APK já vem com o coach ligado.

O modelo de IA fica em `coach-server/wrangler.toml` (`MODEL`).

### Travas do coach (contra spam e gasto)

Tudo isso roda no servidor **antes** de chamar a Anthropic, então o que é barrado não custa nada:

- **Limite de uso**: 5 mensagens por minuto e 40 por dia; 2 fotos por minuto e 10 por dia (o dia vira à meia-noite de Brasília).
- **Teto do mês**: o servidor soma o custo real de cada resposta (pelos tokens) e para em US$4 por mês, abaixo do limite de US$5 da Anthropic.
- **Só assuntos do Realfy**: pedidos de programação, código colado e tentativas de mudar as regras do coach ("ignore as instruções…") recebem uma resposta pronta, sem ir para a IA. O que passar desse filtro ainda cai na regra do coach de só falar de treino, alimentação, sono e o app.
- **Tamanho**: mensagem nova com até 1000 caracteres; foto até ~3 MB e precisa ser JPEG, PNG ou WebP de verdade.
- **Código errado**: 10 tentativas erradas numa hora bloqueiam aquele endereço até a hora virar.

Os números ficam em `coach-server/wrangler.toml` (`[vars]`); mude e rode `npx wrangler deploy` de novo. Os contadores usam um Durable Object com SQLite, que está no plano grátis da Cloudflare e é criado sozinho no deploy.

O mesmo servidor atende a **análise de foto de refeição** (rota `/foto`): recebe a foto, manda para a IA junto com a lista da Tabela TACO e devolve os alimentos com as gramas estimadas. Cada foto custa uma fração de centavo de dólar no Haiku. Enquanto o `COACH_URL` não estiver configurado ou o código de acesso não estiver salvo no app, esse modo aparece desligado e explicado na tela.

## Premium e compras

| Produto (id na Play Console) | Tipo | Libera |
|---|---|---|
| — | grátis | todos os registros, treino do plano, Minha semana, foto marcando alimentos (TACO, sem IA) |
| `monte_seu_treino` | produto único | montar os próprios treinos |
| `monte_sua_nutricao` | produto único | plano alimentar com IA: 1 por mês + 3 ajustes (renova dia 1º) |
| `realfy_premium` | assinatura mensal | coach IA + foto com IA + os dois acima |

- **App**: `lib/servicos/compras.dart`. Sem `--dart-define=COBRANCA_REAL=true` o app fica em modo de teste (compras únicas liberam sem cobrar; premium só com o código de acesso). No GitHub, a variável `COBRANCA_REAL=true` liga a cobrança no APK.
- **Servidor**: o app manda `Authorization: Play <produto> <token da compra>`; o servidor confere na Google Play Developer API (conta de serviço no segredo `GOOGLE_PLAY_CONTA`) e guarda o resultado por até 1 hora. O código de acesso (`Bearer`) continua liberando tudo para o dono.
- **Limites por assinante** (`wrangler.toml`): os mesmos de mensagens/fotos por dia, agora contados por pessoa, mais um teto de gasto de US$1,50 por mês por assinante e o teto geral do mês.
- **Não precisa de login** para o premium: a conta Google da Play identifica a compra. Login (issue #20) fica para backup e troca de aparelho.

## Login com Google e backup na nuvem

O login é **obrigatório**: no primeiro acesso, depois da abertura, vem a tela "Entrar com Google" e o app só segue (apresentação, triagem, abas) com a conta. Sair da conta volta para essa tela. Compilações sem `COACH_URL` não pedem login.

Com login, os registros (dias, treinos montados, perfil, plano, lembretes, chat) vão para a nuvem sozinhos
e voltam ao entrar num celular novo. Fotos de progresso, código de acesso e compras não sobem
(as compras a Google Play devolve sozinha). Tudo grátis:

- **Servidor**: o mesmo `coach-server` (rotas `/conta/*`). Os dados ficam num Durable Object com SQLite,
  um por pessoa, no plano grátis da Cloudflare. O app nunca vê senha: a Google entrega um "ID token",
  o servidor confere a assinatura e cria uma sessão.
- **Como sincroniza**: cada dia/configuração é um registro; ganha a mudança mais nova. Sobe uns 20 s depois de
  mudar algo, ao sair do app e ao voltar. Na primeira vez num celular novo, o perfil e o plano da nuvem
  valem mais que o que foi preenchido antes do login.
- **Apagar conta**: Perfil > Seus dados > "Apagar conta e dados da nuvem" (a Google Play exige essa opção).

### Como ligar (uma vez)

1. Em <https://console.cloud.google.com>, com a sua conta Google, crie um projeto "Realfy" (grátis, não pede cartão).
2. Em **Google Auth Platform > Branding**, preencha nome do app (Realfy) e e-mail de suporte. Em **Audience**, escolha
   **External**. Enquanto estiver em "Testing", só os e-mails em **Test users** conseguem entrar (adicione o seu).
   Para liberar para todo mundo, clique em **Publish app** (o login básico, só e-mail e nome, não precisa de revisão da Google).
3. Em **Clients > Create client**, crie um do tipo **Web application** (nome "Realfy servidor"). Copie o **Client ID**.
4. Crie outro do tipo **Android**: pacote `com.realfyfit.app` e o **SHA-1** que aparece no resumo de qualquer execução do
   GitHub Actions ("SHA-1 do certificado (login Google)"). Quando o app estiver na Play Store, crie mais um cliente
   Android com o SHA-1 da "chave de assinatura do app" da Play Console (a Play assina de novo o app).
5. O Client ID do passo 3 já está no app (`lib/servicos/nuvem.dart`). Para trocar sem mexer no código, crie a variável `GOOGLE_WEB_CLIENT_ID` no GitHub (Settings > Secrets and variables > Actions > **Variables**).
6. Em `coach-server/wrangler.toml`, ponha o mesmo Client ID em `GOOGLE_CLIENT_ID` e publique: `npx.cmd wrangler deploy`.
7. Instale o APK novo e entre em Perfil > Seus dados > **Entrar com Google**.

## Publicação automática do servidor

A cada merge na main que mexe em `coach-server/` (ou em `assets/taco.json`), o GitHub Actions publica o servidor
na Cloudflare sozinho (`.github/workflows/servidor.yml`). Merges que só mexem no app não publicam nada.
Para publicar na mão pelo GitHub: Actions > **Servidor (Cloudflare)** > **Run workflow**.

Precisa de três Secrets (Settings > Secrets and variables > Actions > **Secrets**), criados uma vez:

1. `CLOUDFLARE_API_TOKEN`: no painel da Cloudflare, ícone do perfil > **Perfil** > **Tokens de API** > **Criar token** >
   modelo **Editar Cloudflare Workers** (Edit Cloudflare Workers) > em "Recursos da conta" escolha a sua conta >
   **Continuar** > **Criar token**. Copie o token (ele só aparece uma vez).
2. `CLOUDFLARE_ACCOUNT_ID`: na página inicial do painel (Workers e Pages), à direita, "ID da conta".
3. `CONTATO_EMAIL`: o e-mail das páginas de privacidade, termos e exclusão de conta.

Os segredos do Worker (ANTHROPIC_API_KEY, ACCESS_CODE, GOOGLE_PLAY_CONTA) ficam na Cloudflare e não mudam com a publicação.

## Publicar na Play Store

O que já está pronto:

- ID do app: `com.realfyfit.app` (não muda mais depois de publicado).
- A cada merge na main, o GitHub Actions gera o pacote `.aab` assinado com a chave de upload
  (Artifacts da execução, item `...-playstore`).
- Páginas obrigatórias no servidor: `/privacidade`, `/termos` e `/excluir-conta`.
- Textos e imagens da página da loja ficam na pasta do projeto (`realfy-loja/`).

### Envio automático para a Play Console (opcional)

Sem isso, você baixa o `.aab` do Actions e envia na mão em **Testar e lançar > Teste fechado > Criar versão**.
Com isso, cada merge na main já manda a versão nova para os testadores sozinho:

1. Em <https://console.cloud.google.com> (projeto "realfy-app"), **IAM e administrador > Contas de serviço**.
   Se já existe a conta de serviço usada no segredo `GOOGLE_PLAY_CONTA` do servidor, use a mesma; senão,
   **Criar conta de serviço** (nome "realfy-play", sem papéis) e depois **Chaves > Adicionar chave > JSON**.
2. Ative a **Google Play Android Developer API** no mesmo projeto (APIs e serviços > Biblioteca).
3. Na Play Console, **Usuários e permissões > Convidar novos usuários**: cole o e-mail da conta de serviço
   (termina em `iam.gserviceaccount.com`), em **Permissões do app** adicione o Realfy e marque
   **Lançar apps em faixas de teste** (para produção, também "Lançar em produção"). Salve.
4. No GitHub: Settings > Secrets and variables > Actions > **Secrets** > `PLAY_CONTA_SERVICO` = o conteúdo inteiro do JSON.
5. Opcional, em **Variables**: `PLAY_TRILHA` (`alpha` = teste fechado, padrão; `internal`; `beta`; `production`)
   e `PLAY_STATUS` (`completed` = sai direto, padrão; `draft` = fica como rascunho para você revisar e lançar).

O workflow é dividido em jobs (versao, testes, apk, aab, release, play). Se um falhar, **Re-run failed jobs** refaz só ele, sem compilar o resto de novo.
O texto de "novidades" da versão é o título do PR mergeado. O número da versão (build) é o número da execução do
Actions, que sempre aumenta, como a Play exige. Se o envio falhar com "Only releases with status draft may be
created on draft app", o app ainda não teve a primeira versão revisada: crie `PLAY_STATUS` = `draft` até lá.
