// Shared helpers for the threat-model tools: reading the OWASP Threat Dragon
// model behind docs/p2p-sync, normalizing its text, wrapping it for Markdown,
// and replacing a generated block in a document.

import 'dart:convert';
import 'dart:io';

/// A problem with the model or the document that stops a tool. The CLI prints
/// its message and exits 1.
class ThreatModelError implements Exception {
  ThreatModelError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Reads a Threat Dragon JSON model.
Map<String, dynamic> loadModel(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

/// Every diagram in [model], in file order.
List<Map<String, dynamic>> diagramsOf(Map<String, dynamic> model) =>
    ((model['detail'] as Map)['diagrams'] as List).cast<Map<String, dynamic>>();

/// The cells of [diagram].
List<Map<String, dynamic>> cellsOf(Map<String, dynamic> diagram) =>
    (diagram['cells'] as List).cast<Map<String, dynamic>>();

/// A cell's `data`, or an empty map when it has none.
Map<String, dynamic> dataOf(Map<String, dynamic>? cell) =>
    (cell?['data'] as Map<String, dynamic>?) ?? const {};

final _space = RegExp(r'\s+');

/// Collapses every run of whitespace to one space and trims; null becomes ''.
String norm(Object? s) => ((s as String?) ?? '').replaceAll(_space, ' ').trim();

/// Greedy word wrap, the same as Python's `textwrap.wrap` with
/// `break_long_words=False` and `break_on_hyphens=False`: lines break only at
/// spaces, and a word longer than the width sits on a line of its own. The
/// width includes the indent. [text] must already be normalized.
List<String> wrap(
  String text,
  int width, {
  String initialIndent = '',
  String subsequentIndent = '',
}) {
  final lines = <String>[];
  if (text.isEmpty) return lines;
  final line = StringBuffer();
  var used = 0;
  String indent() => lines.isEmpty ? initialIndent : subsequentIndent;
  for (final word in text.split(' ')) {
    final length = word.runes.length;
    if (used > 0 && used + 1 + length > width - indent().runes.length) {
      lines.add('${indent()}$line');
      line.clear();
      used = 0;
    }
    if (used > 0) {
      line.write(' ');
      used++;
    }
    line.write(word);
    used += length;
  }
  lines.add('${indent()}$line');
  return lines;
}

/// Replaces everything from [start] to [end], markers included, with [block].
/// When the markers are absent, [insert] places the block for the first time.
String replaceBlock(
  String doc,
  String block, {
  required String start,
  required String end,
  required String Function(String doc) insert,
}) {
  if (!doc.contains(start)) return insert(doc);
  final pattern = RegExp(
    '${RegExp.escape(start)}.*?${RegExp.escape(end)}',
    dotAll: true,
  );
  return doc.replaceAllMapped(pattern, (_) => block);
}
