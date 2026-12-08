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
<!-- Generated by tomermaid.py: edit the model, then rerun it. -->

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
  n9 -->|"Reads"| n7
  n3 -->|"Reads"| n11
  n11 -->|"Writes"| n3
  n8 -->|"Reads"| n7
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
  n5 -->|"Peer ID, fingerprint"| n9
  n13 -->|"Records (rejected)"| n5
  n5 -->|"Discovery Broadcast"| n12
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

### Threats

A summary table, then one subsection per threat with the details.

<!-- threats:start -->
<!-- Generated by tothreats.py: edit the model, then rerun it. -->

| ID | STRIDE / LINDDUN | Asset | Adversary | Summary |
| --- | --- | --- | --- | --- |
| T2 | Spoofing | A1–A9 | ADV4 | Thief pairs their own device as the keeper |
| T3 | Spoofing | A1 | Other Applications | Malware's edits are signed as the keeper's |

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

### What about metadata on a local network?

In ["Where does sync reach?"](#where-does-sync-reach),the use of the local
network as the first location for syncing is brought up.

This invites an information discovery attack: the local network will typically
use mDNS or a broadcast. Any listeners on the same network will find, at barest
minimum, a service that listens. Depending on the local network broadcast
method, this can then include that this is BrainFrame, the version of
BrainFrame, the peer ID, and even the device name.

We need to have the mechanisms known and mitigated as much as possible.

This question can be closed when the complete list of metadata that must be made
visible is known, along with the justifications for why that metadata must be
broadcast, and how it gets broadcast.

#### What about attacks after the broadcast?

A stable entity being announced (such as an engram ID, or a peer ID) allows an
attacker to track this device across networks. If any such information is
included in the broadcast, it must be strongly justified.

Anybody on that network can answer, claiming to be a peer. The public key
signatures and membership lists will deny access, but that still will use up
compute resources that should go to a legitimate peer.

This question can be closed when either mitigations have been defined, *or* when
the risks have been accepted as un-mitigatable (with stated reasons why they
can't be mitigated).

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
