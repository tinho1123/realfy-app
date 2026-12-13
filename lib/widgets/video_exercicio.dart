import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../state/diario.dart';
import 'comuns.dart';
import 'tema.dart';
import '../l10n/tr.dart';

/// Vídeo do exercício pelo player oficial do YouTube. A pessoa escolhe um vídeo
/// (de preferência animado) e cola o link; o app guarda e passa a tocar aqui.
/// O vídeo continua sendo do canal: nada é baixado ou copiado para o app.
class CartaoVideo extends StatelessWidget {
  final Diario s;
  final String varianteId, nome;

  /// Vídeo escolhido pelo app para este exercício, usado quando a pessoa não escolheu outro.
  final String? padrao;
  const CartaoVideo({super.key, required this.s, required this.varianteId, required this.nome, this.padrao});

  /// Guardado como "id" ou "id|s" (Short, vídeo vertical).
  static (String, bool)? ler(String? v) {
    if (v == null || v.isEmpty) return null;
    final p = v.split('|');
    return (p[0], p.length > 1 && p[1] == 's');
  }

  /// Extrai o vídeo de um link do YouTube (normal, youtu.be ou Shorts).
  static String? deLink(String link) {
    final t = link.trim();
    final id = YoutubePlayerController.convertUrlToId(t);
    if (id == null) return null;
    return t.contains('/shorts/') ? '$id|s' : id;
  }

  Future<void> _procurar() => launchUrl(
    Uri.parse('https://www.youtube.com/results?search_query=${Uri.encodeQueryComponent(tr('{0} animação 3D', [nome]))}'),
    mode: LaunchMode.externalApplication,
  );

  Future<void> _colar(BuildContext context) async {
    final clip = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
    if (!context.mounted) return;
    final ctrl = TextEditingController(text: deLink(clip) != null ? clip.trim() : '');
    final valor = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Link do vídeo')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('No YouTube, toque em Compartilhar > Copiar link e cole aqui.')),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'https://youtube.com/shorts/...'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Cancelar'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: Text(tr('Salvar'))),
        ],
      ),
    );
    ctrl.dispose();
    if (valor == null || !context.mounted) return;
    final v = deLink(valor);
    if (v == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Esse link não parece ser de um vídeo do YouTube.'))));
      return;
    }
    s.setVideo(varianteId, v);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores, escolhido = s.videos[varianteId], atual = ler(escolhido ?? padrao);
    return Cartao(
      gap: 10,
      children: [
        Row(
          children: [
            Icon(Icons.play_circle_outline_rounded, size: 20, color: c.accentDeep),
            const SizedBox(width: 8),
            Expanded(child: Titulo(tr('Vídeo do exercício'), size: 16)),
            if (atual != null)
              PopupMenuButton<int>(
                icon: Icon(Icons.more_vert_rounded, color: c.muted),
                onSelected: (i) => i == 0 ? _colar(context) : s.setVideo(varianteId, null),
                itemBuilder: (_) => [
                  PopupMenuItem(value: 0, child: Text(tr('Trocar vídeo'))),
                  if (escolhido != null) PopupMenuItem(value: 1, child: Text(padrao != null ? tr('Voltar ao vídeo do app') : tr('Remover vídeo'))),
                ],
              ),
          ],
        ),
        if (atual != null)
          _Miniatura(key: ValueKey(atual.$1), id: atual.$1, vertical: atual.$2, nome: nome)
        else ...[
          Pequeno(
            tr(
              'Escolha um vídeo no YouTube, de preferência animado, que mostre bem o movimento. Copie o link e cole aqui: ele fica salvo e passa a tocar nesta tela.',
            ),
            muted: true,
          ),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(onPressed: _procurar, icon: const Icon(Icons.search_rounded, size: 18), label: Text(tr('Procurar'))),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _colar(context),
                  icon: const Icon(Icons.content_paste_rounded, size: 18),
                  label: Text(tr('Colar link')),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Miniatura do vídeo na tela; ao tocar, o vídeo abre numa janela por cima de tudo.
/// O player do YouTube (WebView) não respeita o recorte da rolagem no Android e
/// "vazava" por cima dos botões, por isso ele não fica mais solto na lista.
class _Miniatura extends StatelessWidget {
  final String id, nome;
  final bool vertical;
  const _Miniatura({super.key, required this.id, required this.vertical, required this.nome});

  void _abrir(BuildContext context) => showDialog<void>(
    context: context,
    barrierColor: Colors.black87,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Player(id: id, vertical: vertical),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => Navigator.of(ctx).pop(),
            icon: const Icon(Icons.close_rounded, color: Colors.white),
            label: Text(tr('Fechar'), style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return Semantics(
      button: true,
      label: tr('Ver vídeo de {0}', [nome]),
      child: GestureDetector(
        onTap: () => _abrir(context),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: c.surface2),
                Image.network(
                  'https://i.ytimg.com/vi/$id/hqdefault.jpg',
                  fit: vertical ? BoxFit.contain : BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                    child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 36),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Player extends StatefulWidget {
  final String id;
  final bool vertical;
  const _Player({required this.id, required this.vertical});
  @override
  State<_Player> createState() => _PlayerState();
}

class _PlayerState extends State<_Player> {
  late final YoutubePlayerController _ctrl = YoutubePlayerController.fromVideoId(
    videoId: widget.id,
    autoPlay: true,
    // Sem controles, legendas nem anotações, e sem toque no vídeo: só a animação rodando.
    params: const YoutubePlayerParams(
      mute: true,
      showControls: false,
      showVideoAnnotations: false,
      enableCaption: false,
      pointerEvents: PointerEvents.none,
      strictRelatedVideos: true,
    ),
  );
  StreamSubscription<YoutubePlayerValue>? _sub;
  StreamSubscription<YoutubeVideoState>? _pos;
  Duration? _duracao;

  @override
  void initState() {
    super.initState();
    // O "loop" do YouTube não repete um vídeo sozinho (só playlists): volta ao início quando acaba.
    _sub = _ctrl.listen((v) {
      if (v.playerState == PlayerState.playing && _duracao == null) {
        _ctrl.duration.then((d) => _duracao = Duration(milliseconds: (d * 1000).round()));
      }
      if (v.playerState == PlayerState.ended || v.playerState == PlayerState.paused) {
        _voltarAoInicio();
      }
    });
    // Volta ao início um pouco antes do fim, para o YouTube não mostrar a tela final com outros vídeos.
    _pos = _ctrl.videoStateStream.listen((e) {
      final d = _duracao;
      if (d != null && d > const Duration(seconds: 1) && e.position >= d - const Duration(milliseconds: 400)) {
        _voltarAoInicio();
      }
    });
  }

  void _voltarAoInicio() {
    _ctrl.seekTo(seconds: 0, allowSeekAhead: true);
    _ctrl.playVideo();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _pos?.cancel();
    _ctrl.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final player = ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: YoutubePlayer(controller: _ctrl, aspectRatio: widget.vertical ? 9 / 16 : 16 / 9),
    );
    // Short em pé: limita a altura para não ocupar a tela toda.
    return widget.vertical
        ? Center(
            child: ConstrainedBox(constraints: const BoxConstraints(maxHeight: 420), child: player),
          )
        : player;
  }
}
