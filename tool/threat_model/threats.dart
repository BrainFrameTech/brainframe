// Renders every threat recorded in the Threat Dragon model as 01's Threats
// section: a summary table ordered by Threat Dragon's number (the T ID), then
// one subsection per threat.

import 'dart:collection';

import 'common.dart';

const threatsStart = '<!-- threats:start -->';
const threatsEnd = '<!-- threats:end -->';

const _tableHead =
    '| ID | STRIDE / LINDDUN | Asset | Adversary | Summary |\n'
    '| --- | --- | --- | --- | --- |';

const _status = {
  'Open': 'Open',
  'Mitigated': 'Mitigated',
  'NotApplicable': 'Not applicable',
};

class _Threat {
  _Threat(this.threat, this.element, this.diagram, this.index);
  final Map<String, dynamic> threat;
  final String element;
  final String diagram;
  final int index;
  int get number => threat['number'] as int;
}

String _cell(Object? s) => norm(s).replaceAll('|', r'\|');

final _assetPattern = RegExp(r'\bA\d+(?:\s*[-–]\s*A\d+)?\b');
final _rangeDash = RegExp(r'\s*[-–]\s*');
final _adversaryPattern = RegExp(r'\bADV\d+\b');

/// The A IDs and ranges named in [description], in order, or '—'.
String assetsIn(String description) {
  final found = LinkedHashSet<String>.of(
    _assetPattern
        .allMatches(description)
        .map((m) => m[0]!.replaceAll(_rangeDash, '–')),
  );
  return found.isEmpty ? '—' : found.join(', ');
}

/// The ADV IDs named in [description], or else the longest actor name it
/// starts with, or '—'.
String adversaryIn(String description, Iterable<String> actors) {
  final found = LinkedHashSet<String>.of(
    _adversaryPattern.allMatches(description).map((m) => m[0]!),
  );
  if (found.isNotEmpty) return found.join(', ');
  final byLength = actors.toList()
    ..sort((a, b) {
      final c = b.length.compareTo(a.length);
      return c != 0 ? c : a.compareTo(b);
    });
  for (final actor in byLength) {
    if (RegExp('^${RegExp.escape(actor)}\\b').hasMatch(description)) {
      return actor;
    }
  }
  return '—';
}

/// The generated block, markers included.
String threatsBlock(Map<String, dynamic> model) {
  final actors = <String>{};
  final threats = <_Threat>[];
  for (final g in diagramsOf(model)) {
    for (final c in cellsOf(g)) {
      final d = dataOf(c);
      if (d['type'] == 'tm.Actor') actors.add(norm(d['name']));
      for (final t in ((d['threats'] as List?) ?? const [])) {
        threats.add(
          _Threat(
            t as Map<String, dynamic>,
            norm(d['name']),
            g['title'] as String,
            threats.length,
          ),
        );
      }
    }
  }
  threats.sort((a, b) {
    final c = a.number.compareTo(b.number);
    return c != 0 ? c : a.index.compareTo(b.index);
  });
  final seen = <int, String>{};
  for (final t in threats) {
    final where = seen[t.number];
    if (where != null) {
      throw ThreatModelError(
        'T${t.number} is on both $where and ${t.element} (${t.diagram})',
      );
    }
    seen[t.number] = '${t.element} (${t.diagram})';
  }

  final out = [
    threatsStart,
    '<!-- Generated: edit the model, then run tool/threat_model.dart '
        'threats. -->',
    '',
    _tableHead,
  ];
  for (final t in threats) {
    final description = norm(t.threat['description']);
    out.add(
      '| T${t.number} | ${_cell(t.threat['type'])} | '
      '${_cell(assetsIn(description))} | '
      '${_cell(adversaryIn(description, actors))} | '
      '${_cell(t.threat['title'])} |',
    );
  }
  for (final t in threats) {
    final severity = norm(t.threat['severity']);
    final status = t.threat['status'] as String;
    out.addAll([
      '',
      '#### T${t.number}: ${norm(t.threat['title'])}',
      '',
      '- Element: ${t.element}, on the ${t.diagram} diagram',
      '- Type: ${norm(t.threat['type'])}',
      '- Severity: ${severity.isEmpty ? 'TBD' : severity}',
      '- Status: ${_status[status] ?? status}',
      '',
    ]);
    final description = norm(t.threat['description']);
    out.addAll(
      description.isEmpty ? ['No description.'] : wrap(description, 80),
    );
    final mitigation = norm(t.threat['mitigation']);
    if (mitigation.isNotEmpty) {
      out.addAll(['', ...wrap('Mitigation: $mitigation', 80)]);
    }
  }
  out.addAll(['', threatsEnd]);
  return out.join('\n');
}

/// How many threats [model] records.
int threatCount(Map<String, dynamic> model) => [
  for (final g in diagramsOf(model))
    for (final c in cellsOf(g)) ...((dataOf(c)['threats'] as List?) ?? []),
].length;

/// [doc] with its threats block replaced, or the empty summary table under
/// "### Threats" replaced the first time.
String writeThreats(String doc, String block) => replaceBlock(
  doc,
  block,
  start: threatsStart,
  end: threatsEnd,
  insert: (doc) {
    if (_tableHead.allMatches(doc).length != 1) {
      throw ThreatModelError(
        'could not find the empty threats table to replace',
      );
    }
    return doc.replaceFirst(_tableHead, block);
  },
);
