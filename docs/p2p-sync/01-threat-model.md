# Sync threat model

- **Status:** draft
- **Author:** Michael J. Pedersen, assisted by Claude
- **Date:** 2026-10-19
- **Part of:** the [P2P sync sequence](README.md), document 1 of 7

## How to read this document

This document answers the first two of the Four Questions: *what are we
working on*, and *what can go wrong*. It ends with a list of security goals
(`G`). The later documents check a protocol against those goals and against
the threats (`T`) one ID at a time. The ID scheme and the terms used here are
in the [README](README.md).

## What we are working on

### What BrainFrame Solves

People ingest information (by reading things, listening to podcasts, watching
videos, etc), they make notes about the things they read, and then those notes
get lost or forgotten. BrainFrame provides the missing piece: It provides
persistent, durable links to the source of the information as part of the notes
themselves. This allows people to retain not just their knowledge, but also
where they learned it, thus helping them find the connections they've lost over
time.

Something unique about BrainFrame: The data the keeper maintains should be
usable in 50 years. All the files should still be visible, and readable. The
internal data (the sqlite databases, the metadata, the CRDT layers) may or may
not be usable within years, but the keeper's data should still be perfectly
usable. This means limiting support to file formats that will survive for that
long. Without any other information, the supported formats are chosen based on
how long they have already survived. If podcasts and video formats stabilize,
then BrainFrame will likely need to support them in future as well.

### What BrainFrame Is

BrainFrame is a second brain and an e-reader in one application. While it can't
provide a single media consumption experience (videos and podcasts are decidedly
out of scope at this time), it does provide a way to manage textual information.
This allows a single collection of files to include Markdown, PDFs, and ePUBs as
well as common graphical formats such as GIF, JPG, and PNG.

It is fully cross-platform, running on Windows, Linux, and macOS for the desktop
experience. For the mobile experience, it runs on Android, iOS, and iPadOS. The
Raspberry Pi is fully supported, running both with and without the Raspberry Pi
desktop. At time of writing, the code runs on a Raspberry Pi 4B with the desktop
environment, as well as on a Raspberry Pi 3B without the desktop environment and
capped at 512MB of RAM (to simulate using it on the Raspberry Pi Zero 2W). In
addition, a new hardware platform is intended for use with this, built from the
Raspberry Pi Zero 2W and an e-Ink display.

On platforms that can support it, pen and handwriting support will be provided.
This is likely to be restricted to Android tablets, iPads, and the e-Ink based
platform. These annotations will also need to be part of the CRDT layer, and
properly synced to multiple peers.

The application will provide peer to peer synchronization over the local
network, while also providing the ability for a headless peer to live outside
the local network. This functionality is the basis for keeping one engram in
sync across all of the peers in the ensemble.

The collection of files that are maintained and visible inside of BrainFrame are
called an engram. The primary file type is Markdown, and editing support for
this file type is provided inside of BrainFrame itself. In addition, BrainFrame
will provide highlighting and annotation support for the common graphics types,
as well as PDFs and ePUBs. All of these file types will have full viewer,
highlight, and annotation support, while only Markdown will have full edit
support.

BrainFrame also maintains a private folder inside the engram, named
`.brainframe`. This folder holds the data about the peers in this ensemble, as
well as engram level metadata. As it is part of the engram, it will travel with
the engram wherever the rest of the files go.

Finally, there is a database that lives outside of the engram that contains the
information for the conflict-free replicated data types that enable the merge
across peers to be automatic.

### What sync does

Sync keeps one engram the same on every peer that holds it. An edit made on one
peer reaches the others, and edits made on two peers at the same time are merged
rather than one overwriting the other.

BrainFrame does not have sync yet. Today, a person who wants an engram on two
devices puts the folder in a file-sync tool of their own (iCloud Drive,
Dropbox, Syncthing, git), and BrainFrame notices the files that change. Sync
built into BrainFrame replaces that tool for the people who want it, and it
exchanges the edit history, which a file-sync tool cannot do.

To accomplish the goals, sync has to move between peers:

- the **notes** themselves, as CRDT operations;
- the **documents** a person reads, as files;
- their **markup**: highlights, annotations, and handwriting;
- the **structure** of the engram: which notes exist, their paths, and what
  links to what;
- the **identity map**: the id of each note, and the name of each peer.
- the **public key**: the public key of each peer in the engram

#### File synchronization tools

Keepers will need to choose one mechanism or another, not both. If BrainFrame
can detect that a second sync method is in use, it must warn the keeper of the
potential problems, including the following:

- A lost or stolen device must be disabled in multiple places: the file sync
  service *and* BrainFrame.
  - The file sync service will provide a new copy of the file, BrainFrame will
    see the edits and treat them as local edits, and the edits will duplicate
    across the ensemble.
  - A removed peer can edit the document, and the file sync service will copy
    the results to another peer. That peer then will add and sign the edits and
    distribute them to the ensemble.
- The file sync service will carry the contents of the `.brainframe` folder in
  whole, potentially leaving artifacts like a sqlite journal file in place to
  create conflicts on other peers.

The protocol details for this section are in the [protocol document](06-brainframe-protocol.md#file-synchronization-tools).

### Why it is worth protecting

A second brain is a record of how one person thinks. That makes it worth more to
an attacker, and its loss worse for its keeper, than most collections of files:

- **It is personal by design.** People write in it what they write nowhere
  else: journals, health, money, relationships, half-formed ideas, work they
  have not shown anyone. The point of the app is that it is all in one place.
- **The whole says more than any part.** The links between notes, the tags,
  and the folder names map what a person cares about and how the parts of
  their life connect. Someone who reads none of the notes, but sees only
  their titles and links, still learns a great deal.
- **It remembers what was deleted.** The edit history is kept so that edits can
  be merged. Text a person deleted, because they regretted writing it, is still
  in that history (until at least the next snapshot), and sync carries the
  history to every peer.
- **What someone reads, and what they mark, is revealing too.** The
  documents in an engram, and the passages highlighted in them, say what a
  person is studying, worried about, or planning.
- **Its keeper relies on it as memory.** A note that was silently changed is
  worse than one that was lost, because the person trusts it and acts on it.
- **Sync spreads mistakes.** Without sync, a corrupted or deleted note is
  lost on one peer. With sync, it can be lost on every peer at once,
  including the one that would have been the backup. Sync therefore has to
  protect against damage as well as against reading.

### Scoping decisions

These have to be settled first. Every later section depends on the answers.

#### Who shares an engram?

An engram starts its existence on a single machine for a single keeper. Over its
lifetime, it is expected to grow to be shared on multiple devices owned by a
single keeper. The ultimate expansion is for the keeper to allow other people
(and their devices) to join the engram as keepers and peers. The initial scope
is small, but the ultimate scope is to allow the keeper to share with others.
BrainFrame does not guarantee the ability to remove the engrams from devices,
only to stop sharing new edits with specific peers.

#### Is there a server?

Only in the loosest sense of the word. A server, even one on the open internet,
is simply another peer. Since it's on the internet, or on a local NAS, it will
be a headless peer, but it is not a server in the traditional sense of the word.

#### Is there a service that can handle multiple keepers' engrams?

Eventually, yes. This is as close to an actual server as BrainFrame will ever
provide. This is also likely to be a paid service when it happens.

Notes about the service:

Ownership of an engram in the service is defined by an account identifier, such
as a GMail account or billing information. Any actions to be taken by an
administrator of the service must confirm ownership of that engram before
proceeding.

Ownership of an engram *outside* of the service is not a recognizable concept.
Every keeper effectively owns the copy of the engram stored on their devices. No
keeper is allowed to reach into another keeper's devices and remove the engram
from the other keeper.

#### Where does sync reach?

Sync will reach for local network first, and it will have the option of using a
hosted service on the open internet. When using something on the open internet,
it will need to have configuration options to ensure that BrainFrame can find
that peer.

#### What happens when a device is lost or stolen?

The peer can be removed from the membership list of the ensemble. This does not
remove the copy of the engram from that device. It only prevents getting new
history onto the peer. Removing existing history and notes would create the risk
of losing all of a keeper's notes, and that is an unacceptable risk.

#### Who is out of scope?

- On reading and writing peers, we will not attempt to defend against attackers
  who have access to the keeper's own account (or administrator access) on the
  local machine. They already have full access to the unencrypted documents
  being managed in BrainFrame, defending further against these attacks would be
  pointless. Instead, we will focus on defending against attacks on BrainFrame
  itself. This means preventing BrainFrame from being used in an escalation of
  privilege attack, as well as preventing attacks from providing unauthorized
  access to BrainFrame protected data (or any other data on the machine that
  BrainFrame could access).
- On blind peers (including the service), the goal is to have minimal knowledge
  of the history and data being stored. Everything should be fully encrypted
  using encryption that stays encrypted, even in the face of well equipped
  attackers, for decades. Potential attackers can gain access by gaining access
  to the underlying infrastructure, and the defense must be robust enough to
  prevent those attackers from learning about the documents being stored on
  behalf of the keeper(s). Some data will still be exposed, including the
  membership list, number of peers, their peerIDs, potentially their IP
  addresses, arrival times and sizes of edits, and how they're ordered relative
  to each other and any snapshots. Where possible, we need to reduce the risk of
  data exposure.
- Explicitly in scope: Using a stolen device to manipulate an engram before the
  proper keeper can remove the peer on the stolen device from that engram. This
  has a race condition, and the race exists *unless* membership changes are
  gated:
  - Attacker steals a device
  - Before the keeper of the device realizes the theft has occurred, the
    attacker removes all other peers from the engram.
  - When this happens, the proper keeper is locked out of the engram. On a
    self-hosted headless peer (regardless of type: reading, writing, or blind),
    the keeper can delete the peer's data from disk and create a new headless
    peer and engram set.
    - On a self-hosted blind peer, the plaintext of the keeper's files was never
      present, so deleting and recreating loses nothing from the keeper's peers.
    - On the service, tools must exist to allow administrators to delete an
      entire engram so the account owner can recreate it.
    - Additional side effect: Service administrators/operators are now an attack
      vector, and could cause an engram keeper to be forced to recreate their
      engram on the service. The attack models must account for this.

### Scope

This threat model is a comprehensive overview of the things that BrainFrame
needs to protect and the things it needs to protect against. It does *not*
include details of the protocol. That is discussed in [BrainFrame
protocol](06-brainframe-protocol.md). It does not compare how BrainFrame's
protections and threats compare to other programs.

This document does not list out the mitigations for any attacks that are
uncovered. If any were found during the creation of the document, they are
linked to their respective section in the [protocol](06-brainframe-protocol.md)
document.

BrainFrame is made up of many pieces, and this document does not cover all of
them. This document is focused on the ensemble, and maintaining the security of
the ensemble as a whole. As such, it covers the following items:

- The peer to peer synchronization, along with the network based attacks that
  can come from that
- Membership in the ensemble, along with how to track membership and remove
  peers from the ensemble
- Encryption keys and decryption keys, both symmetrical and asymmetric.
- The different types of peers participating in the ensemble, including UI
  peers, headless peers, blind peers, reading peers, and writing peers
- The service that will be built as a blind peer, offering internet hosting of
  an engram for the ensemble

In particular, it does not cover the following portions of the system:

- The Markdown editor
- The viewers for the different file types
- Application updates
- The operating system
- Any malware defense

All of these components are essential for the proper functioning and security of
BrainFrame, but they are outside the scope of this document. The assumption is
made that anything that is brought in from the network is being defended by the
synchronization layer working properly (to prevent buffer overruns, use after
free, and any other network based attacks).

Fully defending the markdown editor or file viewers is the sort of job that
entire companies are built around, as the process of detecting malware is (by
itself) a full-time job. Every attempt will be made to provide secure editors
and viewers, but ADV6 means that a hostile keeper finding a zero-day
vulnerability has an attack against the entire ensemble that cannot be
adequately defended against. This is no different from a trusted user being able
to download malware onto a fileserver, with all the same ramifications.

[Any-Sync Protocol](02-any-sync-protocol.md) covers the Any-Sync protocol (used
by AnyType), and [Any-Sync Fit](03-any-sync-fit.md) discusses how well the
Any-Sync protocol fits BrainFrame's needs.

[Syncthing Protocol](04-syncthing-protocol.md) covers the Syncthing protocol,
and [Syncthing Fit](05-syncthing-fit.md) discusses how well the Syncthing
protocol fits BrainFrame's needs. If Any-Sync is determined to be a good fit,
then Syncthing will not be evaluated.

### Data-flow diagram

<!-- dfd-mermaid:start -->
<!-- Generated: edit the model, then run tool/threat_model.dart mermaid. -->

#### BrainFrame Sync (level 0)

```mermaid
flowchart LR
  subgraph n0["An Ensemble"]
    n1(("Standalone Peer"))
    n2(("Blind Peer"))
    n3(("Member Peer"))
  end
  subgraph n4["Multiple Engram Hosting"]
    n5(("Hosted Sync Service"))
  end
  n6["Keeper"]
  n7["File Sync Tools"]
  n8["Legal System"]
  n9["Service Operator"]
  n10["Blind Peer Operator"]
  n11["Payment Processor"]
  n12["Keeper Email Provider"]
  n13["BrainFrame Email Provider"]
  n14["CI/CD System"]
  n15["Infrastructure Providers"]
  n16["Removed Peer"]
  n17["Any Network Host"]
  n18[("Cloud Storage Bucket")]
  n19[("Hosted Service External Cloud Backup")]
  n20[("Blind Peer N External Cloud Backup")]
  n21["Lower Privileged Application"]
  n22["Other Applications"]
  n1 <-->|"Backup/Restore"| n18
  n1 <-->|"Cross Machine Sync"| n7
  n10 <-->|"Operates"| n2
  n3 <-->|"Records"| n1
  n2 <-->|"Records"| n3
  n17 -->|"Attempts to Access"| n5
  n5 <-->|"Records"| n3
  n16 -->|"Records (Quarantined)"| n1
  n16 -->|"Records (Rejected)"| n2
  n17 <-->|"Attempts to Access"| n2
  n17 <-->|"Attempts to Access"| n1
  n11 -.->|"Communicates with keeper"| n12
  n6 <-.->|"Configures, Uses, Reports"| n7
  n5 <-->|"Subscriptions and Subscription Statuses"| n11
  n5 -->|"Notifies Keeper"| n13
  n9 <-->|"Manages, Reports"| n5
  n6 <-->|"Uses, Monitors"| n5
  n5 <-->|"Infrastructure, DNS, certificates"| n15
  n6 <-->|"Uses, Renders"| n1
  n6 <-.->|"Uses, Authenticates"| n12
  n13 <-.->|"Uses, Support"| n6
  n8 <-.->|"Makes Demands, Responds"| n9
  n9 <-.->|"Configuration Updates and Reporting"| n14
  n9 -.->|"Refunds, Disputes"| n11
  n5 <-->|"OIDC verification"| n12
  n6 <-.->|"Payment Information and Verification"| n11
  n9 <-.->|"Support Request, Ownership Confirmation"| n6
  n14 <-->|"Manages Configuration"| n5
  n16 -->|"Records (Rejected)"| n5
  n5 <-->|"Infrastructure Backup/Restore"| n19
  n20 <-->|"Keeper Data Backup/Restore"| n5
  n21 -->|"Attempts to access"| n1
  n22 <-->|"Arbitrary Reads/Writes"| n1
```

Notes on this diagram:

- Keeper, Standalone Peer, and Blind Peer, are all single items in this diagram,
  but in the real world are simply one of many. The diagram will not include
  duplicate entries for these items.

#### Standalone Peer

```mermaid
flowchart LR
  subgraph n0["Standalone Peer"]
    n1(("Peer"))
    n2[("Engram Files")]
    n3[(".brainframe")]
    n4[("app-data")]
    n5[("Encryption Keys")]
    n6[("Quarantine Zone")]
    n7(("Cloud Backup"))
    n8[("Cloud configuration")]
    n9[("Cloud credentials")]
  end
  n10["Keeper"]
  n11["File Sync Tools"]
  n12[("Cloud Storage Bucket")]
  n13(("Member Peers"))
  n14(("Joining Peer"))
  n15["Removed Peer"]
  n16["Any Network Host"]
  n17["Lower Privileged Application"]
  n18["Other Applications"]
  n1 -->|"Rendered Documents"| n2
  n2 -->|"File Scan"| n1
  n11 -->|"From other machines"| n2
  n1 -->|"Writes"| n3
  n3 -->|"Reads"| n1
  n1 -->|"Writes"| n4
  n4 -->|"Reads"| n1
  n5 -->|"Reads"| n1
  n1 -->|"Writes"| n6
  n6 -->|"Reads"| n1
  n2 -->|"Reads"| n7
  n2 -->|"To other machines"| n11
  n7 -->|"Writes"| n2
  n7 -->|"Writes"| n12
  n12 -->|"Reads"| n7
  n1 -->|"Writes"| n8
  n8 -->|"Reads"| n1
  n1 -->|"Writes"| n9
  n9 -->|"Reads"| n1
  n3 -->|"Reads"| n11
  n11 -->|"Writes"| n3
  n7 -->|"Writes"| n3
  n3 -->|"Reads"| n7
  n1 -->|"Writes"| n5
  n1 -->|"Records Out"| n13
  n1 -->|"Documents, Warnings, Pairings"| n10
  n14 -->|"Invitation Acceptance"| n1
  n1 -->|"Missing Records"| n14
  n15 -->|"Records"| n1
  n16 -->|"Connection Attempts"| n1
  n1 -->|"Discovery, Broadcast"| n16
  n10 -->|"Edits, Commands, Pairing"| n1
  n13 -->|"Records In"| n1
  n17 -->|"Attempts to access"| n1
  n18 <-->|"Arbitrary Reads/Writes"| n2
  n8 -->|"Reads"| n7
  n9 -->|"Reads"| n7
```

Notes on this diagram:

- "Other Applications" can read and write *everything* in *all* the stores in
  this diagram. Only one arrow is drawn, but the threat is against all.

#### Blind Peer

```mermaid
flowchart LR
  subgraph n0["Peer Storage"]
    n1[("Encrypted Data")]
    n2[("Unencrypted Metadata")]
    n3[("Iceberg catalog")]
  end
  subgraph n4["Blind Peer Application"]
    n5(("Blind Peer"))
    n6[("Key Pair")]
    n7[("Storage Configuration")]
    n8[("Storage Credentials")]
  end
  n9["Blind Peer Operator"]
  n10(("Member Peer"))
  n11(("Joining Peer"))
  n12["Any Network Host"]
  n13["Removed Peer"]
  n5 -->|"Writes"| n1
  n1 -->|"Reads"| n5
  n5 -->|"Writes"| n2
  n2 -->|"Reads"| n5
  n5 -->|"Writes"| n3
  n3 -->|"Reads"| n5
  n5 <-->|"Reads/Writes"| n6
  n7 -->|"Reads"| n5
  n8 -->|"Reads"| n5
  n9 -->|"Writes"| n8
  n10 -->|"Signed records Agreement records"| n5
  n12 -->|"Connection Attempts"| n5
  n11 -->|"Invitation acceptance"| n5
  n5 -->|"Missing records"| n11
  n5 -->|"Records the member does not have"| n10
  n9 -->|"Writes"| n7
  n9 -->|"Invitation"| n5
  n13 -->|"Records (rejected)"| n5
  n5 -->|"Discovery Broadcast"| n12
  n5 -->|"Peer ID, fingerprint, Alerts and Warnings"| n9
```

#### Hosted Sync Service: Keeper Accounts

```mermaid
flowchart LR
  subgraph n0["Hosted Sync Service Trusted Processes"]
    n1[("Billing and Matching")]
    n2[("Accounts")]
    n3[("Infrastructure Secret Store")]
    n4[("Usage records")]
  end
  subgraph n5["Exposed directly to internet *OR* contains user generated data"]
    n6(("Web Frontend"))
  end
  n7["Keeper N"]
  n8["BrainFrame Email Provider"]
  n9["Any Network Host"]
  n10["Keeper Email Provider"]
  n10 <-.->|"OIDC login and authorization"| n7
  n6 <-->|"Verify OIDC"| n10
  n9 -->|"Attempts to access"| n6
  n4 -->|"Reads"| n6
  n3 -->|"Reads Secrets"| n6
  n6 -->|"Registers engram, invitation"| n1
  n6 -->|"Verification and Recovery Email Requests"| n8
  n8 -.->|"Sends Verification and Recovery Emails"| n7
  n6 -->|"Usage reports, confirmations"| n7
  n7 -->|"Interaction requests"| n6
  n1 -->|"Provides Keeper Subscription Info"| n6
  n6 <-->|"Reads/Writes"| n2
```

Notes on this diagram:

- Keeper N, Member Peer N, Blind Peer N, and Blind Peer N Storage are all single
  items in this diagram, but in the real world are simply one of many. The
  diagram will not include duplicate entries for these items.
- Logging is drawn separately. Arrows from the processes here to Service Logs
  are in "Hosted Sync Service - Logging & Monitoring".
- Everything inside the boundary will be independent processes, but definitely
  inside the "safe" zone, protected by firewalls and ACLs.

#### Hosted Sync Service: Billing

```mermaid
flowchart LR
  subgraph n0["Hosted Sync Service Trusted Processes"]
    n1[("Billing and Matching")]
    n2(("Provisioning"))
    n3[("Infrastructure Secret Store")]
    n4(("Reconciliation"))
  end
  subgraph n5["Exposed directly to internet *OR* contains user generated data"]
    n6(("Web Frontend"))
    n7(("Payment Processor Webhook"))
  end
  n8["Keeper N"]
  n9["Payment Processor"]
  n10["Any Network Host"]
  n7 -->|"Saves Subscription"| n1
  n4 -->|"Requests Subscriptions (Bulk)"| n9
  n9 -->|"Bulk Subscription"| n4
  n9 -->|"Checkout session URL"| n6
  n9 -->|"Subscription events: created, renewed, failed, changed, cancelled, refunded"| n7
  n3 -->|"Secrets"| n7
  n6 -->|"Create checkout, change or cancel subscription"| n9
  n3 -->|"API Keys"| n4
  n1 -->|"Reads Subscriptions"| n4
  n4 -->|"Updates Subscriptions"| n1
  n4 -->|"Cancel Subscription"| n2
  n7 -->|"New subscription, plan changes"| n2
  n8 -.->|"Submits Payment Information"| n9
  n9 -.->|"Requests Payment Information"| n8
  n10 -->|"Attempts to access"| n7
```

Notes on this diagram:

- Keeper N, Member Peer N, Blind Peer N, and Blind Peer N Storage are all single
  items in this diagram, but in the real world are simply one of many. The
  diagram will not include duplicate entries for these items.
- Logging is drawn separately. Arrows from the processes here to Service Logs
  are in "Hosted Sync Service - Logging & Monitoring".
- Everything inside the boundary will be independent processes, but definitely
  inside the "safe" zone, protected by firewalls and ACLs.

#### Hosted Sync Service: Peer Hosting

```mermaid
flowchart LR
  subgraph n0["Hosted Sync Service Trusted Processes"]
    n1[("Billing and Matching")]
    n2(("Usage Metering"))
    n3[("Accounts")]
    n4(("Provisioning"))
    n5[("Infrastructure Secret Store")]
    n6[("Usage records")]
    n7[("Peer Secret Store")]
  end
  subgraph n8["Exposed directly to internet *OR* contains user generated data"]
    n9(("Blind Peer N"))
    n10[("Blind Peer N Storage")]
    n11(("Network Ingress"))
  end
  n12(("Member Peer N"))
  n13["Any Network Host"]
  n14["Removed Peer"]
  n15(("Joining Peer"))
  n13 -->|"Attempts to access"| n11
  n9 <-->|"Read/write"| n10
  n10 -->|"Reads disk usage"| n2
  n7 -->|"Reads TLS private key"| n11
  n9 -->|"Peer ID, public key, status"| n4
  n9 -->|"Sends network statistics"| n2
  n7 <-->|"storage credentials, key pairs"| n9
  n11 <-->|"Send/receive"| n9
  n12 <-->|"Send/receive"| n11
  n5 -->|"Reads"| n4
  n3 -->|"Account verified / suspended"| n4
  n1 -->|"Subscriptions, engram registrations, invitations"| n4
  n4 -->|"Records which blind peer serves which engram"| n1
  n4 -->|"Provisions with invitation, sets the keeper's quota state, tears down"| n9
  n7 -->|"Read-only storage credentials"| n2
  n2 -->|"Usage records writing"| n6
  n6 -->|"Per-engram Usage"| n4
  n14 -->|"Records (Rejected)"| n11
  n15 -->|"Invitation Acceptance"| n11
  n11 -->|"Missing Records"| n15
```

Notes on this diagram:

- Keeper N, Member Peer N, Blind Peer N, and Blind Peer N Storage are all single
  items in this diagram, but in the real world are simply one of many. The
  diagram will not include duplicate entries for these items.
- Logging is drawn separately. Arrows from the processes here to Service Logs
  are in "Hosted Sync Service - Logging & Monitoring".
- "Blind Peer N" does not guarantee a single process per peer. It is expected
  that this will be implemented as a single process. This means that code must
  enforce multi-tenancy properly, and not rely on running different
  containers/VMs to keep engrams separated from each other.
- This is the service's own implementation of a Blind Peer, not a copy of the
  Blind Peer diagram. Its flows are analyzed here.
- Everything inside the boundary will be independent processes, but definitely
  inside the "safe" zone, protected by firewalls and ACLs.

#### Hosted Sync Service: Service Operator

```mermaid
flowchart LR
  subgraph n0["Hosted Sync Service Trusted Processes"]
    n1[("Billing and Matching")]
    n2(("Admin Console"))
    n3[("Accounts")]
    n4(("Provisioning"))
    n5[("Usage records")]
    n6[("Peer Secret Store")]
  end
  subgraph n7["Exposed directly to internet *OR* contains user generated data"]
    n8[("Blind Peer N Storage")]
  end
  n9["Keeper N"]
  n10["Payment Processor"]
  n11["Service Operator"]
  n12["Legal System"]
  n11 -->|"Logs in, operates service"| n2
  n1 -->|"Review Subscription Status"| n2
  n8 -->|"Retrieves Peer Data"| n2
  n2 -->|"Suspend accounts, reset MFA"| n3
  n11 -.->|"Refunds, disputes"| n10
  n12 -.->|"Demands Keeper and Peer Data"| n11
  n11 -.->|"Provides Keeper and Peer Data"| n12
  n2 -->|"Update Status, Peer/Engram Deletion"| n4
  n6 -->|"Read-only storage credentials"| n2
  n5 -->|"Usage statistics"| n2
  n2 -->|"Reads logs, statistics, alerts, keeper and peer data (legal exports)"| n11
  n11 -.->|"Ownership confirmation"| n9
  n3 -->|"Matches Keepers, Peers, and Operator Credentials"| n2
  n9 -.->|"Support requests"| n11
```

Notes on this diagram:

- Keeper N, Member Peer N, Blind Peer N, and Blind Peer N Storage are all single
  items in this diagram, but in the real world are simply one of many. The
  diagram will not include duplicate entries for these items.
- Logging is drawn separately. Arrows from the processes here to Service Logs
  are in "Hosted Sync Service - Logging & Monitoring".
- Everything inside the boundary will be independent processes, but definitely
  inside the "safe" zone, protected by firewalls and ACLs.

#### Hosted Sync Service: Infrastructure

```mermaid
flowchart LR
  subgraph n0["Hosted Sync Service Trusted Processes"]
    n1[("Infrastructure Secret Store")]
    n2[("Peer Secret Store")]
    n3(("Deployment"))
    n4[("Terraform State")]
  end
  n5["Service Operator"]
  n6["CI/CD System"]
  n7["Infrastructure Providers"]
  n3 -->|"Writes"| n1
  n3 -->|"Writes"| n2
  n5 -.->|"Configures"| n6
  n7 <-->|"Infrastructure, DNS, certificates"| n3
  n3 -->|"Job logs"| n6
  n6 -->|"Secrets, code, configuration"| n3
  n3 <-->|"Reads/Writes"| n4
```

Notes on this diagram:

- Deployment deploys code, configuration, and secrets to every process in the
  service
- Everything inside the boundary will be independent processes, but definitely
  inside the "safe" zone, protected by firewalls and ACLs.

#### Hosted Sync Service: Logging & Monitoring

```mermaid
flowchart LR
  subgraph n0["Hosted Sync Service Trusted Processes"]
    n1(("Usage Metering"))
    n2(("Admin Console"))
    n3[("Service Logs")]
    n4(("Provisioning"))
    n5(("Retention"))
    n6(("Monitoring & Alerting"))
    n7(("Reconciliation"))
    n8(("Hosted Sync Infra Backup and Restore"))
    n9(("Blind Peer Backup and Restore"))
  end
  n10(("Blind Peer N"))
  n11(("Web Frontend"))
  n12(("Network Ingress"))
  n13(("Payment Processor Webhook"))
  n14["External Alerting"]
  n12 -->|"Network Ingress logging"| n3
  n10 -->|"Blind Peer logging"| n3
  n1 -->|"Usage logging"| n3
  n5 -->|"Deletes"| n3
  n3 -->|"Reads"| n6
  n11 -->|"Frontend Access logging"| n3
  n2 -->|"Admin Access logging"| n3
  n3 -->|"Reading service logs"| n2
  n5 -->|"Retention Auditing"| n3
  n13 -->|"Webhook Logging"| n3
  n7 -->|"Reconciliation Logging"| n3
  n3 -->|"Expired Entries"| n5
  n6 -->|"Sends alerts"| n2
  n4 -->|"Provisioning logging"| n3
  n9 -->|"Backup/Restore Logging"| n3
  n8 -->|"Backup/Restore Logging"| n3
  n6 -->|"Sends alerts"| n14
```

Notes on this diagram:

- Everything inside the boundary will be independent processes, but definitely
  inside the "safe" zone, protected by firewalls and ACLs.
- Everything outside the boundary will still be BrainFrame processes, but as
  they are exposed to the world *or* hold user created data, they are considered
  unsafe and need extra protections.

#### Hosted Sync Service: Backup and Restore

```mermaid
flowchart LR
  subgraph n0["Hosted Sync Service Trusted Processes"]
    n1[("Billing and Matching")]
    n2[("Accounts")]
    n3[("Infrastructure Secret Store")]
    n4[("Usage records")]
    n5[("Peer Secret Store")]
    n6[("Service Logs")]
    n7(("Retention"))
    n8[("Terraform State")]
    n9(("Blind Peer Backup and Restore"))
    n10(("Hosted Sync Infra Backup and Restore"))
    n11(("Provisioning"))
  end
  subgraph n12["Exposed directly to internet *OR* contains user generated data"]
    n13[("Blind Peer N Storage")]
  end
  n14[("Hosted Service External Cloud Backup")]
  n15[("Blind Peer N External Cloud Backup")]
  n16["Service Operator"]
  n3 -->|"Reads Secrets"| n7
  n7 <-->|"Reads, Deletes"| n14
  n7 <-->|"Reads/Deletes"| n15
  n11 -->|"Instructs"| n7
  n10 <-->|"Reads/Writes"| n14
  n9 <-->|"Reads/Writes"| n15
  n3 <-->|"Reads/Writes"| n10
  n6 <-->|"Reads/Writes"| n10
  n1 <-->|"Reads/Writes"| n10
  n4 <-->|"Reads/Writes"| n10
  n2 <-->|"Reads/Writes"| n10
  n8 <-->|"Reads/Writes"| n10
  n5 <-->|"Reads/Writes"| n10
  n16 <-->|"Monitors, Initiates Restore"| n10
  n16 <-->|"Monitors, Initiates Restore"| n9
  n5 <-->|"Reads/Writes"| n9
  n13 <-->|"Reads/Writes"| n9
```

Notes on this diagram:

- Keeper N, Member Peer N, Blind Peer N, and Blind Peer N Storage are all single
  items in this diagram, but in the real world are simply one of many. The
  diagram will not include duplicate entries for these items.
- Logging is drawn separately. Arrows from the processes here to Service Logs
  are in "Hosted Sync Service - Logging & Monitoring".
- Everything inside the boundary will be independent processes, but definitely
  inside the "safe" zone, protected by firewalls and ACLs.
- Blind Peer backup is protection against the entire Hosted Sync Service being
  destroyed, but does not replace the Keeper maintaining their own backups of
  their data. If their ensemble gets destroyed, the local blind peer will also
  see their data get destroyed, with no way to recover. Their own backups are
  required to protect against that situation.

Dotted arrows are out of scope. Each labelled group is a trust boundary.

<!-- dfd-mermaid:end -->

### Assets

| ID | Asset | Why it matters |
| --- | --- | --- |
| A1 | Keeper notes | This is what the user creates in BrainFrame itself, and their core reason for using the application |
| A2 | Keeper media | Data the user is storing/accessing via BrainFrame |
| A3 | Keeper annotations | Data the user creates but not plain text (such as pen highlights) |
| A4 | Sync data | Edit histories and membership lists and keys, things that allow sync to actually work and be useful |
| A5 | File names | Descriptive names that reveal what is being worked on |
| A6 | Folder names | Descriptive names that reveal the organization of a keeper's thinking |
| A7 | Membership Identity | (Required for the service, optional without) Who is participating in the ensemble |
| A8 | Timing Information | CRDT edit histories include Hybrid Logical Clocks that can reveal which peer was working on a document, along with how much and how long |
| A9 | Intra-Engram Links | How different notes are connected by the keeper |
| A10 | Keeper and operator account data | Used by hosted sync service to determine permitted actions |
| A11 | Login and session secrets | Used by hosted sync service to authenticate current sessions of keepers and operators |
| A12 | Subscription records | Links real identity to individual engrams on hosted sync service |
| A13 | Invitations and pairing records | Grants ensemble membership to other peers (and therefore other devices and/or keepers) |
| A14 | Storage credentials outside the hosted sync service | Grants access to encrypted data from peers. Data stored in cloud storage the peer does not control |
| A15 | Network identity (IP address, device name, peer id) | Ties use of an engram back to the device (and therefore the owner of the device) |
| A16 | Usage records | From hosted sync service, ties frequency and quantity of usage to specific peers. Allows traffic analysis |
| A17 | Service secrets | Private keys (TLS, per-engram blind peer key pairs), cloud storage keys able to delete all hosted data, and API keys for payments, email and login. Terraform state holds plain-text copies of all of them. |
| A18 | Quarantined records | Records from a removed peer that were generated before the removal, but arrived after the removal |

## What can go wrong

### Adversaries

| ID | Adversary | Can | Cannot |
| --- | --- | --- | --- |
| ADV1 | Remote Account Attackers | Can take over accounts (such as GMail); request the service to delete the engram | Decrypt data held on blind peer or the service |
| ADV2 | BrainFrame Service Account Attackers | Social engineer service administrators | Decrypt data held on the service |
| ADV3 | Service Administrators | Can delete any data | Decrypt data held on the service |
| ADV4 | Thief with a stolen device | Read what's on it, act as that writing peer until removed | Forge other peers' signatures; read anything after key rotation |
| ADV5 | Compromised writing peer | Make valid but malicious edits; submit membership records | Sign as other peers; escape removal |
| ADV6 | Hostile keeper | Remove other keepers; fork the engram | Delete anyone's local copy |
| ADV7 | Removed peer | Read what it already holds; sign with its old key | Get new keys; get edits outside the removal accepted |
| ADV8 | Compromised blind peer (host access) | See metadata; withhold, delay, or delete records | Read contents; forge records |
| ADV9 | Network attacker, on-path | See traffic and discovery broadcasts; drop or delay packets | Read encrypted content; forge signed records |
| ADV10 | Network attacker, off-path | Connect to peers ; flood them ; answer discovery as a fake peer | Get past signature checks |
| ADV11 | Lower-privileged app on the same device | Try to use BrainFrame to escalate privileges | Read the keeper's files (if the OS is sound) |
| ADV12 | Legal system | Require data held by a peer, especially the service; read all exposed metadata | Decrypt the data without decryption keys |
| ADV13 | Cloud Providers | Can access underlying systems, providing direct access to everything: Process memory, data stores, firewall rules, encryption keys, etc on hosted sync service | Read private encryption keys of remote peers, which denies them the ability to decrypt peer engram data |

### Assumptions

| ID | Assumption | If it is false |
| --- | --- | --- |
| AS1 | The OS of a keeper's device is not compromised | Attacker has full access to all keys, and can do anything inside the engram/ensemble |
| AS2 | Quality cryptography | Data on the blind peers and service is easily compromised, impersonation becomes possible |
| AS3 | Quality randomness | The keys used for the encryption will be easily found, compromising the encryption |
| AS4 | Keepers compare pairing codes | The keepers are susceptible to man in the middle attacks, compromising their security |
| AS5 | crdt_lf converges correctly | The data in a note can become irretrievable |
| AS6 | BrainFrame app is not compromised | A compromised version of BrainFrame subverts all expectations |
| AS7 | At least one honest writing UI peer remains | The ensemble is irretrievable, and must be recreated |
| AS8 | Keepers act on warnings | Failure to act on them results in unbounded edit-history growth, quarantines of lost data, and files going out of sync |
| AS9 | Private keys never leave their peer | Other devices/peers can impersonate one another |
| AS10 | Each OS account belongs to one keeper | A keeper can modify another keeper's engram, and no way to differentiate keepers |
| AS11 | Keepers keep backups outside of BrainFrame that BrainFrame cannot delete | Entire engram can be permanently lost to attacks on a device |
| AS12 | Keepers protect the cloud backup account | Engram data becomes accessible to an attacker |

### Threats

A summary table, then one subsection per threat with the details.

<!-- threats:start -->
<!-- Generated: edit the model, then run tool/threat_model.dart threats. -->

| ID | STRIDE / LINDDUN | Asset | Adversary | Summary |
| --- | --- | --- | --- | --- |
| T2 | Spoofing | A1–A9 | ADV4 | Thief pairs their own device as the keeper |
| T3 | Spoofing | A1 | Other Applications | Malware's edits are signed as the keeper's |
| T4 | Spoofing | A1 | ADV1 | File-sync account takeover signs edits as the keeper's |
| T5 | Spoofing | A1–A9 | ADV4 | Thief signs edits with the stolen device's keys |
| T6 | Spoofing | A1–A9 | Other Applications | Malware steals the peer's private key |
| T7 | Spoofing | A13 | ADV10 | Fake discovery answer poses as this peer to a joining peer |
| T8 | Spoofing | A1–A9, A14 | ADV1 | Taken-over cloud account reads or deletes backups |
| T9 | Spoofing | A1, A7 | ADV7 | Removed peer backdates edits |
| T10 | Spoofing | A1 | ADV7 | Removed peer reaches a peer that has not seen its removal |
| T11 | Spoofing | A1–A7 | ADV10 | Off-path attacker presents a member's peer ID |
| T12 | Spoofing | A1–A9, A7, A13 | ADV9 | Man in the middle during joining |
| T13 | Spoofing | A1–A9, A7, A13 | ADV1 | Hijacked email or chat swaps the joining fingerprint |
| T14 | Spoofing | A7 | — | Withdrawn invitee joins through a peer that missed the withdrawal |
| T15 | Denial of service | A18 | ADV7 | Removed peer floods the quarantine zone |
| T16 | Denial of service | — | ADV10 | Connection flood exhausts the peer |
| T17 | Tampering | A1 | ADV1 | Tampered cloud backup restored as the keeper's edits |
| T18 | Information disclosure | A15 | — | Discovery broadcast reveals device name and peer ID |
| T19 | Tampering | A1–A3, A9 | ADV5 | Malicious member encrypts the whole engram |
| T20 | Information disclosure | A1–A9 | Other Applications | Malware reads the encryption keys |
| T21 | Tampering | A1–A9 | Other Applications | Malware replaces the encryption keys |
| T22 | Information disclosure | A14, A1–A9 | Other Applications | Malware reads the cloud credentials |
| T23 | Tampering | A1–A9 | Other Applications | Malware changes the cloud configuration |
| T24 | Denial of service | — | Other Applications | Oversized or malformed local stores stop the peer |
| T25 | Elevation of privilege | — | ADV5 | Crafted records exploit the record parser |
| T26 | Denial of service | A1–A9 | ADV5 | Edits too costly to apply stop every peer |
| T27 | Elevation of privilege | A1–A9, A14 | — | Exploit pasted into a note spreads to every member |
| T28 | Tampering | A1 | ADV6 | Keeper distributes illegal content |
| T29 | Repudiation | — | ADV6 | Keeper denies adding content |
| T30 | Denial of service | A1, A7 | ADV9 | On-path attacker delays or drops records |
| T31 | Tampering | A1, A7 | ADV9 | On-path attacker modifies records |
| T32 | Tampering | A1, A7, A13 | ADV9, ADV10 | Replay of old signed records |
| T33 | Information disclosure | A7, A8, A15 | ADV9 | Traffic analysis of records |
| T34 | Tampering | A2, A1 | ADV5 | Skewed clock wins every tie-break |
| T35 | Information disclosure | A1–A9 | ADV1, ADV13 | Cloud backups are readable in the bucket |
| T36 | Information disclosure | A5 | — | --trace-scan writes note names to logs |
| T37 | Tampering | A7 | — | Restored backup brings back old membership or keys |
| T38 | Denial of service | A1–A9 | ADV5 | Flood of valid notes fills the disk |
| T39 | Elevation of privilege | A1, A18 | ADV7 | Keeper tricked into accepting quarantined edits |
| T40 | Information disclosure | A7, A13, A15 | — | Seen pairing code reveals ensemble details |
| T41 | Denial of service | — | ADV10 | Fake discovery answers exhaust the peer |
| T42 | Elevation of privilege | — | ADV5 | Path traversal writes outside the engram |
| T43 | Elevation of privilege | — | — | Writes follow a symlinked directory out of the engram |
| T44 | Denial of service | — | Other Applications | Note grows between size check and read |
| T45 | Spoofing | A7, A1–A9 | ADV4 | Thief removes every other peer |
| T46 | Spoofing | A1–A9, A14 | ADV4 | Thief redirects the cloud backups |
| T47 | Information disclosure | A1–A9 | ADV4 | Stolen device's cloud credentials open every past backup |
| T48 | Information disclosure | A1–A9, A14 | ADV11 | Key and credential files readable by other accounts |
| T49 | Tampering | A7, A1 | — | Torn writes corrupt membership or edit history |
| T50 | Spoofing | A1, A7 | — | Cloned peer: two devices with one peer ID |
| T51 | Spoofing | A7 | — | Peer chooses a misleading device name |
| T52 | Elevation of privilege | A18 | ADV7, ADV5 | Prompt fatigue |
| T53 | Tampering | A1, A18 | ADV7 | Quarantine view differs from what accepting applies |
| T54 | Repudiation | A18 | — | Accepting quarantined edits loses their authorship |
| T55 | Tampering | A1 | — | Re-anchoring diverges between peers |
| T56 | Tampering | A1–A9 | ADV5 | Cloud Backup copies a destroyed engram over good backups |
| T57 | Denial of service | A1–A9 | — | Cloud backups stop silently |
| T58 | Denial of service | A1–A9 | — | Only one peer backs up |
| T59 | Repudiation | A7, A18 | ADV4 | Keeper actions are not logged |
| T60 | Information disclosure | A7, A13, A15 | Any Network Host | Peer reveals information before authenticating a connection |
| T61 | Tampering | A1, A7 | ADV5, ADV9 | Protocol downgrade |
| T62 | Elevation of privilege | A1–A9, A13 | — | Crafted QR code or invitation exploits the parser |
| T63 | Information disclosure | A5, A13 | — | Lock-screen notifications reveal names or codes |
| T64 | Information disclosure | A4, A1–A9 | ADV1, ADV13 | OS backup copies the private keys off the device |
| T65 | Spoofing | A1 | — | Another account writes to a shared engram folder |
| T66 | Denial of service | A1–A9 | ADV13 | Cloud provider suspends or closes the backup account |
| T67 | Spoofing | A1–A9 | ADV4 | Borrowed unlocked device pairs a new peer |
| T68 | Spoofing | A1–A9 | ADV4 | Sold device keeps its ensemble membership |
| T69 | Information disclosure | A1, A4 | — | New member reads history from before it joined |
| T70 | Tampering | A1, A4 | ADV5 | Converting a note to a plain file deletes its history |
| T71 | Tampering | A1 | File Sync Tools | Unsigned identity-map rows decide note identity |
| T72 | Denial of service | A1 | ADV5 | Honest merge exceeds the note ceiling |
| T73 | Tampering | A1, A5 | — | File names that differ only by case collide |
| T74 | Elevation of privilege | — | ADV10 | Peer is pointed at its own network |
| T75 | Elevation of privilege | A7 | — | Reading or headless peer signs a membership record |

#### T2: Thief pairs their own device as the keeper

- Element: Keeper, on the Standalone Peer diagram
- Type: Spoofing
- Severity: High
- Status: Open

ADV4 pretends to be Keeper to Peer, through "Edits, Commands, Pairing", by
confirming pairing with a device of their own, causing ongoing access to the
engram (A1-A9) after the stolen device is removed.

#### T3: Malware's edits are signed as the keeper's

- Element: Keeper, on the Standalone Peer diagram
- Type: Spoofing
- Severity: High
- Status: Not applicable

Other Applications pretends to be Keeper to Peer, through "Arbitrary
Reads/Writes" and "File Scan", by writing data directly to Engram Files used by
Peer, causing it to be signed as the Keeper's edit and spread through "Records
Out" to every member, carrying malicious and possibly illegal content (A1, N80).

Mitigation: Accepted risk: see NG3. Keepers are expected to run their own
malware protection. Revisit before the hosted service launches (N80).

#### T4: File-sync account takeover signs edits as the keeper's

- Element: Keeper, on the Standalone Peer diagram
- Type: Spoofing
- Severity: High
- Status: Not applicable

ADV1 pretends to be Keeper to Peer, through "From Other Machines" and "File
Scan", by writing files into the Keeper's cloud-synced engram folder, causing
them to be signed as the Keeper's own edits and spread through "Records Out" to
every member (A1, N80).

Mitigation: Accepted risk: see NG1.

#### T5: Thief signs edits with the stolen device's keys

- Element: Peer, on the Standalone Peer diagram
- Type: Spoofing
- Severity: High
- Status: Open

ADV4 pretends to be Peer to Member Peers, through "Records Out", by using the
stolen device's own keys, causing malicious edits to be accepted and new edits
to be read until the keeper removes the device (A1–A9).

Mitigation: Partly mitigated: removal stops it (06, Removed peers), but the
window before removal remains.

#### T6: Malware steals the peer's private key

- Element: Peer, on the Standalone Peer diagram
- Type: Spoofing
- Severity: High
- Status: Not applicable

Other Applications pretends to be Peer to Member Peers, through "Records Out",
by reading the Peer's private key from Encryption Keys and signing records with
it from another machine, causing forged edits and membership changes that
continue after the keeper's device is cleaned (A1–A9).

Mitigation: Accepted risk: see NG3. Breaks AS9.

#### T7: Fake discovery answer poses as this peer to a joining peer

- Element: Peer, on the Standalone Peer diagram
- Type: Spoofing
- Severity: Medium
- Status: Mitigated

ADV10 pretends to be Peer to Joining Peer, through "Discovery, Broadcast", by
answering discovery with this peer's peer ID and device name, causing the
joining peer to connect to the attacker instead (A13).

Mitigation: The invitation is bound to key fingerprints exchanged between the
keepers (06, joining), and AS4.

#### T8: Taken-over cloud account reads or deletes backups

- Element: Cloud Backup, on the Standalone Peer diagram
- Type: Spoofing
- Severity: High
- Status: Open

ADV1 pretends to be Cloud Backup to Cloud Storage Bucket, through "Writes" and
"Reads", by using the keeper's taken-over cloud account, or credentials read
from Cloud credentials by Other Applications, causing the backed-up engram to be
read or the backups deleted (A1–A9, A14).

#### T9: Removed peer backdates edits

- Element: Member Peers, on the Standalone Peer diagram
- Type: Spoofing
- Severity: Low
- Status: Mitigated

ADV7 pretends to be a Member Peer to Peer, through "Records", by signing edit
records with its old key and backdating them to before its removal, causing
illegitimate edits to be accepted (A1, A7).

Mitigation: Edits from a removed peer are accepted only if their edit ID and
content hash are in the removal record (06, Removed peers), and timestamps are
never trusted (01, Clocks cannot be trusted).

#### T10: Removed peer reaches a peer that has not seen its removal

- Element: Member Peers, on the Standalone Peer diagram
- Type: Spoofing
- Severity: Medium
- Status: Open

ADV7 pretends to be a Member Peer to a Peer that has not yet received the
removal record, through "Records", by connecting to it while it is detached,
causing new edits to be accepted there and passed on later (A1). A peer restored
from an old backup is one way to become that peer.

Mitigation: Partly mitigated: every peer rejects edits outside the removal
record's set once it arrives (06, Removed peers). Open: new edits and keys the
detached peer sent before then stay sent.

#### T11: Off-path attacker presents a member's peer ID

- Element: Member Peers, on the Standalone Peer diagram
- Type: Spoofing
- Severity: Low
- Status: Mitigated

ADV10 pretends to be a Member Peer to Peer, through "Connection Attempts" and
"Records In", by presenting a member's peer ID, causing forged records to be
accepted (A1–A7).

Mitigation: Every record is signed, and ADV10 cannot pass signature checks
(AS2).

#### T12: Man in the middle during joining

- Element: Joining Peer, on the Standalone Peer diagram
- Type: Spoofing
- Severity: High
- Status: Mitigated

ADV9 pretends to be Joining Peer to Peer, and Peer to Joining Peer, through
"Invitation Acceptance", by putting its own key in place of each side's during
joining, causing its device to be admitted and given decryption keys (A1–A9, A7,
A13).

Mitigation: The invitation carries the key fingerprints the keepers exchanged
directly (06, joining), and AS4.

#### T13: Hijacked email or chat swaps the joining fingerprint

- Element: Joining Peer, on the Standalone Peer diagram
- Type: Spoofing
- Severity: High
- Status: Open

ADV1 pretends to be Joining Peer to the admitting Keeper, through "Edits,
Commands, Pairing" and then "Invitation Acceptance", by sending its own peer ID
and fingerprint through the joining keeper's taken-over email or chat account,
causing the attacker's device to be invited and admitted (A1–A9, A7, A13).

Mitigation: AS4 only helps if keepers compare codes over a channel the attacker
does not control.

#### T14: Withdrawn invitee joins through a peer that missed the withdrawal

- Element: Joining Peer, on the Standalone Peer diagram
- Type: Spoofing
- Severity: Medium
- Status: Open

A peer whose invitation was withdrawn pretends to be an invited Joining Peer to
a Peer that has not yet received the withdrawal, through "Invitation
Acceptance", by accepting the old invitation, causing it to be admitted there
(A7).

Mitigation: Partly mitigated: every peer rejects its records once the withdrawal
arrives (06, joining). Open: whatever it was sent before then stays sent.

#### T15: Removed peer floods the quarantine zone

- Element: Quarantine Zone, on the Standalone Peer diagram
- Type: Denial of service
- Severity: Medium
- Status: Open

ADV7 fills Quarantine Zone on a UI writing peer, through "Records" relayed by a
member that has not yet received the removal, by sending many records outside
the removal record's set, causing the disk to fill and a quarantine too large
for the keeper to review (A18).

Mitigation: 06 "Removed peers" quarantines these edits but sets no limit on how
many.

#### T16: Connection flood exhausts the peer

- Element: Peer, on the Standalone Peer diagram
- Type: Denial of service
- Severity: Medium
- Status: Open

ADV10 exhausts Peer, through "Connection Attempts", by opening many connections
that each force envelope parsing and signature checks, causing sync to stop and,
on the 448 MB Pi, the app to be killed.

Mitigation: Designed, not built: brainframe-sync docs/design/connection.md,
decision 9, limits unproved connections, handshake time and failed calls from
one address, and computes one handshake at a time. A caller takes a place and
starts its deadline before it waits for the handshake, so one slow caller can't
hold up the rest. An attacker with many addresses can still keep new connections
out; proved ones are unaffected.

#### T17: Tampered cloud backup restored as the keeper's edits

- Element: Cloud Storage Bucket, on the Standalone Peer diagram
- Type: Tampering
- Severity: High
- Status: Open

ADV1 tampers with Cloud Storage Bucket, through the keeper's taken-over cloud
account, by replacing backed-up files, causing Cloud Backup "Writes" to restore
them into Engram Files, where File Scan signs them as the keeper's edits and
sends them to every member (A1).

Mitigation: Nothing checks a restored file against what was backed up.

#### T18: Discovery broadcast reveals device name and peer ID

- Element: Discovery, Broadcast, on the Standalone Peer diagram
- Type: Information disclosure
- Severity: Low
- Status: Mitigated

Anyone on the local network reads the device name and peer ID, through
"Discovery, Broadcast", by listening to mDNS, causing the device, and so its
owner, to be tied to BrainFrame use (A15).

Mitigation: The announcement holds neither. It has a random name, replaced at
each start and network change (01, Discovery reveals that a device runs
BrainFrame).

#### T19: Malicious member encrypts the whole engram

- Element: Records In, on the Standalone Peer diagram
- Type: Tampering
- Severity: High
- Status: Open

ADV5 tampers with the engram, through "Records In", by making valid, signed
edits that replace every note with ciphertext, causing the engram to be
destroyed on every member (A1–A3, A9).

Mitigation: 01 "How to define a harmful edit?". Recovery depends on AS11
(backups outside BrainFrame).

#### T20: Malware reads the encryption keys

- Element: Encryption Keys, on the Standalone Peer diagram
- Type: Information disclosure
- Severity: High
- Status: Not applicable

Other Applications reads the private and symmetric keys, causing every engram
the peer belongs to to be readable, and the peer to be impersonated from another
machine (A1–A9).

Mitigation: Accepted risk: see NG3. Breaks AS9.

#### T21: Malware replaces the encryption keys

- Element: Encryption Keys, on the Standalone Peer diagram
- Type: Tampering
- Severity: High
- Status: Not applicable

Other Applications replaces the peer's keys with ones the attacker knows,
causing future edits to be readable by the attacker, or the peer to be rejected
by every member (A1–A9).

Mitigation: Accepted risk: see NG3.

#### T22: Malware reads the cloud credentials

- Element: Cloud credentials, on the Standalone Peer diagram
- Type: Information disclosure
- Severity: High
- Status: Not applicable

Other Applications reads the cloud credentials, causing the backups to be
readable and deletable from anywhere (A14, A1–A9).

Mitigation: Accepted risk: see NG3.

#### T23: Malware changes the cloud configuration

- Element: Cloud configuration, on the Standalone Peer diagram
- Type: Tampering
- Severity: High
- Status: Not applicable

Other Applications changes the bucket name or retention policy, causing backups
to go to the attacker or be deleted early (A1–A9).

Mitigation: Accepted risk: see NG3.

#### T24: Oversized or malformed local stores stop the peer

- Element: Peer, on the Standalone Peer diagram
- Type: Denial of service
- Severity: High
- Status: Open

Other Applications, or a file-sync conflict copy, writes oversized or malformed
data into app-data or .brainframe, through "Reads", causing the Peer to crash or
fail to start, worst on the Pi.

Mitigation: The malicious case is accepted under NG3, but the accidental case is
not: .brainframe is synced by file-sync tools, so the Peer has to treat its own
stores as untrusted input. Open: 01 "Peers must defend against pathological edit
history" covers edits received, not stores read at startup.

#### T25: Crafted records exploit the record parser

- Element: Peer, on the Standalone Peer diagram
- Type: Elevation of privilege
- Severity: High
- Status: Open

ADV5 sends crafted records through "Records In", exploiting a bug in the record
parser, causing code to run on every peer that receives them.

Mitigation: 06 "What about crafted malicious connections or payloads?".

#### T26: Edits too costly to apply stop every peer

- Element: Peer, on the Standalone Peer diagram
- Type: Denial of service
- Severity: High
- Status: Open

ADV5 sends valid edits that are too costly to apply, through "Records In",
causing every rendering peer to fail to start (A1–A9 unavailable).

Mitigation: 01 "How to define a harmful edit?".

#### T27: Exploit pasted into a note spreads to every member

- Element: Peer, on the Standalone Peer diagram
- Type: Elevation of privilege
- Severity: High
- Status: Not applicable

Another application puts content on the clipboard that exploits a bug in the
editor, and the keeper pastes it into a note. The pasted content is saved as an
edit and sent to every member, where the same bug runs it again when the note is
opened, so it spreads through the ensemble (A1–A9, A14).

Mitigation: Accepted risk: see NG4.

#### T28: Keeper distributes illegal content

- Element: Records Out, on the Standalone Peer diagram
- Type: Tampering
- Severity: High
- Status: Open

ADV6 adds illegal content, through "Records Out", by storing it in the engram,
causing every member and the hosted service to hold it (A1, N80).

Mitigation: The malware half is accepted under NG4. The illegal-content half
stays Open: NG4 decides that sync does not inspect content, not what happens
once illegal content is found, which is N80. The service-side half belongs to
the Peer Hosting pass.

#### T29: Keeper denies adding content

- Element: Keeper, on the Standalone Peer diagram
- Type: Repudiation
- Severity: High
- Status: Open

ADV6 denies adding the content.

Mitigation: Records are signed, but a signature proves which peer made an edit,
not which person: T3 and your ADV1 bullet are both ways an edit gets signed as
the keeper's when they didn't make it. This matters for N80 and counsel.

#### T30: On-path attacker delays or drops records

- Element: Records In, on the Standalone Peer diagram
- Type: Denial of service
- Severity: High
- Status: Open

ADV9 delays or drops records, through "Records In", by sitting between this peer
and its members, causing the peer to fall silently behind, and, when the dropped
record is a removal, a removed peer to keep syncing with it (A1, A7).

Mitigation: 06 "What about history attacks against blind peers?" names the same
attack through a blind peer, with no mitigation yet.

#### T31: On-path attacker modifies records

- Element: Records In, on the Standalone Peer diagram
- Type: Tampering
- Severity: Medium
- Status: Mitigated

ADV9 changes records in transit, through "Records In", causing forged edits or
membership changes (A1, A7).

Mitigation: Every record is signed and unsigned or altered records are rejected
(01 "Reading peers"), relying on AS2. A rejected record then becomes the
delay-or-drop threat (T30).

#### T32: Replay of old signed records

- Element: Records In, on the Standalone Peer diagram
- Type: Tampering
- Severity: High
- Status: Open

ADV9 or ADV10 re-sends an old, validly signed record, through "Records In", such
as an invitation acceptance after the invitation was withdrawn, or a membership
record that re-adds a removed peer, or a valid record from another document or
ensemble, which the library accepts because the change names neither, causing
access to be granted again or edits to land in the wrong note (A1, A7, A13).

Mitigation: 01 "Attacks on a blind peer" lists replay and cross-ensemble replay,
with no mitigation yet. Open: what a signature covers has to include the
ensemble, document, record type and the signer's membership.

#### T33: Traffic analysis of records

- Element: Records In, on the Standalone Peer diagram
- Type: Information disclosure
- Severity: Medium
- Status: Open

ADV9 watches record sizes, timing and endpoints, causing the number of devices,
how much and when each edits, and the document IDs to be exposed (A7, A8, A15).

Mitigation: 01 "What about metadata on blind peers?".

#### T34: Skewed clock wins every tie-break

- Element: Records In, on the Standalone Peer diagram
- Type: Tampering
- Severity: High
- Status: Open

ADV5, or a member with a badly set clock, sends edits stamped far in the future,
through "Records In", causing its version of every binary file to win
last-writer-wins and its text edits to sort ahead of everyone else's (A2, A1).

Mitigation: 06 "What about wildly skewed clocks?".

#### T35: Cloud backups are readable in the bucket

- Element: Cloud Storage Bucket, on the Standalone Peer diagram
- Type: Information disclosure
- Severity: High
- Status: Not applicable

ADV1, or ADV13 as the keeper's cloud provider, reads the backup directly,
causing the whole engram and .brainframe to be exposed (A1–A9). The edit history
is in app-data, which Cloud Backup does not read.

Mitigation: Accepted risk: see NG5 and AS12.

#### T36: --trace-scan writes note names to logs

- Element: Peer, on the Standalone Peer diagram
- Type: Information disclosure
- Severity: Low
- Status: Not applicable

The Peer writes note names to stderr when `--trace-scan` is passed, causing file
names to appear in logs (A5).

Mitigation: Accepted risk: the flag is opt-in, and the logs stay in the keeper's
account (AS10).

#### T37: Restored backup brings back old membership or keys

- Element: .brainframe, on the Standalone Peer diagram
- Type: Tampering
- Severity: Medium
- Status: Open

Cloud Backup "Writes" restores an old membership list or old keys, causing the
peer to act on a stale ensemble (A7).

Mitigation: Open: nothing detects a restore yet. Once detected, the keeper is
warned and offered to rejoin as a new peer (01 "Backup restoration"), and to
remove the old peer ID (06 "Backup restoration").

#### T38: Flood of valid notes fills the disk

- Element: Engram Files, on the Standalone Peer diagram
- Type: Denial of service
- Severity: Medium
- Status: Open

ADV5 sends thousands of valid notes at the size ceiling, through "Records In",
causing the disk to fill, worst on a Pi's SD card (A1–A9 unavailable).

Mitigation: 01 "How to define useful file size limits, record size limits,
etc?". 06 "Long Term Detached Peers" warns about growth, but limits nothing a
member sends.

#### T39: Keeper tricked into accepting quarantined edits

- Element: Peer, on the Standalone Peer diagram
- Type: Elevation of privilege
- Severity: Medium
- Status: Open

ADV7 gets the keeper to accept quarantined edits, through "Documents, Warnings,
Pairings" and "Edits, Commands, Pairing", causing them to be re-signed as this
peer's and sent to every member (A1, A18).

Mitigation: 06 "Removed peers" re-signs accepted edits, and AS8 covers acting on
warnings, not judging them well.

#### T40: Seen pairing code reveals ensemble details

- Element: Documents, Warnings, Pairings, on the Standalone Peer diagram
- Type: Information disclosure
- Severity: Low
- Status: Open

Someone who sees the code or QR learns the ensemble ID, the peer IDs and where
to connect (A7, A13, A15).

#### T41: Fake discovery answers exhaust the peer

- Element: Peer, on the Standalone Peer diagram
- Type: Denial of service
- Severity: Medium
- Status: Open

ADV10 answers discovery with many phantom peers, through "Connection Attempts",
causing sockets, CPU and RAM to be used up trying them, worst on the Pi.

Mitigation: Partly built. Discovery keeps at most 8 candidates from one address
and 64 in total (brainframe-sync docs/design/peer-discovery.md, decision 5).
Limits on calling them are designed, not built (docs/design/connection.md,
decision 9). This is outgoing, unlike the connection flood (T16), which is
incoming.

#### T42: Path traversal writes outside the engram

- Element: Peer, on the Standalone Peer diagram
- Type: Elevation of privilege
- Severity: High
- Status: Open

ADV5 sends a file record whose path holds `../`, an absolute path or a reserved
name, or `./.brainframe/…`, which passes the marker check and writes into
.brainframe, through "Records In", causing the Peer to write outside the engram,
overwriting the keeper's own files (.bashrc runs as the keeper next login).

Mitigation: Partly mitigated: FileSystemEngramStore rejects `..` and
backslashes. Open: the marker check has to run on the normalized path, and the
same paths can arrive through Cloud Backup "Writes" on a restore.

#### T43: Writes follow a symlinked directory out of the engram

- Element: Peer, on the Standalone Peer diagram
- Type: Elevation of privilege
- Severity: High
- Status: Open

A symlinked directory placed in Engram Files, by a restore, a file-sync tool or
Other Applications, makes a record arriving through "Records In" for `link/x`
write outside the engram, causing the keeper's own files to be overwritten.

Mitigation: Partly mitigated: File Scan lists with followLinks: false, so it
never sends a symlinked directory's files, and 06 sends only regular files.
Open: check that the real path stays inside the engram before every read and
write, including the time between the check and the open.

#### T44: Note grows between size check and read

- Element: Peer, on the Standalone Peer diagram
- Type: Denial of service
- Severity: Medium
- Status: Open

Other Applications, or a file-sync tool, grows a note (or swaps it for a symlink
or pipe) between the size check and the read, through "File Scan", causing the
Peer to read past the 128 KiB ceiling and be killed on the Pi.

Mitigation: The malicious case is NG3, but an ordinary save hits the same
window. Open: the read has to stop at the ceiling itself, not trust the earlier
`stat`.

#### T45: Thief removes every other peer

- Element: Keeper, on the Standalone Peer diagram
- Type: Spoofing
- Severity: High
- Status: Open

ADV4 pretends to be the keeper to the Peer, through "Edits, Commands, Pairing",
by issuing remove commands for every other peer, causing the keeper's other
devices to be cut off and the stolen device to become the ensemble (A7, A1–A9).

Mitigation: 01 lets any writing UI peer remove others; nothing slows or confirms
a mass removal.

#### T46: Thief redirects the cloud backups

- Element: Keeper, on the Standalone Peer diagram
- Type: Spoofing
- Severity: High
- Status: Open

ADV4 pretends to be the keeper to the Peer, through "Edits, Commands, Pairing",
by pointing Cloud configuration and Cloud credentials at the thief's own bucket,
causing every later backup to go to the thief, even after the device is returned
(A1–A9, A14).

Mitigation: Nothing tells the keeper the backup target changed.

#### T47: Stolen device's cloud credentials open every past backup

- Element: Cloud Storage Bucket, on the Standalone Peer diagram
- Type: Information disclosure
- Severity: High
- Status: Open

ADV4 reads every past backup, using the Cloud credentials on the stolen device,
causing the whole engram and its history to be exposed (A1–A9).

Mitigation: AS12 covers part of it, if protecting the account includes rotating
its keys after a loss. Open: whether BrainFrame prompts for that when a peer is
removed.

#### T48: Key and credential files readable by other accounts

- Element: Encryption Keys, on the Standalone Peer diagram
- Type: Information disclosure
- Severity: High
- Status: Open

ADV11 reads the private keys, cloud credentials or edit history, because
BrainFrame created them readable by other accounts, causing AS9 to break and the
engram to be readable (A1–A9, A14). Another person's account on the same device
can do the same.

Mitigation: ADV11's "Cannot: read the keeper's files" holds only if BrainFrame
sets these modes. Open: no file mode is documented. Android already keeps them
app-private.

#### T49: Torn writes corrupt membership or edit history

- Element: app-data, on the Standalone Peer diagram
- Type: Tampering
- Severity: Medium
- Status: Open

Power loss, worst on a Pi's SD card, leaves the membership list or edit history
half-written, causing the Peer to fail to start or to act on a damaged
membership list (A7, A1).

Mitigation: No adversary needed. Single files and SQLite writes are already
atomic. Open: changes that span stores are not: removal plus key rotation,
snapshot plus pruning, a conversion plus the catalog and identity map.
convertToPlainFile deletes the document's data before creating its replacement,
with no transaction around both.

#### T50: Cloned peer: two devices with one peer ID

- Element: Peer, on the Standalone Peer diagram
- Type: Spoofing
- Severity: Medium
- Status: Open

The keeper, or a restore onto a new machine, copies app-data and keys, so two
devices act as one Peer to Member Peers, through "Records Out", causing both to
issue the same edit IDs with different content, a conflict record each time, and
no way to tell the devices apart (A1, A7). Restoring an OS backup (Android Auto
Backup, iCloud, Time Machine) onto a new device is another route.

Mitigation: Breaks AS9 without any attacker. Open: 06 "Backup restoration"
covers an old peer coming back, not two at once.

#### T51: Peer chooses a misleading device name

- Element: Member Peers, on the Standalone Peer diagram
- Type: Spoofing
- Severity: Medium
- Status: Open

A joining or member peer pretends to be another device to the Keeper, through
"Documents, Warnings, Pairings", by choosing its own device name, causing the
keeper to remove the wrong peer, or to keep one they meant to remove (A7).

Mitigation: Device names are self-chosen and unauthenticated.

#### T52: Prompt fatigue

- Element: Peer, on the Standalone Peer diagram
- Type: Elevation of privilege
- Severity: Medium
- Status: Open

ADV7 or ADV5 floods the Keeper with quarantined edits or conflict prompts,
through "Documents, Warnings, Pairings", causing the keeper to accept edits
without reading them (A18).

Mitigation: AS4 and AS8 assume the keeper reads them. Open: no limit on prompts.
Pairing requests have no route: a joining keeper never requests an invitation
via BrainFrame (06, joining).

#### T53: Quarantine view differs from what accepting applies

- Element: Quarantine Zone, on the Standalone Peer diagram
- Type: Tampering
- Severity: High
- Status: Open

ADV7 crafts quarantined edits whose readable view differs from what applying
them does, through "Records", causing the keeper to accept content they never
saw (A1, A18).

Mitigation: The view has to be rendered from the same operations that accepting
applies.

#### T54: Accepting quarantined edits loses their authorship

- Element: Peer, on the Standalone Peer diagram
- Type: Repudiation
- Severity: Low
- Status: Open

Accepted edits are re-signed as this peer's, causing the ensemble to lose which
removed peer wrote them (A18).

Mitigation: Open: keep the original author's ID and signature with the re-signed
edit.

#### T55: Re-anchoring diverges between peers

- Element: Peer, on the Standalone Peer diagram
- Type: Tampering
- Severity: High
- Status: Open

A removal record makes every writing peer re-anchor the same surviving edits,
each as "a write of its own" (06), causing different peers to place the text
differently and the notes to diverge (A1).

Mitigation: Not covered by AS5: re-anchoring is BrainFrame's logic, not
crdt_lf's. Open: re-anchoring has to be deterministic, or done once by one peer.

#### T56: Cloud Backup copies a destroyed engram over good backups

- Element: Cloud Storage Bucket, on the Standalone Peer diagram
- Type: Tampering
- Severity: High
- Status: Open

ADV5, through valid edits, or ransomware (NG3), destroys the engram, and Cloud
Backup "Writes" copies the damaged files over the good backups, causing the only
recovery copy to be lost (A1–A9).

Mitigation: Object versioning helps only if the credential that writes the
backups cannot delete versions or shorten retention, and restore has to offer
older versions. Open: Cloud Backup holds delete-capable credentials, so it is
not the AS11 backup as worded.

#### T57: Cloud backups stop silently

- Element: Cloud Backup, on the Standalone Peer diagram
- Type: Denial of service
- Severity: High
- Status: Open

The bucket fills or the Cloud credentials expire, causing backups to stop while
the keeper believes they still have them, so a later loss can't be recovered
(A1–A9).

Mitigation: The failure has to reach the keeper through "Documents, Warnings,
Pairings".

#### T58: Only one peer backs up

- Element: Cloud Backup, on the Standalone Peer diagram
- Type: Denial of service
- Severity: Medium
- Status: Open

The one peer with backups configured is lost, removed or stops, causing the
ensemble to have no backups while the keeper's other devices show nothing wrong
(A1–A9).

Mitigation: Logging keeper actions to the ensemble (T59) is the proposed way for
other devices to notice.

#### T59: Keeper actions are not logged

- Element: Peer, on the Standalone Peer diagram
- Type: Repudiation
- Severity: Medium
- Status: Open

A keeper, or ADV4 acting as one, accepts quarantined edits or changes the backup
target, and the keeper's other devices are never told, causing the change to go
unnoticed (A7, A18). Membership changes are already signed by the approving peer
(06, Read Only Membership).

Mitigation: The log must carry the backup's status, never the Cloud credentials
(A14).

#### T60: Peer reveals information before authenticating a connection

- Element: Peer, on the Standalone Peer diagram
- Type: Information disclosure
- Severity: Medium
- Status: Open

Any Network Host connects, through "Connection Attempts", and reads what the
Peer sends before checking who it is, causing the ensemble ID, peer IDs or
member list to be exposed (A7, A13, A15).

Mitigation: Designed, not built: the caller must already know the key of the
peer it calls and proves its own first, and every refusal is the same silence
(brainframe-sync docs/design/connection.md, decision 4). Checking first also has
to stay cheap, or it becomes the connection flood (T16).

#### T61: Protocol downgrade

- Element: Connection Attempts, on the Standalone Peer diagram
- Type: Tampering
- Severity: High
- Status: Open

ADV5, or ADV9 rewriting the offer in transit, asks for an older protocol
version, causing the Peer to use weaker checks or cryptography (A1, A7).

Mitigation: Designed, not built: both ends mix the protocol version into the
handshake, so a changed offer makes it fail instead of choosing an older version
(brainframe-sync docs/design/connection.md, decision 4). How a member learns
that it needs an update is open (N116).

#### T62: Crafted QR code or invitation exploits the parser

- Element: Peer, on the Standalone Peer diagram
- Type: Elevation of privilege
- Severity: Low
- Status: Open

An attacker hands the keeper a crafted QR code or invitation, through "Edits,
Commands, Pairing", exploiting a bug in the invitation parser, causing code to
run in the Peer (A1–A9, A13).

Mitigation: Low: the keeper has to scan or paste it themselves. Open: no
validation rule for invitations is documented.

#### T63: Lock-screen notifications reveal names or codes

- Element: Documents, Warnings, Pairings, on the Standalone Peer diagram
- Type: Information disclosure
- Severity: Low
- Status: Open

Anyone who sees the locked phone reads note names or pairing codes in a
notification, causing them to be exposed (A5, A13).

Mitigation: Notifications have to say only that something needs attention.

#### T64: OS backup copies the private keys off the device

- Element: Encryption Keys, on the Standalone Peer diagram
- Type: Information disclosure
- Severity: High
- Status: Open

The OS backup service copies Encryption Keys and app-data to the keeper's cloud
account, causing the private keys to leave the peer without anyone deciding they
should, where ADV1 or ADV13 can read them (A4, A1–A9). Breaks AS9.

Mitigation: Open: the key and app-data folders have to be opted out of OS
backup. Android Auto Backup is on, because the manifest sets no allowBackup.
Windows is not a route: app-data is in the non-roaming LocalAppData.

#### T65: Another account writes to a shared engram folder

- Element: Keeper, on the Standalone Peer diagram
- Type: Spoofing
- Severity: Medium
- Status: Open

Another person's account on the same device pretends to be the Keeper to the
Peer, by writing to a shared Engram Files that "File Scan" reads, causing their
edits to be signed as this keeper's and sent to every member (A1). No malice
needed.

Mitigation: Open: the Peer could refuse, or warn about, an engram folder that
other accounts can write to. An administrator account belonging to someone else
is out of scope.

#### T66: Cloud provider suspends or closes the backup account

- Element: Cloud Storage Bucket, on the Standalone Peer diagram
- Type: Denial of service
- Severity: High
- Status: Open

ADV13, as the keeper's own cloud provider, suspends or closes the keeper's
account, for example after an automated policy flag, causing every backup to be
lost at once (A1–A9).

Mitigation: Partly mitigated: AS11, backups outside BrainFrame. NG5 calls these
backups the only way to recover.

#### T67: Borrowed unlocked device pairs a new peer

- Element: Keeper, on the Standalone Peer diagram
- Type: Spoofing
- Severity: High
- Status: Open

ADV4, as someone handed an unlocked device (a family member, a borrower, a
repair shop), pretends to be the Keeper to the Peer, through "Edits, Commands,
Pairing", by pairing a device of their own or changing the backup target, then
returning the device, causing access the keeper never thinks to revoke (A1–A9).
Differs from T2 and T46: there is no theft to notice.

Mitigation: Open: new pairings and backup-target changes should show on the
keeper's other devices (T59).

#### T68: Sold device keeps its ensemble membership

- Element: Peer, on the Standalone Peer diagram
- Type: Spoofing
- Severity: High
- Status: Open

ADV4, as the new owner of a device sold or recycled without being removed,
pretends to be the Peer to Member Peers, through "Records Out", using the keys
left on the device, causing ongoing access to the engram (A1–A9).

Mitigation: Open: there is no "leave this ensemble" step for retiring a device,
and Housekeeping's "clean up" deletes local data without removing the peer from
the ensemble.

#### T69: New member reads history from before it joined

- Element: Missing Records, on the Standalone Peer diagram
- Type: Information disclosure
- Severity: Medium
- Status: Open

A newly admitted readable peer receives, through "Missing Records" (Peer →
Joining Peer), every edit since the last snapshot and the keys to read them,
causing text deleted before it joined to be exposed (A1, A4).

Mitigation: Open: 01 has to say what a new member may read (06 "Joining", "Key
rotation process" keep old keys).

#### T70: Converting a note to a plain file deletes its history

- Element: app-data, on the Standalone Peer diagram
- Type: Tampering
- Severity: Medium
- Status: Open

ADV5, or an honest writing peer, converts a text note to a plain file, and every
other peer follows without asking, through "Records In", causing the note's edit
history and other peers' unsynced edits to it to be deleted (A1, A4).

Mitigation: Open: accepted in docs/design/note-size-ceiling.md (Decisions 3–4),
but 06's rule that history goes only after every readable peer agrees to a
snapshot does not cover this route.

#### T71: Unsigned identity-map rows decide note identity

- Element: .brainframe, on the Standalone Peer diagram
- Type: Tampering
- Severity: Medium
- Status: Open

File Sync Tools, or anyone who can write .brainframe through them, writes
identity-map rows claiming any peer, causing the Peer to adopt, retire or
convert notes on that claim (A1). The rows are unsigned, and mergeIdentity
applies no membership check.

Mitigation: Open: decide whether NG1 covers this; if it does, mark it accepted.

#### T72: Honest merge exceeds the note ceiling

- Element: Peer, on the Standalone Peer diagram
- Type: Denial of service
- Severity: High
- Status: Open

Two members, or ADV5 on purpose, each add text to the same note while apart,
through "Records In", causing the merged note to exceed the 128 KiB ceiling, and
on a Pi the memory budget (A1). A 120 KiB note with 5 KiB added on each of two
peers merges to 130 KiB. No adversary needed.

Mitigation: Open: the ceiling design says sync "Cannot deliver a text note over
the ceiling", which is not true for merges; no rule says what happens to one.

#### T73: File names that differ only by case collide

- Element: Engram Files, on the Standalone Peer diagram
- Type: Tampering
- Severity: High
- Status: Open

A member creates A.md and a.md, or names differing only by Unicode normalization
or a trailing dot or space, through "Records In", causing one note to overwrite
the other on a case-insensitive filesystem (A1, A5). No adversary needed.
Differs from T42: nothing leaves the engram.

Mitigation: Open: no portable naming rule or collision handling is defined.

#### T74: Peer is pointed at its own network

- Element: Peer, on the Standalone Peer diagram
- Type: Elevation of privilege
- Severity: Medium
- Status: Open

ADV10, through "Connection Attempts", or a hijacked invitation, through "Edits,
Commands, Pairing", gives the Peer an address pointing at loopback, a LAN-only
service or a cloud metadata address, causing the Peer to connect there on the
attacker's behalf.

Mitigation: Open: LAN peers are wanted, so blocking private addresses is not the
answer; which addresses a peer will connect to, and from what source, needs
defining.

#### T75: Reading or headless peer signs a membership record

- Element: Peer, on the Standalone Peer diagram
- Type: Elevation of privilege
- Severity: High
- Status: Open

A compromised reading peer, or a writing headless peer, sends a membership or
key record through "Records In", which the Peer accepts because its signature is
valid, causing members to be added or removed by a peer not allowed to (A7).

Mitigation: Open: 06 "Read Only Membership" records only reading, writing or
blind, so "UI peer" is not in the record; 06 needs a table of which roles may
originate which records.

<!-- threats:end -->

## What must hold

### Security goals

| ID | Goal | Defends against |
| --- | --- | --- |

### Non-goals

| ID | Non-goal | Why not |
| --- | --- | --- |
| NG1 | Do not protect against file-sync tools | Keepers may use this as a backup mechanism |
| NG2 | Do not protect the whole device and OS from attacks | This is impractical, and likely to conflict with keeper desires for how they manage their security |
| NG3 | Do not provide defense against malware | The keeper is expected to use other tools to defend against malware, such as MalwareBytes or Microsoft Defender or other tools |
| NG4 | Do not inspect or filter the content of the edits and files the sync layer carries | Content is end-to-end encrypted and blind peers cannot read it; whether content is safe to open is the editor's and viewers' job, which are out of scope of this document |
| NG5 | Do not encrypt cloud backups | They are the only way to recover if an ensemble is lost, and encrypted backups could become impossible to restore (machine-generated keys get lost, human memory is faulty) |

## Open questions

Questions raised during review that are not settled yet.

### Should some actions require a person to be physically present?

For example: pairing a new peer, removing one, or changing who can read an
engram, authorized by a tap on a hardware key rather than by anything a
compromised peer could do alone. An OpenPGP smart card (such as a YubiKey) is
one way to do it; FIDO2 is another, with wider support on phones. This is a
mechanism, so it is chosen in [document 6](06-brainframe-protocol.md). Here the
question is only whether the threat model asks for the property, and for which
actions.

We need to have a mechanism to prevent a stolen peer from taking over an
ensemble. Right now, as stated, any writing UI peer can remove any other peer.
We should provide options to the keeper to manage this, including the idea of
requiring something like a YubiKey or a passkey or a Fido2 key. Additionally,
removal and rejoining needs to be protected somehow.

### Attacks on a blind peer

- Related [open question](#how-to-define-a-harmful-edit)
- Related [open
  question](#how-to-define-useful-file-size-limits-record-size-limits-etc)

Blind peers are susceptible to attacks that can propagate to the entire
ensemble, and the consequences of those attacks can be more harmful to the
ensemble than to just one peer in the ensemble. Possible attacks include:

- Sending in extremely large individual edits
- Sending in millions of small edits
- Undecryptable garbage - an edit that provides everything *except* a valid
  payload
- Forced divergence - sending a blind peer one edit, while sending other peers a
  different edit with the same ID
- DDOS variant - opening connections and never completing signature
  verification, burning CPU cycles before letting the peer close the connection
- Eclipse - causing the blind peer to become a detached peer, and coercing
  communication only with the malicious actor
- Replay - re-sending an existing record (especially a membership record), and
  causing the blind peer to accept it and add it to the ensemble.
- Cross-ensemble replay - taking a record for one ensemble and submitting it to
  another ensemble.
- Noisy neighbor - One engram exhausts bandwith or storage on a shared system
- Free hosting - A keeper uses the encrypted storage to host illegal data (such
  as CSAM), which carries legal implications

This question can be closed when each of these threats is listed, along with
either mitigations or acceptance of the risks.

### How to define a harmful edit?

Related [open
question](#how-to-define-useful-file-size-limits-record-size-limits-etc).

Also related: [attacks on blind peers](#attacks-on-a-blind-peer).

An edit is harmful under a number of different circumstances, with the most
obvious one being the case where a future restart will actually be prevented due
to the system running out of memory or taking too long to consume the edit and
produce a meaningful result. Further research is needed to define the harmful
edit cases, and then provide the actual defense against them. Note that the same
definition of harmful edit must be applied to *all* peers, whether they are
running on a server with multiple terabytes of RAM or a single Raspberry Pi Zero
2W with 512MB of RAM. If the rules are allowed to differ based on the specs of
the machine running the rules, then divergent CRDT trees become possible, and
that is an unacceptable state.

### How long to keep history from before snapshots?

The history data for a given document can be valuable in the recovery from a
malicious actor. Multiple methods exist for keeping history *outside* of
BrainFrame. Among them:

- git (or another version control system)
- S3 (or other cloud storage), particularly with object versioning and lifecycle
  management
- Offline backup

These options provide a recovery path in the face of an attack or a mishap.

This open question is different: How long, after a snapshot is made, should
prior edit history be kept? Should a keeper be able to rewind history past a
snapshot? Keeping all history, forever, is not a viable option. CRDTs use a
large data structure to represent a small change (potentially as much as
500bytes for a single character). Keepers will be unwilling to use
multiple-terabyte storage systems to maintain gigabytes of their data, so a
decision must be made.

The reason this is a difficult decision is that, absent any other recovery
mechanism, this ability represents how long a keeper has to notice vandalism and
recover from it.

This question can be closed when that decision is made and documented, along
with any supporting rationale behind the decision.

### How to define useful file size limits, record size limits, etc?

This question has moved to the [protocol document](06-brainframe-protocol.md#how-to-define-useful-file-size-limits-record-size-limits-etc).

### What about metadata on blind peers?

With key management being in scope, and blind peers being a requirement, the
exposed metadata on a blind peer (especially as it relates to the service)
leaves attack surface, specifically the area of traffic analysis.

Related to the history, we need to list the metadata that is needed for blind
peers to function. A partial list of all metadata includes the following:

- account identifiers, such as an email address
- membership list
- peer count
- device count
- peerIDs
- document IDs
- links between edits and snapshots
- the timing of edits
- timing of arrivals of edits
- last seen edit ids from a given peer
- sizes of edits
- IP addresses of peers

This is only a partial list. When this question is resolved, the full list of
metadata must be known, and the list of what metadata is required for a
blind peer to function must also be known. Once the full list is known, we must
limit the usability of the metadata for an attacker. Potential mitigations
include:

- Padding edit sizes to always be a fixed size, and grouping edits into buckets
  with each at a fixed size to allow large edits.
- Batching or delaying distribution of edits to prevent arrival times revealing
  more than required
- Not exposing IP addresses to the blind peer for instance via relaying

Additional (related) question: Can we separate billing information on the
service somehow? While unlikely, we should explore this. We have to limit the
amount of data and bandwidth a given customer stores, and bill them
appropriately. The costs for storing and transmitting 50M per month are
noticeably different from storing and transmitting 50T per month. Somehow, we
have to track the individual customer usage, and (ideally) not expose that
information if an attacker gets access to the data. Again, we need to minimize
the connections and the exposed metadata as much as possible, and this paragraph
is about trying to make sure we do so.

Closing out this question requires knowing the full list of metadata, the full
list of metadata required for the blind peer, and mitigation strategies to
reduce the risks of exposure from a blind peer. It also requires having the list
of residual risk, including definitions of the risk and why this risk must
remain.

### What about history attacks against blind peers?

This question has moved to the [protocol document](06-brainframe-protocol.md#what-about-history-attacks-against-blind-peers).

### What about wildly skewed clocks?

This question has moved to the [protocol document](06-brainframe-protocol.md#what-about-wildly-skewed-clocks).

### What about crafted malicious connections or payloads?

This question has moved to the [protocol document](06-brainframe-protocol.md#what-about-crafted-malicious-connections-or-payloads).

## Settled in review

Decisions made in review, with the reasoning, so they are not argued again.

### Clocks cannot be trusted

No device's clock may be used to form the basis of a trust decision. Attackers
can manipulate their local clock, or submit edits where the hybrid logical clock
references timestamps that were not actually accurate. Most Raspberry Pi devices
do not have a hardware clock, and can become out of sync with internet clocks
easily. A desktop or laptop can get time from an untrusted source. Mobile
devices can have their time be manipulated by the keeper manually changing it,
or even just due to a misconfigured time server.

Clock times are not reliable, and cannot be used to determine an actual trust
relationship in any way. This has direct impacts on how to determine if a
removed peer has the ability to submit an edit to the ensemble, and is therefore
called out here.

For non-trust based choices, clocks are acceptable.

- CRDTs use Hybrid Logical Clocks. These are susceptible to attacks based on
  concurrent edits, but the risk here is that one peer will always win in a
  truly conflicting edit. A consequence of this is that a wildly skewed peer
  (decades ahead, for example) drags all other peers forward, effectively
  forcing the entire ensemble to use the new time for the HLC until everything
  catches up. This will devolve into using the counter portion of the HLC until
  the ensemble catches up. The risk of dragging is accepted *except* for counter
  exhaustion, which is described in the [open
  question](#what-about-wildly-skewed-clocks).
- Last writer wins for non-markdown files (PDF, JPG, etc). The same risk is true
  as for CRDTs, and this is known and accepted.

### Discovery reveals that a device runs BrainFrame

Sync looks for peers on the local network first (["Where does sync
reach?"](#where-does-sync-reach)), by announcing itself over mDNS. Anyone on that
network can read the announcement. It holds only what finding a peer needs:

- The service type, `_brainframe._tcp`, so peers recognize each other
- A random name, because mDNS requires a unique one. It is replaced each time
  discovery starts and each time the device changes network.
- The device's address and port, so peers can connect
- The version of the announcement format, so it can change later

It never includes the device name, peer ID, ensemble ID, engram name, a public
key, or the version of BrainFrame.

**Accepted:** a listener learns that a device at that address runs BrainFrame,
and when. A vaguer service name would hide little, because the source is public.

**Tracking.** Nothing in the announcement stays the same from one network to the
next. The device's hardware address, or a name its operating system announces,
may still identify it. BrainFrame can't prevent that.

**False answers.** Anyone on the network can answer, claiming to be a peer. An
answer is only a hint: a connection succeeds only with a peer that proves it
holds a member's key. Answers still cost work to try, which T41 covers.

The details are in brainframe-sync's [peer discovery
note](https://github.com/BrainFrameTech/brainframe-sync/blob/main/docs/design/peer-discovery.md).

### Membership listings

Any UI peer with writing permission is able to update the membership, either to
remove or add a peer. When it does so, it submits a membership record to the
ensemble recording it. *Only* the UI peer that actually performs the
admission/removal submits this record, never the peer being added or removed.
The intent is that a keeper with the correct permissions is always the
membership updater, and never a possibly stolen peer or malicious actor.

Note: A compromised writing peer can still submit a membership record. This is a
[known gap](#should-some-actions-require-a-person-to-be-physically-present).

Membership listings must be verified as coming from writing peers that were
present in the ensemble at the time of the membership listing or update.

Membership listings are the exception to the snapshot rules. They must be kept
indefinitely, as they determine what edits are valid, when they are valid, and
which peers are allowed to make the edits. As such, it is important to keep the
membership records as small as possible, while still keeping them complete. This
is the one record we cannot afford to lose from BrainFrame's internal data.
Because we cannot keep thousands (or more) edit IDs forever without consuming
unreasonable amounts of storage space, we should store the public keys and
associated peer IDs in a separate table.

### Reading peers

The membership list, coupled with key distribution and signatures, covers the
scenarios for reading or blind peers.

A given peer publishes a public key to the ensemble, and everything it does is
signed before it gets sent to another peer. Any unsigned items are rejected
during the synchronization process, protecting the receiving peer (and, in turn,
protecting the ensemble).

Blind peers can also use this mechanism to protect themselves. Using it, they
can reject writes from reading peers as well as reject any connections (and
any edits from those connections) from non-peers. One exception to the rejection
exists: When an invitation exists for a current non-peer, that connection is
allowed to propagate an invitation acceptance record.

The protocol details for this section are in the [protocol document](06-brainframe-protocol.md#read-only-membership).

### A blind peer can validate membership

A blind peer can validate that incoming connections and edits are from valid
writing peers. See [membership listing](#membership-listings) and [read-only
membership](#reading-peers).

What remains is how to have a blind peer reject a harmful action from a
malicious current peer, such as over-sized edits, flooding the ensemble, etc.
That is an [open question](#attacks-on-a-blind-peer).

### Edit histories and other records

All records that are coming into a given peer are validated against membership
listings. This includes edit histories, membership updates, file data, and
anything else that can possibly travel between peers. If an edit or membership
change or a snapshot was not generated by a writing peer that was considered a
writing peer at the time of the record generation, then it must be rejected and
never stored on the receiving peer. It is not stored, and not examined beyond
that check. Other records are accepted from any current member. The only
exception to this is an invitation acceptance record, which comes from a current
non-peer. As long as the acceptance is attached to a current (valid) invitation
record, the acceptance record is allowed to propagate. The two boundaries for a
given peer are when it joined the ensemble, and when it left the ensemble.

Edits from before the join are identical to the edits under [Removed
peers](#removed-peers) discussion of what happens to edits while a peer is not a
member of the ensemble, including raising conflict records.

Edits while it is already a member are considered valid.

The protocol details for this section are in the [protocol document](06-brainframe-protocol.md#edit-histories-and-other-records).

### Conflict records and agreement records

This section has moved to the [protocol document](06-brainframe-protocol.md#conflict-records-and-agreement-records).

### Removed peers

The keeper must be able to tell BrainFrame that a peer is removed from the
ensemble (lost, stolen, reformatted, whatever the reason), so that it will stop
tracking the peer, and therefore allow snapshots to occur without the peer. This
removed peer status must be able to travel to the rest of the ensemble as well,
so that other peers (including other keepers) will stop tracking when that
notification arrives. Some consequences of this decision:

- A keeper may remove a peer from the ensemble using a UI peer with writing
  permission. This prevents the use of a headless peer to remove another peer.
- On peer removal and rejoining:
  - A peer may get removed from the ensemble (lost/stolen device, dispute
    between keepers, etc).
    - Side effect: One keeper can remove another keeper from the ensemble
      entirely, and deliberately. The primary data, from the keeper's
      perspective, is unencrypted and unmanaged by BrainFrame. Deleting the
      `.brainframe` folder and re-adopting it from inside of BrainFrame will
      create a new engram, and allows the creation of a new ensemble without the
      other keeper being able to participate in any way. The original ensemble
      will still be intact, and a new ensemble with the same content (but with
      different document and peer IDs) will now exist. Because any keeper can
      always fork in this way, protecting a keeper from removal would not
      prevent one keeper from excluding another. It would only change which one
      of them forks. It is therefore not worth the complexity.
  - A peer may join again after having been removed from participating in the
    ensemble. It will be permitted to rejoin the ensemble by any writing peer.
    As this will require a keeper and UI to permit the rejoin, a headless peer
    has no technical ability to permit the rejoin. Only a UI peer can permit
    the rejoin.
  - The local edit history on the rejoining peer can experience data loss at
    this stage. The data loss possibility is not merely cosmetic: CRDT
    operations can be rejected by the ensemble, and those rejections can cause
    the rejoining peer to lose some of the rendered content when new edits
    or snapshots come to the rejoining peer. The data loss possibility is real
    and material to the keeper of the peer that is rejoining the ensemble.
  - The keeper will have to decide how to handle this scenario, on a
    file-by-file basis. Either new documents have to be made, or local edit
    history is lost. From a user experience perspective, this is less than
    ideal. However, it is still better than having indefinite edit history
    growth.
  - A removed peer must not be able to exploit this loophole: By communicating
    with a detached peer that has not yet received the updated membership list,
    a removed peer can submit edits to the ensemble. To prevent this, the
    following rules are followed:
    - The rules have moved to the [protocol document](06-brainframe-protocol.md#removed-peers).

The protocol details for this section are in the [protocol document](06-brainframe-protocol.md#removed-peers).

### Edits must form a DAG

This section has moved to the [protocol document](06-brainframe-protocol.md#edits-must-form-a-dag).

### What's encrypted?

The rendered notes are not kept encrypted at rest on the keeper's device. The
files will be kept as plain, unencrypted data outside of the `.brainframe`
folder. This is the desired state of the system, and allows us to hit our goal
of making the data usable for the next 50 years. Encryption is only in place
where it is needed to protect the keeper's privacy. For example, a service (as
defined in the [README](README.md#glossary)) keeps every engram's content and
edit history encrypted.

Data inside of the `.brainframe` folder will not be encrypted, *except* in the
case of a blind peer. A blind peer, as defined in the
[README](README.md#glossary), is expected to keep as much data as possible
encrypted in the `.brainframe` folder. The membership list can't be kept
encrypted and still validate membership in the ensemble. For other data that
can't be kept encrypted, see this [Scoping Decision](#who-is-out-of-scope).

The third location for data contains this peer's copy of the global edit history
for the engram across the ensemble back to the last snapshot, and this location
is not part of either the keeper's data *or* part of the `.brainframe` folder.
On reading and writing peers, encrypting this data does not make sense. An
attacker who has access to the keeper's account also has the ability to access
the decryption keys, resulting in a trivial attack to get that edit history. On
blind peers, the data for this location will be encrypted, preventing an
attacker from gaining anything more than the encrypted copy.

### Key management

The most painful consequence of having peer removal: Key management is now
confirmed to be in scope. When a peer gets removed, every remaining reading or
writing peer must now get a new key for receiving the data and decrypting it;
blind peers never receive a decryption key. This also means that, once a peer is
removed, it is not able to get the new key *nor* is it able to receive new data
from the engram.

The loss of access is only true after every peer has performed key rotation once
a peer is removed from the ensemble. Until that time, it is possible for a
removed peer to synchronize with a peer that has not been informed of the peer
removal.

An attacker who gains OS level access to a blind peer (or the service) will be
unable to read the data, but will still be able to review (and possibly modify)
the metadata. This specific attack area must be mitigated. See [blind-peer
metadata](#what-about-metadata-on-blind-peers) and
[history](#what-about-history-attacks-against-blind-peers) open questions.

### What a decryption key is and where it is stored

This section has moved to the [protocol document](06-brainframe-protocol.md#what-a-decryption-key-is-and-where-it-is-stored).

### Key rotation process

This section has moved to the [protocol document](06-brainframe-protocol.md#key-rotation-process).

### Peers must defend against pathological edit history

Any individual peer must have a way to reject edits that are harmful to peers
that are in the ensemble. See the open questions for this one: "How to define a
harmful edit". To clarify it:

- Any reading or writing peer that will render the output of the edit history
  must reject pathological edits.
- Any blind peer that is unable to read the contents of the edit history must
  not drop edits for being unreadable until a peer provides a new snapshot
  that allows it to discard edit history. It cannot provide defense for the
  other peers.

### Backup restoration

From the keeper's perspective, the only files that matter are the notes and
documents the keeper is maintaining. The `.brainframe` folder does not matter to
them. When a backup is performed, the `.brainframe` folder gets included
normally, and a restore of that folder will also include the `.brainframe`
folder. Depending on the scope of the restore, it could also include the third
data location, which includes the global edit history.

This introduces all of the same risks as in [file
synchronization](#file-synchronization-tools). If BrainFrame is able to detect
that such a file restore has occurred, it should warn the keeper, and offer to
rejoin the ensemble as a new peer.

The protocol details for this section are in the [protocol document](06-brainframe-protocol.md#backup-restoration).

### Long Term Detached Peers

When a peer is detached for a long time, it prevents other peers from performing
snapshots. This consumes resources, both in storage and in RAM usage when
rendering a document from the current edit history. This cost is unbounded
without constraints.

The protocol details for this section are in the [protocol document](06-brainframe-protocol.md#long-term-detached-peers).

### Snapshots require special handling

A snapshot covers the internal state of a given document, and is an integral
part of producing the output document. Especially in the case of a blind peer,
the system is vulnerable to a malicious actor. The malicious actor would be able
to submit a falsified snapshot that empties out a document without the handling
described below.

The protocol details for this section are in the [protocol document](06-brainframe-protocol.md#snapshots-require-special-handling).

### A fake ensemble is a fork

A compromised writing peer can create a fake membership list, with fake
signatures, and present those to a peer trying to join an ensemble. The joining
peer will be able to be tricked by this because a single peer controls the
joining, and making a joining peer talk to multiple peers just to join an
ensemble will result in the sync feature being unused, which means it will
protect nothing.

This scenario is, simply put, a fork. The admitting peer has created a new
ensemble that will simply not bring the new peer into the actual ensemble. The
attacker who has compromised the admitting peer will gain nothing more than the
ability to work with the joining peer just like any other peer in any other
ensemble.

Furthermore, the joining peer will quickly learn that it is not able to
communicate with the actual ensemble, just as the members of the actual ensemble
are unable to communicate with that joining peer. Edits will simply not be
transmitted, causing all involved keepers to figure out that something is wrong.

With all of this in mind, we accept this risk as a real attack, but with no
practical value.

### Changing membership type for a peer

No peer may change its own role, and only a writing UI peer may change the role
of another peer.

The protocol details for this section are in the [protocol document](06-brainframe-protocol.md#changing-membership-type-for-a-peer).

### Bootstrapping an ensemble

The primary problem for this bootstrapping record is verification: A joining
peer must be able to verify that this root record actually represents the
ensemble the joining peer is attempting to join. Using solutions like [Bitcoin
Improvement Proposal
39](https://github.com/bitcoin/bips/blob/master/bip-0039.mediawiki) (BIP-39)
will provide a mechanism, usable by humans, to communicate the fingerprint of
the bootstrapping record. Note that this fingerprint must always be at least 128
bits, though longer is acceptable. If BIP-39 is used, then that would mean 12
words.

The same mechanism can be used to provide the same security to the admitting
keeper that the peer joining is the intended joining peer.

The protocol details for this section are in the [protocol document](06-brainframe-protocol.md#bootstrapping-an-ensemble).

### Joining an ensemble, even for peers separated by hundreds of miles

This section has moved to the [protocol document](06-brainframe-protocol.md#joining-an-ensemble-even-for-peers-separated-by-hundreds-of-miles).

### Legal demands

The courts have the capability to compel the operator of the service to provide
copies of all data and metadata stored in the service on behalf of a given
keeper.

The service will be hosted in the United States of America. The specific state
is not yet determined, and will be subject to available hosting service
capabilities (AWS provides different locations from GCP, for example). This is
done to minimize conflicts for the operators of the service, who are also
expected to reside in the USA.

All legal requests will be subject to the laws of the USA, and abided by as
such. Any international legal requests will be followed as long as they do not
cause conflict with the laws of the USA.

Negative effects: Some countries (eg Russia) require service offerings to be
hosted within their country, and fully subject to their laws. Any such country,
once identified, will be placed on a geo-ip block list, prohibiting their users
from accessing the service.

Additionally, the digital sovereignty movement in Europe (and other countries)
will likely disagree and not use the service because of the dependence on
following USA laws. While this is unfortunate, it is expected and understood.
