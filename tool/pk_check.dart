// Checks a live PK battle on the server, as a viewer. Read-only: it logs in,
// reads battle data and listens. It never sends gifts, messages or changes.
//
//   dart tool/pk_check.dart
//
// Use a TEST viewer account, never a host of the battle. Your password is not
// shown, saved, or written to the report.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

typedef Json = Map<String, dynamic>;

final base =
    Platform.environment['PK_CHECK_URL'] ?? 'https://api.qobo1live.in';
final http = HttpClient()..connectionTimeout = const Duration(seconds: 10);
final log = <Json>[];
String token = '';

Json asMap(dynamic v) =>
    v is Map ? v.map((k, v) => MapEntry('$k', v)) : <String, dynamic>{};

dynamic pick(Json j, List<String> keys) {
  for (final k in keys) {
    if (j[k] != null && '${j[k]}'.isNotEmpty) return j[k];
  }
  return null;
}

String str(Json j, List<String> keys) => '${pick(j, keys) ?? ''}'.trim();
int? number(Json j, List<String> keys) =>
    num.tryParse('${pick(j, keys) ?? ''}')?.toInt();

DateTime? date(Json j, List<String> keys) {
  final v = pick(j, keys);
  final n = num.tryParse('${v ?? ''}');
  if (n != null) {
    final ms = n < 100000000000 ? n * 1000 : n;
    return DateTime.fromMillisecondsSinceEpoch(ms.toInt(), isUtc: true);
  }
  return v == null ? null : DateTime.tryParse('$v')?.toUtc();
}

Future<(int, Json)> call(String method, String path, [Json? body]) async {
  try {
    final req = await http
        .openUrl(method, Uri.parse('$base$path'))
        .timeout(const Duration(seconds: 10));
    if (token.isNotEmpty) req.headers.set('Authorization', 'Bearer $token');
    if (body != null) {
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(body));
    }
    final res = await req.close().timeout(const Duration(seconds: 10));
    final text = await res
        .transform(utf8.decoder)
        .join()
        .timeout(const Duration(seconds: 10));
    Json json;
    try {
      json = asMap(jsonDecode(text));
    } catch (_) {
      json = {};
    }
    return (res.statusCode, json);
  } catch (_) {
    return (0, <String, dynamic>{});
  }
}

/// Reads [path] and keeps the reply for the report.
Future<(int, Json)> read(String path) async {
  final reply = await call('GET', path);
  log.add({
    'time': DateTime.now().toUtc().toIso8601String(),
    'request': path,
    'status': reply.$1,
    'reply': reply.$2,
  });
  return reply;
}

Future<(int, Json)> activeFor(String room, {bool keep = true}) async {
  final path = '/api/pk/active?room_id=${Uri.encodeQueryComponent(room)}';
  final (code, json) = keep ? await read(path) : await call('GET', path);
  return (code, asMap(asMap(json['data'])['battle']));
}

/// One viewer connection that has joined a single channel.
class Listener {
  Listener(this.label, this.channel);
  final String label;
  final String channel;
  final events = <(DateTime, String, Json)>[];
  WebSocket? _ws;
  bool joined = false;

  Future<void> open() async {
    final u = Uri.parse(base);
    final uri = Uri(
      scheme: u.scheme == 'https' ? 'wss' : 'ws',
      host: u.host,
      port: u.hasPort ? u.port : (u.scheme == 'https' ? 443 : 80),
      path: '/socket.io/',
      queryParameters: {'EIO': '4', 'transport': 'websocket'},
    );
    try {
      final ws = await WebSocket.connect('$uri').timeout(
        const Duration(seconds: 10),
      );
      _ws = ws;
      ws.listen((raw) {
        final m = '$raw';
        if (m.startsWith('0')) {
          ws.add('40');
        } else if (m == '2') {
          ws.add('3');
        } else if (m.startsWith('40')) {
          joined = true;
          ws.add('42${jsonEncode(['join_room', channel])}');
          ws.add('42${jsonEncode(['join_live_room', channel])}');
        } else if (m.startsWith('42')) {
          _onEvent(m.substring(2));
        }
      }, onError: (_) {}, onDone: () => _ws = null);
    } catch (_) {
      _ws = null;
    }
  }

  void _onEvent(String text) {
    try {
      final list = jsonDecode(text) as List;
      final name = '${list.first}';
      if (!name.toLowerCase().startsWith('pk')) return;
      final body = list.length > 1 ? asMap(list[1]) : <String, dynamic>{};
      final now = DateTime.now().toUtc();
      events.add((now, name, body));
      log.add({
        'time': now.toIso8601String(),
        'socket': label,
        'event': name,
        'data': body,
      });
    } catch (_) {}
  }

  bool get open_ => _ws != null && joined;
  bool got(String name) => events.any((e) => e.$2.toLowerCase() == name);
  Future<void> close() async => _ws?.close();
}

String hidden(String label) {
  stdout.write(label);
  final echo = stdin.hasTerminal;
  if (echo) stdin.echoMode = false;
  try {
    return stdin.readLineSync() ?? '';
  } finally {
    if (echo) stdin.echoMode = true;
    stdout.writeln();
  }
}

Future<String?> logIn() async {
  stdout.write('Test viewer username or phone: ');
  final user = (stdin.readLineSync() ?? '').trim();
  final pass = hidden('Password (not shown): ');
  final id =
      'pkcheck-${List.generate(12, (_) => Random.secure().nextInt(16).toRadixString(16)).join()}';
  final (code, json) = await call('POST', '/api/auth/login', {
    'username': user,
    'password': pass,
    'platform': 'android',
    'deviceId': id,
    'device_id': id,
  });
  final data = asMap(json['data']);
  final t = str(data, ['token', 'accessToken', 'access_token']);
  token = t.isNotEmpty ? t : str(json, ['token', 'accessToken']);
  if (token.isEmpty) {
    print('Login failed ($code): ${json['message'] ?? 'no reply'}');
    print('If it says the account is in use, log out on that phone first.');
    return null;
  }
  final u = asMap(data['user']);
  return str(u.isEmpty ? data : u, ['id', '_id', 'userId', 'user_id']);
}

List<Json> rowsIn(dynamic v) {
  if (v is List) return v.whereType<Map>().map(asMap).toList();
  if (v is Map) {
    for (final x in v.values) {
      final rows = rowsIn(x);
      if (rows.isNotEmpty) return rows;
    }
  }
  return [];
}

Future<Json> findBattle() async {
  print('\nLooking for a running battle. Start a 2-minute PK now...');
  final until = DateTime.now().add(const Duration(minutes: 5));
  while (DateTime.now().isBefore(until)) {
    final ids = <String>{};
    for (final path in [
      '/api/room/list?page=1&limit=40',
      '/api/live-streaming/list?page=1&limit=50',
    ]) {
      final (_, json) = await call('GET', path);
      for (final row in rowsIn(json['data'])) {
        final id = str(row, ['room_id', 'roomId', 'id', '_id']);
        if (id.isNotEmpty) ids.add(id);
      }
    }
    for (final id in ids) {
      final (_, battle) = await activeFor(id, keep: false);
      if (battle.isNotEmpty) return battle;
    }
    stdout.write('.');
    await Future<void>.delayed(const Duration(seconds: 3));
  }
  return {};
}

final results = <String>[];
void report(String point, String state, String detail) {
  results.add('$state  $point\n         $detail');
}

/// PASS, FAIL or NOT TESTED for a list of (check, ok).
void judge(String point, List<(String, bool)> checks) {
  final bad = [for (final c in checks) if (!c.$2) c.$1];
  report(
    point,
    bad.isEmpty ? 'PASS      ' : 'FAIL      ',
    bad.isEmpty ? checks.map((c) => c.$1).join('; ') : 'Not true: ${bad.join('; ')}',
  );
}

/// Audience and top gifters the server sends for each team.
Map<String, List<Json>> peopleIn(Json session) => {
  for (final side in ['sideA', 'sideB'])
    side: [
      ...rowsIn(asMap(session[side])['audienceList']),
      ...rowsIn(asMap(session[side])['audience_list']),
      ...rowsIn(asMap(session[side])['topContributors']),
      ...rowsIn(asMap(session[side])['top_contributors']),
    ],
};

/// The gift part of each score message, as the app reads it.
void checkGiftMessages(List<Listener> rooms) {
  final gifts = [
    for (final s in rooms)
      for (final e in s.events)
        if (e.$2.toLowerCase() == 'pk_score_update')
          asMap(e.$3['lastGift'] ?? e.$3['last_gift']),
  ];
  if (gifts.isEmpty) {
    report('Point 2 Gift details', 'NOT TESTED', 'No score message arrived.');
    return;
  }
  final gift = gifts.lastWhere((g) => g.isNotEmpty, orElse: () => {});
  judge('Point 2 Gift details in the message (lastGift)', [
    if (gift.isEmpty)
      ('lastGift is sent', false)
    else ...[
      ('gift_id', str(gift, ['gift_id', 'giftId']).isNotEmpty),
      ('quantity', number(gift, ['quantity']) != null),
      ('sender_id', str(gift, ['sender_id', 'senderId']).isNotEmpty),
      ('sender_name', str(gift, ['sender_name', 'senderName']).isNotEmpty),
      (
        'which team got it',
        str(gift, [
          'receiver_room_id',
          'receiverRoomId',
          'targetSide',
          'target_side',
        ]).isNotEmpty,
      ),
    ],
  ]);
}

Future<void> checkPeople(Map<String, List<Json>> people, String me) async {
  const photo = ['avatarUrl', 'avatar_url', 'avatar', 'displayPicture'];
  final all = [...people['sideA']!, ...people['sideB']!];
  judge('Point 4 Audience of both teams', [
    ('Team A has people', people['sideA']!.isNotEmpty),
    ('Team B has people', people['sideB']!.isNotEmpty),
    if (all.isNotEmpty) ...[
      (
        'everyone has an id and a name',
        all.every(
          (p) =>
              str(p, ['userId', 'user_id', 'id']).isNotEmpty &&
              str(p, ['displayName', 'display_name', 'name']).isNotEmpty,
        ),
      ),
      (
        'photos are sent (${all.where((p) => str(p, photo).isNotEmpty).length}'
            ' of ${all.length} have one)',
        all.any((p) => str(p, photo).isNotEmpty),
      ),
    ],
  ]);
  // Someone else's profile when possible: that is what the app asks for.
  final ids = [
    for (final p in all) str(p, ['userId', 'user_id', 'id']),
    me,
  ].where((id) => id.isNotEmpty).toList();
  final id = ids.firstWhere((id) => id != me, orElse: () => me);
  if (id.isEmpty) return;
  final (code, json) = await read('/api/user/public/$id');
  final data = asMap(json['data']);
  final user = asMap(data['user']).isNotEmpty ? asMap(data['user']) : data;
  judge('Point 4 Public profile', [
    ('a viewer can read it (got $code)', code == 200),
    ('name', str(user, ['name']).isNotEmpty),
    ('displayPicture field', user.containsKey('displayPicture')),
  ]);
}

Future<void> main() async {
  print('PK battle server check: $base\n');
  final me = await logIn();
  if (me == null) exit(1);
  final found = await findBattle();
  if (found.isEmpty) {
    print('\nNo battle was visible to this viewer in 5 minutes.');
    print('If a battle WAS running, that is a FAIL for point 3.');
    exit(1);
  }

  final id = str(found, ['battle_id', 'id', 'pkId']);
  final room1 = str(found, ['room1Id', 'room1_id']);
  final room2 = str(found, ['room2Id', 'room2_id']);
  print('\nBattle found. Watching until it ends. Please send gifts to BOTH teams.');

  final sockets = [
    Listener('room 1 viewer', room1),
    Listener('room 2 viewer', room2),
    Listener('battle channel', id),
  ];
  await Future.wait(sockets.map((s) => s.open()));

  final (_, a1) = await activeFor(room1);
  final (_, a2) = await activeFor(room2);
  final (sessionCode, sessionJson) = await read('/api/v1/pk/$id');
  final sessionData = asMap(sessionJson['data']);
  final session = asMap(sessionData['session']).isNotEmpty
      ? asMap(sessionData['session'])
      : sessionData;
  // The latest copy is used for the audience check, after people have joined.
  var people = peopleIn(session);
  final sessionOk =
      sessionCode == 200 && str(session, ['pkId', 'pk_id', 'id']) == id;
  final hosts = [
    for (final side in ['sideA', 'sideB'])
      str(asMap(session[side]), ['hostId', 'host_id']),
    for (final room in ['room1', 'room2'])
      str(asMap(a1[room]), ['host_id', 'hostId']),
  ].where((h) => h.isNotEmpty).toSet();
  if (me.isNotEmpty && hosts.contains(me)) {
    print('This account is a host of the battle. Please use a viewer account.');
    exit(1);
  }

  final duration =
      number(session, ['durationSec', 'duration_sec', 'duration']) ??
      number(found, ['duration', 'durationSec']) ??
      0;
  final starts = date(session, ['startsAt', 'starts_at', 'startAt']);
  final ends = date(session, ['endsAt', 'ends_at', 'endAt']);
  final lead = min(30, duration ~/ 2);

  // Watch to the end.
  (int, int)? previous, atCut;
  var rose = false, lateChange = false, sawEnd = false;
  final stop = DateTime.now().add(Duration(seconds: max(duration, 60) + 90));
  var nextPeople = DateTime.now().add(const Duration(seconds: 8));
  while (DateTime.now().isBefore(stop)) {
    if (sessionOk && DateTime.now().isAfter(nextPeople)) {
      nextPeople = DateTime.now().add(const Duration(seconds: 15));
      final (_, again) = await read('/api/v1/pk/$id');
      final data = asMap(again['data']);
      final nested = asMap(data['session']);
      final now = peopleIn(nested.isNotEmpty ? nested : data);
      for (final side in ['sideA', 'sideB']) {
        if (now[side]!.length >= people[side]!.length) {
          people[side] = now[side]!;
        }
      }
    }
    final (code, b) = await activeFor(room1);
    if (code == 200 && b.isEmpty) {
      sawEnd = true;
      break;
    }
    final status = str(b, ['status']).toLowerCase();
    if (const ['completed', 'ended', 'finished'].contains(status)) break;
    final left = number(b, ['remainingSeconds', 'remaining_seconds']);
    final s1 = number(b, ['room1Score', 'room1_score']);
    final s2 = number(b, ['room2Score', 'room2_score']);
    if (s1 != null && s2 != null) {
      final now = (s1, s2);
      if (previous != null && previous != now) rose = true;
      if (left != null && left < lead - 1) {
        if (atCut != null && atCut != now) lateChange = true;
        atCut ??= now;
      }
      previous = now;
    }
    stdout.write('\r${left ?? '?'}s left, score ${s1 ?? '?'} - ${s2 ?? '?'}     ');
    await Future<void>.delayed(const Duration(seconds: 2));
  }
  print('\nBattle over. Checking the result...');
  await Future<void>.delayed(const Duration(seconds: 6));

  final (c1, after1) = await activeFor(room1);
  final (c2, after2) = await activeFor(room2);
  final (resultCode, resultJson) = await read('/api/v1/pk/$id/result');
  final resultData = asMap(resultJson['data']);
  final result = asMap(resultData['result']).isNotEmpty
      ? asMap(resultData['result'])
      : resultData;

  judge('Point 3 Viewers can find and read the battle', [
    ('found from room 1', str(a1, ['battle_id', 'id', 'pkId']) == id),
    ('found from room 2', str(a2, ['battle_id', 'id', 'pkId']) == id),
    ('both host ids sent', hosts.length >= 2),
    ('viewer may read /api/v1/pk/{pkId} (got $sessionCode)', sessionOk),
  ]);

  final r1 = sockets[0], r2 = sockets[1];
  if (!r1.open_ && r1.events.isEmpty || !r2.open_ && r2.events.isEmpty) {
    report('Point 2 Socket messages reach both rooms', 'NOT TESTED',
        'The socket did not stay connected.');
  } else {
    judge('Point 2 Socket messages reach both rooms', [
      if (rose) ...[
        ('score message in room 1', r1.got('pk_score_update')),
        ('score message in room 2', r2.got('pk_score_update')),
      ],
      ('end message in room 1', r1.got('pk_completed') || r1.got('pk_result')),
      ('end message in room 2', r2.got('pk_completed') || r2.got('pk_result')),
    ]);
    if (!rose) {
      report('Point 2 Score messages', 'NOT TESTED', 'No gift changed the score.');
    }
  }

  checkGiftMessages([r1, r2]);
  await checkPeople(people, me);

  report('Point 1 Gifts and single charging', 'NOT TESTED',
      'This tool never sends gifts. Score moved during the battle: '
          '${rose ? 'yes' : 'no'}. Check the viewer\'s coins by hand.');

  if (lateChange) {
    report('Point 5 Late gifts do not count', 'FAIL      ',
        'The score changed in the last $lead seconds.');
  } else {
    report('Point 5 Late gifts do not count', 'NOT TESTED',
        'No score change was seen in the last $lead seconds, but the new app '
            'blocks gifts then. Ask the backend team to test it.');
  }

  if (duration == 0 || starts == null || ends == null) {
    report('Extra: exact battle time', 'FAIL      ',
        'Duration, startsAt or endsAt is missing for a viewer.');
  } else {
    final span = ends.difference(starts).inSeconds;
    judge('Extra: exact battle time (server says ${duration}s, was that picked?)', [
      ('endsAt - startsAt is ${span}s', (span - duration).abs() <= 1),
      ('serverTime sent', date(session, ['serverTime', 'server_time']) != null),
    ]);
  }

  final a = number(result, ['scoreA', 'score_a']);
  final b = number(result, ['scoreB', 'score_b']);
  final side = str(result, ['winnerSide', 'winner_side']).toUpperCase();
  final done = [
    for (final s in sockets)
      for (final e in s.events)
        if (e.$2.toLowerCase() == 'pk_completed') e.$3,
  ];
  if (resultCode != 200 || a == null || b == null) {
    report('Point 6 Same result everywhere', 'FAIL      ',
        'A viewer could not read the result (got $resultCode).');
  } else {
    final expected = a == b ? 'TIE' : (a > b ? 'A' : 'B');
    final scores = [a, b]..sort();
    final end = done.isEmpty
        ? null
        : ([
            number(done.last, ['room1Score', 'room1_score']) ?? -1,
            number(done.last, ['room2Score', 'room2_score']) ?? -1,
          ]..sort());
    judge('Point 6 Same result everywhere', [
      ('winnerSide "$side" matches $a - $b',
          side == expected || (expected == 'TIE' && side == 'DRAW')),
      if (end != null)
        ('pk_completed has the same scores', '$end' == '$scores'),
    ]);
  }

  judge('Point 6 Finished battle closes', [
    ('it ended on the server', sawEnd || (c1 == 200 && after1.isEmpty)),
    ('room 1 is free', c1 == 200 && after1.isEmpty),
    ('room 2 is free', c2 == 200 && after2.isEmpty),
  ]);
  report('Extra: both hosts\' video', 'NOT TESTED',
      'Look at the viewer\'s phone: both hosts must be visible.');

  final file = File('output/pk_check_report.txt');
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(
    'PK battle server check  $base\n${DateTime.now()}\n\n'
    '${results.join('\n')}\n\n--- Everything received ---\n'
    '${const JsonEncoder.withIndent('  ').convert(log)}\n',
  );
  print('\n${results.join('\n')}\n\nSaved: ${file.path}');
  await Future.wait(sockets.map((s) => s.close()));
  exit(0);
}
