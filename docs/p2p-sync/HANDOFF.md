# P2P sync: handoff

Where the threat-model work stood when it was set aside on 2026-12-12, and
how to pick it up again. The open questions themselves live in
[review-notes.md](review-notes.md); this page only says where to start.

## Where it stands

- **01, threat model:** being drafted, not accepted. Scope, assets,
  adversaries, assumptions and non-goals are written. The Security goals
  table is still empty.
- **Standalone Peer diagram:** STRIDE pass complete. 74 threats, T2–T75:
  58 Open, 10 Not applicable (accepted risks), 6 Mitigated. T18 was mitigated
  on 2026-12-20, by discovery as built in brainframe-sync.
- **Blind Peer diagram:** threats drafted in
  [worksheets/blind-peer-ideas.md](worksheets/blind-peer-ideas.md), not yet
  reviewed or imported.
- **The seven hosted-service diagrams:** drawn, no threats yet. Findings to
  start them with are in review-notes R7.
- **06, protocol:** material moved out of 01, not yet reviewed.
- **02–05 and 07:** placeholders, waiting for 01 to be accepted.

## Next steps, in order

1. Review `worksheets/blind-peer-ideas.md` a section at a time: keep, change
   or delete each translation. Its "Codex review" section holds the newest
   entries.
2. Import the Blind Peer threats into the model and regenerate 01 (see "The
   loop" below).
3. Make the first protocol design decisions, the most serious gaps found so
   far: N89–N95 in review-notes (stale keys after a removal, concurrent
   membership changes, removed members' control records, removal-set unions,
   which roles may issue which records, snapshot ciphertext, merges over the
   note ceiling).
4. Then, in any order: the 01 decisions (N82–N88), diagram fixes and new
   actors (R6, R8), and the hosted-service diagrams.

## The loop

Each diagram goes through the same steps:

1. Write threats as plain-words bullets in `worksheets/<diagram>-ideas.md`,
   one bullet per threat, no categories needed.
2. Claude adds the STRIDE translation under each bullet as an **→**
   sub-bullet: category, element, severity, status, and the threat sentence.
3. Review the translations.
4. **Close Threat Dragon**, then have Claude import the threats into
   `BrainFrameSync.json`. Threat Dragon overwrites the file on its next save
   if it was open during an import.
5. Regenerate 01's generated sections and check the model, from the
   repository root:

   ```bash
   dart run tool/threat_model.dart threats docs/p2p-sync/BrainFrameSync.json docs/p2p-sync/01-threat-model.md
   dart run tool/threat_model.dart mermaid docs/p2p-sync/BrainFrameSync.json docs/p2p-sync/01-threat-model.md
   dart run tool/threat_model.dart check docs/p2p-sync/BrainFrameSync.json
   ```

   Never edit 01's Threats section or diagrams by hand; they are rewritten
   from the model every time.

Three completeness passes per diagram has proved to be about right; after
that, new finds are small.

## Things that bite

- **Threat Dragon open during an import.** Close it first, every time.
- **Markdown lint blocks commits.** The pre-commit hook lints untracked
  files too, so a stray worksheet with a long line stops an unrelated
  commit. Run `markdownlint-cli2` from the repository root first.
- **difit's `--include-untracked`** marks every untracked file for adding,
  including `AGENTS.md`, which must never be committed. Mark new files by
  name with `git add -N` instead.
- **Big review batches.** Reviewing dozens of entries at once wears down
  attention, the same failure as threat T52. Keep batches to one section.
- **Side documents.** Keep `worksheets/` to one ideas file per diagram.
  Reviews and other material get folded into the ideas file or
  review-notes, not left as separate files.

## Where things are

| File | Holds |
| --- | --- |
| [README.md](README.md) | The document sequence, its status, and the glossary |
| [01-threat-model.md](01-threat-model.md) | The threat model; Threats and diagrams are generated |
| [06-brainframe-protocol.md](06-brainframe-protocol.md) | Protocol material, draft |
| [BrainFrameSync.json](BrainFrameSync.json) | The Threat Dragon model: diagrams and threats |
| [review-notes.md](review-notes.md) | Every open decision, gap and fix, by ID |
| [worksheets/](worksheets/) | One ideas file per diagram |
| `tool/threat_model.dart` | Regenerates 01 from the model and checks it |
