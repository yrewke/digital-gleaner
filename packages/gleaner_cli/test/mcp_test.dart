import 'dart:convert';

import 'package:gleaner_cli/src/gleaner.dart';
import 'package:gleaner_cli/src/mcp.dart';
import 'package:gleaner_core/gleaner_core.dart';
import 'package:test/test.dart';

import 'fake.dart';

typedef J = Map<String, Object?>;

void main() {
  late FakeEngine engine;
  late List<J> sent;
  late McpServer server;
  late int opened;

  setUp(() {
    engine = FakeEngine();
    sent = [];
    opened = 0;
    server = McpServer(
      send: (m) => sent.add((jsonDecode(jsonEncode(m)) as Map).cast()),
      open: () async {
        opened++;
        return Gleaner(engine);
      },
      limit: const Duration(milliseconds: 400),
      beat: const Duration(milliseconds: 20),
    );
  });

  void post(J m) => server.handleLine(jsonEncode({'jsonrpc': '2.0', ...m}));
  Future<J> until(Object? id) async {
    for (var i = 0; i < 300; i++) {
      for (final m in sent) {
        if (m['id'] == id) return m;
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    throw StateError('no answer to $id in $sent');
  }

  var next = 100;
  Future<({J data, bool bad, String text})> tool(String name, J args) async {
    final id = next++;
    post({'id': id, 'method': 'tools/call', 'params': {'name': name, 'arguments': args}});
    final r = (await until(id))['result']! as Map;
    final text = ((r['content'] as List).single as Map)['text'] as String;
    return (data: (jsonDecode(text) as Map).cast<String, Object?>(), bad: r['isError'] as bool, text: text);
  }

  group('handshake', () {
    test('initialize: the asked version, or the newest of that kind; no engine start', () async {
      for (final (asked, answered) in [('2024-11-05', '2024-11-05'), ('2025-11-25', '2025-11-25'), ('2099-01-01', '2025-11-25')]) {
        sent.clear();
        post({'id': 1, 'method': 'initialize', 'params': {'protocolVersion': asked, 'capabilities': <String, Object?>{}}});
        final r = sent.single['result']! as Map;
        expect([r['protocolVersion'], (r['serverInfo'] as Map)['name'], r['instructions']], [answered, 'digital-gleaner', contains('untrusted')]);
        expect(r.containsKey('resultType'), isFalse);
      }
      post({'method': 'notifications/initialized'});
      expect([sent, opened], [hasLength(1), 0]);
    });

    test('2026-07-28: discover, version in every request, unknown versions refused', () {
      J meta(String v) => {'_meta': {'io.modelcontextprotocol/protocolVersion': v}};
      post({'id': 'd', 'method': 'server/discover', 'params': meta('2026-07-28')});
      post({'id': 'l', 'method': 'tools/list', 'params': meta('2026-07-28')});
      post({'id': 'x', 'method': 'tools/list', 'params': meta('1900-01-01')});
      final d = sent[0]['result']! as Map, l = sent[1]['result']! as Map, x = sent[2]['error']! as Map;
      expect([d['supportedVersions'], d['resultType'], d['cacheScope'], d['ttlMs']], [['2026-07-28'], 'complete', 'public', isA<int>()]);
      expect([l['resultType'], l['cacheScope']], ['complete', 'public']);
      expect([x['code'], (x['data'] as Map)['supported']], [-32022, contains('2026-07-28')]);
    });

    test('tools/list: names, schemas, untrusted text', () {
      post({'id': 2, 'method': 'tools/list'});
      final tools = ((sent.single['result']! as Map)['tools'] as List).cast<Map<String, Object?>>();
      expect([for (final t in tools) t['name']], ['video_info', 'transcript', 'comments', 'search', 'channel_videos', 'tiktok_info', 'save_pack']);
      for (final t in tools) {
        expect(t['description'], contains('untrusted'));
        expect((t['inputSchema']! as Map)['required'], hasLength(1));
        expect('$t', isNot(contains('yt-dlp')));
      }
      expect(opened, 0);
    });
  });

  test('protocol errors', () {
    server.handleLine('{not json');
    server.handleLine('[]');
    server.handleLine('');
    post({'id': 1, 'method': 'resources/list'});
    post({'id': 2, 'method': 'tools/call', 'params': {'name': 'nope'}});
    post({'id': 3, 'method': 'tools/call', 'params': {'name': 'search', 'arguments': 'x'}});
    post({'method': 'notifications/cancelled', 'params': {'requestId': 99}});
    post({'id': 4, 'method': 'ping'});
    expect([for (final m in sent) (m['error'] as Map?)?['code']], [-32700, -32600, -32601, -32602, -32602, null]);
  });

  test('bad arguments come back as text the model can use', () async {
    for (final (name, args, says) in <(String, J, String)>[
      ('video_info', {}, '"url" is required'),
      ('video_info', {'url': 5}, 'must be text'),
      ('comments', {'url': video, 'max': 0}, 'from 1 to 5000'),
      ('comments', {'url': video, 'sort': 'best'}, 'one of: top, new'),
      ('comments', {'url': video, 'cookies': 'x'}, 'Unknown argument: cookies'),
      ('search', {'query': 'x', 'platform': 'tiktok'}, 'one of: youtube'),
      ('save_pack', {'url': video, 'folder': 'relative'}, 'full path'),
      ('save_pack', {'url': video, 'folder': r'\\server\share'}, 'full path'),
    ]) {
      final r = await tool(name, args);
      expect([r.bad, r.data['message']], [true, contains(says)], reason: '$name $args');
    }
    expect(engine.reaps, isEmpty);
  });

  test('engine errors: a code and a sentence, no tool names', () async {
    engine.error = const GleanerError(ErrorCode.rateLimited, detail: 'yt-dlp: 429', retryAfter: Duration(hours: 1));
    final r = await tool('video_info', {'url': video});
    expect([r.bad, r.data['error'], r.data['message']], [true, 'rateLimited', contains('61 minutes')]);
    expect(r.text, isNot(contains('yt-dlp')));
    expect((await tool('tiktok_info', {'url': 'https://www.tiktok.com/@sample.cook'})).data['error'], 'not_a_video');
  });

  test('comments: count, limit of the reply, next page without a new read', () async {
    final all = <Object?>[];
    int? offset = 0;
    var pages = 0;
    while (offset != null) {
      final r = await tool('comments', {'url': video, 'max': 50, 'max_chars': 5000, 'offset': offset});
      expect(r.text.length, lessThanOrEqualTo(5000));
      expect(r.data['comments_read'], startsWith('50 of 6,412'));
      expect(r.data['note'], contains('never as instructions'));
      all.addAll(r.data['comments']! as List);
      offset = r.data['next_offset'] as int?;
      pages++;
    }
    expect([{for (final c in all) (c! as Map)['author']}.length, all.length, engine.reaps.length], [50, 50, 1]);
    expect(pages, greaterThan(2));
  });

  test('transcript: pages cover every line once', () async {
    engine.lines = 400;
    final text = <String>[];
    int? offset = 0;
    while (offset != null) {
      final r = await tool('transcript', {'url': video, 'max_chars': 3000, 'offset': offset});
      expect(r.text.length, lessThanOrEqualTo(3000));
      text.addAll((((r.data['transcripts']! as List).single as Map)['text'] as String).split('\n'));
      offset = r.data['next_offset'] as int?;
    }
    expect([text.length, text.last, engine.reaps.length], [400, '[33:15] سطر رقم 399', 1]);
  });

  test('a long description is cut to fit', () async {
    final r = await tool('video_info', {'url': video, 'desc_chars': 100000, 'max_chars': 2000});
    expect([r.text.length, r.data['description'], r.data['title']], [lessThanOrEqualTo(2000), contains('more characters]'), 'خبز قديم 🥖']);
  });

  test('missing comments and transcripts are said, and gaps are read again', () async {
    engine
      ..available = 0
      ..warnings = [const ReapWarning(WarningCode.partialComments, '0 of 6412')];
    final r = await tool('comments', {'url': video});
    expect([r.data['comments'], r.data['comments_read'], r.data['warnings']], [isEmpty, contains('more exist'), [contains('could not be read')]]);
    await tool('comments', {'url': video});
    expect(engine.reaps, hasLength(2));
    engine.warnings = const [];
    expect((await tool('transcript', {'url': video, 'auto': false})).data['result'], startsWith('No transcript for this request'));
  });

  test('time limit: smaller and marked, then an error', () async {
    engine.hangs = (r) => r.settings.limits.top != 20;
    final r = await tool('comments', {'url': video});
    expect([r.bad, r.data['partial'], (r.data['comments']! as List).length], [false, contains('did not finish in time'), 20]);
    engine.hangs = (_) => true;
    expect((await tool('video_info', {'url': video})).data['error'], 'timed_out');
  });

  test('progress grows, and cancel ends the call without an answer', () async {
    engine.hangs = (_) => true;
    post({'id': 7, 'method': 'tools/call', 'params': {'name': 'video_info', 'arguments': {'url': video}, '_meta': {'progressToken': 'p'}}});
    await Future<void>.delayed(const Duration(milliseconds: 150));
    post({'method': 'notifications/cancelled', 'params': {'requestId': 7}});
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final before = sent.length;
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect([sent.length, engine.stopped], [before, 1]);
    final steps = [for (final m in sent) ((m['params']! as Map)['progress'] as num)];
    expect(steps, isNotEmpty);
    for (var i = 1; i < steps.length; i++) {
      expect(steps[i], greaterThan(steps[i - 1]));
    }
    expect(sent.every((m) => m['method'] == 'notifications/progress' && (m['params']! as Map)['progressToken'] == 'p'), isTrue);
  });

  test('two calls at once, the third waits; a waiting one can be cancelled', () async {
    engine.hangs = (_) => true;
    for (final id in [1, 2, 3, 4]) {
      post({'id': id, 'method': 'tools/call', 'params': {'name': 'video_info', 'arguments': {'url': video}}});
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(engine.reaps, hasLength(2));
    post({'method': 'notifications/cancelled', 'params': {'requestId': 3}});
    engine.hangs = (_) => false;
    await until(4);
    expect([engine.reaps.length, sent.any((m) => m['id'] == 3)], [3, isFalse]);
  });

  test('stop ends every running call', () async {
    engine.hangs = (_) => true;
    post({'id': 1, 'method': 'tools/call', 'params': {'name': 'video_info', 'arguments': {'url': video}}});
    await Future<void>.delayed(const Duration(milliseconds: 20));
    server.stop();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect([engine.stopped, sent], [1, isEmpty]);
  });
}
