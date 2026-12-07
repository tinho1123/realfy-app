import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

import '../logic/regras.dart';
import '../models/dia.dart';
import '../state/diario.dart';
import '../widgets/comuns.dart';
import '../widgets/digitando.dart';
import '../widgets/tema.dart';

/// Endereço do servidor do coach, definido na compilação:
///   flutter build apk --dart-define=COACH_URL=https://realfy-coach.SEU-USUARIO.workers.dev
/// A chave da API da IA fica SÓ no servidor. O app nunca vê a chave.
const coachUrl = String.fromEnvironment('COACH_URL');

class TelaCoach extends StatefulWidget {
  final Diario s;
  final String k;
  const TelaCoach({super.key, required this.s, required this.k});
  @override
  State<TelaCoach> createState() => _TelaCoachState();
}

class _TelaCoachState extends State<TelaCoach> {
  final _msg = TextEditingController(), _codigo = TextEditingController();
  final _rolagem = ScrollController();
  bool _pendente = false;

  @override
  void dispose() {
    _msg.dispose();
    _codigo.dispose();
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
    final s = widget.s, txt = _msg.text.trim();
    if (txt.isEmpty || _pendente) return;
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
            headers: {'content-type': 'application/json', 'authorization': 'Bearer ${s.codigoCoach}'},
            body: jsonEncode({'contexto': contexto(s.dias, widget.k), 'messages': ult.map((m) => m.toJson()).toList()}),
          )
          .timeout(const Duration(seconds: 60));
      final j = (() {
        try {
          return jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
        } catch (_) {
          return <String, dynamic>{};
        }
      })();
      if (r.statusCode == 401) {
        s.setCodigoCoach(null);
        throw 'Código de acesso errado. Digite de novo.';
      }
      if (r.statusCode == 429) throw j['erro'] ?? 'Limite de mensagens atingido. Tente mais tarde.';
      if (r.statusCode != 200) throw j['erro'] ?? 'Não consegui responder agora. Tente de novo.';
      s.setChat([...s.chat, ChatMsg('assistant', '${j['text'] ?? '(sem resposta)'}')]);
    } catch (e) {
      s.setChat([...s.chat, ChatMsg('sys', e is String ? e : 'Sem conexão com o coach. Tente de novo.')]);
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
              const Expanded(child: Titulo('Seu coach de IA está chegando', size: 18)),
            ],
          ),
          const Text(
            'O chat com o coach precisa de um pequeno servidor para guardar a chave da IA com segurança. Ele ainda não foi ligado nesta versão.',
          ),
          Pequeno('Enquanto isso, registre tudo nas abas. Seus dados ficam neste celular e o coach vai usá-los quando for ligado.', muted: true),
        ],
      );
    } else if (s.codigoCoach == null) {
      corpo = Cartao(
        children: [
          const Titulo('Código de acesso'),
          const Pequeno('Digite o código do coach. Ele fica salvo só neste celular e impede que outras pessoas usem o seu servidor.'),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _codigo,
                  obscureText: true,
                  decoration: const InputDecoration(hintText: 'Código'),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(onPressed: () => s.setCodigoCoach(_codigo.text.trim()), child: const Text('Salvar')),
            ],
          ),
        ],
      );
    } else {
      corpo = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          const Cartao(
            children: [
              Pequeno(
                'Fale como no chat: "comi 3 ovos e arroz, deu quanto de proteína?", "o leg press ficou leve, subo?". Por enquanto o coach responde; o registro você faz nas abas.',
              ),
            ],
          ),
          if (s.chat.isEmpty) Center(child: Pequeno('Nenhuma conversa ainda.', muted: true)),
          for (final m in s.chat)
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
                child: Text(
                  m.content,
                  style: TextStyle(color: m.role == 'user' ? c.accentInk : (m.role == 'sys' ? c.muted : c.ink), fontSize: m.role == 'sys' ? 12 : 15),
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
                  decoration: const InputDecoration(hintText: 'Escreva para o coach'),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(onPressed: _pendente ? null : _enviar, child: const Text('Enviar')),
            ],
          ),
          if (s.chat.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(onPressed: () => s.setChat([]), child: const Text('Limpar conversa')),
            ),
        ],
      );
    }
    return ListView(
      controller: _rolagem,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        Text(
          'Coach',
          style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: c.ink),
        ),
        Pequeno('Tire dúvidas de treino e alimentação', muted: true),
        const SizedBox(height: 16),
        corpo,
      ],
    );
  }
}
