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
import '../l10n/tr.dart';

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
          title: Text(tr('Perfil'), style: TextStyle(fontWeight: FontWeight.w800)),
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
                          Titulo(s.nome ?? tr('Sem nome'), size: 20),
                          Pequeno(s.perfil == null ? tr('Avaliação não feita') : tr('Objetivo: {0}', [nomesObjetivo[s.perfil!.objetivo]]), muted: true),
                        ],
                      ),
                    ),
                  ],
                ),
                CampoSalva(rotulo: tr('Seu nome'), valor: s.nome ?? '', onSalvar: s.setNome),
              ],
            ),
            _cartaoPremium(context, c),
            Secao(tr('Avaliação e plano')),
            Cartao(
              children: [
                if (rx != null) ...[
                  Pequeno(
                    tr('{0} dias de musculação{1} · {2} séries de {3}–{4} · {5} kcal e {6}–{7} g de proteína por dia', [
                      rx!.diasMusc,
                      rx!.diasCardio > 0 ? tr(' + {0} de cardio', [rx!.diasCardio]) : '',
                      rx!.series,
                      rx!.repMin,
                      rx!.repMax,
                      rx!.kcal,
                      rx!.protMin,
                      rx!.protMax,
                    ]),
                  ),
                  if (rx!.liberacao) Nota(tr('Lembre de passar pelo médico antes de aumentar a intensidade.'), aviso: true),
                ] else
                  Pequeno(tr('Responda a avaliação para o app montar o treino e a alimentação para o seu objetivo.'), muted: true),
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
                    label: Text(s.perfil == null ? tr('Fazer avaliação') : tr('Refazer avaliação')),
                  ),
                ),
              ],
            ),
            Secao(tr('Lembretes')),
            CartaoLembretes(s: s),
            Secao(tr('Idioma')),
            Cartao(
              children: [
                for (final (v, nome) in [('auto', tr('Automático (idioma do celular)')), for (final i in idiomasSuportados) (i, nomesIdiomas[i]!)])
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: Icon(v == 'auto' ? Icons.phone_android_rounded : Icons.language_rounded, color: c.muted),
                    title: Text(nome, style: const TextStyle(fontWeight: FontWeight.w600)),
                    trailing: s.idioma == v ? Icon(Icons.check_circle_rounded, color: c.accentDeep) : null,
                    onTap: () => s.setIdioma(v),
                  ),
                Pequeno(tr('No automático, o Realfy usa o idioma do celular. Se não for português nem espanhol, abre em inglês.'), muted: true),
              ],
            ),
            Secao(tr('Aparência')),
            Cartao(
              children: [
                Segmentos<String>(
                  opcoes: [('claro', tr('Claro')), ('escuro', tr('Escuro')), ('sistema', tr('Automático'))],
                  valor: s.tema,
                  onChanged: s.setTema,
                ),
                Pequeno(tr('Automático segue o modo do seu celular. A escolha fica salva.'), muted: true),
              ],
            ),
            Secao(tr('Seus dados')),
            CartaoConta(s: s),
            Cartao(
              children: [
                Pequeno(
                  tr(
                    'Backup manual: copie o texto e guarde num lugar seguro (por exemplo, um e-mail para você). Leva os registros, mas não as fotos: elas ficam no celular.',
                  ),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.copy_rounded),
                  label: Text(tr('Copiar backup')),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: s.exportar()));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(tr('Backup copiado. Cole num lugar seguro, como um e-mail para você.'))));
                    }
                  },
                ),
                OutlinedButton.icon(icon: const Icon(Icons.download_rounded), label: Text(tr('Importar backup')), onPressed: () => _importar(context)),
              ],
            ),
            Secao(tr('Sobre')),
            Cartao(
              children: [
                const Row(
                  children: [
                    Logo(tam: 40),
                    SizedBox(width: 12),
                    Expanded(child: Titulo('Realfy', size: 18)),
                  ],
                ),
                Pequeno(
                  tr('{0} · Treino, nutrição, sono e evolução. As orientações não substituem médico, nutricionista ou fisioterapeuta presencial.', [
                    appVersaoTexto,
                  ]),
                  muted: true,
                ),
                TextButton(onPressed: () => _reverApresentacao(context), child: Text(tr('Ver a apresentação de novo'))),
                if (coachUrl.isNotEmpty) ...[
                  Link(tr('Política de privacidade'), paginaDoServidor('privacidade')),
                  Link(tr('Como excluir a conta'), paginaDoServidor('excluir-conta')),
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
                Titulo(s.premium ? tr('Você é Premium') : 'Realfy Premium', size: 17),
                Pequeno(
                  s.premium
                      ? tr('Coach IA, foto do prato com IA, Monte seu treino e Monte sua nutrição liberados')
                      : tr('Coach IA, foto do prato com IA, Monte seu treino e Monte sua nutrição'),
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
        title: Text(tr('Importar backup')),
        content: TextField(
          controller: c,
          maxLines: 8,
          decoration: InputDecoration(hintText: tr('Cole aqui o texto do backup')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Cancelar'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: Text(tr('Importar'))),
        ],
      ),
    );
    if (texto == null || texto.trim().isEmpty || !context.mounted) return;
    String msg;
    try {
      msg = tr('{0} dias importados.', [s.importar(texto)]);
    } catch (_) {
      msg = tr('Texto inválido.');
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
