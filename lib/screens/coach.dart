import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

import '../logic/regras.dart';
import '../models/dia.dart';
import '../state/diario.dart';
import '../widgets/comuns.dart';
import '../widgets/denuncia.dart';
import '../widgets/digitando.dart';
import '../widgets/tema.dart';
import 'premium.dart';
import '../l10n/tr.dart';

/// Endereço do servidor do coach, definido na compilação:
///   flutter build apk --dart-define=COACH_URL=https://realfy-coach.SEU-USUARIO.workers.dev
/// A chave da API da IA fica SÓ no servidor. O app nunca vê a chave.
const coachUrl = String.fromEnvironment('COACH_URL');

/// Endereço de uma página pública do servidor (ex.: "privacidade", "excluir-conta").
String paginaDoServidor(String pagina) {
  final u = Uri.parse(coachUrl);
  return u.replace(path: '${u.path.replaceAll(RegExp(r'/+$'), '')}/$pagina').toString();
}

class TelaCoach extends StatefulWidget {
  final Diario s;
  final String k;
  const TelaCoach({super.key, required this.s, required this.k});
  @override
  State<TelaCoach> createState() => _TelaCoachState();
}

class _TelaCoachState extends State<TelaCoach> {
  final _msg = TextEditingController();
  final _rolagem = ScrollController();
  bool _pendente = false;

  @override
  void dispose() {
    _msg.dispose();
    _rolagem.dispose();
    super.dispose();
  }

  /// Desce até o fim da conversa (última mensagem / balão de digitando).
  void _descer() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_rolagem.hasClients) return;
      final reduzir = MediaQuery.disableAnimationsOf(context);
      final fim = _rolagem.position.maxScrollExtent;
      if (reduzir) {
        _rolagem.jumpTo(fim);
      } else {
        _rolagem.animateTo(fim, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _enviar() async {
    final s = widget.s, txt = _msg.text.trim(), credencial = s.credencial('coach');
    if (txt.isEmpty || _pendente || credencial == null) return;
    final msgs = [...s.chat, ChatMsg('user', txt)];
    s.setChat(msgs);
    _msg.clear();
    setState(() => _pendente = true);
    _descer();
    final hist = msgs.where((m) => m.role != 'sys').toList();
    final ult = hist.length > 16 ? hist.sublist(hist.length - 16) : hist;
    while (ult.isNotEmpty && ult.first.role != 'user') {
      ult.removeAt(0);
    }
    try {
      final r = await http
          .post(
            Uri.parse(coachUrl),
            headers: {'content-type': 'application/json', 'authorization': credencial},
            body: jsonEncode({'idioma': idiomaServidor, 'contexto': contexto(s.dias, widget.k), 'messages': ult.map((m) => m.toJson()).toList()}),
          )
          .timeout(const Duration(seconds: 60));
      final j = (() {
        try {
          return jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
        } catch (_) {
          return <String, dynamic>{};
        }
      })();
      if (r.statusCode == 401 && s.acessoDono) {
        s.setCodigoCoach(null);
        throw tr('Código de acesso errado. Digite de novo.');
      }
      if (r.statusCode == 401 || r.statusCode == 403 || r.statusCode == 503) throw j['erro'] ?? tr('Não consegui confirmar a sua assinatura. Tente de novo.');
      if (r.statusCode == 429) throw j['erro'] ?? tr('Limite de mensagens atingido. Tente mais tarde.');
      if (r.statusCode != 200) throw j['erro'] ?? tr('Não consegui responder agora. Tente de novo.');
      s.setChat([...s.chat, ChatMsg('assistant', '${j['text'] ?? tr('(sem resposta)')}')]);
    } catch (e) {
      s.setChat([...s.chat, ChatMsg('sys', e is String ? e : tr('Sem conexão com o coach. Tente de novo.'))]);
    }
    if (mounted) {
      setState(() => _pendente = false);
      _descer();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s, c = context.cores;
    final Widget corpo;
    if (coachUrl.isEmpty) {
      corpo = Cartao(
        children: [
          Row(
            spacing: 12,
            children: [
              IconeQuadro(Icons.auto_awesome_rounded),
              Expanded(child: Titulo(tr('Seu coach de IA está chegando'), size: 18)),
            ],
          ),
          Text(tr('O chat com o coach precisa de um pequeno servidor para guardar a chave da IA com segurança. Ele ainda não foi ligado nesta versão.')),
          Pequeno(tr('Enquanto isso, registre tudo nas abas. Seus dados ficam neste celular e o coach vai usá-los quando for ligado.'), muted: true),
        ],
      );
    } else if (s.credencial('coach') == null) {
      corpo = Cartao(
        children: [
          Row(
            spacing: 12,
            children: [
              IconeQuadro(Icons.workspace_premium_rounded),
              Expanded(child: Titulo(tr('O coach de IA é do Premium'), size: 18)),
            ],
          ),
          Text(tr('Converse com o coach sobre treino, alimentação e sono, com base no que você registra no Realfy.')),
          Pequeno(tr('Os registros continuam grátis. O Premium também libera a foto do prato com IA, o Monte sua nutrição e o Monte seu treino.'), muted: true),
          FilledButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaPremium(s: s))),
            icon: const Icon(Icons.workspace_premium_rounded),
            label: Text(tr('Conhecer o Premium')),
          ),
          TextButton(onPressed: () => pedirCodigoAcesso(context, s), child: Text(tr('Tenho um código de acesso'))),
        ],
      );
    } else {
      corpo = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Cartao(
            children: [
              Pequeno(
                tr(
                  'Fale como no chat: "comi 3 ovos e arroz, deu quanto de proteína?", "o leg press ficou leve, subo?". Por enquanto o coach responde; o registro você faz nas abas.',
                ),
              ),
            ],
          ),
          if (s.chat.isEmpty) Center(child: Pequeno(tr('Nenhuma conversa ainda.'), muted: true)),
          for (final (i, m) in s.chat.indexed)
            Align(
              alignment: m.role == 'user' ? Alignment.centerRight : (m.role == 'sys' ? Alignment.center : Alignment.centerLeft),
              child: Container(
                constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: m.role == 'sys'
                    ? null
                    : BoxDecoration(
                        color: m.role == 'user' ? c.accent : c.surface,
                        border: m.role == 'user' ? null : Border.all(color: c.line),
                        borderRadius: BorderRadius.circular(12),
                      ),
                child: m.role != 'assistant'
                    ? Text(
                        m.content,
                        style: TextStyle(color: m.role == 'user' ? c.accentInk : c.muted, fontSize: m.role == 'sys' ? 12 : 15),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(m.content, style: TextStyle(color: c.ink, fontSize: 15)),
                          // Regra da Google Play: toda resposta da IA pode ser denunciada sem sair do app.
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              style: TextButton.styleFrom(
                                foregroundColor: c.muted,
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(horizontal: 6),
                                textStyle: const TextStyle(fontSize: 12),
                              ),
                              onPressed: () => denunciarRespostaIA(
                                context,
                                credencial: s.credencial('coach'),
                                onde: 'coach',
                                resposta: m.content,
                                pergunta: s.chat.take(i).lastWhere((x) => x.role == 'user', orElse: () => ChatMsg('user', '')).content,
                              ),
                              icon: const Icon(Icons.flag_outlined, size: 16),
                              label: Text(tr('Denunciar')),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          if (_pendente) const BalaoDigitando(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _msg,
                  minLines: 1,
                  maxLines: 5,
                  maxLength: 1000,
                  decoration: InputDecoration(hintText: tr('Escreva para o coach')),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(onPressed: _pendente ? null : _enviar, child: Text(tr('Enviar'))),
            ],
          ),
          if (s.chat.isNotEmpty || s.acessoDono)
            Wrap(
              spacing: 8,
              children: [
                if (s.chat.isNotEmpty) TextButton(onPressed: () => s.setChat([]), child: Text(tr('Limpar conversa'))),
                if (s.acessoDono)
                  TextButton.icon(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaDenuncias(credencial: s.credencial('coach')!))),
                    icon: const Icon(Icons.flag_outlined, size: 18),
                    label: Text(tr('Denúncias recebidas')),
                  ),
              ],
            ),
        ],
      );
    }
    return ListView(
      controller: _rolagem,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        Text(
          tr('Coach'),
          style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: c.ink),
        ),
        Pequeno(tr('Tire dúvidas de treino e alimentação'), muted: true),
        const SizedBox(height: 16),
        corpo,
      ],
    );
  }
}
