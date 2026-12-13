import 'package:material_ui/material_ui.dart';

import '../servicos/nuvem.dart';
import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/comuns.dart';
import '../widgets/tema.dart';
import 'abertura.dart' show Logo;
import '../l10n/tr.dart';

/// Primeiro nome do nome da conta Google ("Wellington Carvalho" vira "Wellington").
String primeiroNomeGoogle(String nome) => nome.trim().split(RegExp(r'\s+')).first;

/// Entra com a conta Google e faz a primeira troca com a nuvem. Devolve a mensagem para mostrar (ou null se cancelou).
Future<String?> entrarComGoogle(Diario s) async {
  final nuvem = s.nuvem;
  if (nuvem == null || !loginDisponivel) return tr('O login ainda não foi ativado nesta versão do app.');
  try {
    final token = await LoginGoogle.idToken();
    if (token == null) return null;
    final (sessao, email, nomeGoogle) = await ApiNuvemHttp.entrar(token);
    final trouxe = await nuvem.conectar(sessao, email);
    // Conta nova: já preenche o nome com o primeiro nome da conta Google (dá para trocar na apresentação ou no Perfil).
    final primeiro = primeiroNomeGoogle(nomeGoogle.trim().isNotEmpty ? nomeGoogle : LoginGoogle.ultimoNome);
    if ((s.nome ?? '').trim().isEmpty && primeiro.isNotEmpty) s.setNome(primeiro);
    if (nuvem.erro != null) return nuvem.erro;
    return trouxe > 0 ? tr('Pronto! Seus dados da nuvem voltaram para este celular.') : tr('Pronto! O backup automático está ligado.');
  } on ErroNuvem catch (e) {
    return e.msg;
  } catch (e) {
    return tr('Não deu para entrar agora. Tente de novo.');
  }
}

/// Login obrigatório: primeira tela depois da abertura, enquanto a pessoa não entrar com a conta Google.
/// Ao entrar, os dados da nuvem voltam (celular novo) e o app segue para a apresentação/triagem ou direto para o início.
class TelaLogin extends StatefulWidget {
  final Diario s;
  const TelaLogin({super.key, required this.s});
  @override
  State<TelaLogin> createState() => _TelaLoginState();
}

class _TelaLoginState extends State<TelaLogin> {
  bool _entrando = false;
  String? _erro;

  Future<void> _entrar() async {
    setState(() {
      _entrando = true;
      _erro = null;
    });
    final msg = await entrarComGoogle(widget.s);
    if (!mounted) return;
    // Se entrou, a tela some sozinha (a raiz do app escuta a conta). Se não, mostra o motivo aqui.
    setState(() {
      _entrando = false;
      if (widget.s.nuvem?.conectado != true) _erro = msg;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return Scaffold(
      backgroundColor: c.surface,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              const Center(child: Logo(tam: 96)),
              const SizedBox(height: 28),
              Center(child: Titulo(tr('Bem-vindo ao Realfy'), size: 28)),
              const SizedBox(height: 12),
              Text(
                tr(
                  'Entre com a sua conta Google para começar. Seus treinos, refeições e evolução ficam guardados na sua conta: se trocar de celular, é só entrar de novo.',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, height: 1.5, color: c.muted),
              ),
              const Spacer(),
              if (_erro != null) ...[Nota(_erro!, aviso: true), const SizedBox(height: 14)],
              SizedBox(
                height: 54,
                child: FilledButton.icon(
                  onPressed: _entrando ? null : _entrar,
                  icon: _entrando ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.login_rounded),
                  label: Text(_entrando ? tr('Entrando…') : tr('Entrar com Google'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                tr('Usamos só o seu nome e e-mail para identificar a conta. As fotos de progresso ficam só no celular.'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, height: 1.4, color: c.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cartão "Conta e backup" do Perfil: entrar com Google, ver o último backup, sair e apagar a conta.
class CartaoConta extends StatefulWidget {
  final Diario s;
  const CartaoConta({super.key, required this.s});
  @override
  State<CartaoConta> createState() => _CartaoContaState();
}

class _CartaoContaState extends State<CartaoConta> {
  bool _entrando = false;

  void _aviso(String? msg) {
    if (msg != null && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _entrar() async {
    setState(() => _entrando = true);
    final msg = await entrarComGoogle(widget.s);
    if (!mounted) return;
    setState(() => _entrando = false);
    _aviso(msg);
  }

  /// Com login obrigatório, sem conta o app volta para a tela de entrada (fecha o Perfil e o que estiver aberto).
  void _voltarAoLogin() {
    if (mounted && widget.s.precisaLogin) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  Future<void> _sair() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Sair da conta?')),
        content: Text(tr('Seus dados continuam neste celular. Para usar o app de novo, entre com a sua conta Google.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Cancelar'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('Sair'))),
        ],
      ),
    );
    if (ok != true) return;
    await widget.s.nuvem?.sincronizar(); // sobe o que faltava antes de sair
    await widget.s.nuvem?.desconectar();
    await LoginGoogle.esquecer();
    _aviso(tr('Você saiu da conta.'));
    _voltarAoLogin();
  }

  Future<void> _apagar() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Apagar conta e dados da nuvem?')),
        content: Text(
          tr('Isso apaga para sempre a sua conta do Realfy e todo o backup guardado na nuvem. Os dados deste celular continuam aqui. Não dá para desfazer.'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Cancelar'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('Apagar')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.s.nuvem?.apagarConta();
      await LoginGoogle.esquecer();
      _aviso(tr('Conta e dados da nuvem apagados.'));
      _voltarAoLogin();
    } on ErroNuvem catch (e) {
      _aviso(e.msg);
    } catch (_) {
      _aviso(tr('Não deu para apagar agora. Tente de novo.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final nuvem = widget.s.nuvem;
    if (nuvem == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: nuvem,
      builder: (context, _) {
        final c = context.cores;
        if (!nuvem.conectado) {
          return Cartao(
            children: [
              Row(
                children: [
                  IconeQuadro(Icons.cloud_outlined, fundo: c.accentSoft),
                  const SizedBox(width: 12),
                  Expanded(child: Titulo(tr('Backup na nuvem'), size: 17)),
                ],
              ),
              Pequeno(
                tr(
                  'Entre com a sua conta Google para guardar seus registros na nuvem. Se trocar ou perder o celular, é só entrar de novo e tudo volta. As fotos de progresso continuam só no celular.',
                ),
              ),
              if (nuvem.erro != null) Nota(nuvem.erro!, aviso: true),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: !loginDisponivel || _entrando ? null : _entrar,
                  icon: _entrando ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.login_rounded),
                  label: Text(_entrando ? tr('Entrando…') : tr('Entrar com Google')),
                ),
              ),
              if (!loginDisponivel) Pequeno(tr('O login ainda não foi ativado nesta versão do app.'), muted: true),
            ],
          );
        }
        final ultima = nuvem.ultima;
        final status = nuvem.sincronizando
            ? tr('Sincronizando…')
            : ultima == null
            ? tr('Ainda não sincronizou.')
            : tr('Último backup: {0}/{1} às {2}:{3}', [pad(ultima.day), pad(ultima.month), pad(ultima.hour), pad(ultima.minute)]);
        return Cartao(
          children: [
            Row(
              children: [
                IconeQuadro(Icons.cloud_done_rounded, fundo: c.accentSoft, cor: c.accentDeep),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [Titulo(tr('Backup automático ligado'), size: 17), Pequeno(nuvem.email ?? '', muted: true)],
                  ),
                ),
              ],
            ),
            Pequeno(status),
            if (nuvem.erro != null) Nota(nuvem.erro!, aviso: true),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: nuvem.sincronizando
                      ? null
                      : () async {
                          await nuvem.sincronizar();
                          _aviso(nuvem.erro ?? tr('Tudo em dia com a nuvem.'));
                        },
                  icon: const Icon(Icons.sync_rounded),
                  label: Text(tr('Sincronizar agora')),
                ),
                TextButton(onPressed: _sair, child: Text(tr('Sair da conta'))),
              ],
            ),
            TextButton(
              onPressed: _apagar,
              style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
              child: Text(tr('Apagar conta e dados da nuvem')),
            ),
          ],
        );
      },
    );
  }
}
