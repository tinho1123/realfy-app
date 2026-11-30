# Realfy

App Android de treino, alimentação, sono e evolução, com coach de IA. Feito em **Flutter** (Dart).

## O que já faz (versão 1)

- **Hoje**: treino do dia (A, B, C, cardio ou descanso), desenho de cada exercício, registro de séries (kg e repetições), sugestão de carga com base na última vez, botões "Vou começar" e "Feito".
- **Comida**: refeições do dia com proteína, atalhos (ovo, frango, leite…), meta de 130–160 g e gráfico da semana.
- **Corpo**: sono (hora que deitou e acordou), peso com gráfico, fotos de evolução e backup dos dados.
- **Histórico**: evolução das cargas por exercício e resumo dos últimos 28 dias.
- **Check-in de domingo**: resumo da semana, disposição, dor e observações.
- **Coach**: chat com IA (precisa do servidor, veja abaixo).

Os dados ficam **salvos no próprio celular** por enquanto. Quando o login entrar, a troca para banco de dados é feita em um lugar só: `lib/data/repositorio.dart`.

## Como baixar o APK (sem instalar nada)

1. Abra a aba **Actions** do repositório no GitHub.
2. Entre na execução mais recente de **Android APK** que terminou com ✅.
3. Em **Artifacts**, baixe `realfy-apk` (vem um .zip com o `app-release.apk`).
4. Passe o APK para o celular e abra. O Android vai pedir para permitir "instalar apps de fontes desconhecidas".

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
  data/repositorio.dart  onde os dados são salvos (hoje: celular)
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
