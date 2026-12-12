// Renders the data-flow diagrams of the Threat Dragon model as Mermaid, for
// 01-threat-model.md. Processes are circles, stores are cylinders, actors are
// boxes, and each trust boundary is a labelled group. Out-of-scope arrows are
// dotted. Text notes on a diagram are listed under it.

import 'common.dart';

const mermaidStart = '<!-- dfd-mermaid:start -->';
const mermaidEnd = '<!-- dfd-mermaid:end -->';

/// The diagrams in the order 01 shows them.
const diagramOrder = [
  'BrainFrame Sync',
  'Standalone Peer',
  'Blind Peer',
  'Hosted Sync Service - Keeper Accounts',
  'Hosted Sync Service - Billing',
  'Hosted Sync Service - Peer Hosting',
  'Hosted Sync Service - Service Operator',
  'Hosted Sync Service - Infrastructure',
  'Hosted Sync Service - Logging & Monitoring',
  'Hosted Sync Service - Backup and Restore',
];

const _elementTypes = {'tm.Process', 'tm.Store', 'tm.Actor'};

String _quote(Object? s) => norm(s).replaceAll('"', '#quot;');

/// The generated block, markers included.
String mermaidBlock(Map<String, dynamic> model) {
  final byTitle = {for (final g in diagramsOf(model)) g['title'] as String: g};
  final out = [
    mermaidStart,
    '<!-- Generated: edit the model, then run tool/threat_model.dart '
        'mermaid. -->',
    '',
  ];
  for (final title in diagramOrder) {
    final diagram = byTitle[title];
    if (diagram == null) throw ThreatModelError('no diagram named "$title"');
    out.addAll(_diagram(title, cellsOf(diagram)));
  }
  out.addAll([
    'Dotted arrows are out of scope. Each labelled group is a trust boundary.',
    '',
    mermaidEnd,
  ]);
  return out.join('\n');
}

List<String> _diagram(String title, List<Map<String, dynamic>> cells) {
  final ids = <String, String>{};
  String nid(Map<String, dynamic> c) =>
      ids.putIfAbsent(c['id'] as String, () => 'n${ids.length}');

  final boxes = cells
      .where((c) => dataOf(c)['type'] == 'tm.BoundaryBox')
      .toList();
  String? boxOf(Map<String, dynamic> c) {
    final p = c['position'] as Map, s = c['size'] as Map;
    final cx = (p['x'] as num) + (s['width'] as num) / 2;
    final cy = (p['y'] as num) + (s['height'] as num) / 2;
    final hits = boxes.where((b) {
      final bp = b['position'] as Map, bs = b['size'] as Map;
      final x = bp['x'] as num, y = bp['y'] as num;
      return x <= cx &&
          cx <= x + (bs['width'] as num) &&
          y <= cy &&
          cy <= y + (bs['height'] as num);
    }).toList();
    if (hits.length > 1) {
      throw ThreatModelError(
        '$title: ${norm(dataOf(c)['name'])} is inside ${hits.length} '
        'boundaries',
      );
    }
    return hits.isEmpty ? null : hits.first['id'] as String;
  }

  String node(Map<String, dynamic> c) {
    final d = dataOf(c);
    final name = _quote(d['name']);
    return switch (d['type']) {
      'tm.Process' => '${nid(c)}(("$name"))',
      'tm.Store' => '${nid(c)}[("$name")]',
      _ => '${nid(c)}["$name"]',
    };
  }

  final elements = cells
      .where(
        (c) =>
            c['shape'] != 'flow' && _elementTypes.contains(dataOf(c)['type']),
      )
      .toList();
  final notes = [
    for (final c in cells)
      if (dataOf(c)['type'] == 'tm.Text') norm(dataOf(c)['name']),
  ];
  final lines = ['```mermaid', 'flowchart LR'];
  for (final b in boxes) {
    final inside = elements.where((c) => boxOf(c) == b['id']).toList();
    lines.add('  subgraph ${nid(b)}["${_quote(dataOf(b)['name'])}"]');
    lines.addAll(inside.map((c) => '    ${node(c)}'));
    lines.add('  end');
  }
  lines.addAll([
    for (final c in elements)
      if (boxOf(c) == null) '  ${node(c)}',
  ]);
  for (final c in cells) {
    if (c['shape'] != 'flow') continue;
    final d = dataOf(c);
    String end(String side) {
      final id = (c[side] as Map?)?['cell'];
      final n = ids[id];
      if (n == null) {
        throw ThreatModelError(
          '$title: arrow "${norm(d['name'])}" is not attached at its $side',
        );
      }
      return n;
    }

    final source = end('source'), target = end('target');
    final outOfScope = d['outOfScope'] == true;
    final arrow = d['isBidirectional'] == true
        ? (outOfScope ? '<-.->' : '<-->')
        : (outOfScope ? '-.->' : '-->');
    lines.add('  $source $arrow|"${_quote(d['name'])}"| $target');
  }
  lines.add('```');
  var heading = title.replaceAll(
    'Hosted Sync Service - ',
    'Hosted Sync Service: ',
  );
  if (title == 'BrainFrame Sync') heading += ' (level 0)';
  final out = ['#### $heading', '', ...lines, ''];
  if (notes.isNotEmpty) {
    out.addAll(['Notes on this diagram:', '']);
    for (final note in notes) {
      out.addAll(wrap(note, 80, initialIndent: '- ', subsequentIndent: '  '));
    }
    out.add('');
  }
  return out;
}

/// [doc] with its Mermaid block replaced, or inserted before "### Assets"
/// the first time.
String writeMermaid(String doc, String block) => replaceBlock(
  doc,
  block,
  start: mermaidStart,
  end: mermaidEnd,
  insert: (doc) {
    const anchor = '\n### Assets\n';
    if (anchor.allMatches(doc).length != 1) {
      throw ThreatModelError('could not find one "### Assets" heading');
    }
    return doc.replaceFirst(anchor, '\n$block\n$anchor');
  },
);
