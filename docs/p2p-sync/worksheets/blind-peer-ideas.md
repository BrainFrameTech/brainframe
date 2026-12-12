# Blind Peer: threat ideas

Same format as `standalone-peer-ideas.md`: one plain-words bullet per threat,
with Claude's STRIDE translation as **→** sub-bullets under it.

Bullets come from four places:

- **(From 01)** or **(From 06)**: an attack you already wrote in those
  documents, named by its section
- **(Suggested)**: Claude's, for you to keep, change or delete
- **(Codex)**: from the Codex review of 2026-12-12, agreed by Codex and
  Claude; also yours to keep, change or delete
- your own, in the last section

Each entry names exactly one element of the Blind Peer diagram. Arrows are
named by their label and their two ends, since several are just "Reads" or
"Writes". "Same as Tnn" means the threat is already in the model on the
Standalone Peer diagram; it gets imported as a copy on this diagram's element,
with "Same as Tnn" as its mitigation, so the element shows it.

Unlike the Standalone Peer, attacks by someone with access to the blind peer's
host or storage are in scope: 01 "Who is out of scope?" says the defense "must
be robust enough to prevent those attackers from learning about the documents".
So NG2 and NG3 are not used here.

## Network and connections

- **(From 01 "Attacks on a blind peer")** DDOS variant: opening connections and
  never completing signature verification.
  - **→ D · Blind Peer** (High, Open): ADV10 opens many connections through
    "Connection Attempts" (Any Network Host → Blind Peer) that never finish
    the signature check, causing the blind peer to stop relaying for every
    member at once (A4). Same as T16, but worse: the blind peer is on the
    internet and every member relies on it.
- **(From 06 "What about crafted malicious connections or payloads?")** A
  crafted payload exploits the parser.
  - **→ E · Blind Peer** (High, Open): ADV10, or ADV4 using a stolen writing
    peer, sends a record whose envelope exploits the record parser, through
    "Connection Attempts" (Any Network Host → Blind Peer), causing code to
    run on an internet-facing host that holds the Storage Credentials (A14,
    A4). The envelope is parsed before the signature is checked, so ADV10 is
    enough.
  - **→ already covered by T25** for the spread: each member's own parser is
    the target once the blind peer relays the record, and the blind peer
    cannot inspect what it carries (NG4).
- **(From 01 "Attacks on a blind peer")** Replay and cross-ensemble replay.
  - **→ T · "Signed records Agreement records" (Member Peer → Blind Peer)**
    (High, Open): ADV9 or ADV10 re-sends an old, validly signed record, such
    as a membership record, or one taken from another ensemble the attacker
    belongs to, causing the blind peer to store it and relay it to every
    member (A7, A13). Same as T32, but the blind peer passes it to everyone.
- **(From 01 "Attacks on a blind peer")** Forced divergence: one edit to the
  blind peer, a different edit with the same ID to the other peers.
  - **→ T · "Signed records Agreement records" (Member Peer → Blind Peer)**
    (Medium, Open): ADV5 sends the blind peer one edit and other members a
    different edit with the same ID, causing members that sync only through
    the blind peer to diverge from the rest (A1). Partly mitigated: 06 "Edit
    histories and other records" raises a conflict for a duplicate ID with a
    different hash, but only once both copies reach the same peer.
- **(From 01 "Attacks on a blind peer")** Eclipse: making the blind peer a
  detached peer that only talks to the attacker.
  - **→ D · "Signed records Agreement records" (Member Peer → Blind Peer)**
    (High, Open): ADV9 cuts the blind peer off from the real members and
    becomes its only contact, causing members that reach the ensemble only
    through the blind peer to fall silently behind, including missing removal
    records (A4, A7).
- **(Suggested)** Traffic to and from an internet blind peer can be watched.
  - **→ I · "Records the member does not have" (Blind Peer → Member Peer)**
    (Medium, Open): ADV9 watches record sizes, timing and the members' IP
    addresses, causing the number of devices, when each one edits and where
    they are to be exposed (A7, A8, A15). Same as T33, but visible to anyone
    on the internet path, not just the local network.
- **(Suggested)** The blind peer answers strangers before checking them.
  - **→ I · Blind Peer** (Medium, Open): Any Network Host connects through
    "Connection Attempts" and reads what the blind peer sends before it
    checks who is connecting, causing the ensemble ID and peer IDs to be
    exposed, and internet scanners to list BrainFrame blind peers (A7, A15).
    Same as T60.
- **(Suggested)** Protocol downgrade.
  - **→ T · "Connection Attempts" (Any Network Host → Blind Peer)** (High,
    Open): ADV9 or ADV10 asks for an older protocol version, causing the
    blind peer to use weaker checks (A4, A7). Same as T61.
- **(Suggested)** Discovery on a LAN.
  - **→ I · "Discovery Broadcast" (Blind Peer → Any Network Host)** (Low,
    Open): anyone on the local network reads the blind peer's peer ID and
    device name, causing it to be tied to BrainFrame use (A15). Same as T18,
    and only when the blind peer runs on a LAN.

## Size and volume

- **(From 01 "Attacks on a blind peer")** Extremely large edits, and millions
  of small edits.
  - **→ D · Encrypted Data** (High, Open): ADV5 sends huge or very many valid
    edits through "Signed records Agreement records" (Member Peer → Blind
    Peer), causing the storage to fill, its cost to grow, and every member to
    receive them too (A4). Same as T26 and T38, but the blind peer sees only
    sizes and counts, never content, so it can't judge cost the way a reading
    peer can. Open: 01 "How to define useful file size limits, record size
    limits, etc?".
- **(From 01 "Attacks on a blind peer")** Undecryptable garbage: a record with
  everything except a valid payload.
  - **→ T · Encrypted Data** (Medium, Open): ADV5 sends correctly signed
    records whose payload won't decrypt, causing the blind peer to store and
    relay them, and every member to spend storage and bandwidth before
    discarding them (A4). The blind peer has no key, so it can't tell.
- **(Suggested)** A peer that never publishes an agreement record blocks
  pruning forever.
  - **→ D · Encrypted Data** (Medium, Open): ADV5, or a peer that is simply
    gone, never publishes an agreement record, causing the blind peer to keep
    all history forever (A4). Partly mitigated: 06 "Long Term Detached Peers"
    warns keepers on UI peers. Open: 06 doesn't say the blind peer warns its
    operator through "Peer ID, fingerprint, Alerts and Warnings".

## History

- **(From 06 "What about history attacks against blind peers?")** Deleting,
  delaying or withholding records, worst for a removal record.
  - **→ D · "Records the member does not have" (Blind Peer → Member Peer)**
    (High, Open): ADV8 withholds or delays records, causing members that rely
    on the blind peer to miss edits, and to keep syncing with a peer that was
    removed (A1, A7). Open: 06 asks how a peer can trust it gets every update.
- **(Suggested)** Rolling the storage back to an older state.
  - **→ T · Iceberg catalog** (High, Open): ADV8 or ADV13 points the catalog
    at an older table version, or restores an older copy of the bucket,
    causing the blind peer to serve an old history with recent edits and
    removals missing (A1, A7). Signatures catch forged records, not missing
    ones.
- **(Suggested)** The blind peer can't be held to what it received.
  - **→ R · Blind Peer** (Medium, Open): ADV8 denies having received a record
    it withheld, causing members to be unable to prove that records were
    withheld or delayed (A4). Open: signed receipts from the blind peer would
    let a member prove it.

## Storage and host access

- **(From 01 "What about metadata on blind peers?")** The unencrypted metadata
  reveals the ensemble.
  - **→ I · Unencrypted Metadata** (High, Open): ADV8, ADV12 or ADV13 reads
    the metadata, causing the membership list, peer and device counts, peer
    IDs, document IDs, edit sizes and timing, and the links between edits and
    snapshots to be exposed (A7, A8, A15). Open: 01 "What about metadata on
    blind peers?".
- **(From 01 "Key management")** Host access lets an attacker "review (and
  possibly modify) the metadata".
  - **→ T · Unencrypted Metadata** (Medium, Open): ADV8 or ADV13 changes the
    stored membership list or record index, causing the blind peer to accept
    or relay records it should reject, or to refuse real members (A7, A4).
    Members still check every signature themselves, which limits the harm to
    what the blind peer serves.
- **(Suggested)** Deleting the stored data.
  - **→ D · Encrypted Data** (Medium, Open): ADV8 or ADV13 deletes or
    corrupts the stored records, causing members that rely on the blind peer
    to lose history they don't hold themselves (A4, A1). AS7 keeps the
    ensemble alive; the loss is history not yet on any other peer.
- **(Suggested)** Keep everything now, decrypt later.
  - **→ I · Encrypted Data** (Medium, Open): ADV8, ADV12 or ADV13 keeps a copy
    of every record, and any later leak of one member's private key unlocks
    every key message sent to that member, and with them all history (A1–A9).
    06 "Key rotation process" keeps old keys, so nothing expires. 01 "Who is
    out of scope?" asks for encryption that holds "for decades" (AS2).
- **(Suggested)** Stealing the storage credentials.
  - **→ I · Storage Credentials** (High, Open): ADV8 reads the Storage
    Credentials, causing the bucket to be read or deleted from anywhere, even
    after the host is cleaned (A14, A4). Open: whether the credentials can
    reach only this bucket, and whether they can delete.
- **(Suggested)** Pointing the blind peer at the attacker's storage.
  - **→ T · Storage Configuration** (Medium, Open): ADV8 changes the endpoint
    or bucket name, causing every later record to go to storage the attacker
    controls, where it can be rolled back or watched (A4, A8).
- **(Suggested)** Stealing the blind peer's key pair.
  - **→ I · Key Pair** (Medium, Open): ADV8 copies the private key, causing
    the attacker to run a second blind peer that members accept as the real
    one, so it can withhold records and collect metadata even after the host
    is cleaned (A4, A7). A blind peer holds no decryption key and cannot sign
    membership changes, which limits the harm. Open: re-keying means removing
    and re-adding the blind peer.
- **(Suggested)** The blind peer's own logs.
  - **→ I · Blind Peer** (Low, Open): the blind peer writes diagnostic logs to
    stderr, causing peer IDs, IP addresses or record IDs to be exposed to
    whoever reads the host's logs (A7, A15). Open: no rule on what it logs.

## Operator and membership

- **(Suggested)** Failures nobody hears about.
  - **→ D · Blind Peer** (Medium, Open): the storage fills, a quota is hit or
    the Storage Credentials expire, causing the blind peer to refuse records
    while nobody is told (A4). Same as T57. Open: the "Peer ID, fingerprint,
    Alerts and Warnings" arrow (Blind Peer → Blind Peer Operator) is where
    these must go, and 06 doesn't yet say which failures are reported.
- **(Suggested)** The operator is handed an attacker's invitation.
  - **→ S · Member Peer** (Medium, Open): ADV1 pretends to be the admitting
    keeper's peer to the Blind Peer Operator, through "Invitation" (Blind
    Peer Operator → Blind Peer), by sending an invitation for the attacker's
    own ensemble over a taken-over email or chat account, causing the
    operator's blind peer to store the attacker's encrypted data for free
    (A14). Partly mitigated: the bootstrapping fingerprint (01 "Bootstrapping
    an ensemble") and AS4, if the operator compares it out of band.
- **(Suggested)** A removed peer reaches a blind peer that hasn't seen the
  removal.
  - **→ S · Member Peer** (Medium, Open): ADV7 pretends to be a member to a
    blind peer that has not yet received its removal, through "Records
    (rejected)" (Removed Peer → Blind Peer), causing its new edits to be
    stored and relayed (A1). Same as T10, which the Codex review moves from
    Mitigated to Open (see "Corrections to imported threats" in
    `standalone-peer-ideas.md`).
- **(Suggested)** A withdrawn invitee joins through a blind peer that missed
  the withdrawal.
  - **→ S · Joining Peer** (Medium, Open): a peer whose invitation was
    withdrawn accepts the old invitation, through "Invitation acceptance"
    (Joining Peer → Blind Peer), causing the blind peer to send it the
    encrypted history (A7, A8). Same as T14, which also moves to Open. It
    gets no decryption key, so it learns only metadata.
- **(From 01 "Who is out of scope?")** A thief removes every other peer.
  - **→ already covered by T45.** On a self-hosted blind peer, recovery is to
    delete and recreate it; it never held plaintext (01 "Who is out of
    scope?").
- **(From 01 "Attacks on a blind peer")** Free hosting of illegal data.
  - **→ already covered by T28** for a self-hosted blind peer, whose operator
    is usually one of the keepers. The service side goes to the Peer Hosting
    pass.
- **(From 01 "Attacks on a blind peer")** Noisy neighbor.
  - **→ D · Blind Peer** (Medium, Open): another workload sharing the host,
    such as other services on a self-hosted NAS or MinIO server, uses up the
    storage, CPU or bandwidth, causing the blind peer to slow down or refuse
    records (A4). Open: no budget is set. On the service, where the neighbor
    is another engram, it goes to the Peer Hosting pass.
    (Corrected after the Codex review: this was "only happens on the
    service".)

## Codex review

New threats from the Codex review of 2026-12-12 that land on this diagram.

- **(Codex)** A writer gets every peer to agree on a snapshot, then hands the
  blind peer ciphertext that isn't that snapshot. 06's snapshot hash covers
  the plaintext, which the blind peer can't check.
  - **→ T · Encrypted Data** (High, Open): ADV5 collects agreement records on
    snapshot S, then sends corrupt or missing ciphertext claimed to be S,
    through "Signed records, Agreement records" (Member Peer → Blind Peer),
    and the blind peer prunes the history S replaced, causing joiners to have
    nothing valid to recover from (A1, A4). Open: the agreement has to cover
    the stored ciphertext too, and 06 has to say who decrypts and checks it
    (N94 in `review-notes.md`).
- **(Codex)** An address the blind peer is given points at its own network:
  a discovery reply, an invitation's "where to connect", or a storage
  endpoint that redirects to loopback, a LAN service or a cloud metadata
  address.
  - **→ E · Blind Peer** (Medium, Open): ADV10, through "Connection
    Attempts" (Any Network Host → Blind Peer), or ADV1, through a hijacked
    "Invitation" (Blind Peer Operator → Blind Peer), gives the blind peer an
    address that points at a service on the host's own network, causing the
    blind peer to probe or attack it, and on a cloud host, to read the
    instance's own credentials (A14). Same as the Standalone Peer's
    outbound-address entry.
  - **→ I · Storage Credentials** (High, Open): the storage endpoint in
    Storage Configuration redirects to another host, so the blind peer's
    "Writes" (Blind Peer → Encrypted Data) carry the Storage Credentials
    there (A14).
    Open: credentials must never follow a redirect to a new host.
- **(Codex)** A compromised blind peer signs a record only a writing UI peer
  may issue. Blind peers do sign some agreement records, and a valid
  signature alone doesn't say which record types a peer may originate.
  - **→ E · Member Peer** (High, Open): ADV8 has the Blind Peer sign a
    membership or key record, through "Records the member does not have"
    (Blind Peer → Member Peer), which the Member Peer accepts because the
    signature is valid, causing members to be added or removed (A7). Open:
    06 needs a table of which roles may originate which records (N93).
    Needs ADV8 widened, or a new ADV for a malicious blind member (N88).

## Your ideas
