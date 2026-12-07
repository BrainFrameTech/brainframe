# Sync threat model: review notes

The running list of review findings for the [sync threat
model](01-threat-model.md) and the [protocol document](06-brainframe-protocol.md),
kept apart from both so each holds only its own content. It is a working
document, not part of the [sequence](README.md), and is meant to keep the work
on track until the threat model is accepted.

Every entry belongs to one document: its heading says which. Line numbers are
written as `01:123` or `06:123` and are as of 2026-11-12; the quoted text finds
each spot when they drift. An entry is removed once it is addressed.

## Reference: trust models and methods

Two separate lists, kept here for filling in the tables. They answer different
questions: the models say who is trusted and how much, and the methods are the
tools applied to each model.

**Trust models** (who is trusted, and how much). The doc combines these; the
names are the standard ones, not terms it has defined.

- **Trusted endpoint.** Reading and writing peers on a keeper's own hardware.
  Anyone with the keeper's account is out of scope; attacks on BrainFrame
  itself, such as privilege escalation, are in scope. See the first bullet of
  [Who is out of scope?](01-threat-model.md#who-is-out-of-scope).
- **Untrusted server.** Blind peers and the service, at two strengths:
  - *Honest-but-curious* (or semi-honest): follows the protocol, but tries to
    learn what it can. "What about metadata on blind peers?" is written
    against this.
  - *Malicious*: also deletes, delays, or withholds. "What about history
    attacks against blind peers?" is written against this.

  The design goal for this model is usually called end-to-end encryption, or
  "zero-knowledge" storage.
- **Insider, or Byzantine.** A legitimate member that behaves arbitrarily: a
  stolen device, a compromised writing peer, a hostile keeper. Most of
  *Settled in review* is about this model, along with most of what moved to
  the [protocol document](06-brainframe-protocol.md).
- **Network attacker** (arguably a fourth, and still thin in the doc). Described
  in RFC 3552's terms. "What about metadata on a local network?" belongs here.

**Methods** (the tools, listed in the README's "How the threat model is
built").

- **The Four Questions** give the document its structure: *What are we working
  on? What can go wrong? What are we going to do about it? Did we do a good
  enough job?* This document answers the first two.
- **STRIDE** is the checklist for security threats: Spoofing, Tampering,
  Repudiation, Information disclosure, Denial of service, Elevation of
  privilege.
- **LINDDUN** is the checklist for privacy threats: Linking, Identifying,
  Non-repudiation, Detecting, Data disclosure, Unawareness, Non-compliance.
- **RFC 3552's attacker terms** describe what each adversary can do: passive or
  active, on-path or off-path.

**How they meet in the tables.** The models supply the rows of the Adversaries
table. Running STRIDE and LINDDUN against each adversary supplies the Threats
table: for example, the service against Information disclosure and Linking, or
a stolen writing peer against Tampering and Elevation of privilege.

## Data-flow diagrams (BrainFrameSync.json)

Entries here concern the Threat Dragon model behind 01's data-flow diagram
section. Each entry names its diagram, the element or arrow, the text there as
of the 2026-12-03 07:05 save, and which field to change: the **label** (shown
on the canvas) or the **description** (shown only in the side panel). `python3
-I docs/p2p-sync/check3.py docs/p2p-sync/BrainFrameSync.json` rechecks every
H, L, P and B entry, and accepts its words in either field.

### Remaining diagram work

In this order, after the entries above.

Completeness gaps from the 2026-12-05 review, to settle before R4. Each is a
question; "no change" with a reason in the diagram's notes is a valid answer.

- [ ] **R4.** STRIDE: go over every element and arrow for Spoofing, Tampering,
  Repudiation, Information disclosure, Denial of service and Elevation of
  privilege, recording each threat in Threat Dragon.
- [ ] **R5.** LINDDUN: the same, for Linking, Identifying, Non-repudiation,
  Detecting, Data disclosure, Unawareness and Non-compliance.

## Threat model (01)

Entries here concern [01-threat-model.md](01-threat-model.md): what can go
wrong, and what must hold. No contradictions were found in the sweep of
2026-11-07.

### Overlapping open questions

### Decisions still to make

- [ ] **N79. An honest keeper as an unwitting malware carrier.** An outside
  attacker gets a keeper to add a file with an exploit in it, such as a PDF.
  Sync delivers it, validly signed, to every peer of every keeper in the
  ensemble. From there, an exploit in a viewer can spread to other engrams on
  those machines. Scope (01:280) covers only the hostile keeper ("ADV6 means
  that a hostile keeper finding a zero-day…"), and 06's "crafted malicious
  connections or payloads" covers only attacks on the parser. This case also
  contradicts Scope's "anything that is brought in from the network is being
  defended by the synchronization layer working properly": the sync layer works
  properly and delivers the payload anyway. Needs:
  - a new adversary, such as "Malicious content sender": can get a keeper to
    add a file, but cannot sign records, join, or reach a peer;
  - a threat on Standalone Peer's "Records In" → "Rendered Documents" path;
  - a decision to defend or accept. Any mitigations go to 06 or 07.
- [ ] **N80. Illegal content in an ensemble and on the service.** The content
  arrives either through N79's malware, which downloads it onto an honest
  keeper's machine, or because a hostile keeper (ADV6) adds it deliberately.
  Either way it reaches every peer, including the service, which holds it as
  ciphertext it cannot inspect. Edit history before the next snapshot,
  removed peers' copies, and "BrainFrame does not guarantee the ability to
  remove the engrams from devices" all keep it around. The diagrams already
  have a takedown path: Legal System ↔ Service Operator, Admin Console
  "Peer/Engram Deletion", and Provisioning → Retention for the backups. Needs:
  - a threat entry for each route: an innocent keeper holding planted
    content, and a hostile keeper's deliberate abuse;
  - a defend-or-accept decision that does not weaken "Everything should be
    fully encrypted";
  - the service's response to a legal notice: how fast it acts, what it
    deletes, and what it keeps as evidence. This needs legal advice before
    the service launches.

  US federal law, 18 U.S.C. § 2258A, sets the shape of that response.
  Counsel should confirm the details before launch:
  - No duty to scan: the statute says outright that providers need not
    monitor content, so end-to-end encryption does not conflict with it.
  - A duty to report on actual knowledge: once the service knows, through a
    legal notice or a keeper's report, it reports to NCMEC's CyberTipline.
  - A duty to preserve: reported material is kept for one year (the REPORT
    Act, 2024). This collides with deleting an engram and its backups at
    once, so the takedown path needs a "preserve, then delete" step: a
    preservation hold that Retention honours.
  - Section 230 does not apply to federal criminal law, so the service cannot
    rely on it here.

  Likely LINDDUN Non-compliance as well as STRIDE.

### Mixed open questions

Each of these asks both *whether* to defend and *how*. In 01, name the threat
and decide whether to defend it or accept it; hand the *how* to 06 as its own
question.

- [ ] **N74.** [Attacks on a blind
  peer](01-threat-model.md#attacks-on-a-blind-peer): for each attack listed,
  decide defend or accept. The mitigations go to 06.
- [ ] **N75.** [How to define a harmful
  edit?](01-threat-model.md#how-to-define-a-harmful-edit): keep the definition
  of harm in 01. "Provide the actual defense" goes to 06.
- [ ] **N76.** [What about metadata on blind
  peers?](01-threat-model.md#what-about-metadata-on-blind-peers): keep the list
  of what is exposed and the residual risk. Padding and relaying go to 06.
- [ ] **N77.** [What about metadata on a local
  network?](01-threat-model.md#what-about-metadata-on-a-local-network): keep
  what a listener learns, and whether that is accepted. How discovery works
  goes to 06.
- [ ] **N78.** [What about attacks after the
  broadcast?](01-threat-model.md#what-about-attacks-after-the-broadcast): keep
  the tracking and spoofing threats, and defend or accept each. The mitigations
  go to 06.

### Before acceptance

- [ ] **F26. Empty sections.** Scope, Data-flow diagram, Assets, Threats, and
  Security goals are still empty, and later documents check against them. The
  removed "How to validate snapshots?" named two Threats rows worth keeping: a
  stolen writing peer encrypting notes (ransomware) or rewriting them en masse.
- [ ] **F32. A goal for each section that moved.** Fourteen sections now point
  to the protocol document. Each should leave a one-line security goal (`G`)
  in 01, stated as a property documents 3 and 5 can check a protocol against.
  Examples, one per area:

  | Moved section | Example goal |
  | --- | --- |
  | Read Only Membership: record fields | Every record names its signer, and peers reject unsigned ones |
  | Edit histories: removal records | A removed peer's edits outside its removal set are never applied |
  | Edits must form a DAG | Edits are signed and bound to the edits they build on |
  | Removed peers: edit ID rules | A reused edit ID with new content is never applied |
  | Snapshots require special handling | No history is discarded until every member agrees on the snapshot |
  | Bootstrapping an ensemble | An ensemble has exactly one origin, which a joiner can verify |
  | Joining an ensemble | A peer joins only by invitation, confirmed by both keepers |
  | Decryption keys, Key rotation | A removed peer cannot read anything written after rotation |
  | Long Term Detached Peers | A detached peer cannot grow history unnoticed |
  | File synchronization tools, Backup restoration | Keepers are warned when another tool writes to the engram |
  | Removed peers: quarantine | A removed peer's edits reach the ensemble only through a keeper |

- [ ] **F34. Seven open questions remain in 01.** Two are pure threat-model
  questions; the other five are N74–N78. Four protocol questions moved to 06.
- [ ] **F36. Accepted risks are scattered.** Clock drag, a keeper removing
  another, a fake ensemble, and legal access to metadata are each accepted in
  their own section. Non-goals is the place to list them together.
- [ ] **F44. The blind-peer metadata list mixes two needs.** The list at
  01:529 holds what the service needs (account IDs, for billing) and what a
  blind peer needs. Marking each item "blind peer", "service" or both answers
  half of the question.
- [ ] **F46. Blind peers sync with each other, but no document says so.**
  Decided 2026-12-03 (D2), and drawn as "Member Peer" in the Blind Peer and
  Hosted Sync Service diagrams. The README glossary's **Blind peer** entry
  (`README:162`) now reads: "a peer that receives, stores, and passes on
  history it cannot read. It cannot check what it carries. …" Add a sentence
  there, such as: "Blind peers sync with any member, including other blind
  peers, for example a NAS blind peer and the hosted service."

### Housekeeping

- [ ] **F45.** Scope (01:265): "built as a blind peer". The service runs blind
  peers (README:195); it isn't one.

## Protocol design (06)

Entries here concern [06-brainframe-protocol.md](06-brainframe-protocol.md):
how BrainFrame defends, in the material moved from the threat model.

### Decisions still to make

- [ ] **N61. Conflict records are used but not defined.** Add them to the record
  types (`06:53`), and say who may raise one and whether blind peers carry them.
- [ ] **N62. Promoting a blind peer.** "Changing membership type" (`06:405`)
  covers downgrades only. A blind peer made reading or writing needs the keys.
- [ ] **N65. crdt_lf drops a peer's clock on partial pruning.** Importing a
  snapshot older than local history under-reports that peer's version
  (`dag/graph.dart:133`). Never import an older snapshot; report it upstream.
- [ ] **N67. What a blind peer stores** (carried over from N63). Still
  undocumented: which encrypted items a blind peer keeps (whole files, edits
  since the last snapshot, a snapshot for joiners) and when it drops each.
- [ ] **N68. The agreement record needs defining.** "Snapshots require special
  handling" (`06:381`) adds snapshot hash and agreement records. Add both to
  the record types (`06:53`), and say who proposes a snapshot and which version
  it covers, so every peer builds the same one. Also state that a received
  snapshot is never imported as is: members build their own, and a joiner
  checks one against the agreement records first.
- [ ] **N69. Conflict records stay local, but three places send them out.**
  `06:144` ("transmitted to the ensemble"), `06:167` ("distributed to the
  ensemble as a"), and `06:212` ("it must generate a conflict record") predate
  the rule in "Conflict records and agreement records" (`06:127`). Each needs
  another record type, or a reword.
- [ ] **N70. Only writing UI peers can resolve a conflict.** A blind peer sees
  only ciphertext, so it can't judge content; a local-only record found by a
  blind, headless or reading peer is never resolved. Conflict records need a
  rethink.

### Housekeeping

- [ ] **F11.** `06:200`: "making this edits" ("these").
- [ ] **F12.** `06:261`: "link back to the previous edit" should be "to each
  edit it builds on".
- [ ] **F25. Glossary gaps.** The README glossary lacks conflict record,
  quarantine, bootstrapping record, invitation, fingerprint, and symmetric key,
  all used in the protocol document.
- [ ] **F27.** `06:538`: "must not accept an invitation from the peer" should be
  "an invitation acceptance from".
- [ ] **F31. "Read only" wording.** `06:38` heading, `06:117`, `06:429`, and
  `06:461` say "read only"; the glossary term is **reading peer**.
- [ ] **F33. Sort the moved material further.** Everything moved to 06 for now,
  but some of it is not wire protocol. Key generation, storage, and rotation
  could become a key-management document shared with encryption (#66, #69).
  Detached-peer reminders, file-sync and backup warnings, and quarantine
  handling describe BrainFrame's behaviour, and fit the [sync
  design](07-sync-design.md).
