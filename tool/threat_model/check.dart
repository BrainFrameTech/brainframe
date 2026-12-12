// Structure checks for the data-flow diagrams in the Threat Dragon model. They
// know no element's name, so renaming things never breaks them:
//
// - every arrow is attached at both ends;
// - every element has at least one arrow;
// - every process and store has an arrow in and an arrow out;
// - every out-of-scope arrow has a reason;
// - no arrow appears in two diagrams.
//
// Diagrams whose titles start with "Hosted Sync Service" are one system split
// across several diagrams, with copies of elements on each seam, so they are
// checked as one: an element's arrows in and out may sit in different
// diagrams.

import 'common.dart';

const _groupPrefix = 'Hosted Sync Service';
const _elementKinds = {'Process', 'Store', 'Actor'};

/// The result of checking one group of diagrams.
class GroupResult {
  GroupResult(this.name, this.titles, this.problems);

  /// The diagram's title, or the shared prefix for a group.
  final String name;
  final List<String> titles;

  /// Sorted and without duplicates; empty when the group passes.
  final List<String> problems;

  bool get passed => problems.isEmpty;

  /// The lines `check` prints for this group.
  List<String> get report => passed
      ? ['[x] $name (${titles.length} diagram(s))']
      : [
          '[ ] $name (${titles.length} diagram(s): ${titles.join(', ')})',
          for (final p in problems) '      $p',
        ];
}

String _kind(Map<String, dynamic> c) {
  final type = (dataOf(c)['type'] as String?) ?? '';
  return type.length > 3 ? type.substring(3) : '';
}

/// Checks every diagram in [model], one result per group, in file order.
List<GroupResult> checkModel(Map<String, dynamic> model) {
  final groups = <String, List<Map<String, dynamic>>>{};
  for (final g in diagramsOf(model)) {
    final title = g['title'] as String;
    final key = title.startsWith(_groupPrefix) ? _groupPrefix : title;
    groups.putIfAbsent(key, () => []).add(g);
  }
  return [
    for (final MapEntry(:key, :value) in groups.entries)
      _checkGroup(key, value),
  ];
}

GroupResult _checkGroup(String key, List<Map<String, dynamic>> members) {
  final problems = <String>{};
  final kinds = <String, String>{};
  final ins = <String>{}, outs = <String>{};
  final seenArrows = <String, String>{};
  for (final g in members) {
    final title = g['title'] as String;
    final cells = {for (final c in cellsOf(g)) c['id'] as String: c};
    String name(String id) => norm(dataOf(cells[id])['name']);
    final used = <String>{};
    for (final c in cellsOf(g)) {
      if (c['shape'] == 'flow') continue;
      final k = _kind(c);
      if (_elementKinds.contains(k)) kinds[norm(dataOf(c)['name'])] = k;
    }
    for (final c in cellsOf(g)) {
      if (c['shape'] != 'flow') continue;
      final d = dataOf(c);
      final label = norm(d['name']).isEmpty ? '(unlabelled)' : norm(d['name']);
      final sourceId = (c['source'] as Map?)?['cell'];
      final targetId = (c['target'] as Map?)?['cell'];
      if (!cells.containsKey(sourceId) || !cells.containsKey(targetId)) {
        problems.add('$title: arrow "$label" is not attached at both ends');
        continue;
      }
      final s = name(sourceId as String), t = name(targetId as String);
      used.addAll([sourceId, targetId]);
      outs.add(s);
      ins.add(t);
      if (d['isBidirectional'] == true) {
        outs.add(t);
        ins.add(s);
      }
      final arrow = '$s\u0000$t\u0000$label';
      final other = seenArrows[arrow];
      if (other != null) {
        problems.add('$s -> $t "$label" is in both $other and $title');
      }
      seenArrows[arrow] = title;
      if (d['outOfScope'] == true && norm(d['reasonOutOfScope']).isEmpty) {
        problems.add('$s -> $t "$label" is out of scope with no reason');
      }
    }
    for (final c in cellsOf(g)) {
      if (c['shape'] != 'flow' &&
          _elementKinds.contains(_kind(c)) &&
          !used.contains(c['id'])) {
        problems.add(
          '$title: ${_kind(c).toLowerCase()} "${norm(dataOf(c)['name'])}" '
          'has no arrows',
        );
      }
    }
  }
  for (final name in kinds.keys.toList()..sort()) {
    final k = kinds[name]!;
    if (k == 'Process' || k == 'Store') {
      if (!ins.contains(name)) {
        problems.add('${k.toLowerCase()} "$name" has no arrow in');
      }
      if (!outs.contains(name)) {
        problems.add('${k.toLowerCase()} "$name" has no arrow out');
      }
    }
  }
  return GroupResult(key, [
    for (final g in members) g['title'] as String,
  ], problems.toList()..sort());
}
