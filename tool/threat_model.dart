// Tools for the sync threat model in docs/p2p-sync. Run from the repository
// root:
//
//   dart run tool/threat_model.dart mermaid MODEL DOC
//   dart run tool/threat_model.dart threats MODEL DOC
//   dart run tool/threat_model.dart check MODEL
//
// MODEL is the OWASP Threat Dragon file, docs/p2p-sync/BrainFrameSync.json;
// DOC is docs/p2p-sync/01-threat-model.md.
//
// - mermaid rewrites the data-flow diagrams between the dfd-mermaid markers.
// - threats rewrites the Threats section between the threats markers.
// - check checks the diagrams' structure; it exits 1 if any group fails.
//
// Rerun mermaid and threats after every change to the model: those sections
// are generated and are never edited by hand. Close Threat Dragon before
// anything else writes the model, or its next save overwrites the change.

import 'dart:io';

import 'threat_model/check.dart';
import 'threat_model/common.dart';
import 'threat_model/mermaid.dart';
import 'threat_model/threats.dart';

const _usage = '''
usage: dart run tool/threat_model.dart mermaid MODEL DOC
       dart run tool/threat_model.dart threats MODEL DOC
       dart run tool/threat_model.dart check MODEL''';

void main(List<String> args) => exit(run(args, stdout, stderr));

/// Runs one command and returns its exit code.
int run(List<String> args, IOSink out, IOSink err) {
  final command = args.isEmpty ? '' : args.first;
  final wanted = switch (command) {
    'mermaid' || 'threats' => 3,
    'check' => 2,
    _ => 0,
  };
  if (wanted == 0 || args.length != wanted) {
    err.writeln(_usage);
    return 64;
  }
  try {
    final model = loadModel(args[1]);
    switch (command) {
      case 'check':
        final results = checkModel(model);
        for (final r in results) {
          r.report.forEach(out.writeln);
        }
        return results.every((r) => r.passed) ? 0 : 1;
      case 'mermaid':
        final block = mermaidBlock(model);
        _rewrite(args[2], (doc) => writeMermaid(doc, block));
        out.writeln('ok ${block.split('\n').length} lines');
      case 'threats':
        _rewrite(args[2], (doc) => writeThreats(doc, threatsBlock(model)));
        out.writeln('ok ${threatCount(model)} threats');
    }
    return 0;
  } on ThreatModelError catch (e) {
    err.writeln(e.message);
    return 1;
  }
}

void _rewrite(String path, String Function(String doc) change) {
  final file = File(path);
  file.writeAsStringSync(change(file.readAsStringSync()));
}
