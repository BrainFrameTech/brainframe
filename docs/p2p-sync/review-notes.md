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
  in RFC 3552's terms. "Discovery reveals that a device runs BrainFrame"
  belongs here.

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
on the canvas) or the **description** (shown only in the side panel). `dart run
tool/threat_model.dart check docs/p2p-sync/BrainFrameSync.json` checks the
diagrams' structure: arrows attached at both ends, an arrow in and out of every
process and store, a reason on every out-of-scope arrow, and no duplicates.

### Remaining diagram work

In this order, after the entries above.

Completeness gaps from the 2026-12-05 review, to settle before R4. Each is a
question; "no change" with a reason in the diagram's notes is a valid answer.

- [ ] **R4.** STRIDE: go over every element and arrow for Spoofing, Tampering,
  Repudiation, Information disclosure, Denial of service and Elevation of
  privilege, recording each threat in Threat Dragon.
- [ ] **R5.** LINDDUN: the same, for Linking, Identifying, Non-repudiation,
  Detecting, Data disclosure, Unawareness and Non-compliance.
- [ ] **R6. Actors for the attackers in N81.**
  - Standalone Peer: an OS backup service, with arrows from Encryption Keys
    and app-data; ADV14's account, with arrows to Engram Files and to the
    Peer (or Any Network Host's description widened to include it); a cloud
    storage provider, with an arrow to Cloud Storage Bucket.
  - Blind Peer: a cloud storage provider, with an arrow into the Peer Storage
    stores; host access (ADV8), with an arrow into the Blind Peer Application
    boundary and a note like the one Other Applications has.

- [ ] **R7. Hosted-service findings from the Codex review (2026-12-12).**
  Seeds for those diagrams' ideas files; none are threats yet.
  - Keeper Accounts: OIDC needs a stable issuer-and-subject binding, token,
    nonce and callback checks, and explicit account linking, never merging by
    matching email. Sessions, recovery links and MFA resets need attacks of
    their own: credential stuffing, enumeration, session theft or fixation,
    CSRF on deletion, stored XSS in peer names, reused recovery links, and
    recovery weaker than MFA. Recovery must never replace an ensemble's peer
    keys.
  - Billing: paying for hosting is not ensemble authority; registering an
    ensemble ID or invitation needs proof of membership, and one payer may
    host for several keepers. Payment events can be forged, replayed,
    duplicated or reordered (an old cancellation after a renewal).
    Cancellation, suspension and deletion need separate states, with grace,
    holds and a separately authorized irreversible delete.
  - Peer Hosting: tenant scope on every read, write, cache, queue and
    background job, tested with two tenants. Provisioning retries can create
    two peers or revive a cancelled tenant; bind each job to a lifecycle
    generation. Self-reported usage and pooled quotas allow undercounting,
    double charges and one member spending the payer's pool. The over-quota
    allowance for snapshots, agreements and removals can be used up by an
    attacker, and a removal also needs a new key and key packages that the
    allowance doesn't cover.
  - Service Operator: MFA resets need proof that the requester may have one,
    and an audit trail. Legal and abuse handling (N80) adds false reports
    deleting an account, exports to an impersonator or the wrong tenant, and
    a hold lost during a restore; counsel to confirm before launch.
  - Infrastructure: the secret stores hold mass-delete cloud keys and every
    tenant's key pair; state which process may read which secret. Self-hosted
    CI/CD, deployment tokens and Terraform state are privileged attackers in
    scope, not covered by "client application updates" being out of scope.
  - Logging & Monitoring: log lines are attacker input (injection, floods,
    secrets in URLs and dumps); audit entries need protecting from the
    deletion authority they record.
  - Backup and Restore: a full restore can bring back revoked passwords,
    sessions, deleted tenants and removed memberships; restore into
    isolation and reapply current revocations before reactivating. Recovery
    copies must survive the credential that can delete (see N83).
- [ ] **R8. Diagram fixes from the Codex review.**
  - Blind Peer, process **Blind Peer**, description: says the operating
    system is out of scope, while ADV8 (host access) is in scope. Reword to
    say the OS isn't hardened here, but content must stay confidential after
    host compromise.
  - Hosted Sync Service - Billing, store **Billing and Matching**,
    description: "Unused invitations grant membership, so treat them as
    secrets" conflicts with pairing codes being public fingerprints (T40).
    Settle with N85.
  - The security flags (encrypted, stores credentials, public network) are
    unset everywhere. Optional; an unset flag is not evidence either way.
  - 01's Mermaid still says "Peer ID, fingerprint"; regenerate it for "Alerts
    and Warnings".

## Threat model (01)

Entries here concern [01-threat-model.md](01-threat-model.md): what can go
wrong, and what must hold. No contradictions were found in the sweep of
2026-11-07.

### Overlapping open questions

### Decisions still to make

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

- [ ] **N81. Attackers the adversary table is missing.** Found 2026-12-12; the
  threats that use them are in `worksheets/standalone-peer-ideas.md` under
  "Missing attackers". Proposed rows:
  - ADV4, widened: "Someone with an unlocked device" | "Read what's on it, act
    as that writing peer until removed. Includes a thief, a borrower, a repair
    shop, or the buyer of a device that was never removed" | Cannot unchanged.
    The keeper may never learn that removal is needed.
  - ADV13, widened beyond the service: "Cloud Providers" | "Access the
    storage they host, for the service or a keeper's own cloud account; on the
    service, also process memory, firewall rules and encryption keys; suspend
    or close an account" | Cannot unchanged.
  - New ADV14: "Another person's account on the same device" | "Read anything
    the OS lets other accounts read; run their own peer on the same machine" |
    "Read the keeper's files, unless the OS is unsound or the account is an
    administrator".
  - Scope decision: is an administrator account belonging to someone else
    (a shared family laptop) out of scope, as 01 "Who is out of scope?" says
    for "administrator access"? If so, say so beside AS10.

- [ ] **N82. A draft for the Security goals table (F26, F32).** From the Codex
  review; keep the G-ID convention when adopting any of them:
  - Authenticated context: a record is accepted only for its authenticated
    ensemble, document, record type and author.
  - Role-limited authority: every record has a signer allowed to originate
    it in its membership state; relaying grants nothing.
  - Deterministic membership: the same membership history gives the same
    permissions in any delivery order; unresolved forks are explicit.
  - Qualified revocation: a peer that has learned of a removal sends nothing
    new under keys the removed peer holds.
  - Explicit historical access: joining or changing role exposes exactly the
    history the policy promises (N85).
  - Key recovery: replacing stolen keys restores future confidentiality.
  - Validated immutable history: an accepted edit ID never changes content;
    invalid records never reach storage or the accepted frontier.
  - Convergence under limits: correct peers agree on accepted state; running
    out of local resources never changes what is valid.
  - Safe history retirement: deleted history is replaced by an authenticated,
    durable, usable recovery state.
  - Bounded hostile work: unauthenticated, member and tenant work stays
    within stated CPU, memory, storage and network budgets.
  - Filesystem confinement: remote records affect only engram content paths.
  - Explicit incomplete state: stored, pending, applied, missing and failed
    are distinguishable, and incomplete is never shown as complete.
  - Independent recovery: one recovery copy survives the modeled deletion
    or credential compromise.
  - Tenant separation, data minimization, and auditable destructive actions,
    for the service.
- [ ] **N83. Is Cloud Backup the AS11 backup?** AS11: "Keepers keep backups
  outside of BrainFrame that BrainFrame cannot delete". Cloud Backup holds
  delete-capable credentials, so by that wording it isn't. Either say so in
  01, or require credentials that cannot delete versions or shorten
  retention. T56's correction in `standalone-peer-ideas.md` depends on it.
- [ ] **N85. Decisions from the Codex review.** Each needs a sentence in 01:
  - What a new member may read: all history since the last snapshot, deleted
    text and old keys, or only the current notes and what follows. Includes
    a blind peer promoted to readable (N62), which may have archived old
    ciphertext.
  - Whether NG1 covers the identity map. It is read from unsigned SQLite rows
    in .brainframe, and `mergeIdentity` settles peer and clock claims with no
    membership check. If NG1 covers it, say so; if not, the move from
    file-sync identity hints to signed records needs defining, including how
    the engram ULID maps to the ensemble.
  - Whether "UI peer" is a permission or a convention. 06 "Read Only
    Membership" records only reading, writing or blind; a writing headless
    peer can sign the same membership record as a UI peer.
  - Whether an invitation is a secret that grants membership or public data
    bound to the joiner's key. The Billing and Matching store says the first,
    T40 the second (R8).
  - Joining an occupied folder: 06 "Bootstrapping" says BrainFrame "will make
    safe edits where it can" and that the keeper makes "an informed choice".
    Say what that choice allows to be uploaded. Also: a readable keeper can
    copy everything, which only needs stating; and "A fake ensemble is a
    fork" says "no practical value", though the fork receives the joiner's
    later writing until they notice.
  - Scope, agreed by Codex and Claude: a valid sync signature grants no
    permission for local-file access, credential-bearing requests or
    external actions; the viewer work owns that policy (NG4). No threats.
- [ ] **N86. Converting a note to a plain file drops its history.** Accepted
  in `docs/design/note-size-ceiling.md` (Decisions 3–4): one keeper converts,
  other devices follow without asking, and `convertToPlainFile` calls
  `deleteDocumentData`. 06 says history goes only after every readable peer
  agrees to a snapshot. Accept the loss explicitly, say who may convert and
  what happens to concurrent edits, and qualify 06's rule to match.
- [ ] **N87. What "removed" and "for decades" promise.** Options for you, not
  requirements:
  - While peers are apart, a detached peer keeps sending a removed peer new
    edits, and possibly keys, until it learns of the removal. Immediate
    revocation during a partition is not possible. Choose the residual
    exposure to accept, or a freshness check and its availability cost.
    Say what the UI means by "removed", "pending" and "caught up". A member
    who chooses to hand plaintext to a removed peer can't be stopped.
  - 01 limits loss of access to "after every peer has performed key
    rotation", but 06 keeps old keys and wraps new ones to each recipient's
    public key, so a stolen private key unlocks the archive. Say what
    "for decades" covers: stolen private keys, future cryptanalysis of the
    key wrapping (post-quantum), and what is lost if every readable copy is.
- [ ] **N88. Adversaries and assumptions the Codex review found.**
  - No ADV for a compromised reading peer or a malicious blind member; only
    ADV5 (writing) and ADV8 (host). Both can sign records.
  - AS7 (one honest writing UI peer) doesn't mean that peer holds every edit
    or can reach anyone.
  - AS9 (private keys never leave their peer) is broken by T48, T50 and OS
    backups; qualify it.
  - Coverage: record which diagrams and elements have had a STRIDE pass, so
    the empty ones read as not done rather than clean.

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

- [ ] **F34. Open questions remain in 01.** Two are pure threat-model
  questions; the other three are N74–N76. Four protocol questions moved to 06.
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

- [ ] **F47. Data lifetimes and recipients.** From the Codex review; extends
  F44 and the parked LINDDUN work. For each item of data: its purpose, who
  receives it (service, blind peer, other members, network, backup, email or
  alert providers), how long it's kept, and how it's deleted. Keeping
  membership forever and restoring backups can keep identifying data after
  an account is deleted.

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

- [ ] **N84. What a signature covers.** From the Codex review. crdt_lf's
  native change carries no document or ensemble ID; Codex's probe imported
  doc-A's change into doc-B and it was accepted (not re-run by Claude).
  Signatures, hashes and the encryption's associated data have to cover the
  protocol version, record type, ensemble, document and its epoch, signer
  and membership incarnation, dependencies and key ID, with canonical bytes
  and length framing. Say whether a content hash names plaintext or
  ciphertext. Extends T32 (see `standalone-peer-ideas.md`).

The next seven, from the Codex review, are the first design decisions: the
most serious gaps it found, all in how the protocol's rules interact over
time.

- [ ] **N89. A stale key can win after a removal.** "Key rotation process"
  picks the key "later in the membership list DAG" and forces a fresh
  rotation only when two rotations are at the same level. A removes R and
  makes K1; detached B, unaware, makes K2 and sends it to R. B's longer branch
  can win, and everyone keeps encrypting to a key R holds. Bind the active
  key to an agreed membership state, and require a new key whenever a merged
  history removes a recipient. Test unequal depths, not only equal ones.
- [ ] **N90. Concurrent membership changes have no rule.** A and B remove
  each other while apart; B adds C while A removes B; two peers give C
  different roles. Define the outcome of each pair independent of delivery
  order. HLC order is not evidence of causality. 01 needs the promised
  outcome; 06 the rules.
- [ ] **N91. A removed member's control records.** 06 "Removed peers" cuts
  off a removed peer's edits, but not its invitations, admissions, removals
  of others, role changes, key packages or snapshot agreements. Example: A
  removes B; detached C accepts B's invitation of X and sends X keys; the
  removal then reaches C. X's membership is left unresolved. Define each
  record type's fate, and say that information already disclosed can't be
  undone.
- [ ] **N92. The union of removal sets can grow a removal.** 06 accepts "any
  edit ID + content hash pair in either set". A removes B with set S;
  detached C keeps receiving B's edits, then removes B with S plus those.
  The union admits them. Define the cut in causal terms, when the union is
  final, and a bounded representation (the set is largest exactly when an
  urgent removal is needed).
- [ ] **N93. Which roles may originate which records.** Only a writing UI
  peer may change membership or send keys, but the record has no "UI" field
  (N85), and reading and blind peers sign agreement records too. Write a
  role-by-record-type table, separating relaying a record from originating
  it.
- [ ] **N94. The snapshot agreement doesn't bind the stored ciphertext.** 06
  hashes the canonical plaintext; a blind peer stores ciphertext it can't
  check. A writer can collect agreement on S, store different ciphertext, and
  have the blind peer prune what S replaced. Bind the agreement to the
  stored object, key epoch and length, say who decrypts and attests to it,
  and how a joiner checks it without the pruned history. Encryption isn't
  deterministic, so honest copies of S won't share a ciphertext hash.
- [ ] **N95. An honest merge can exceed the note ceiling.** Two peers each add
  5 KiB to a 120 KiB note while apart; the merge is 130 KiB (Codex's probe,
  scaled; not re-run). The ceiling design's Sync row says sync "Cannot
  deliver a text note over the ceiling". Define what happens to an oversized
  merge, the same on every peer, without first building it in memory. Rendered
  size also doesn't bound tombstones or history.

The rest of the Codex review's protocol findings:

- [ ] **N96. The joining transaction.** Invitations and acceptances don't
  carry a unique invitation ID, the ensemble, the role and the membership
  state, and the role is set after acceptance. Undefined: two invitations to
  one peer, re-inviting after a withdrawal, an acceptance relayed to another
  admitter, replay across invitation generations. Depends on N85's
  secret-or-public decision.
  Invitations now carry the joining peer's connection key, so any peer,
  including a blind one, can recognize an invited caller. It may fetch the
  invitation and accept it; the exact messages are still undefined.
- [ ] **N97. Peer identity and key binding.** 06 lets a removed peer ID be
  reused if its edit counter can continue, and doesn't say a key belongs to
  one ID. Define key changes, collisions (one key under two IDs, a second
  key under one ID), and which membership incarnation each signed record
  belongs to. Extends T50.
  Each peer now has a signing key and a connection key, so this covers both.
- [ ] **N98. Encryption beyond key length.** "At least as good as AES256"
  says nothing about authenticated encryption or nonces. Several peers
  encrypt with one group key at once; restores, clones and retries can reuse
  a nonce. Require a standard AEAD with a nonce rule that survives those,
  authenticate chunk order and completeness, and keep signing and encryption
  keys separate.
  Signing and connection keys are now separate. Which key wraps the symmetric
  key for a member is still open (#66).
- [ ] **N99. Authorize each request on a connection.** Inventories,
  missing-record requests, refusals, key requests and address updates aren't
  signed records. Define which of them each kind of member may send. The other
  half of this entry is settled: the Noise `IK` handshake proves that each end
  holds its key, bound to the ensemble and the session, with no certificates
  and no clock (06 "Finding and connecting to peers"). It leaves one known
  risk: a stolen connection key exposes who called that peer in the past.
- [ ] **N100. Recovering from a stolen private key.** Rotating the symmetric
  key doesn't help while new keys are still wrapped to the stolen public key.
  Define replacing signing and encryption keys, how long old keys are kept,
  and algorithm migration. Pairs with N87.
  The connection key needs replacing too: whoever steals it can connect as
  that peer until the ensemble removes it.
- [ ] **N101. The snapshot agreement names one checkpoint.** Extends N68.
  Signatures must name the document, conversion epoch, exact causal
  frontier, prior checkpoint, format, and the membership view whose signers
  are required, or old agreements and ones collected under different
  memberships can be combined. Test a join or removal during collection.
- [ ] **N102. Agreement is not durable recovery.** A peer can agree before its
  snapshot and key are on disk; a blind peer can acknowledge without keeping.
  Define persist-before-acknowledge and snapshot-before-prune, and whether
  an ensemble of only blind peers is allowed (it can never make a new
  snapshot).
- [ ] **N103. Pruning removes evidence.** 06 drops removal sets after a
  snapshot because old edits have "no valid place in the DAG", but a
  snapshot keeps IDs and version vectors. Define what replaces the pruned
  evidence, so a restored peer or joiner makes the same decisions, and how
  long the permanent rejection list on rejoin is kept.
- [ ] **N104. Quarantine and conflicts as one system.** Extends N61, N69 and
  N70. Causal dependencies, anchors and meaning differ; quarantining every
  descendant captures most honest later work. Define what is removed, what
  stays viewable, who resolves it on a peer with no UI, and make an approval
  refer to a fixed set of edits on a known base.
- [ ] **N105. Validation before crdt_lf.** `importChanges` skips failures and
  filters by version vector; `saveChange` uses `INSERT OR REPLACE`. Codex's
  probe gave two peers one edit ID with different content: each imported
  nothing and they stayed different (not re-run).
  `import_causal_readiness_test` shows missing-parent changes are dropped,
  not buffered. Define an admission layer that checks author, signature,
  handler, ID ownership, dependencies, immutable ID-to-content and size
  before import, and keeps rejected, pending, duplicate and applied
  distinct. Extends T25, T26 and T32.
- [ ] **N106. A binary's record is not its bytes.** `BlobDocument` stores only
  a digest and size; the bytes travel separately (#67). A winning record can
  name bytes no honest peer has. Define chunk manifests, completeness
  checks, and keeping the winning, losing and in-flight versions.
- [ ] **N107. Crash recovery across stores.** See T49's correction. Define
  the order and recovery of each multi-store change (removal plus rotation,
  snapshot plus pruning, conversion plus catalog and identity map), so a
  crash or full disk never leaves a state that assumes a missing record,
  key or object exists.
- [ ] **N108. Budgets beyond payload size.** Also: membership, invitation and
  key churn, removal and rejection sets, dependency fan-out and depth,
  version-vector size, unknown-key queues, chunk reassembly, slow handshakes,
  outstanding requests, retries and temp files. Set budgets per connection,
  peer, ensemble and process, with admission before allocation. Rejecting
  differently on different hardware must not split accepted history.
  Connections, handshakes and calls now have limits in brainframe-sync's
  connection note, decision 9. Incoming calls and connections are built and
  tested (brainframe-sync #7 and #9), and outgoing calls follow the same note.
  The rest is open.
- [ ] **N109. Plaintext hashes leak content.** A hash of a short or guessable
  note lets anyone holding it test guesses offline, and equal hashes link
  content across ensembles. ULIDs carry a creation time. Classify each
  exposed hash and ID, and use a keyed construction where observers needn't
  verify plaintext.
- [ ] **N110. Adversarial tests for 06.** The Codex review's minimum set:
  - membership: remove/remove, remove/add, role/remove, a removed
    approver's descendants, remove and rejoin, old keys and clones;
  - keys: unequal-depth stale rotation, an unavailable winner, a bad
    recipient package, rollback and nonce reuse;
  - joining and sessions: wrong ensemble, role or invitation generation;
    withdraw and reissue; replayed handshakes; cross-document substitution;
  - snapshots and conversion: mixed agreements, a bad encrypted snapshot, a
    missing object, a join during pruning, conversion racing edits;
  - admission: missing parents, cycles, forged authors or element IDs, a
    reused ID with new content, a merged oversized note;
  - files: case and normalization collisions, `./.brainframe` aliases,
    symlinked parents, missing chunks, rename/delete/recreate;
  - exhaustion and crashes: slow pre-auth work, control-record churn, a full
    disk during removal or pruning, a crash at every step.

### From comparing with any-sync and Syncthing

Found on 2026-12-20, by reading any-sync at `cb940c50` and Syncthing at
`1a6045572`, and checking each finding against the code. Rules for the
connection layer went into 06 "Finding and connecting to peers" and
brainframe-sync's connection note.

- [ ] **N111. Keep names and addresses out of what a blind peer reads.**
  Syncthing tells its untrusted devices, its nearest thing to blind peers, the
  folder's name and the other devices' names and addresses, unencrypted. Check
  every record and header a blind peer can read, including membership records,
  so that none carries an engram name, a peer or device name, or an address.
  Extends T33 and N76.
- [ ] **N112. Limit what an invited caller can make a peer store.** Syncthing
  saves every unknown device that calls, under a name the caller chooses, with
  no limit. Before an invitation matches, store nothing. After, give an
  invited caller a fixed budget. Extends N96 and N108.
- [ ] **N113. A recognition tag for local discovery.** Postponed in the
  discovery note (its "Settled in review", 1). any-sync has a design to start
  from: each side proves knowledge of a key per space, bound to a random value
  and to both ends, with padded lengths and a constant-time comparison. Its key
  never changes, so former members keep recognizing peers. Ours should come
  from a key that changes when a member is removed. Depends on the key design
  (#66). Extends T41.
- [ ] **N114. Never derive a key from a password, or send a value that checks
  one.** Syncthing's untrusted devices receive a value that lets them test
  password guesses offline. If BrainFrame ever offers a passphrase, for
  exports or recovery, nothing derived from it may leave the device.
- [ ] **N115. A future internet lookup for peers.** If blind peers can ever be
  found over the internet, the lookup must not be keyed by anything visible on
  a local network, and must need authentication. Syncthing announces its
  device ID locally and lets anyone look that ID up on its servers, so one
  sighting on a café's Wi-Fi finds the device's internet address later.
  Extends T18.
- [ ] **N116. Telling a member it needs an update.** The version is mixed into
  the handshake, so peers with no version in common get the same silence as a
  stranger. any-sync tells the other side why it refused, which shows users
  need the message, but would tell strangers too. Decide how a member learns
  it, without telling anyone else. Extends T61.

### From watching Anytype on the local network

Recorded on 2026-12-20: Anytype's announcements and connections between two of
our own devices, a Linux desktop and an Android phone, for 14 minutes. Only
packets between those two were kept, and only their headers, so nothing was
decrypted. Anytype is any-sync's app.

- [ ] **N117. Choose a new listening port each time discovery starts.** Anytype
  announces each device under a peer ID that never changes, and on a port that
  stayed the same across restarts and network changes. Our name is random and
  never stored, so the port is all that's left. 01 says nothing in the
  announcement stays the same between networks, but nothing yet makes the port
  change. Let the system pick a free port, and never store it. Extends T18.
- [ ] **N118. Announce no addresses that aren't the one the packet comes
  from.** The desktop's announcement listed its Docker bridge (`172.17.0.1`)
  beside its network address. A peer that dials announced addresses tries a
  useless one, or one inside a container on its own machine. We already use
  the packet's source address. When the plugin registers an address record on
  iOS, register only the network the announcement goes out on.

  The first demo of two connected devices showed what the extra address costs.
  Each device found the other at both addresses, and called it at both at
  once. Each end then held two calls of its own, all a pair may have while a
  duplicate is settled, and refused the call the lower key kept, so neither
  had a connection. In brainframe-sync, the peer with the higher key now
  keeps one call of its own to a member in progress, and tries the next
  address only once it ends; the lower key may call every address, since it
  closes the extras itself. Keying this on names would let anyone who copies
  a device's name delay its calls. 06 should state the rule, since an
  implementation that calls every address at once meets the same trap.
- [ ] **N119. Test two peers calling each other at the same moment.** Both
  devices dialled each other within 5 ms, twice in 14 minutes, at a restart
  and at a network change, and ran both connections side by side. Test that
  both ends choose the same connection, that the other closes without a sync
  running on it, and that neither side then calls again in a loop.

  Building it showed that the first rule, where each end kept the call made by
  the lower key on its own, lets the two ends keep different connections and
  leave the engram with none. brainframe-sync's connection note, decisions 6
  and 9, now sets these rules, which every implementation must follow:

  - **Key order.** Keys are compared byte by byte, first byte first, each read
    as unsigned: the way a dictionary orders words, with each byte a number
    from 0 to 255 in place of a letter. It is only a tie-breaker both ends
    work out alone. Keys are random, so being lower carries no rank or trust.
  - **The lower key chooses.** It keeps the first connection proved at its
    end, sends "ready" on it at once, and closes any later one between the
    same two peers. The other peer sends nothing but pings until "ready"
    arrives, waits for it no longer than 10 seconds, and never closes a
    connection for being a duplicate. A ready connection is never replaced,
    so a stolen key can't push off a working one.
  - **Message types.** Each message starts with a byte: 0 for a ping, 1 for
    "ready", 2 for a sync message. A ping and "ready" carry nothing else, so a
    sync message holds at most 65,518 bytes, the Noise maximum less its tag
    and the type byte. Any other message ends the
    connection: an unknown type, "ready" from the higher key or sent twice, or
    a sync message before "ready".

### From building the connection layer

Found on 2026-12-22, by working through two devices that share all their
engrams, such as a person's laptop and phone.

- [ ] **N120. Changing a connection key can cut an engram off for good.** A
  call needs each end to hold the other's current connection key, and the
  membership record that carries a new key arrives by syncing that engram.
  The laptop moves to a new key for engram Z while the phone is off. The phone
  calls the old key, which the laptop can no longer read, and refuses the new
  one as a stranger's. If no other device holds Z, nothing can ever deliver
  the new key. "Key rotation process" covers only the engram's symmetric key,
  so nothing says yet when a connection key changes or how. Either a device
  keeps its old connection key, and keeps answering calls to it, until every
  member has acknowledged the new one; or a new connection key counts as
  leaving and joining again, which needs a person on another device. Test it
  with exactly two members. Extends N89 and N110.
- [ ] **N121. BrainFrame must say when it has something to send.** An engram
  that isn't connected waits for its turn at one of the 32 places, up to about
  25 minutes for two devices that share 40 engrams. brainframe-sync calls at
  once when the app says it has something to send in an engram, and that is
  what keeps an edit from waiting its turn. The sync design (07) needs to say
  when BrainFrame tells it: on every saved edit, or in batches, so that a
  burst of edits doesn't start a round for each. Extends N108.

- [ ] **N122. A knock refused unread looks like a member who isn't there.** A
  caller can't tell "nobody here is that member" from "the device here was too
  busy to read the knock", or from a knock that ran out of time. Both are
  remembered as a miss, and that member isn't called at that address for an
  hour, even when the app has something to send. brainframe-sync keeps its
  failed knocks to half the other side's limit, so an honest pair shouldn't
  meet this, but a busy device could still hide a member for an hour. Should a
  device be able to say "busy, try later" without telling a stranger which
  members it holds? Extends N108.

### From building known addresses

Found on 2026-12-28, building decision 10 of brainframe-sync's connection note,
where the app gives a peer addresses to call.

- [ ] **N123. Say exactly which addresses a hosted peer refuses.** 06 says a
  hosted peer checks the addresses it learned from anywhere but a person, but
  "private and loopback" taken literally lets through link-local addresses,
  among them `169.254.169.254`, where cloud servers hand out their own
  credentials. brainframe-sync calls a learned address only if it is public:
  it refuses private, loopback, link-local, shared (CGNAT, which Tailscale
  uses), unique-local, unspecified, multicast and broadcast addresses, and the
  ranges kept for documentation, testing and future use. In IPv6 only
  `2000::/3` passes. An IPv4 address carried inside IPv6 (mapped, NAT64, 6to4,
  Teredo) is refused rather than unwrapped, since what it reaches depends on
  the network. A host name is looked up again before each round, at most once
  in 30 seconds, and only the addresses that passed are dialled, never the
  name, so a second answer can't swap in an inside address. 06 should carry the
  list, so that every hosted implementation refuses the same ones. This
  answers T74 for hosted peers. Still open: whether a peer that isn't hosted
  needs any check (it calls LAN peers on purpose), and where a hosted peer
  learns addresses from at all, since nothing yet passes them between peers.

### From designing records and files

Found on 2026-12-28, designing how brainframe-sync exchanges edit records and
files (its `docs/design/records-and-files.md`). Sizes were measured with
`crdt_lf` 3.5.0 by its `tool/measure_records.dart`.

- [ ] **N124. Put the record and file rules every peer must apply in 06.** A
  128 KiB note brought in as one insert, as BrainFrame does, is one `crdt_lf`
  change of about 2.9 MB: some 22 bytes for each character, since each has
  its own ID. Every member must refuse the same records, so these were agreed
  as protocol rules, not settings of one device:

  - **Caps are per engram,** fixed when it is made: a note limit and a file
    cap. The record cap follows from the note limit, note limit × 24 + 8 KiB,
    so no note within the limit can be too big to sync. Changing a limit later
    needs every member to agree (close to N90).
  - **The header** carries the engram, the note's ULID, the edit ID, at most
    128 dependencies each with the SHA-256 of its record, the key ID, and the
    body's length and hash, signed with Ed25519 by the peer in the edit ID.
    The body is sealed whole with XChaCha20-Poly1305 under a random 24-byte
    nonce, since every member shares the engram key.
  - **The body's encoding is pinned:** wire format 0 means `crdt_lf` change
    schema 2. A record in a schema a peer doesn't know is quarantined, not
    rejected, and a new schema needs a new wire format version.
  - **Files are named on the wire by a keyed hash** of their SHA-256, so a
    blind peer can't tell whether the engram holds a file it already knows.
    They are sealed in pieces with the STREAM construction, under a key
    derived for each file from a random salt.

  Settled while building the record format, on 2026-12-30, and as binding on
  every peer:

  - **A header format a peer doesn't know is rejected,** since nothing in it
    can be checked; only an unknown `crdt_lf` schema, found inside a body
    already authenticated, is quarantined.
  - **A dependency held under another hash is conflicting,** like a second
    record under one edit ID.
  - **The body cap counts the sealed body, tag included:** note limit × 24.
  - **A record's hash, the one dependents name, is the SHA-256 of its signed
    header,** every byte before the signature. Sealing a change twice makes a
    second record that conflicts with the first, so a writer seals each change
    once.
  - **The first byte of every record is its format version, forever,** and a
    version a peer doesn't know is rejected before anything else is read.
    Version 255 is never a version itself: it is reserved to mean that a
    longer version number follows.
  - **A header has one valid form:** dependencies in order of edit ID, none
    twice and none the edit itself, nothing after the body. The signature
    covers a context string naming the record kind and format first, and the
    body's associated data is the header through the nonce.
  - **An edit ID is unique only within a note.** A device writes every note
    under one peer ID and each note has its own clock, so a record is known
    by its note and edit ID, and a dependency must be in the same note.

  Once built, these answer part of 06's "How to define useful file size
  limits, record size limits, etc?", and T25, T31 and T32 for records.
- [ ] **N125. One full-size note may not fit the Pi's memory budget.** Building
  one 128 KiB note in `crdt_lf` took, compiled on a desktop, 154 MiB when
  pasted in at once, 374 MiB when typed a letter at a time, and 1.3 GiB when
  emptied and refilled a dozen times (69 MB of changes). The process alone
  took 7 MiB, and the figures include the encoded changes held to measure
  them, but they sit beside the 448 MB budget and the ~550 bytes per element
  the note-size design assumed. Measure on the Pi Zero 2 W before relying on the
  128 KiB ceiling, and say how a new member catches up on a note whose history
  is many times its size. Extends N108.
- [ ] **N126. Decide whether an engram's records are capped in number.** 06
  worries about a compromised writer sending millions of small edits.
  brainframe-sync slows a busy sender but never refuses a record for being one
  too many, since one peer refusing what another accepts splits the history.
  A cap on how many records an engram, a note or a writer may have would have
  to be a rule every peer applies, decided here. Extends T38.
- [ ] **N127. Put the rules for moving records in 06.** brainframe-sync now
  moves records over a connection (its `records-and-files.md`, question 3).
  Every peer must follow these, or two peers can't exchange records:

  - **Each side opens with hello:** its record format version and the
    engram's note limit and file cap. Any difference closes the connection.
  - **Records move by offer, want, grant, piece and answer,** each one sync
    message of its own type. An offer names at most 64 records of one note,
    60 bytes each: the edit ID, the record's hash and its length. The
    receiver wants those it lacks, then grants them one by one, "send it
    now", only once it has room. At most 4 go unanswered.
  - **Each record gets one answer, only after the receiver's app has saved
    it,** with its verdict, or a refusal. A refused record isn't offered
    again on that connection.
  - **A record that stalls is dropped, not the connection:** the receiver
    answers it refused as stalled, and the sender stops sending it. Its
    pieces still on the way are thrown away, up to the length offered.
  - **Anything out of turn breaks the protocol** and closes the connection:
    an unknown type, an offer of a record of no bytes or over the cap, a
    piece not granted or longer than offered, a second offer while one is
    open, or replies left unread past a bound.
  - **Only members exchange records;** an invited peer gets none.

  These answer part of 06's questions on transfer, and T38 for records: a
  sender can't make a receiver hold anything it didn't ask for.

  Left open: **another version of an edit offered.** A receiver that holds
  an edit under one hash, and is offered it under another, doesn't fetch it,
  and tells its app; an offer isn't signed, so that is a warning, not proof.
  Decide whether a peer should fetch the signed header as proof of a
  conflicting writer, and how an app then holds two versions of one edit.
- [ ] **N128. Put the rules for finding what each side is missing in 06.**
  brainframe-sync now compares notes in buckets and pulls by version vector,
  as decided in its `records-and-files.md`, question 4. Every peer must
  compute and enforce the same:
  - **A note's summary** is SHA-256 of a context string, then each head's
    edit ID and record hash in order of edit ID, counting accepted records
    only. A note with no accepted edit isn't listed.
  - **A note's bucket** is the first byte of SHA-256 of a context string and
    its ID. A bucket's hash is SHA-256 of a context string, then each note's
    ID and summary in order of ID; an empty bucket is 32 zero bytes.
  - **Messages 10 to 14:** the 256 bucket hashes, sent once after hello; an
    ask for a bucket's notes after a given one; a page of at most 256 notes
    in order of ID; a version vector of at most 2,048 writers, none twice;
    and "caught up", once every offer answering a vector is answered.
  - **One pull waits at a time in each direction.** A second before the
    first is answered, a page out of order or in another bucket, or a pull
    before the asker has the other side's buckets, breaks the protocol.
  - **Past 2,048 writers, a vector leaves out the oldest:** the other side
    offers their edits again, which costs an offer entry each, and nothing
    breaks.
  - **Only members are told anything,** buckets, notes or writers.

  Left open: **walking back from the heads,** for when a version vector hides
  a gap. Its records must arrive oldest first, or each is pending and the
  vector never moves on; so it collects edit IDs walking back, then offers
  them in dependency order. Decide its bound on IDs held, and how a side says
  it holds an edit, since "not wanted" also covers a full budget and a record
  already arriving from elsewhere.
- [ ] **N129. Put the rules for walking back from the heads in 06.**
  brainframe-sync now walks back when a version vector hides a gap, and
  answers N128's two open points. Every peer must apply the same:
  - **The side missing edits drives the walk,** and checks its own app for
    what it has accepted, so no message says "I hold this". It stops only at
    accepted edits, never at one held pending, which waits on the very edit
    the walk is looking for. It walks only a note whose summary still
    differs after its vector is answered, once a connection.
  - **Messages 15 to 19:** an ask for a note's heads; the heads, at most 256,
    none twice, or a flag saying there are more; an ask for what up to 64
    edits build on; the answer, with a 2-byte count, for those edits in the
    order asked, each held with up to 128 dependencies or not held, then
    following on down the dependencies they name as far as one message
    holds, each extra answer of a dependency named earlier and none twice;
    and an ask to offer up to 64 edits, ended by "caught up".
  - **Records come oldest first:** the walker sorts what it found by
    dependency before asking for it, since an edit's clock isn't checked
    against its dependencies'.
  - **A walk holds at most 1,024 edits.** Past that, or past 256 heads, the
    note is fetched whole by an empty version vector, so a gap always heals
    and an invented endless chain is cut off.
  - **Anything out of turn breaks the protocol;** an edit asked about that
    the other side doesn't hold is answered as not held.
  - **Only members are told heads or dependencies.**
  - **An edit accepted under another hash** than the other side names is a
    warning for the app, as for an offer, and not fetched.

  Its cost: a gap of 1,024 edits takes about two round trips. A side that
  refused a record walks back to it, and takes it again to refuse it, on
  every connection; whether to remember refusals across connections is for
  later.

  This changes the 2026-12-28 wording in brainframe-sync's
  `records-and-files.md`, where each head was offered with its dependencies.

- [ ] **N130. Put the rules for moving files in 06.**
  brainframe-sync now names, seals and moves files' bytes. A file's version
  is an ordinary edit record holding its SHA-256 and size; these are the
  rules for the bytes, which every peer must apply the same:
  - **A file is named on the wire** by HMAC-SHA256 of its SHA-256, under a
    key derived from the engram key with HKDF-SHA256 and the label
    "brainframe-sync file name v0". A peer without the engram key can't tell
    whether the engram holds a file it knows.
  - **It is sealed in pieces** with the STREAM construction, as `age` does:
    ChaCha20-Poly1305, under a key derived from the engram key, a random
    16-byte salt and the label "brainframe-sync file v0" followed by the
    file's name; each piece's nonce is its number in the file in 11 bytes,
    big-endian, then 1 if it is the last. A piece reordered, cut short,
    padded or of another file doesn't open.
  - **Every peer cuts a file 65,500 bytes apart,** numbered from its start,
    so a transfer picks up at a piece boundary from any sender, under a new
    salt. An empty file is one empty piece.
  - **Messages 7 to 9 and 20 to 22:** an ask naming the key by its ID, the
    file, its size and the first piece wanted; whether the sender holds it,
    and the salt; a sealed piece; a grant of more pieces, at most four
    ahead; a cancel by the receiver; and a failure by the sender. Each names
    a transfer the receiver numbers.
  - **One file is sent at a time on a connection,** and one ask may wait
    while a cancelled one unwinds. What crosses a file's end is dropped if it
    names that file and is no more than it could be; anything else out of
    turn breaks the protocol.
  - **A piece that doesn't open stops that file alone,** and the connection
    stays up.
  - **A file arriving too slowly is stopped,** as a record is: after 10
    seconds and 1 more for each 16 KiB still to come, counted while a piece
    is owed. Pieces are granted at most four ahead, each once the one before
    is written.
  - **The file is checked whole** against the SHA-256 in its record once it
    has arrived; a part held from a broken transfer is hashed with it, so a
    bad part shows only then.
  - **Only members are sent files,** and only members are asked.

  Left open: **what a blind peer can check of a file,** with neither the key
  nor the plain hash: only the size, for now. Blind peers aren't built.

- [ ] **N131. Find out whether an engram needs a smallest note limit.** N124
  caps a note limit from above, at 128 KiB, but not from below. A record's
  body may take note limit × 24 bytes, but each `crdt_lf` change also carries
  a fixed overhead of about 80 bytes, so under a small limit a full note can't
  be sealed. Measured in the brainframe-sync demo, with ASCII text brought in
  as one insert: n characters make a change of about 20n + 79 bytes, plus a
  16-byte tag, which fits only from a note limit of about 24. One character
  alone needs a limit of about 5. To investigate: whether these figures hold
  for typed notes and changes with many dependencies, and whether every peer
  should refuse an engram under some floor. brainframe-sync refuses under 64
  for now, as a margin, not a measured need.

- [ ] **N132. Find out what should happen when a merged note is over its
  note limit.** Each record is checked alone against the engram's note limit,
  but a note is the merge of every writer's records. Two devices that each
  fill the same note while apart each seal records within the limit, and the
  note they merge into holds about twice it; with more writers, more. The
  brainframe-sync demo can show it: `fill` the same note on both devices
  while they're offline, then bring them online. brainframe-sync never merges
  notes, so it can't see this; only the app can. To investigate:
  whether the limit is meant for each record or for the merged note, what
  the app does with a note over it (open it, warn, refuse edits that make it
  bigger), and whether a note several times the limit still fits in memory on
  the smallest device (N125).

- [ ] **N133. Find out how long a peer may take to answer during catch-up.**
  A device catching up asks the other side for a bucket's notes, a note's
  heads and the dependencies of edits it is offered, and waits for each
  answer. Nothing says how long: a member that never answers leaves catch-up
  unfinished for as long as the connection stays up, and it is never told
  that it broke anything. An honest side may itself take a while, since each
  item it reads from its app gets 10 seconds. Found by an adversarial review
  of brainframe-sync. To investigate: how long a side may take to answer
  each request, whether a side that takes longer ends only the pull (marked
  incomplete, the connection kept) or the whole session, and whether every
  peer must use the same figure.

- [ ] **N134. Find out how quickly a connection gone at one end should be
  replaced.** When a peer loses power or roams and calls back within
  seconds, the other end still holds the old connection, which looks alive
  until 90 seconds of silence. The new call is then turned away as a
  duplicate at both ends, and the two reconnect only after about 5 minutes.
  brainframe-sync never lets a new call replace a ready connection (its
  connection.md, decision 6), so a stolen key can't push the real peer off.
  Pings get no reply, so an end can't check the old connection quickly.
  Found by an adversarial review of brainframe-sync. To investigate: whether
  5 minutes is acceptable, whether the protocol should have a ping that is
  answered so an end can test the old connection before keeping it, and
  what that costs against a stolen key.

- [ ] **N135. Find out how far a member may keep catch-up busy.** A member
  answering a pull can list notes that don't exist, one to a page and
  always with more to come, each ID made to fall in the bucket asked about.
  Memory stays bounded, but each note costs this device several questions to
  its app, the pull never finishes, and buckets after that one are never
  reached on that connection. This differs from N133, where the peer doesn't
  answer at all. Found by an adversarial review of brainframe-sync. To
  investigate: whether a pull should stop after so many notes or pages, or
  after so many listed notes that bring nothing, and whether it then ends
  incomplete or ends the session, given that a real bucket can hold many
  notes.

- [ ] **N136. Find out how long an offer may wait for its answers.** N133
  covers catch-up's requests; record offers have the same gap from the other
  side. A receiver that wants records and then never grants or answers
  leaves the offer waiting for good, and the offers behind it fill the 8
  places for waiting offers. Found by an adversarial review of
  brainframe-sync. To investigate: how long an offer may wait for each
  answer, and whether running out of time drops the offer or ends the
  session, settled together with N133.

- [ ] **N137. Find out whether a replayed knock should tell anyone
  anything.** A knock recorded on the network and sent again, to any
  address, is answered only by the device it was meant for, and only while
  that device still counts the caller a member. So a listener can follow a
  device from network to network, whatever names discovery rotates through,
  and can tell whether a member was removed. A stranger who knows a device's
  public key and ensemble ID may also tell a matching knock by how long the
  device takes to close. brainframe-sync's connection.md notes that a replay
  is answered, but not these uses of it. A device that changes network also
  calls every device it knew at once, before discovery has run again, so the
  addresses and ports of the old network show on the new one. Found by an
  adversarial review of brainframe-sync. To investigate: whether knocks need
  a freshness check, such as a time or a nonce the answering side remembers,
  and what that costs on the smallest device, and whether a device should
  wait for discovery before calling after a change of network.

- [ ] **N138. Find out how long a made-up offer may hold up a record.** A
  receiver claims every record it wants from an offer, up to 64, when it
  asks for them, and drops them one at a time, each after 10 seconds of
  nothing arriving. A member that offers 63 made-up records and then a real
  one, and sends nothing, holds that record's claim for about 10 minutes.
  Another device's offer of it now waits at most 10 seconds, one stall time,
  and then fetches it anyway, so the record is delayed by that much, not
  withheld; but the same record may then arrive twice. Found by an
  adversarial review of brainframe-sync. To investigate: whether a record
  should be claimed only once it is granted, or a session ended after so
  many records dropped in one offer, whether 10 seconds is the right wait,
  and whether any of it should be a rule every peer follows.

- [ ] **N139. Find out why a device that doesn't choose connects slowly.** Of
  two peers, the one with the lower key chooses which connection stays
  (brainframe-sync's connection.md, decision 6). A device that doesn't choose
  for any of its peers has been seen calling one at a time, where the limit
  is 4, and a device with 20 such peers can take up to an hour to reach them
  all. Keys are random, so which devices this happens to is luck. Found by an
  adversarial review of brainframe-sync's tests. To investigate: what holds
  the calls back, and whether the rule for who calls whom should change.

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
