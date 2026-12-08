# Standalone Peer: Spoofing worksheet

Spoofing is pretending to be something you are not. For each element below,
ask: **who could pretend to be this, to whom, and what would they gain?**

Spoofing applies to actors and processes, so stores and arrows aren't listed.
A threat goes on the element being impersonated.

Write each threat as one sentence:

> [Adversary] pretends to be [element] to [whom], through [arrow], by
> [action], causing [harm to asset].

The "by" part is the step a mitigation has to stop. The "causing" part names
an asset (an A number) or says what an asset loses.

Optional: add a severity (Low, Medium, High) at the end.

Under each element, write one of these:

- one or more threats, each as a bullet
- `none`, meaning you looked and found nothing
- `see <element>`, when the threat is already recorded elsewhere

Leave it blank until you've looked at it. A **Suggested** line is only a
suggestion: delete it, or replace it with your own answer.

## Keeper (actor)

- Arrows: Keeper → Peer "Edits, Commands, Pairing"; Peer → Keeper
  "Documents, Warnings, Pairings"
- Also: anything written to Engram Files by Other Applications reaches the
  Peer through Engram Files → Peer "File Scan", and is signed as the keeper's
  edit
- Related:
  - ADV4: Thief with a stolen device
  - AS1: The OS of a keeper's device is not compromised
  - AS10: Each OS account belongs to one keeper
  - NG3: Do not provide defense against malware
- Suggested, from earlier in chat:
  - Malware running under the keeper's OS account pretends to be the Keeper
    to the Peer, by writing to Engram Files, which File Scan signs as the
    keeper's edit and sends through "Records Out" to every member, causing
    malicious or illegal content (A1, N80) to spread under the keeper's
    signature. High. Accepted: see NG3.
  - A thief with an unlocked device (ADV4) pretends to be the Keeper to the
    Peer, through "Edits, Commands, Pairing", confirming pairing with a device
    of their own, causing ongoing access to the engram (A1–A9) that survives
    removal of the stolen device. High.

Threats:

- ADV4 pretends to be Keeper to Peer, through "Edits, Commands, Pairing", by
  confirming pairing with a device of their own, causing ongoing access to the
  engram (A1-A9) after the stolen device is removed. HIGH
- Other Applications pretends to be Keeper to Peer, through "Arbitrary
  Reads/Writes" and "File Scan", by writing data directly to Engram Files used
  by Peer, causing it to be signed as the Keeper's edit and spread through
  "Records Out" to every member, carrying malicious and possibly illegal content
  (A1, N80). HIGH. NG3 means we do not address this threat.
- ADV1 pretends to be Keeper to Peer, through "From Other Machines" and "File
  Scan", by writing files into the Keeper's cloud-synced engram folder, causing
  them to be signed as the Keeper's own edits and spread through "Records Out"
  to every member (A1, N80). HIGH. NG1 means we do not address this threat.

## File Sync Tools (actor)

- Arrows: File Sync Tools → Engram Files "From other machines"; Engram Files →
  File Sync Tools "To other machines"; File Sync Tools ↔ .brainframe
- Related:
  - NG1: Do not protect against file-sync tools
  - AS1: The OS of a keeper's device is not compromised
- Suggested: `none`. Covered by NG1. Other programs writing the engram folder
  are the Other Applications row.

Threats:

- none, nobody gains by pretending to be a file sync service. Attacks are on the
  data, and covered elsewhere.

## Removed Peer (actor)

- Arrows: Removed Peer → Peer "Records"
- Related:
  - ADV7: Removed peer
  - AS9: Private keys never leave their peer

Threats:

- none, nobody gains by pretending to be a removed peer.

## Any Network Host (actor)

- Arrows: Any Network Host → Peer "Connection Attempts"; Peer → Any Network
  Host "Discovery, Broadcast"
- Related:
  - ADV9: Network attacker, on-path
  - ADV10: Network attacker, off-path
  - AS2: Quality cryptography
  - AS4: Keepers compare pairing codes

Threats:

- none, nobody gains by pretending to be an arbitrary host. Its attempts to
  pass as a member, a joining peer or this peer are on those rows.

## Other Applications (actor)

- Arrows: Other Applications ↔ Engram Files "Arbitrary Reads/Writes"; the
  diagram note says it can read and write every store in this boundary
- Related:
  - NG3: Do not provide defense against malware
  - AS1: The OS of a keeper's device is not compromised
  - AS10: Each OS account belongs to one keeper
- Suggested: `none`. No one gains by pretending to be it. What it does as the
  keeper is on the Keeper row; what it reads or changes goes on the stores,
  under Tampering and Information Disclosure.

Threats:

- none, nobody gains by pretending to be it. What it does as the keeper is on
  the Keeper row, and as this peer on the Peer row.

## Lower Privileged Application (actor)

- Arrows: Lower Privileged Application → Peer "Attempts to access"
- Related:
  - ADV11: Lower-privileged app on the same device
  - AS1: The OS of a keeper's device is not compromised
  - AS10: Each OS account belongs to one keeper
- Suggested: `none`. No one gains by pretending to be this app. Its attacks go
  on the Peer, under Tampering and Elevation of Privilege.

Threats:

- none, nobody gains by pretending to be it. Its attacks go on the Peer,
  under Tampering and Elevation of Privilege.

## Peer (process)

- Arrows: to and from Engram Files, .brainframe, app-data, Encryption Keys,
  Quarantine Zone, Cloud configuration, Cloud credentials; Peer → Member Peers
  "Records Out"; Peer → Joining Peer "Missing Records"; Peer → Keeper;
  Peer → Any Network Host "Discovery, Broadcast"
- Related:
  - AS9: Private keys never leave their peer
  - ADV4: Thief with a stolen device
  - ADV9: Network attacker, on-path
  - ADV10: Network attacker, off-path

Threats:

- ADV4 pretends to be Peer to Member Peers, through "Records Out", by using the
  stolen device's own keys, causing malicious edits to be accepted and new
  edits to be read until the keeper removes the device (A1–A9). High. Partly
  mitigated: removal stops it (06, Removed peers), but the window before
  removal remains.
- Other Applications pretends to be Peer to Member Peers, through "Records
  Out", by reading the Peer's private key from Encryption Keys and signing
  records with it from another machine, causing forged edits and membership
  changes that continue after the keeper's device is cleaned (A1–A9). High.
  Breaks AS9. NG3 means we do not address this threat.
- ADV10 pretends to be Peer to Joining Peer, through "Discovery, Broadcast",
  by answering discovery with this peer's peer ID and device name, causing the
  joining peer to connect to the attacker instead (A13). Medium. Mitigated:
  the invitation is bound to key fingerprints exchanged between the keepers
  (06, joining), and AS4.

## Cloud Backup (process)

- Arrows: Engram Files ↔ Cloud Backup; .brainframe ↔ Cloud Backup; Cloud
  Backup ↔ Cloud Storage Bucket; Cloud credentials → Cloud Backup; Cloud
  configuration → Cloud Backup
- Related:
  - AS1: The OS of a keeper's device is not compromised
  - AS11: Keepers keep backups outside of BrainFrame that BrainFrame cannot delete

Threats:

- ADV1 pretends to be Cloud Backup to Cloud Storage Bucket, through "Writes"
  and "Reads", by using the keeper's taken-over cloud account, or credentials
  read from Cloud credentials by Other Applications, causing the backed-up
  engram to be read or the backups deleted (A1–A9, A14). High. Open.

## Member Peers (process)

- Arrows: Member Peers → Peer "Records In"; Peer → Member Peers "Records Out"
- Related:
  - ADV5: Compromised writing peer
  - ADV7: Removed peer
  - ADV8: Compromised blind peer (host access)
  - AS2: Quality cryptography
  - AS9: Private keys never leave their peer

Threats:

- ADV7 pretends to be a Member Peer to Peer, through "Records", by signing edit
  records with its old key and backdating them to before its removal, causing
  illegitimate edits to be accepted (A1, A7). Low. Mitigated: edits from a
  removed peer are accepted only if their edit ID and content hash are in the
  removal record (06, Removed peers), and timestamps are never trusted (01,
  Clocks cannot be trusted).
- ADV7 pretends to be a Member Peer to a Peer that has not yet received the
  removal record, through "Records", by connecting to it while it is detached,
  causing new edits to be accepted there and passed on later (A1). Medium.
  Mitigated: every peer rejects edits outside the removal record's set once it
  arrives (06, Removed peers).
- ADV10 pretends to be a Member Peer to Peer, through "Connection Attempts"
  and "Records In", by presenting a member's peer ID, causing forged records
  to be accepted (A1–A7). Low. Mitigated: every record is signed, and ADV10
  cannot pass signature checks (AS2).

## Joining Peer (process)

- Arrows: Joining Peer → Peer "Invitation Acceptance"; Peer → Joining Peer
  "Missing Records"
- Related:
  - ADV9: Network attacker, on-path
  - ADV10: Network attacker, off-path
  - AS4: Keepers compare pairing codes

Threats:

- ADV9 pretends to be Joining Peer to Peer, and Peer to Joining Peer, through
  "Invitation Acceptance", by putting its own key in place of each side's
  during joining, causing its device to be admitted and given decryption keys
  (A1–A9, A7, A13). High. Mitigated: the invitation carries the key
  fingerprints the keepers exchanged directly (06, joining), and AS4.
- ADV1 pretends to be Joining Peer to the admitting Keeper, through "Edits,
  Commands, Pairing" and then "Invitation Acceptance", by sending its own peer
  ID and fingerprint through the joining keeper's taken-over email or chat
  account, causing the attacker's device to be invited and admitted (A1–A9,
  A7, A13). High. Open: AS4 only helps if keepers compare codes over a channel
  the attacker does not control.
- A peer whose invitation was withdrawn pretends to be an invited Joining Peer
  to a Peer that has not yet received the withdrawal, through "Invitation
  Acceptance", by accepting the old invitation, causing it to be admitted
  there (A7). Medium. Mitigated: every peer rejects its records once the
  withdrawal arrives (06, joining).

## Parking Lot

### Removed Peer

- Attack: Flooding the quarantine zone on a UI Writing Peer
- Attack: Denial of Service by flooding the connect and forcing key
  verification, using CPU and RAM

### Cloud Backup

- Restore: an attacker who can write the bucket gets files restored into
  Engram Files, which File Scan then signs as the keeper's (Tampering).

### Peer

- Discovery broadcasts the device name and peer ID to the whole network
  (Information Disclosure, A15).
