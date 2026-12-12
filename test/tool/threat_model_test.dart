import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/threat_model.dart';
import '../../tool/threat_model/check.dart';
import '../../tool/threat_model/common.dart';
import '../../tool/threat_model/mermaid.dart';
import '../../tool/threat_model/threats.dart';

// Builders for a minimal Threat Dragon model.
Map<String, dynamic> element(
  String id,
  String type,
  String name, {
  num x = 0,
  num y = 0,
  List<Map<String, dynamic>> threats = const [],
}) => {
  'id': id,
  'shape': type == 'tm.Store' ? 'store' : 'process',
  'position': {'x': x, 'y': y},
  'size': {'width': 10, 'height': 10},
  'data': {'type': type, 'name': name, 'threats': threats},
};

Map<String, dynamic> box(String id, String name, num x, num y, num w, num h) =>
    {
      'id': id,
      'shape': 'trust-boundary-box',
      'position': {'x': x, 'y': y},
      'size': {'width': w, 'height': h},
      'data': {'type': 'tm.BoundaryBox', 'name': name},
    };

Map<String, dynamic> flow(
  String id,
  String? source,
  String? target,
  String name, {
  bool outOfScope = false,
  String reason = '',
  bool bidirectional = false,
}) => {
  'id': id,
  'shape': 'flow',
  'source': source == null ? {'x': 0, 'y': 0} : {'cell': source},
  'target': target == null ? {'x': 0, 'y': 0} : {'cell': target},
  'data': {
    'type': 'tm.Flow',
    'name': name,
    'outOfScope': outOfScope,
    'reasonOutOfScope': reason,
    'isBidirectional': bidirectional,
  },
};

Map<String, dynamic> threat(
  int number, {
  String title = 'A threat',
  String type = 'Spoofing',
  String status = 'Open',
  String severity = 'High',
  String description = '',
  String mitigation = '',
}) => {
  'number': number,
  'title': title,
  'type': type,
  'status': status,
  'severity': severity,
  'description': description,
  'mitigation': mitigation,
};

Map<String, dynamic> model(Map<String, List<Map<String, dynamic>>> diagrams) =>
    {
      'detail': {
        'diagrams': [
          for (final e in diagrams.entries) {'title': e.key, 'cells': e.value},
        ],
      },
    };

/// Every diagram 01 shows, empty except for [cells] on [title].
Map<String, dynamic> fullModel(
  String title,
  List<Map<String, dynamic>> cells,
) => model({for (final t in diagramOrder) t: t == title ? cells : []});

void main() {
  group('norm', () {
    test('collapses whitespace, trims, and maps null to empty', () {
      expect(norm('  Any\nNetwork \t Host '), 'Any Network Host');
      expect(norm(null), '');
    });
  });

  group('wrap', () {
    test('breaks at spaces within the width, indent included', () {
      expect(wrap('aaa bbb ccc', 7), ['aaa bbb', 'ccc']);
      expect(
        wrap('aaa bbb ccc', 8, initialIndent: '- ', subsequentIndent: '  '),
        ['- aaa', '  bbb', '  ccc'],
      );
    });
    test('keeps a word longer than the width whole, on its own line', () {
      expect(wrap('a abcdefghij b', 5), ['a', 'abcdefghij', 'b']);
    });
    test('returns nothing for empty text', () {
      expect(wrap('', 80), isEmpty);
    });
  });

  group('assetsIn', () {
    test('lists A IDs and ranges in order, once each, with an en dash', () {
      expect(assetsIn('loses A7 and A1 - A9, then A7 again'), 'A7, A1–A9');
    });
    test('is a dash when none are named', () {
      expect(assetsIn('nothing here'), '—');
    });
  });

  group('adversaryIn', () {
    test('prefers ADV IDs', () {
      expect(adversaryIn('ADV4 or ADV1, ADV4', ['Keeper']), 'ADV4, ADV1');
    });
    test('falls back to the longest actor the description starts with', () {
      expect(
        adversaryIn('Other Applications reads it', [
          'Other',
          'Other Applications',
        ]),
        'Other Applications',
      );
    });
    test('needs a word boundary after the actor', () {
      expect(adversaryIn('Keepers do it', ['Keeper']), '—');
    });
  });

  group('mermaidBlock', () {
    test('draws shapes, boundaries, arrows and notes', () {
      final block = mermaidBlock(
        fullModel('Standalone Peer', [
          box('b', 'Device', 0, 0, 100, 100),
          element('p', 'tm.Process', 'The\nPeer', x: 10, y: 10),
          element('s', 'tm.Store', 'Keys', x: 20, y: 20),
          element('a', 'tm.Actor', 'Say "hi"', x: 500, y: 500),
          flow('f1', 'a', 'p', 'In'),
          flow('f2', 'p', 's', 'Out', outOfScope: true, reason: 'r'),
          flow('f3', 'p', 'a', 'Both', bidirectional: true),
          flow(
            'f4',
            's',
            'a',
            'Both out',
            bidirectional: true,
            outOfScope: true,
          ),
          {
            'id': 't',
            'shape': 'td-text-block',
            'data': {'type': 'tm.Text', 'name': 'A note'},
          },
        ]),
      );
      expect(block, startsWith(mermaidStart));
      expect(block, endsWith(mermaidEnd));
      expect(block, contains('#### BrainFrame Sync (level 0)'));
      expect(block, contains('#### Hosted Sync Service: Billing'));
      expect(
        block,
        contains(
          '  subgraph n0["Device"]\n'
          '    n1(("The Peer"))\n'
          '    n2[("Keys")]\n'
          '  end\n'
          '  n3["Say #quot;hi#quot;"]\n'
          '  n3 -->|"In"| n1\n'
          '  n1 -.->|"Out"| n2\n'
          '  n1 <-->|"Both"| n3\n'
          '  n2 <-.->|"Both out"| n3\n',
        ),
      );
      expect(block, contains('Notes on this diagram:\n\n- A note\n'));
    });
    test('refuses an element inside two boundaries', () {
      expect(
        () => mermaidBlock(
          fullModel('Blind Peer', [
            box('b1', 'One', 0, 0, 100, 100),
            box('b2', 'Two', 0, 0, 100, 100),
            element('p', 'tm.Process', 'Peer', x: 10, y: 10),
          ]),
        ),
        throwsA(isA<ThreatModelError>()),
      );
    });
    test('refuses an arrow that is not attached', () {
      expect(
        () => mermaidBlock(
          fullModel('Blind Peer', [
            element('p', 'tm.Process', 'Peer'),
            flow('f', 'p', null, 'Loose'),
          ]),
        ),
        throwsA(isA<ThreatModelError>()),
      );
    });
    test('refuses a model missing a diagram', () {
      expect(
        () => mermaidBlock(model({'Standalone Peer': []})),
        throwsA(isA<ThreatModelError>()),
      );
    });
  });

  group('writeMermaid', () {
    test('replaces an existing block', () {
      const doc = 'a\n$mermaidStart\nold\n$mermaidEnd\nb';
      expect(writeMermaid(doc, 'NEW'), 'a\nNEW\nb');
    });
    test('inserts before Assets the first time', () {
      expect(
        writeMermaid('a\n### Assets\nb', 'NEW'),
        'a\nNEW\n\n### Assets\nb',
      );
    });
    test('refuses a document with no Assets heading', () {
      expect(() => writeMermaid('a', 'NEW'), throwsA(isA<ThreatModelError>()));
    });
  });

  group('threatsBlock', () {
    Map<String, dynamic> withThreats(List<Map<String, dynamic>> threats) =>
        model({
          'Standalone Peer': [
            element('a', 'tm.Actor', 'Any\nNetwork Host'),
            element('p', 'tm.Process', 'Peer', threats: threats),
          ],
        });

    test('orders by number and writes a row and a section for each', () {
      final block = threatsBlock(
        withThreats([
          threat(
            3,
            title: 'Pipe | title',
            status: 'NotApplicable',
            severity: '',
            mitigation: 'Accepted risk.',
          ),
          threat(
            2,
            type: 'Tampering',
            status: 'Mitigated',
            description: 'Any Network Host floods it, causing loss (A1).',
          ),
        ]),
      );
      expect(block.indexOf('| T2 |'), lessThan(block.indexOf('| T3 |')));
      expect(
        block,
        contains('| T2 | Tampering | A1 | Any Network Host | A threat |'),
      );
      expect(block, contains(r'| T3 | Spoofing | — | — | Pipe \| title |'));
      expect(
        block,
        contains(
          '#### T3: Pipe | title\n\n'
          '- Element: Peer, on the Standalone Peer diagram\n'
          '- Type: Spoofing\n'
          '- Severity: TBD\n'
          '- Status: Not applicable\n\n'
          'No description.\n\n'
          'Mitigation: Accepted risk.',
        ),
      );
      expect(block, contains('- Status: Mitigated'));
      expect(block, endsWith(threatsEnd));
    });
    test('refuses a number used twice', () {
      expect(
        () => threatsBlock(withThreats([threat(2), threat(2)])),
        throwsA(isA<ThreatModelError>()),
      );
    });
    test('counts every threat', () {
      expect(threatCount(withThreats([threat(2), threat(5)])), 2);
    });
  });

  group('writeThreats', () {
    const empty =
        '| ID | STRIDE / LINDDUN | Asset | Adversary | Summary |\n'
        '| --- | --- | --- | --- | --- |';
    test('replaces an existing block', () {
      const doc = 'a\n$threatsStart\nold\n$threatsEnd\nb';
      expect(writeThreats(doc, 'NEW'), 'a\nNEW\nb');
    });
    test('replaces the empty table the first time', () {
      expect(writeThreats('a\n$empty\nb', 'NEW'), 'a\nNEW\nb');
    });
    test('refuses a document with no empty table', () {
      expect(() => writeThreats('a', 'NEW'), throwsA(isA<ThreatModelError>()));
    });
  });

  group('checkModel', () {
    test('passes a well-formed diagram', () {
      final results = checkModel(
        model({
          'Peer': [
            element('a', 'tm.Actor', 'Keeper'),
            element('p', 'tm.Process', 'Peer'),
            flow('f', 'a', 'p', 'Edits', bidirectional: true),
          ],
        }),
      );
      expect(results.single.passed, isTrue);
      expect(results.single.report, ['[x] Peer (1 diagram(s))']);
    });
    test('reports every rule it breaks', () {
      final result = checkModel(
        model({
          'Peer': [
            element('a', 'tm.Actor', 'Keeper'),
            element('p', 'tm.Process', 'Peer'),
            element('s', 'tm.Store', 'Keys'),
            element('x', 'tm.Actor', 'Lonely'),
            flow('f1', 'a', 'p', 'Edits'),
            flow('f2', 'a', 'p', 'Edits'),
            flow('f3', 'p', 's', '', outOfScope: true),
            flow('f4', 'p', null, 'Loose'),
          ],
        }),
      ).single;
      expect(result.passed, isFalse);
      expect(result.problems, [
        'Keeper -> Peer "Edits" is in both Peer and Peer',
        'Peer -> Keys "(unlabelled)" is out of scope with no reason',
        'Peer: actor "Lonely" has no arrows',
        'Peer: arrow "Loose" is not attached at both ends',
        'store "Keys" has no arrow out',
      ]);
      expect(result.report.first, '[ ] Peer (1 diagram(s): Peer)');
      expect(result.report[1], startsWith('      '));
    });
    test('checks Hosted Sync Service diagrams as one system', () {
      final results = checkModel(
        model({
          'Hosted Sync Service - A': [
            element('a', 'tm.Actor', 'Keeper'),
            element('p', 'tm.Process', 'Web'),
            flow('f1', 'a', 'p', 'In'),
          ],
          'Hosted Sync Service - B': [
            element('p2', 'tm.Process', 'Web'),
            element('s', 'tm.Store', 'DB'),
            flow('f2', 'p2', 's', 'Out'),
          ],
        }),
      );
      expect(results.single.name, 'Hosted Sync Service');
      expect(results.single.problems, ['store "DB" has no arrow out']);
    });
  });

  group('run', () {
    late Directory dir;
    late String modelPath, docPath;
    late IOSink out, err;
    late File outFile, errFile;
    setUp(() {
      dir = Directory.systemTemp.createTempSync('threat_model_test');
      modelPath = '${dir.path}/model.json';
      docPath = '${dir.path}/doc.md';
      File(modelPath).writeAsStringSync(
        '{"detail": {"diagrams": ['
        '${diagramOrder.map((t) => '{"title": "$t", "cells": []}').join(', ')}'
        ']}}',
      );
      File(docPath).writeAsStringSync(
        'x\n$mermaidStart\n$mermaidEnd\n$threatsStart\n$threatsEnd\n',
      );
      outFile = File('${dir.path}/out');
      errFile = File('${dir.path}/err');
      out = outFile.openWrite();
      err = errFile.openWrite();
    });
    tearDown(() => dir.deleteSync(recursive: true));

    Future<(int, String, String)> go(List<String> args) async {
      final code = run(args, out, err);
      await out.close();
      await err.close();
      return (code, outFile.readAsStringSync(), errFile.readAsStringSync());
    }

    test('mermaid rewrites the document', () async {
      final (code, o, _) = await go(['mermaid', modelPath, docPath]);
      expect(code, 0);
      expect(o, startsWith('ok '));
      expect(File(docPath).readAsStringSync(), contains('#### Blind Peer'));
    });
    test('threats rewrites the document', () async {
      final (code, o, _) = await go(['threats', modelPath, docPath]);
      expect(code, 0);
      expect(o, 'ok 0 threats\n');
      expect(File(docPath).readAsStringSync(), contains('| --- | --- |'));
    });
    test('check prints each group and passes', () async {
      final (code, o, _) = await go(['check', modelPath]);
      expect(code, 0);
      expect(o, contains('[x] Blind Peer (1 diagram(s))'));
    });
    test('check fails on a broken diagram', () async {
      File(modelPath).writeAsStringSync(
        '{"detail": {"diagrams": [{"title": "T", "cells": ['
        '{"id": "a", "shape": "actor", "data": {"type": "tm.Actor", '
        '"name": "Lonely"}}]}]}}',
      );
      final (code, o, _) = await go(['check', modelPath]);
      expect(code, 1);
      expect(o, contains('has no arrows'));
    });
    test('reports a model error and exits 1', () async {
      File(docPath).writeAsStringSync('no markers');
      final (code, _, e) = await go(['threats', modelPath, docPath]);
      expect(code, 1);
      expect(e, contains('empty threats table'));
    });
    test('prints usage for a bad command line', () async {
      final (code, _, e) = await go(['mermaid', modelPath]);
      expect(code, 64);
      expect(e, contains('usage:'));
    });
  });
}
