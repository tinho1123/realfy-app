import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/prescricao.dart';
import '../state/diario.dart';
import '../widgets/comuns.dart';
import '../widgets/tema.dart';
import '../util/versao.dart';
import 'abertura.dart';
import 'coach.dart' show coachUrl, paginaDoServidor;
import 'conta.dart';
import 'lembretes.dart';
import 'premium.dart';
import 'triagem.dart';

/// Perfil e configurações: nome, tema (claro/escuro) e backup dos dados.
class TelaPerfil extends StatelessWidget {
  final Diario s;
  const TelaPerfil({super.key, required this.s});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: s,
    builder: (context, _) {
      final c = context.cores;
      return Scaffold(
        appBar: AppBar(
          title: const Text('Perfil', style: TextStyle(fontWeight: FontWeight.w800)),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: espacar([
            Cartao(
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: c.accentSoft,
                      child: Text(
                        s.primeiroNome.isEmpty ? '?' : s.primeiroNome[0].toUpperCase(),
                        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: c.accentDeep),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Titulo(s.nome ?? 'Sem nome', size: 20),
                          Pequeno(s.perfil == null ? 'Avaliação não feita' : 'Objetivo: ${nomesObjetivo[s.perfil!.objetivo]}', muted: true),
                        ],
                      ),
                    ),
                  ],
                ),
                CampoSalva(rotulo: 'Seu nome', valor: s.nome ?? '', onSalvar: s.setNome),
              ],
            ),
            _cartaoPremium(context, c),
            const Secao('Avaliação e plano'),
            Cartao(
              children: [
                if (rx != null) ...[
                  Pequeno(
                    '${rx!.diasMusc} dias de musculação${rx!.diasCardio > 0 ? ' + ${rx!.diasCardio} de cardio' : ''} · ${rx!.series} séries de ${rx!.repMin}–${rx!.repMax} · '
                    '${rx!.kcal} kcal e ${rx!.protMin}–${rx!.protMax} g de proteína por dia',
                  ),
                  if (rx!.liberacao) const Nota('Lembre de passar pelo médico antes de aumentar a intensidade.', aviso: true),
                ] else
                  const Pequeno('Responda a avaliação para o app montar o treino e a alimentação para o seu objetivo.', muted: true),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (ctx) => Triagem(s: s, aoConcluir: () => Navigator.pop(ctx)),
                      ),
                    ),
                    icon: const Icon(Icons.assignment_outlined),
                    label: Text(s.perfil == null ? 'Fazer avaliação' : 'Refazer avaliação'),
                  ),
                ),
              ],
            ),
            const Secao('Lembretes'),
            CartaoLembretes(s: s),
            const Secao('Aparência'),
            Cartao(
              children: [
                Segmentos<String>(opcoes: const [('claro', 'Claro'), ('escuro', 'Escuro'), ('sistema', 'Automático')], valor: s.tema, onChanged: s.setTema),
                const Pequeno('Automático segue o modo do seu celular. A escolha fica salva.', muted: true),
              ],
            ),
            const Secao('Seus dados'),
            CartaoConta(s: s),
            Cartao(
              children: [
                const Pequeno(
                  'Backup manual: copie o texto e guarde num lugar seguro (por exemplo, um e-mail para você). Leva os registros, mas não as fotos: elas ficam no celular.',
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.copy_rounded),
                  label: const Text('Copiar backup'),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: s.exportar()));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(const SnackBar(content: Text('Backup copiado. Cole num lugar seguro, como um e-mail para você.')));
                    }
                  },
                ),
                OutlinedButton.icon(icon: const Icon(Icons.download_rounded), label: const Text('Importar backup'), onPressed: () => _importar(context)),
              ],
            ),
            const Secao('Sobre'),
            Cartao(
              children: [
                const Row(
                  children: [
                    Logo(tam: 40),
                    SizedBox(width: 12),
                    Expanded(child: Titulo('Realfy', size: 18)),
                  ],
                ),
                const Pequeno(
                  '$appVersaoTexto · Treino, nutrição, sono e evolução. As orientações não substituem médico, nutricionista ou fisioterapeuta presencial.',
                  muted: true,
                ),
                TextButton(onPressed: () => _reverApresentacao(context), child: const Text('Ver a apresentação de novo')),
                if (coachUrl.isNotEmpty) ...[
                  Link('Política de privacidade', paginaDoServidor('privacidade')),
                  Link('Como excluir a conta', paginaDoServidor('excluir-conta')),
                ],
              ],
            ),
          ], 14),
        ),
      );
    },
  );

  /// Premium com lugar fixo: fica no topo do Perfil.
  Widget _cartaoPremium(BuildContext context, Cores c) => Cartao(
    cor: c.accentSoft,
    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaPremium(s: s))),
    children: [
      Row(
        children: [
          IconeQuadro(Icons.workspace_premium_rounded, fundo: c.accent, cor: c.accentInk),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Titulo(s.premium ? 'Você é Premium' : 'Realfy Premium', size: 17),
                Pequeno(
                  s.premium
                      ? 'Coach IA, foto do prato com IA, Monte seu treino e Monte sua nutrição liberados'
                      : 'Coach IA, foto do prato com IA, Monte seu treino e Monte sua nutrição',
                  muted: true,
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: c.muted),
        ],
      ),
    ],
  );

  void _reverApresentacao(BuildContext context) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => _Rever(s: s)));
  }

  Future<void> _importar(BuildContext context) async {
    final c = TextEditingController();
    final texto = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Importar backup'),
        content: TextField(
          controller: c,
          maxLines: 8,
          decoration: const InputDecoration(hintText: 'Cole aqui o texto do backup'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Importar')),
        ],
      ),
    );
    if (texto == null || texto.trim().isEmpty || !context.mounted) return;
    String msg;
    try {
      msg = '${s.importar(texto)} dias importados.';
    } catch (_) {
      msg = 'Texto inválido.';
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }
}

class _Rever extends StatelessWidget {
  final Diario s;
  const _Rever({required this.s});
  @override
  Widget build(BuildContext context) => Apresentacao(s: s, aoConcluir: () => Navigator.pop(context));
}
