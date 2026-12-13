import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../logic/treinos.dart';
import '../l10n/tr.dart';

/// Preferências de lembretes (salvas no celular).
class Lembretes {
  bool ativo, academia, dormir, pesagem, fotos, descanso, agua;

  /// Medidas com fita métrica a cada 4 semanas (opcional, começa desligado).
  bool medidas;
  String horaAcademia, horaDormir, horaPesagem;
  Lembretes({
    this.ativo = true,
    this.academia = true,
    this.dormir = true,
    this.pesagem = true,
    this.fotos = true,
    this.descanso = true,
    this.agua = true,
    this.medidas = false,
    this.horaAcademia = '19:15',
    this.horaDormir = '22:20',
    this.horaPesagem = '06:45',
  });

  Map<String, dynamic> toJson() => {
    'ativo': ativo,
    'academia': academia,
    'dormir': dormir,
    'pesagem': pesagem,
    'fotos': fotos,
    'descanso': descanso,
    'agua': agua,
    'medidas': medidas,
    'horaAcademia': horaAcademia,
    'horaDormir': horaDormir,
    'horaPesagem': horaPesagem,
  };

  factory Lembretes.fromJson(Map<String, dynamic> j) => Lembretes(
    ativo: j['ativo'] != false,
    academia: j['academia'] != false,
    dormir: j['dormir'] != false,
    pesagem: j['pesagem'] != false,
    fotos: j['fotos'] != false,
    descanso: j['descanso'] != false,
    agua: j['agua'] != false,
    medidas: j['medidas'] == true,
    horaAcademia: j['horaAcademia'] ?? '19:15',
    horaDormir: j['horaDormir'] ?? '22:20',
    horaPesagem: j['horaPesagem'] ?? '06:45',
  );

  static Lembretes ler(String? s) {
    if (s == null) return Lembretes();
    try {
      return Lembretes.fromJson(Map<String, dynamic>.from(jsonDecode(s)));
    } catch (_) {
      return Lembretes();
    }
  }
}

/// Notificações locais: lembretes da rotina e aviso de fim do descanso.
/// Só funciona no Android; em outras plataformas as chamadas não fazem nada.
class Notificacoes {
  static final _p = FlutterLocalNotificationsPlugin();
  static bool _pronto = false;

  static const _idDescansoContagem = 900, _idDescansoFim = 901;

  static AndroidNotificationDetails get _canalLembretes => AndroidNotificationDetails(
    'lembretes',
    tr('Lembretes'),
    channelDescription: tr('Academia, sono, pesagem, água, fotos e medidas'),
    importance: Importance.high,
    priority: Priority.high,
  );
  static AndroidNotificationDetails get _canalDescanso => AndroidNotificationDetails(
    'descanso',
    tr('Fim do descanso'),
    channelDescription: tr('Avisa quando o descanso entre as séries termina'),
    importance: Importance.max,
    priority: Priority.max,
    enableVibration: true,
    category: AndroidNotificationCategory.alarm,
  );

  static bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static AndroidFlutterLocalNotificationsPlugin? get _impl => _p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  static Future<void> iniciar() async {
    if (!_android || _pronto) return;
    try {
      tzdata.initializeTimeZones();
      try {
        final local = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(local.identifier));
      } catch (_) {
        tz.setLocalLocation(tz.getLocation('America/Sao_Paulo'));
      }
      await _p.initialize(settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')));
      _pronto = true;
    } catch (e) {
      debugPrint('Notificações indisponíveis: $e');
    }
  }

  /// Pede a permissão de notificação (Android 13+). Retorna se foi concedida.
  static Future<bool> pedirPermissao() async {
    if (!_pronto) return false;
    return await _impl?.requestNotificationsPermission() ?? false;
  }

  static Future<AndroidScheduleMode> _modo() async {
    final exato = await _impl?.canScheduleExactNotifications() ?? false;
    return exato ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  static (int, int) _hm(String h) {
    final p = h.split(':');
    return (int.tryParse(p[0]) ?? 0, int.tryParse(p.length > 1 ? p[1] : '0') ?? 0);
  }

  /// Próxima data com o dia da semana (1 = segunda … 7 = domingo) e horário pedidos.
  static tz.TZDateTime _proxima(int diaSemana, String hora) {
    final (h, m) = _hm(hora);
    final agora = tz.TZDateTime.now(tz.local);
    var d = tz.TZDateTime(tz.local, agora.year, agora.month, agora.day, h, m);
    while (d.weekday != diaSemana || !d.isAfter(agora)) {
      d = d.add(const Duration(days: 1));
    }
    return d;
  }

  /// Reagenda todos os lembretes. `semana`: 0 = domingo … 6 = sábado → tipo do treino.
  /// `fotos`: próximas datas (AAAA-MM-DD) das fotos de progresso.
  static Future<void> agendar(Lembretes l, Map<int, String> semana, List<String> fotos) async {
    if (!_pronto) return;
    for (var id = 1; id < 100; id++) {
      await _p.cancel(id: id);
    }
    if (!l.ativo) return;
    final modo = await _modo();
    final det = NotificationDetails(android: _canalLembretes);

    Future<void> semanal(int id, int dia, String hora, String titulo, String texto) => _p.zonedSchedule(
      id: id,
      scheduledDate: _proxima(dia, hora),
      notificationDetails: det,
      androidScheduleMode: modo,
      title: titulo,
      body: texto,
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
    );

    if (l.academia) {
      for (var d = 0; d < 7; d++) {
        final t = semana[d] ?? 'descanso', dia = d == 0 ? 7 : d;
        if (isMusc(t)) {
          await semanal(
            10 + d,
            dia,
            l.horaAcademia,
            tr('Hora do {0} 💪', [
              isPersonalizado(t) || isCasa(t) ? nomeTipo(t) : tr('Treino {0}', [t]),
            ]),
            tr('Abra o Realfy e siga o passo a passo.'),
          );
        } else if (t == 'cardio') {
          await semanal(10 + d, dia, l.horaAcademia, tr('Hora do cardio ❤️'), tr('Cardio leve e depois o alongamento.'));
        }
      }
    }
    if (l.dormir) {
      for (var d = 1; d <= 7; d++) {
        await semanal(20 + d, d, l.horaDormir, tr('Hora de desacelerar 😴'), tr('Desligue as telas e vá para a cama. O músculo cresce no sono.'));
      }
    }
    if (l.pesagem) {
      await semanal(30, 1, l.horaPesagem, tr('Pesagem de segunda ⚖️'), tr('Em jejum, depois do banheiro. Anote na aba Progresso.'));
    }
    if (l.agua) {
      final avisos = [
        ('10:00', tr('Hora da água 💧'), tr('Um copo agora. Registre no Realfy com +1 copo.')),
        ('12:00', tr('Água com o almoço 💧'), tr('Beba um copo junto com a refeição.')),
        ('14:00', tr('Pausa para a água 💧'), tr('Sentado o dia todo? Levante e beba um copo.')),
        ('16:00', tr('Hora da água 💧'), tr('Mais um copo para chegar bem hidratado no treino.')),
        ('18:00', tr('Água antes do treino 💧'), tr('Um copo agora e leve a garrafa para a academia.')),
      ];
      for (var i = 0; i < avisos.length; i++) {
        final (hora, titulo, texto) = avisos[i];
        final (h, m) = _hm(hora);
        final agora = tz.TZDateTime.now(tz.local);
        var quando = tz.TZDateTime(tz.local, agora.year, agora.month, agora.day, h, m);
        if (!quando.isAfter(agora)) quando = quando.add(const Duration(days: 1));
        await _p.zonedSchedule(
          id: 50 + i,
          scheduledDate: quando,
          notificationDetails: det,
          androidScheduleMode: modo,
          title: titulo,
          body: texto,
          matchDateTimeComponents: DateTimeComponents.time,
        );
      }
    }
    if (l.fotos) {
      final agora = tz.TZDateTime.now(tz.local);
      var id = 40;
      for (final f in fotos) {
        final p = f.split('-').map(int.parse).toList();
        final quando = tz.TZDateTime(tz.local, p[0], p[1], p[2], 9);
        if (!quando.isAfter(agora)) continue;
        await _p.zonedSchedule(
          id: id++,
          scheduledDate: quando,
          notificationDetails: det,
          androidScheduleMode: modo,
          title: tr('Dia das fotos de progresso 📸'),
          body: tr('Frente, lado e costas, mesma luz e mesmo lugar. Tire pelo app na aba Progresso.'),
        );
        if (id >= 46) break;
      }
    }
    if (l.medidas) {
      final agora = tz.TZDateTime.now(tz.local);
      var id = 60;
      for (final f in fotos) {
        final p = f.split('-').map(int.parse).toList();
        final quando = tz.TZDateTime(tz.local, p[0], p[1], p[2], 9, 5);
        if (!quando.isAfter(agora)) continue;
        await _p.zonedSchedule(
          id: id++,
          scheduledDate: quando,
          notificationDetails: det,
          androidScheduleMode: modo,
          title: tr('Dia de medir 📏'),
          body: tr('Cintura, peito, braço, coxa e quadril com a fita métrica. Anote na aba Progresso.'),
        );
        if (id >= 66) break;
      }
    }
  }

  /// Mostra a contagem do descanso na barra de notificações e agenda o aviso do fim.
  static Future<void> descansoIniciar(DateTime fim, String exercicio) async {
    if (!_pronto) return;
    await descansoCancelar();
    await _p.show(
      id: _idDescansoContagem,
      title: tr('Descansando'),
      body: tr('Próxima série: {0}', [exercicio]),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'descanso_contagem',
          tr('Contagem do descanso'),
          channelDescription: tr('Mostra o tempo de descanso restante'),
          importance: Importance.low,
          priority: Priority.low,
          ongoing: true,
          onlyAlertOnce: true,
          showWhen: true,
          when: fim.millisecondsSinceEpoch,
          usesChronometer: true,
          chronometerCountDown: true,
          timeoutAfter: fim.difference(DateTime.now()).inMilliseconds.clamp(1000, 3600000),
        ),
      ),
    );
    await _p.zonedSchedule(
      id: _idDescansoFim,
      scheduledDate: tz.TZDateTime.from(fim, tz.local),
      notificationDetails: NotificationDetails(android: _canalDescanso),
      androidScheduleMode: await _modo(),
      title: tr('Descanso acabou ⏱️'),
      body: tr('Bora para a próxima série de {0}!', [exercicio]),
    );
  }

  static Future<void> descansoCancelar() async {
    if (!_pronto) return;
    await _p.cancel(id: _idDescansoContagem);
    await _p.cancel(id: _idDescansoFim);
  }
}
