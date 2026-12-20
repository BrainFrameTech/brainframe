# Standalone Peer: threat ideas

Write each threat you can see as one bullet, in your own words. No IDs,
categories, arrows or template needed.

Claude translates each bullet into STRIDE and LINDDUN entries, written as
sub-bullets marked **→** directly under it, so this file is the only one to
review. Each entry gives the category and element, a proposed severity and
status, and the threat sentence. A bullet can also be marked:

- `→ already covered by …`: an existing entry says the same thing
- `→ out of scope: …`: with the line of Scope that excludes it

Every status is a proposal. "Mitigated" is used only where 01 or 06 already
says how.

## Ideas

- A removed peer floods the quarantine zone on a UI writing peer.
  - **→ D · Quarantine Zone** (Medium, Open): ADV7 fills Quarantine Zone on a
    UI writing peer, through "Records" relayed by a member that has not yet
    received the removal, by sending many records outside the removal record's
    set, causing the disk to fill and a quarantine too large for the keeper to
    review (A18). Open: 06 "Removed peers" quarantines these edits but sets no
    limit on how many.
- Flooding the peer with connections, forcing it to verify keys, using up CPU
  and RAM.
  - **→ D · Peer** (Medium, Open): ADV10 exhausts Peer, through "Connection
    Attempts", by opening many connections that each force envelope parsing and
    signature checks, causing sync to stop and, on the 448 MB Pi, the app to be
    killed. Open: no connection limits are documented.
- An attacker who can write to the cloud backup bucket gets files restored into
  the engram files, which the peer then signs as the keeper's edits.
  - **→ T · Cloud Storage Bucket** (High, Open): ADV1 tampers with Cloud
    Storage Bucket, through the keeper's taken-over cloud account, by replacing
    backed-up files, causing Cloud Backup "Writes" to restore them into Engram
    Files, where File Scan signs them as the keeper's edits and sends them to
    every member (A1). Open: nothing checks a restored file against what was
    backed up.
  - The impersonation side is T8, "Taken-over cloud account reads or deletes
    backups".
- Discovery broadcasts the device name and peer ID to the whole network.
  - **→ I · "Discovery, Broadcast"** (Low, Mitigated): anyone on the local
    network reads the device name and peer ID, through "Discovery, Broadcast", by
    listening to mDNS, causing the device, and so its owner, to be tied to
    BrainFrame use (A15). Settled: 01 "Discovery reveals that a
    device runs BrainFrame".
  - **→ LINDDUN, Identifiability and Linkability · "Discovery, Broadcast"**:
    the same broadcast identifies the device and links its appearances across
    networks. Parked until LINDDUN import is tried.
- The joining peer is actually malicious, encrypts the entire engram.
  - Not Spoofing: it really is the joining peer. Once admitted it is a member,
    so this is ADV5.
  - **→ T · "Records In"** (High, Open): ADV5 tampers with the engram, through
    "Records In", by making valid, signed edits that replace every note with
    ciphertext, causing the engram to be destroyed on every member (A1–A3, A9).
    Open: 01 "How to define a harmful edit?". Recovery depends on AS11
    (backups outside BrainFrame).
- Local processes, running in the keeper's account, tamper with BrainFrame
  stores. Results include:
  - stealing encryption keys
    - **→ I · Encryption Keys** (High, accepted, NG3): Other Applications reads
      the private and symmetric keys, causing every engram the peer belongs to
      to be readable, and the peer to be impersonated from another machine
      (A1–A9). Breaks AS9.
    - The impersonation side is T6, "Malware steals the peer's private
      key".
  - changing encryption keys to ones controlled by an attacker
    - **→ T · Encryption Keys** (High, accepted, NG3): Other Applications
      replaces the peer's keys with ones the attacker knows, causing future
      edits to be readable by the attacker, or the peer to be rejected by
      every member (A1–A9).
  - stealing cloud backup credentials/configuration
    - **→ I · Cloud credentials** (High, accepted, NG3): Other Applications
      reads the cloud credentials, causing the backups to be readable and
      deletable from anywhere (A14, A1–A9).
  - maliciously manipulating cloud backup
    - **→ T · Cloud configuration** (High, accepted, NG3): Other Applications
      changes the bucket name or retention policy, causing backups to go to the
      attacker or be deleted early (A1–A9).
  - making changes that make BrainFrame unable to work properly
    - prevent startup due to too large of an edit history (especially on the
      Pi/e-ink)
    - program crash while running due to inability to process the file and/or
      the edit history
    - **→ D · Peer** (High, Open): Other Applications, or a file-sync conflict
      copy, writes oversized or malformed data into app-data or .brainframe,
      through "Reads", causing the Peer to crash or fail to start, worst on the
      Pi. The malicious case is accepted under NG3, but the accidental case is
      not: .brainframe is synced by file-sync tools, so the Peer has to treat
      its own stores as untrusted input. Open: 01 "Peers must defend against
      pathological edit history" covers edits received, not stores read at
      startup.
    - Oversized notes in Engram Files are already handled: a text note over
      the 128 KiB ceiling becomes a plain file and is never decoded as a CRDT
      (docs/design/note-size-ceiling.md).
  - making changes that are difficult even for a human to detect (changing an O
    to a 0 or vice versa)
    - **→ already covered by T3**: the change is signed as the keeper's edit
      and sent to every member, like any other write by Other Applications.
  - selective deletion of files
    - **→ already covered by T3**: deletions are signed and sent the same way.
      T3's harm names only malicious content; widen it to "or deleting the
      keeper's files" if you want this explicit.
  - careful addition of malicious files to infect both the peer and the ensemble
    - **→ already covered by T3.**
- A member peer gets compromised, allowing it to
  - send records that could break the standalone peer
    - **→ E · Peer** (High, Open): ADV5 sends crafted records through "Records
      In", exploiting a bug in the record parser, causing code to run on every
      peer that receives them. Open: 06 "What about crafted malicious
      connections or payloads?".
    - **→ D · Peer** (High, Open): ADV5 sends valid edits that are too costly
      to apply, through "Records In", causing every rendering peer to fail to
      start (A1–A9 unavailable). Open: 01 "How to define a harmful edit?".
  - send files that could break the standalone peer
    - **→ out of scope** for the viewer: Scope excludes "The viewers for the
      different file types". The record-parsing half is the E · Peer entry
      above.
    - **→ already covered** for the spread: the sync layer carries the file to
      every member without inspecting it, as accepted under NG4 (see E ·
      "Records Out" under the clipboard bullet).
  - send records or files that include malware or illegal content
    - **→ already covered**: malware by NG4 (sync does not inspect what it
      carries), and illegal content by the last bullet in this list, with ADV5
      as a second adversary.
- An honest keeper could be tricked into typing into the peer content that
  breaks the engram
  - **→ out of scope** for the editor crash: Scope excludes "The Markdown
    editor".
  - **→ already covered by D · Peer** under the compromised member peer: once
    saved, the edit goes out through "Records Out", and every member has to
    reject it the same way. Pastes over the note ceiling are already refused.
- Another application puts something on the clipboard that, when pasted into the
  peer, causes a crash
  - Possibly constructed such that the save is triggered first, causing the
    application to be unable to start
  - **→ out of scope** for the exploit itself: a crafted blob that runs code
    through the editor or paste handling is excluded by Scope ("The Markdown
    editor"). Not recorded here.
  - **→ E · "Records Out"** (High, accepted, NG4): the pasted content is saved
    as an edit and sent to every member, where the same bug runs it again when
    the note is opened, so it spreads through the ensemble (A1–A9, A14).
  - **→ already covered by D · Peer** under local processes, for the
    crash-only version: a saved edit that stops startup is the same entry.
- File Sync Tools get compromised in the same way as "local processes", enabling
  all the same attacks
  - **→ already covered** by your ADV1 bullet on the Keeper row (writes signed
    as the keeper's), and by D · Peer under local processes (.brainframe).
    File-sync tools reach only Engram Files and .brainframe, not app-data or
    the keys.
- Keeper deliberately stores malware or illegal content in the engram with the
  express purpose of distributing to an ensemble or the hosted sync service
  - **→ T · "Records Out"** (High, Open): ADV6 adds illegal content, through
    "Records Out", by storing it in the engram, causing every member and the
    hosted service to hold it (A1, N80). The malware half is accepted under
    NG4. The illegal-content half stays Open: NG4 decides that sync does not
    inspect content, not what happens once illegal content is found, which is
    N80. The service-side half belongs to the Peer Hosting pass.
  - **→ R · Keeper** (High, Open): ADV6 denies adding the content. Records are
    signed, but a signature proves which peer made an edit, not which person:
    T3 and your ADV1 bullet are both ways an edit gets signed as the keeper's
    when they didn't make it. This matters for N80 and counsel.
  - **→ LINDDUN, Non-compliance · "Records Out"**: the service ends up holding
    content it has legal duties about (N80). Parked until LINDDUN import is
    tried.
- An attacker between two peers delays or drops records, including dropping
  membership removal records
  - **→ D · "Records In"** (High, Open): ADV9 delays or drops records,
    through "Records In", by sitting between this peer and its members,
    causing the peer to fall silently behind, and, when the dropped record is
    a removal, a removed peer to keep syncing with it (A1, A7). Open: 06 "What
    about history attacks against blind peers?" names the same attack through
    a blind peer, with no mitigation yet.
- An attacker between two peers modifies records in transit. Signatures should
  prevent successful modification
  - **→ T · "Records In"** (Medium, Mitigated): ADV9 changes records in
    transit, through "Records In", causing forged edits or membership changes
    (A1, A7). Mitigated: every record is signed and unsigned or altered records
    are rejected (01 "Reading peers"), relying on AS2. A rejected record then
    becomes the delay-or-drop entry above.
- An attacker replays an old, valid record. Especially with an invitation or
  joining acceptance, this could grant access improperly
  - **→ T · "Records In"** (High, Open): ADV9 or ADV10 re-sends an old,
    validly signed record, through "Records In", such as an invitation
    acceptance after the invitation was withdrawn, or a membership record that
    re-adds a removed peer, causing access to be granted again (A7, A13).
    Open: 01 "Attacks on a blind peer" lists replay and cross-ensemble replay,
    with no mitigation yet.
- An attacker between two peers analyses the traffic, allowing traffic analysis.
  Potential exposure includes devices, quantity of edits, size of edits, and
  even internal document IDs (since a blind peer needs to know them to know when
  a snapshot can dictate dropping old edits)
  - **→ I · "Records In" and "Records Out"** (Medium, Open): ADV9 watches
    record sizes, timing and endpoints, causing the number of devices, how much
    and when each edits, and the document IDs to be exposed (A7, A8, A15).
    Open: 01 "What about metadata on blind peers?".
  - **→ LINDDUN, Linkability and Detectability · "Records In" and "Records
    Out"**: the same traffic links a keeper's devices and shows when they
    work. Parked until LINDDUN import is tried.
- A peer sets its clock far ahead (either maliciously or inadvertently), causing
  it to win all tie-breaks. Especially bad for last-writer-wins scenarios, where
  that peer's binary files become the only copy no matter what else happens
  - **→ T · "Records In"** (High, Open): ADV5, or a member with a badly set
    clock, sends edits stamped far in the future, through "Records In",
    causing its version of every binary file to win last-writer-wins and its
    text edits to sort ahead of everyone else's (A2, A1). Open: 06 "What about
    wildly skewed clocks?".
- Cloud backups are unencrypted copies, allowing attackers who gain access to
  the bucket to read everything directly, including edit history, and allowing
  analysis of the history
  - **→ I · Cloud Storage Bucket** (High, accepted, NG5 and AS12): ADV1, or
    the keeper's cloud provider, reads the backup directly, causing the whole
    engram, its edit history and .brainframe to be exposed (A1–A9).
- --trace-scan flag writes note names to log files. Local data for the peer, so
  likely fully acceptable, but needs to be listed.
  - **→ I · Peer** (Low, accepted): the Peer writes note names to stderr when
    `--trace-scan` is passed, causing file names to appear in logs (A5).
    Accepted: the flag is opt-in, and the logs stay in the keeper's account
    (AS10).
- A backup that gets restored *can* bring back old membership list or old keys.
  The keeper has to be warned that this is happening, and needs to get brought
  up to date with the ensemble as rapidly as possible.
  - **→ T · .brainframe and app-data** (Medium, Mitigated): Cloud Backup
    "Writes" restores an old membership list or old keys, causing the peer to
    act on a stale ensemble (A7). Mitigated: the keeper is warned and offered
    to rejoin as a new peer (01 "Backup restoration"), and to remove the old
    peer ID (06 "Backup restoration").
- A restored backup, bringing back old membership lists and keys, can begin
  accepting edits from a peer that was removed after the backup took place.
  - **→ already covered** by T10, "Removed peer reaches a peer that has not
    seen its removal". A restored peer is one way to become that peer. The
    entry should name restore as a route; I'll add it when importing.
- A member sends a large volume of valid (cheap) edits that fill the disk. Not
  the same as edits too costly to apply: Think of thousands of files at exactly
  the individual note size limit filled with nothing but the character 0.
  - **→ D · Engram Files and app-data** (Medium, Open): ADV5 sends thousands
    of valid notes at the size ceiling, through "Records In", causing the disk
    to fill, worst on a Pi's SD card (A1–A9 unavailable). Open: 01 "How to
    define useful file size limits, record size limits, etc?". 06 "Long Term
    Detached Peers" warns about growth, but limits nothing a member sends.
- The keeper is tricked into accepting quarantined edits that should not be
  accepted.
  - **→ E · Peer** (Medium, Open): ADV7 gets the keeper to accept quarantined
    edits, through "Documents, Warnings, Pairings" and "Edits, Commands,
    Pairing", causing them to be re-signed as this peer's and sent to every
    member (A1, A18). Open: 06 "Removed peers" re-signs accepted edits, and
    AS8 covers acting on warnings, not judging them well.
- An attacker gains a copy of the pairing codes (shoulder-surfing, snooping on
  screenshots)
  - **→ not a Spoofing threat**: pairing codes are public key fingerprints,
    meant to be compared, not kept secret. A copy doesn't help without the
    private key (AS9, AS2). Substituting the attacker's own fingerprint is the
    T13, "Hijacked email or chat swaps the joining fingerprint".
  - **→ I · "Documents, Warnings, Pairings"** (Low, Open): someone who sees
    the code or QR learns the ensemble ID, the peer IDs and where to connect
    (A7, A13, A15).
- Fake discovery answers flood the peer with phantom peers to try, causing
  resource exhaustion (network sockets and potentially CPU/RAM)
  - **→ D · Peer** (Medium, Open): ADV10 answers discovery with many phantom
    peers, through "Connection Attempts", causing sockets, CPU and RAM to be
    used up trying them, worst on the Pi. Open: no limits are documented. This
    is outgoing, unlike the connection flood above, which is incoming.
- Files get submitted with a relative path that points outside of local storage
  for the engram. If the attacker has sufficient knowledge of the configuration
  of the destination, then sensitive configuration files and directories could
  be found and added to the engram (such as .gnupg/ or .bashrc). Could also
  result in overwriting the data stored in those locations, destroying
  non-engram data.
  - **→ E · Peer** (High, Open): ADV5 sends a file record whose path holds
    `../`, an absolute path or a reserved name, through "Records In", causing
    the Peer to write outside the engram, overwriting the keeper's own files
    (.bashrc runs as the keeper next login). The same path can arrive through
    Cloud Backup "Writes" on a restore. Open: 06 handles symlinks only for
    files going out.
  - **→ I · Peer** (High, Open): a symlink placed in Engram Files, by a member's
    record, a restore or a file-sync tool, points at .gnupg or similar, and
    "File Scan" follows it, causing those files to be signed and sent to every
    member as engram content, though they were never part of it. Partly
    mitigated: 06 "How to define useful file size limits…" sends only regular
    files, never symlinks. Open: a symlinked *directory* holds regular files,
    so File Scan must not follow it.
- Race condition applies: A note is open in another app. BrainFrame tries to
  open locally, does a size check first, and the note is fine in size. The other
  app saves, increasing the size beyond the note size limit, and then BrainFrame
  tries to read it, resulting in a note that is beyond the size limit.
  - **→ D · Peer** (Medium, Open): Other Applications, or a file-sync tool,
    grows a note (or swaps it for a symlink or pipe) between the size check
    and the read, through "File Scan", causing the Peer to read past the
    128 KiB ceiling and be killed on the Pi. The malicious case is NG3, but an
    ordinary save hits the same window. Open: the read has to stop at the
    ceiling itself, not trust the earlier `stat`.
- Stolen device: The thief removes every other peer before the keeper notices.
  - **→ S · Keeper** (High, Open): ADV4 pretends to be the keeper to the Peer,
    through "Edits, Commands, Pairing", by issuing remove commands for every
    other peer, causing the keeper's other devices to be cut off and the
    stolen device to become the ensemble (A7, A1–A9). Open: 01 lets any
    writing UI peer remove others; nothing slows or confirms a mass removal.
- Stolen device: The thief changes the cloud backup configuration to point to
  the thief's own bucket. Particularly insidious since the thief could now
  return the device and maintain full access to the engram's backup data, and
  the keeper won't know unless they check the configuration manually.
  - **→ S · Keeper** (High, Open): ADV4 pretends to be the keeper to the Peer,
    through "Edits, Commands, Pairing", by pointing Cloud configuration and
    Cloud credentials at the thief's own bucket, causing every later backup to
    go to the thief, even after the device is returned (A1–A9, A14). Open:
    nothing tells the keeper the backup target changed.
- Stolen device: the cloud credentials on it still open every past
  backup. Removing the peer and rotating the engram keys don't revoke them.
  - **→ I · Cloud Storage Bucket** (High, Open): ADV4 reads every past backup,
    using the Cloud credentials on the stolen device, causing the whole engram
    and its history to be exposed (A1–A9). AS12 covers part of it, if
    protecting the account includes rotating its keys after a loss. Open:
    whether BrainFrame prompts for that when a peer is removed.
- File permissions for high risk files (containing peer secret keys, cloud
  credentials, and edit history) must be set to be as minimal as possible.
  Ideally, restrict to the BrainFrame process only, but if not possible, should
  restrict to the keeper account only (on UNIX: 0600 for these files, 0700 for
  the directories).
  - **→ I · Encryption Keys, Cloud credentials and app-data** (High, Open):
    ADV11 reads the private keys, cloud credentials or edit history, because
    BrainFrame created them readable by other accounts, causing AS9 to break
    and the engram to be readable (A1–A9, A14). ADV11's "Cannot: read the
    keeper's files" holds only if BrainFrame sets these modes. Open: no file
    mode is documented. Android already keeps them app-private.
- Torn writes: Power loss mid-write corrupts the membership list or edit history
  - **→ T · app-data and .brainframe** (Medium, Open): power loss, worst on a
    Pi's SD card, leaves the membership list or edit history half-written,
    causing the Peer to fail to start or to act on a damaged membership list
    (A7, A1). No adversary needed. Open: no write-then-rename rule is
    documented.
- Cloned peers: All BrainFrame configuration is managed via local files. If
  those files are copied to another device manually, then we have two individual
  peers with the same id and credentials, meaning that edit history looks like
  one device is making the changes.
  - **→ S · Peer** (Medium, Open): the keeper, or a restore onto a new
    machine, copies app-data and keys, so two devices act as one Peer to
    Member Peers, through "Records Out", causing both to issue the same edit
    IDs with different content, a conflict record each time, and no way to
    tell the devices apart (A1, A7). Breaks AS9 without any attacker. Open:
    06 "Backup restoration" covers an old peer coming back, not two at once.
- Device names come from the peer to start, allowing an attacker to name the
  peer "John Doe's Laptop". Easily missed during peer joining would result in a
  peer that is unlikely to ever be removed, even if the keeper intended for the
  other keeper to have future access removed.
  - **→ S · Member Peers** (Medium, Open): a joining or member peer pretends
    to be another device to the Keeper, through "Documents, Warnings,
    Pairings", by choosing its own device name, causing the keeper to remove
    the wrong peer, or to keep one they meant to remove (A7). Open: device
    names are self-chosen and unauthenticated.
- Prompt fatigue: Too many prompts for pairing, quarantines, or conflicts until
  the keeper approves without reading.
  - **→ E · Peer** (Medium, Open): ADV10 or ADV7 floods the Keeper with
    pairing requests or quarantined edits, through "Documents, Warnings,
    Pairings", causing the keeper to approve one without reading it, and so
    admit a peer or accept edits (A7, A18). AS4 and AS8 assume the keeper
    reads them. Open: no limit on prompts.
- Quarantined edits: An attacker constructs an edit record such that one thing
  gets shown on screen, but another thing gets written to disk.
  - **→ T · Quarantine Zone** (High, Open): ADV7 crafts quarantined edits
    whose readable view differs from what applying them does, through
    "Records", causing the keeper to accept content they never saw (A1, A18).
    Open: the view has to be rendered from the same operations that accepting
    applies.
- Quarantined edits: Accepted edits are re-signed as coming from the peer that
  approves the edit, which means that the actual authorship gets lost. This is
  an accepted risk, as it allows for edits that could otherwise be lost forever
  that should have been accepted.
  - **→ R · Peer** (Low, accepted): accepted edits are re-signed as this
    peer's, causing the ensemble to lose which removed peer wrote them (A18).
    Accepted: it is the only way to keep edits that should have been
    accepted.
- Document 06 states that any removed edits will re-anchor to the nearest
  surviving text. This must produce the same edit on every peer, or the ensemble
  will diverge.
  - **→ T · Peer** (High, Open): a removal record makes every writing peer
    re-anchor the same surviving edits, each as "a write of its own" (06),
    causing different peers to place the text differently and the notes to
    diverge (A1). Not covered by AS5: re-anchoring is BrainFrame's logic, not
    crdt_lf's. Open: re-anchoring has to be deterministic, or done once by
    one peer.
- Cloud Backup process copies a damaged engram. Once the engram has been
  encrypted by ransomware, cloud backup initiates the backup process, resulting
  in the data being copied into the bucket. Note that simply having backups in
  dated individual folders is *not* a mitigation: an attacker could destroy
  those as well. The actual mitigation is to turn on object versioning, and help
  the keeper deal with restoring from older versions of the objects in buckets.
  - **→ T · Cloud Storage Bucket** (High, Open): ADV5, through valid edits, or
    ransomware (NG3), destroys the engram, and Cloud Backup "Writes" copies the
    damaged files over the good backups, causing the only recovery copy to be
    lost (A1–A9). Open: Cloud configuration has to turn on object versioning,
    and restore has to offer older versions.
- Cloud backups get stopped silently. If the bucket becomes full, or the
  credentials expire, the keeper could still believe they have current valid
  backups. Mitigation: Have the cloud backup process fail noisily so as to have
  the keeper fix the problem the day it is discovered.
  - **→ D · Cloud Backup** (High, Open): the bucket fills or the Cloud
    credentials expire, causing backups to stop while the keeper believes they
    still have them, so a later loss can't be recovered (A1–A9). Open: the
    failure has to reach the keeper through "Documents, Warnings, Pairings".
- Cloud backups are *per* *peer*. The same keeper with five devices, but only
  one of them has cloud backup configured. If that device stops performing the
  backup, then there are no more backups for the keeper.
  - **→ D · Cloud Backup** (Medium, Open): the one peer with backups configured
    is lost, removed or stops, causing the ensemble to have no backups while
    the keeper's other devices show nothing wrong (A1–A9). Open: the ensemble
    log below is the proposed way for other devices to notice.
- Ensemble actions are not logged or transmitted. Membership changes, quarantine
  edit acceptance, and cloud backup configuration change must be logged for the
  ensemble to see. Side benefit: If the backup stops happening on one device, a
  keeper using another device can see that fact and take steps to get backup
  working again.
  - **→ R · Peer** (Medium, Open): a keeper, or ADV4 acting as one, removes
    peers, accepts quarantined edits or changes the backup target, and nothing
    records which peer did it or when, causing the change to go unnoticed and
    be impossible to trace afterwards (A7, A18). Open. The log must carry the
    backup's status, never the Cloud credentials (A14).
- "Any Network Host" must connect before a signature can be checked on that
  connection. The signature checking must happen immediately, before any other
  operation. Failure to do so exposes any information from the peer receiving
  the connection, such as the ensemble ID, peer id, member list, etc.
  - **→ I · Peer** (Medium, Open): Any Network Host connects, through
    "Connection Attempts", and reads what the Peer sends before checking who
    it is, causing the ensemble ID, peer IDs or member list to be exposed (A7,
    A13, A15). Open. Checking first also has to stay cheap, or it becomes the
    connection flood under D · Peer above.
- A connecting member peer requests an older protocol with weaker protections.
  - **→ T · "Connection Attempts" and "Records In"** (High, Open): ADV5, or
    ADV9 rewriting the offer in transit, asks for an older protocol version,
    causing the Peer to use weaker checks or cryptography (A1, A7). Open: 06
    sets no minimum version, and the version choice has to be covered by the
    signatures so ADV9 cannot change it.
- Pairing QR codes and invitations are untrusted input. The parser must check
  for validity before trying to parse and use them.
  - **→ E · Peer** (Low, Open): an attacker hands the keeper a crafted QR code
    or invitation, through "Edits, Commands, Pairing", exploiting a bug in the
    invitation parser, causing code to run in the Peer (A1–A9, A13). Low: the
    keeper has to scan or paste it themselves. Open: no validation rule for
    invitations is documented.
- Phone lock-screen notifications should not show names or codes, only that
  something is coming in.
  - **→ I · "Documents, Warnings, Pairings"** (Low, Open): anyone who sees the
    locked phone reads note names or pairing codes in a notification, causing
    them to be exposed (A5, A13). Open: notifications have to say only that
    something needs attention.

## Missing attackers

Added 2026-12-12, after the Blind Peer review turned up attackers this diagram
had no actor for. All are **(Suggested)**. The proposed ADV rows (ADV4 and
ADV13 widened, a new ADV14) are N81 in `review-notes.md`, and the diagram
changes are R6. The entries below use those proposed names.

- **(Suggested)** The OS backs up BrainFrame's private files. Android Auto
  Backup is on, because the manifest sets no `allowBackup`; iCloud backup and
  Time Machine may do the same, so check each platform's actual policy.
  Windows roaming profiles are not a route: `appDataSourceFor` puts app-data
  in the non-roaming LocalAppData on purpose.
  - **→ I · Encryption Keys** (High, Open): the OS backup service copies
    Encryption Keys and app-data to the keeper's cloud account, causing the
    private keys to leave the peer without anyone deciding they should, where
    ADV1 or ADV13 can read them (A4, A1–A9). Breaks AS9. Open: the key and
    app-data folders have to be opted out of OS backup.
  - **→ already covered by T50** for restoring that backup onto a new device:
    it makes a cloned peer. Add OS backup as a route when importing.
- **(Suggested)** Another person's account on the same machine is an
  administrator.
  - **→ out of scope** (decided 2026-12-12): 01 "Who is out of scope?"
    excludes "administrator access" on reading and writing peers. Worth a
    line beside AS10 saying so.
- **(Suggested)** Two accounts on one machine run BrainFrame on the same
  shared engram folder.
  - **→ S · Keeper** (Medium, Open): ADV14 pretends to be the Keeper to the
    Peer, by writing to a shared Engram Files that "File Scan" reads, causing
    their edits to be signed as this keeper's and sent to every member (A1).
    No malice needed. Open: the Peer could refuse, or warn about, an engram
    folder that other accounts can write to.
- **(Suggested)** The other account's own peer on the same machine.
  - **→ already covered by T16 and T60**, through "Connection Attempts". ADV14
    needs an arrow to the Peer, or Any Network Host's description widened to
    include it.
- **(Suggested)** Key files readable by other accounts.
  - **→ already covered by T48.** Add ADV14 beside ADV11 when importing.
- **(Suggested)** The keeper's cloud provider suspends or closes the account,
  for example after an automated policy flag.
  - **→ D · Cloud Storage Bucket** (High, Open): ADV13 suspends or closes the
    keeper's cloud account, causing every backup to be lost at once (A1–A9).
    NG5 calls these backups the only way to recover. Partly mitigated by AS11
    (backups outside BrainFrame).
- **(Suggested)** The cloud provider reads the backups.
  - **→ already covered by T35.** Add ADV13 as its adversary when importing.
- **(Suggested)** Someone uses an unlocked device for a while and hands it
  back: a family member, a borrower, a repair shop.
  - **→ S · Keeper** (High, Open): ADV4 pretends to be the Keeper to the Peer,
    through "Edits, Commands, Pairing", by pairing a device of their own or
    changing the backup target, then returning the device, causing access the
    keeper never thinks to revoke (A1–A9). Differs from T2 and T46: there is
    no theft to notice. Open: new pairings and backup-target changes should
    show on the keeper's other devices (T59).
- **(Suggested)** A device is sold or recycled without being removed from the
  ensemble.
  - **→ S · Peer** (High, Open): ADV4, as the new owner, pretends to be the
    Peer to Member Peers, through "Records Out", using the keys left on the
    device, causing ongoing access to the engram (A1–A9). Open: there is no
    "leave this ensemble" step for retiring a device, and Housekeeping's
    "clean up" deletes local data without removing the peer from the
    ensemble.

## Corrections to imported threats

From the Codex review of 2026-12-12; Claude checked each in the source and
agrees. Each bullet names the threat and what's wrong; the **→** line is the
proposed replacement. Nothing is changed in the JSON until you approve.

- T10, "Removed peer reaches a peer that has not seen its removal", is marked
  Mitigated, but rejecting the edits later doesn't undo what the detached
  peer already sent the removed peer.
  - **→ S · Member Peers** (Medium, Open): description unchanged, plus "A peer
    restored from an old backup is one way to become that peer". Mitigation:
    "Partly mitigated: every peer rejects edits outside the removal record's
    set once it arrives (06, Removed peers). Open: new edits and keys the
    detached peer sent before then stay sent; see N87 in `review-notes.md`."
- T14, "Withdrawn invitee joins through a peer that missed the withdrawal",
  has the same problem.
  - **→ S · Joining Peer** (Medium, Open): mitigation "Partly mitigated: every
    peer rejects its records once the withdrawal arrives (06, joining). Open:
    whatever it was sent before then stays sent."
- T32, "Replay of old signed records", covers replay in time but not
  substitution across documents or ensembles. crdt_lf's native change carries
  no document or ensemble ID; Codex's probe imported doc-A's change into
  doc-B and it was accepted (not re-run by Claude).
  - **→ T · "Records In"** (High, Open): add to the description "or a valid
    record from another document or ensemble, which the library accepts
    because the change names neither". Mitigation adds: "Open: what a
    signature covers has to include the ensemble, document, record type, and
    the signer's membership; see N84."
- T35, "Cloud backups are readable in the bucket", says the backups include
  the edit history. Cloud Backup reads only Engram Files and .brainframe; the
  history is in app-data. 01 "Backup restoration" says a keeper's own wider
  restore "could also include the third data location".
  - **→ I · Cloud Storage Bucket** (High, NotApplicable): "…causing the whole
    engram and .brainframe to be exposed (A1–A9)." Adversary becomes "ADV1,
    or ADV13 as the keeper's cloud provider" once N81 is settled.
- T37, "Restored backup brings back old membership or keys", is Mitigated,
  but 01 "Backup restoration" only says "If BrainFrame is able to detect that
  such a file restore has occurred, it should warn". Nothing detects it yet.
  - **→ T · .brainframe** (Medium, Open): mitigation "Open: nothing detects a
    restore yet. Once detected, the keeper is warned and offered to rejoin as
    a new peer (01 "Backup restoration") and to remove the old peer ID (06
    "Backup restoration")."
- T42, "Path traversal writes outside the engram", misses an alias that gets
  into .brainframe: `./.brainframe/x` passes `_refuseMarker`, which checks the
  raw prefix, and `_resolve`, which only rejects `..`. It also doesn't credit
  the guards that exist.
  - **→ E · Peer** (High, Open): add "or `./.brainframe/…`, which writes into
    .brainframe" to the description. Mitigation: "Partly mitigated:
    `FileSystemEngramStore` rejects `..` and backslashes. Open: the marker
    check has to run on the normalized path, and the same paths can arrive
    through Cloud Backup "Writes" on a restore."
- T43, "File Scan follows a symlinked directory out of the engram", is wrong:
  `FileSystemEngramStore` lists with `followLinks: false`, so File Scan never
  enters a symlinked directory. The real gap is writing through one: Codex's
  probe wrote `link/probe.txt` outside the engram (not re-run).
  - **→ E · Peer** (High, Open), retitled "Writes follow a symlinked
    directory out of the engram": a symlinked directory placed in Engram
    Files, by a restore, a file-sync tool or Other Applications, makes a
    record arriving through "Records In" for `link/x` write outside the
    engram, causing the keeper's own files to be overwritten. Mitigation:
    "Partly mitigated: File Scan doesn't follow symlinked directories, and 06
    sends only regular files. Open: check that the real path stays inside the
    engram before every read and write, including the time between the check
    and the open."
- T49, "Torn writes corrupt membership or edit history", says no
  write-then-rename rule exists. `writeBytes` already writes a temp file and
  renames it (`_atomicWrite`), the identity map does the same, and SQLite has
  transactions.
  - **→ T · app-data** (Medium, Open): mitigation "Single files and SQLite
    writes are already atomic. Open: changes that span stores are not:
    removal plus key rotation, snapshot plus pruning, a conversion plus the
    catalog and identity map. `convertToPlainFile` deletes the document's
    data before creating its replacement, with no transaction around both."
- T52, "Prompt fatigue", includes pairing requests, which have no route: 06
  "Joining" says "a joining keeper never requests an invitation via
  BrainFrame".
  - **→ E · Peer** (Medium, Open): "ADV7 or ADV5 floods the Keeper with
    quarantined edits or conflict prompts, through "Documents, Warnings,
    Pairings", causing the keeper to accept edits without reading them
    (A18)."
- T54, "Accepting quarantined edits loses their authorship", is an accepted
  risk on the grounds that re-signing is "the only way to keep edits". That's
  wrong: an accepted edit can carry the removed peer's ID and signature
  alongside this peer's.
  - **→ R · Peer** (Low, Open): mitigation "Open: keep the original author's
    ID and signature with the re-signed edit."
- T56, "Cloud Backup copies a destroyed engram over good backups", relies on
  object versioning, which doesn't help if the credential Cloud Backup holds
  can delete versions or shorten retention.
  - **→ T · Cloud Storage Bucket** (High, Open): mitigation "Object versioning
    helps only if the credential that writes the backups cannot delete
    versions or shorten retention. Restore has to offer older versions." See
    N83 in `review-notes.md` on whether Cloud Backup is the AS11 backup.
- T59, "Keeper actions are not logged", says nothing records which peer made
  a change. Membership records already carry the approving peer's ID and
  signature (06 "Read Only Membership").
  - **→ R · Peer** (Medium, Open): "A keeper, or ADV4 acting as one, accepts
    quarantined edits or changes the backup target, and the keeper's other
    devices are never told, causing the change to go unnoticed (A7, A18).
    Membership changes are already signed by the approving peer." Mitigation
    unchanged.

## Codex review

New threats from the Codex review of 2026-12-12, each one agreed by Codex and
Claude to be a distinct attack on this diagram. All are **(Codex)**: yours to
keep, change or delete.

- **(Codex)** A peer that joins can read history from before it joined,
  including deleted text, because it gets the old keys (06 "Joining", "What a
  decryption key is", "Key rotation process").
  - **→ I · "Missing Records"** (Medium, Open): a newly admitted readable peer
    receives, through "Missing Records" (Peer → Joining Peer), every edit
    since the last snapshot and the keys to read them, causing text deleted
    before it joined to be exposed (A1, A4). Your call: what a new member may
    read (N85).
- **(Codex)** Converting a note to a plain file deletes its history with no
  snapshot agreement (`docs/design/note-size-ceiling.md`, Decisions 3–4;
  `convertToPlainFile` calls `deleteDocumentData`).
  - **→ T · app-data** (Medium, Open): ADV5, or an honest writing peer,
    converts a text note to a plain file, and every other peer follows
    without asking, through "Records In", causing the note's edit history and
    other peers' unsynced edits to it to be deleted (A1, A4). 06's rule that
    history goes only after every readable peer agrees to a snapshot doesn't
    cover this route. Your call: accept the loss (N86).
- **(Codex)** The identity map in .brainframe is read as unsigned SQLite rows,
  and `mergeIdentity` settles peer and clock claims with no membership check.
  - **→ T · .brainframe** (Medium, Open): File Sync Tools, or anyone who can
    write .brainframe through them, writes identity-map rows claiming any
    peer, causing the Peer to adopt, retire or convert notes on that claim
    (A1). Your call: whether NG1 covers this; if it does, NotApplicable, with
    a line in 01 saying so (N85).
- **(Codex)** Two honest edits can merge into a note over the 128 KiB ceiling.
  A 120 KiB note gets 5 KiB added on each of two peers while apart: both are
  125 KiB, the merge is 130 KiB. The ceiling design's Sync row says sync
  "Cannot deliver a text note over the ceiling".
  - **→ D · Peer** (High, Open): two members, or ADV5 on purpose, each add
    text to the same note while apart, through "Records In", causing the
    merged note to exceed the ceiling, and on a Pi the memory budget (A1). No
    adversary needed. Open: no rule says what happens to a merge over the
    ceiling.
- **(Codex)** Two file names that differ only by case, Unicode normalization
  or a trailing dot or space are different notes on Linux but one file on
  macOS or Windows.
  - **→ T · Engram Files** (High, Open): a member creates `A.md` and `a.md`,
    through "Records In", causing one note to overwrite the other on a
    case-insensitive filesystem (A1, A5). No adversary needed. Differs from
    T42: nothing leaves the engram. Your call: if your notes on filename
    collisions exist somewhere, point this entry at them (Claude and Codex
    didn't find any in 01, 06, 07 or docs/).
- **(Codex)** An address the Peer is given can point at its own network: a
  discovery reply or an invitation's "where to connect" naming loopback, a
  LAN-only service or a cloud metadata address.
  - **→ E · Peer** (Medium, Open): ADV10, through "Connection Attempts", or a
    hijacked invitation, through "Edits, Commands, Pairing", gives the Peer an
    address pointing at a service on the keeper's own network, causing the
    Peer to connect there on the attacker's behalf. Open: LAN peers are
    wanted, so "block private addresses" isn't the answer; which addresses a
    peer will connect to, and from what source, needs defining.
- **(Codex)** A compromised reading peer signs a record it isn't allowed to
  issue. 06 "Read Only Membership" records only reading, writing or blind, so
  "UI peer" isn't in the record, and a writing headless peer can sign the
  same membership record as a UI peer.
  - **→ E · Peer** (High, Open): a reading peer, or a writing headless peer,
    sends a membership or key record through "Records In", which the Peer
    accepts because its signature is valid, causing members to be added or
    removed by a peer not allowed to (A7). Needs a new ADV (N88). Your call:
    whether "UI peer" is a real permission or a convention (N85).
