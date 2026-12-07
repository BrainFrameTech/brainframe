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

## File Sync Tools (actor)

- Arrows: File Sync Tools → Engram Files "From other machines"; Engram Files →
  File Sync Tools "To other machines"; File Sync Tools ↔ .brainframe
- Related:
  - NG1: Do not protect against file-sync tools
  - AS1: The OS of a keeper's device is not compromised
- Suggested: `none`. Covered by NG1. Other programs writing the engram folder
  are the Other Applications row.

Threats:

## Removed Peer (actor)

- Arrows: Removed Peer → Peer "Records"
- Related:
  - ADV7: Removed peer
  - AS9: Private keys never leave their peer

Threats:

## Any Network Host (actor)

- Arrows: Any Network Host → Peer "Connection Attempts"; Peer → Any Network
  Host "Discovery, Broadcast"
- Related:
  - ADV9: Network attacker, on-path
  - ADV10: Network attacker, off-path
  - AS2: Quality cryptography
  - AS4: Keepers compare pairing codes

Threats:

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

## Lower Privileged Application (actor)

- Arrows: Lower Privileged Application → Peer "Attempts to access"
- Related:
  - ADV11: Lower-privileged app on the same device
  - AS1: The OS of a keeper's device is not compromised
  - AS10: Each OS account belongs to one keeper
- Suggested: `none`. No one gains by pretending to be this app. Its attacks go
  on the Peer, under Tampering and Elevation of Privilege.

Threats:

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

## Cloud Backup (process)

- Arrows: Engram Files ↔ Cloud Backup; .brainframe ↔ Cloud Backup; Cloud
  Backup ↔ Cloud Storage Bucket; Cloud credentials → Cloud Backup; Cloud
  configuration → Cloud Backup
- Related:
  - AS1: The OS of a keeper's device is not compromised
  - AS11: Keepers keep backups outside of BrainFrame that BrainFrame cannot delete

Threats:

## Member Peers (process)

- Arrows: Member Peers → Peer "Records In"; Peer → Member Peers "Records Out"
- Related:
  - ADV5: Compromised writing peer
  - ADV7: Removed peer
  - ADV8: Compromised blind peer (host access)
  - AS2: Quality cryptography
  - AS9: Private keys never leave their peer

Threats:

## Joining Peer (process)

- Arrows: Joining Peer → Peer "Invitation Acceptance"; Peer → Joining Peer
  "Missing Records"
- Related:
  - ADV9: Network attacker, on-path
  - ADV10: Network attacker, off-path
  - AS4: Keepers compare pairing codes

Threats:
