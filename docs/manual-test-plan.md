# BrainFrame manual UI test plan

Automated tests (`flutter test`) prove behavior against a fake canvas. This
plan covers what they cannot see: real pixels on a real panel, real input
devices, platform chrome, accessibility services, and the timing of frames.
Hand it to yourself cold and follow the numbered steps — no thinking required.

- **Derived from code, not aspiration.** Every case below maps to a
  user-facing interaction that ships in `lib/` today (as of the current
  `main`). Roadmap features that are designed but not yet coded live in
  [Not yet testable](#not-yet-testable-the-frontier), with the reason each is
  out of reach — the reasons matter as much as the tests.
- **Keep it current.** The maintenance rule lives in [CLAUDE.md](../CLAUDE.md)
  under "Manual test plan": update this file in the same change as any
  user-facing UI change, so it stays in lockstep with the widgets it describes.

## How to read the matrix

The **columns** are the seven target platforms plus the two layout modes:

| Column | Meaning |
| --- | --- |
| **Win / Mac / Lin** | Windows, macOS, Linux desktop builds |
| **Android** | Android phone (small screen, touch) |
| **PixelTab** | Pixel Tablet / any large-screen Android (touch, often no keyboard) |
| **iOS** | iPhone or iPad |
| **Pi/eink** | Raspberry Pi with no desktop, via flutter-pi on a DRM/KMS display. The SPI e-ink panel is **not** this column — it needs a different embedder ([design](design/eink-embedder.md)), so panel-refresh verdicts here describe the app's behaviour, not the panel's |
| **Master-detail** | Wide layout: sidebar + reader side-by-side (window ≥ 720 px) |
| **Full-panel** | Narrow layout: reader fills the pane, sidebar is an off-canvas drawer (window < 720 px) |

**Modes are not a user toggle.** They are the same UI at two widths, chosen by
`_drawerBreakpoint = 720` in
[engram_browser.dart](../lib/engram/ui/engram_browser.dart#L26). A phone is
always full-panel; a desktop/tablet window is master-detail until you shrink it
past 720 px, then it becomes full-panel. So on desktop you test *both* modes by
resizing the window; on a phone only full-panel exists.

**Platform equivalence.** BrainFrame is one Flutter codebase; most interactions
are pixel-identical across platforms. Rather than copy the same recipe seven
times, each feature states the steps **once**, then a per-platform table gives a
verdict per column:

- **✓** — run the steps exactly as written.
- **✓ + note** — run the steps, but with the stated platform delta.
- **N/A — reason** — the feature does not apply here, and *why*. A surprising
  N/A (a feature that *should* work on a platform but is marked N/A) is a signal
  to investigate, not a finished answer.

**Cold-hands convention.** "Open a writable engram" means: launch the app, tap
the engram name in the sidebar footer (or the drawer footer on full-panel), and
pick a **non-read-only** engram (no lock icon). The recommended one for driving
this plan is the committed **Field Notebook** fixture (see Safety) — it is
varied enough to exercise every case. The two built-ins (tutorial, help) are
read-only and show no edit affordances — use them only where a case says
"read-only engram".

> **Safety (from `.claude/rules/visual-verification.md`).** The app reopens
> whatever engram it last used — which **may** be real notes, a throwaway, or a
> built-in. Don't assume; **check what's open** before you touch anything.
> For any destructive-flow case (rename, delete, move, new note), use the
> committed manual-testing fixture **Field Notebook** at
> [`test/fixtures/engram`](../test/fixtures/engram) — do **not** create a new
> engram for this, and never run these cases against real notes. Open it on
> desktop via the engram switcher → **Open folder…**, choosing that directory
> (it carries a `.brainframe` marker, so it adopts as-is). Reset it after any
> run with:
>
> ```bash
> git checkout -- test/fixtures/engram/ && git clean -fd test/fixtures/engram/
> ```
>
> Both halves are needed: `checkout` restores tracked files you edited or
> deleted, and `git clean -fd` removes **untracked** byproducts a test creates —
> folders you added, and the per-engram `.brainframe/settings.json` the app
> writes on the first settings change (e.g. a per-engram theme override, F19).
> `checkout` alone leaves those behind, so the next run starts from a poisoned
> state. (No `-x`, so nothing gitignored is touched.) On Android, copy the
> fixture to the device's shared storage
> (`adb push test/fixtures/engram /sdcard/Documents/FieldNotebook`) and open it
> with **Open folder…** once file access is granted (F39); reset it by pushing
> it again after deleting the copy. On iOS, copy the fixture into the Files
> app (**On My iPhone**, or iCloud Drive — AirDrop or a share from a Mac will
> do) and open it with **Open folder…** (F40); reset it by copying it again.
> On the Pi, where **Open folder…** isn't offered, create a scratch engram
> with **New engram** instead.

---

## Bug classes this plan hunts

Your architecture produces a specific bug profile. These five classes are woven
into the cases below and also run as dedicated sweeps in
[Bug-class deep-dives](#bug-class-deep-dives):

1. **Declarative-model trap** — a new widget description was built but the
   pixels did not actually change (or changed when they should not have).
   Flutter can rebuild without repainting, and repaint without a visible delta.
2. **E-ink push timing** — does the panel refresh on the deliberate action
   (page turn, pen lift, file open) and *not* on internal-only rebuilds? (Mostly
   frontier today — see the deep-dive and Not yet testable.)
3. **RTL geometry** — the master-detail sidebar flips side via `Directionality`;
   any refresh region or hit-test that assumes a left-anchored sidebar breaks.
4. **Semantics / accessibility** — screen reader, text scaling, high contrast,
   reduced motion, and bold-text via `MediaQuery`, per
   [.claude/rules/accessibility.md](../.claude/rules/accessibility.md).
5. **State survival across rebuild** — nothing lost on a rebuild that should
   persist (scroll offset, edit buffer, selection, divider width, collapse set).

---

## Shipped feature matrix

### F1 — Cold start & desktop window restore

**Steps:**

1. On desktop, resize and move the app window; then quit it.
2. Relaunch the app.
3. Observe the first frame and the settle.

**Expected:** a brief centered progress spinner, then the last-opened engram's
browser. On desktop the window returns to the **size** and **maximized** state
it had at quit; on X11 sessions (Windows, macOS, Linux/X11) it also returns to
its **position**. No flash of a wrong-sized window before restore.

> **Linux/Wayland caveat:** under Wayland the compositor owns window placement —
> the app can restore size and maximized state but **cannot** set position
> (`setPosition` is a no-op). Do **not** flag "position didn't restore" as a bug
> on Wayland; verify size + maximized only. Run the full position check under an
> X11 session.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ | ✓ + position restore only under **X11**; on **Wayland** size + maximized restore but position does **not** (compositor owns placement) — expected, not a bug | ✓ but **N/A** for window geometry — OS owns the window; only the spinner→engram start applies | same as Android | same as Android | ✓ for start-up; **N/A** for geometry — flutter-pi is a single fullscreen surface with no window plugin, so start-up skips the restore entirely (a crash here on `window_manager` is a regression) |

- **Master-detail / Full-panel:** start-up restores whichever mode the current
  width implies; it does not persist a mode.
- **State survival:** the *active engram* survives a restart (persisted via
  `setLastOpened`). Verify the same engram reopens, not the default built-in.
- **Declarative-trap probe:** confirm the spinner is actually replaced by
  content, not painted over by it — shrink the window during launch and confirm
  no ghost spinner remains behind the browser.

### F2 — Master-detail layout & resizable divider

**Steps:**

1. Open any engram in a window **wider than 720 px**.
2. Confirm the sidebar (file tree + footer) sits left, reader right, a thin
   divider between.
3. Drag the divider left and right. Release.
4. Drag it as far right as it goes, then as far left.
5. Quit and relaunch (same window size).

**Expected:** the divider drags smoothly; the sidebar never shrinks below its
floor nor grows enough to starve the reader (reader keeps ≥ 320 px). The chosen
width **persists** across relaunch. The reader fills the full pane height (no
short, vertically-centered block).

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ | ✓ | **N/A** — phone width is always < 720 px (full-panel only) | ✓ (drag by touch) | ✓ (iPad; N/A on iPhone < 720 px) | ✓ but discouraged — drag repaints continuously; see e-ink probe |

- **Full-panel:** N/A — there is no divider below 720 px.
- **Keyboard/AT operation (desktop, PixelTab-with-keyboard):** Tab to the
  divider, press **←/→**. Width nudges by 24 px per press and persists on
  release. A screen reader announces it as a slider with a width value.
- **State survival:** dragging the divider must **not** re-list the store —
  after a drag, the tree keeps its scroll offset and collapse state.
- **Declarative-trap probe:** while dragging, only the split should repaint —
  confirm the file tree above does not flicker/reload (it holds the engram's
  file list; a reload here is the bug).

### F3 — Full-panel layout, drawer & scrim

**Steps:**

1. Open an engram in a window **narrower than 720 px** (or on a phone).
2. Confirm the reader fills the pane and the app bar shows a **menu (☰)**
   button on the leading side.
3. Tap ☰. The sidebar slides in from the left over a dark scrim.
4. Tap a file in the drawer.
5. Reopen ☰, then tap the scrim (outside the drawer).

**Expected:** the drawer opens over a scrim; selecting a file opens it in the
reader **and closes the drawer**; tapping the scrim closes the drawer with no
selection change. With Reduce Motion on, the drawer appears/disappears
instantly (no slide/fade).

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ (shrink window < 720) | ✓ (shrink window) | ✓ (shrink window) | ✓ | ✓ (portrait / small window) | ✓ | ✓ — but the slide animation is why it must respect Reduce Motion |

- **Master-detail:** N/A — no menu button, no drawer above 720 px.
- **RTL probe:** in an RTL locale the menu button and the drawer must move to
  the **right** edge, and the scrim/slide geometry flip with them (see RTL
  deep-dive; currently frontier — no RTL locale ships).
- **Reduced-motion (a11y):** enable OS Reduce Motion → drawer transition
  duration is zero. This is also the e-ink code path.
- **State survival:** open a file, open ☰ again — the tree still shows the
  correct selected-file highlight and the same collapse state.

### F4 — File tree: folders, selection, horizontal scroll

**Steps:**

1. Open an engram that has folders and long file names.
2. Click a folder's disclosure triangle to collapse it; click again to expand.
3. Collapse a folder, quit, relaunch → confirm it is still collapsed.
4. Select a file with a very long name; scroll the tree horizontally to the end
   of the name.
5. Scroll the tree vertically past many rows.

**Expected:** folders toggle in place (all expanded by default); the collapsed
set **persists per engram** across relaunch; long names are reachable via a
horizontal scrollbar pinned to the sidebar edge; the selected file is
highlighted; vertical scroll is smooth over large trees.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ | ✓ | ✓ (open drawer first) | ✓ | ✓ | ✓ |

- **Both modes:** identical tree; in full-panel it lives in the drawer.
- **Declarative-trap probe (ink bleed):** hover or tap a row **wider than the
  sidebar** on a pointer platform — the highlight/splash must stay clipped to
  the tree viewport and **not** bleed across the reader. This is the exact bug
  the local `Material` surface in `_treeView` guards against.
- **A11y:** each row exposes `button: true` with a "File: …" / "Folder: …"
  label and expanded/selected state; folder rows announce expanded/collapsed.
  Row height never drops below 48 px even at large text scale.
- **State survival:** collapsing a folder must not lose the current file
  selection or the reader's scroll position.

### F5 — File selection opens the reader

**Steps:**

1. Open an engram.
2. Tap several different files in the tree.
3. Tap a file, scroll the reader down, tap another file, then tap back.

**Expected:** each tap swaps the reader to that file (breadcrumb updates to the
new path); a freshly opened file starts scrolled at the top, not at the
previous file's offset.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ | ✓ | ✓ (drawer closes on select) | ✓ | ✓ | ✓ |

- **Declarative-trap probe:** because the reader is keyed on `path`, switching
  files must actually re-read and repaint — confirm content changes, not just
  the breadcrumb. Rapidly tap A→B→A and confirm the final pixels are A's.
- **E-ink:** file open is a *deliberate* action → the panel should refresh here
  (frontier; see deep-dive).

### F6 — Markdown reader & intra-engram links

**Steps:**

1. Open a `.md` file that contains headings, lists, code, and a relative link
   to another file in the engram (e.g. `[other](sub/other.md)`).
2. Read the rendered output under the muted file-path breadcrumb.
3. Tap the relative link.
4. Open a `.txt` file.
5. Tap an external link (`https://…`) if present.

**Expected:** Markdown renders in a centered readable column (max 720 px);
tapping a relative link that resolves to an existing engram file navigates the
reader to it; `.txt` renders as formatted text (single newlines reflow — known);
external links do nothing (no external opener in this milestone); a link to a
missing file does nothing.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |

- **A11y:** rendered text is screen-reader readable; text is intentionally
  **not** selectable (avoids unlabeled long-press tap targets) — verify a
  long-press does nothing rather than selecting.
- **Text scaling:** raise OS font scale to max → the column reflows, nothing
  clips, headings and body both scale.
- **Declarative-trap probe:** navigate A→B via a link, then Back-select A in the
  tree — confirm A's content re-renders (not a stale B frame).

### F7 — Image viewer (fit / actual size)

**Steps:**

1. Open an image file (`.png/.jpg/.jpeg/.gif/.webp/.bmp`) — small and large.
2. On a large image, tap the fullscreen/expand button in the header.
3. Scroll the image in both axes.
4. Tap the button again to return to fit.
5. Switch to a different image while in actual-size mode.

**Expected:** default **fit-to-window** shows the whole image centered;
**actual-size** shows natural pixels with an always-visible scrollbar on each
axis; switching files resets to fit (you never land mid-scroll on a new,
differently-sized image).

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ (color images render grayscale on the panel) |

- **A11y:** the image exposes a generated semantic label (the filename); a
  decode failure shows the unreadable-file message.
- **State survival:** the fit/actual toggle is per-open-image; confirm it resets
  on file switch (the `didUpdateWidget` reset), not carried over.
- **Scrollbars visible without hover:** on touch/e-ink both scrollbars must be
  visible at rest (`thumbVisibility: true`).

### F8 — Unsupported-file placeholder

**Steps:**

1. Open a file whose type has no viewer yet (e.g. `.pdf`, `.epub`, `.docx`).

**Expected:** the shared breadcrumb header, then a centered "can't display this
format" message naming the file. No crash, no blank pane.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |

- This is the seam PDF/EPUB viewers replace — see Not yet testable.

### F9 — Markdown editor: Edit / Preview toggle

**Steps:**

1. Open a **writable** engram; select a `.md` file. It opens in **Edit** mode.
2. Confirm the title bar shows a **magnifying glass** (F27) left of Help, and
   the header under it shows the save-status chip and an **Edit/Preview**
   segmented control on one row, with the file-path breadcrumb on its own line
   beneath them.
3. Type a new heading in the source.
4. Switch to **Preview**.
5. Switch back to **Edit**.

**Expected:** Edit shows a monospace source field; Preview renders the current
content (including the just-typed heading, because toggling to Preview flushes
first); switching back to Edit shows the in-progress buffer, not the on-open
snapshot.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ | ✓ | ✓ (on-screen keyboard) | ✓ | ✓ | ✓ but see e-ink editor open item — live keystrokes are the unsolved panel case |

- **Read-only engram:** N/A — a built-in engram shows the reader with **no**
  toggle, no chip and no magnifying glass in the title bar (verify the absence
  explicitly; F17 checks chrome).
- **Narrow screen / soft keyboard:** on a phone, open a note several folders
  deep with a long name, type a character (the chip reads **Unsaved changes**,
  its longest label), and bring up the on-screen keyboard. The breadcrumb stays
  **one line**, clipped at the right edge — never wrapped, never one character
  per line; the chip and the whole Edit/Preview toggle fit on their row (the
  chip's label may shorten with an ellipsis before the toggle is cut off); and
  the lines being typed stay visible above the keyboard.
- **Declarative-trap probe:** toggle Edit→Preview→Edit without typing — the
  editor must show the same text each time (buffer is source of truth), and
  Preview must reflect the last edit, not a cached render.
- **A11y:** the source field exposes `textField: true` with a label; text scale
  and bold-text apply; the caret does not blink-fade under Reduce Motion.

### F10 — Save pipeline: autosave, chip, Ctrl/Cmd+S, flush points

**Steps:**

1. In a writable `.md` file (Edit mode), type a character. Watch the chip.
2. Stop typing and wait ~5 s. Watch the chip.
3. Type continuously for > 30 s without pausing. Watch the chip.
4. Type, then immediately press **Ctrl+S** (Windows/Linux/Pi) or **Cmd+S**
   (macOS/iOS with a keyboard). Watch the chip.
5. Type, then **select a different file** without saving; reopen the first.
6. Type, then click **outside** the editor (focus loss).
   - **6b (desktop):** type, then *within the 5 s debounce* switch to another
     application's window (Alt+Tab / Cmd+Tab) so BrainFrame stays visible but
     loses window focus. Watch the chip, then check the file on disk.
7. Type, then background/quit the app; relaunch and reopen the file.
8. Edit text, then edit it **back** to the original.
9. **Desktop exit (no lifecycle warning):** type a character and, *within the
   5 s debounce*, quit with **File ▸ Quit** / **Ctrl+Q** (Cmd+Q on macOS).
   Repeat using the window's own **close button**. Relaunch and reopen the file.
10. **Edit ▸ quit ▸ reopen, with history:** in a **filesystem** engram, edit a
    note and let it save. Quit the app fully, relaunch, reopen the same note.
11. Repeat step 10 in a **built-in (read-only)** engram's note — expect the
    editor to be unavailable there, which is the point: nothing to save.

**Expected:**

- Chip goes `unsaved` on first edit; after ~5 s idle it goes `saving`→`saved`.
- During a > 30 s unbroken burst it still checkpoints (`saving`→`saved`) at
  least once (the max-wait cap).
- Ctrl/Cmd+S writes immediately (`saving`→`saved`); the chip is itself a
  tappable "save now" when `unsaved`/`error`.
- Switching files flushes the outgoing file first — the edit is on disk when you
  return; nothing stranded.
- Focus loss and app pause/detach both flush — and so does losing the
  **window** (step 6b): the chip goes `saving`→`saved` on the switch, not 5 s
  later, and the file on disk already holds the keystroke. A desktop app gets
  only `inactive` for that, and the reason it must flush on it is a second
  BrainFrame over the same folder: its resume scan runs the instant it is
  focused, and before this it read the folder from before your edit.
- Editing back to the original returns the chip to `saved` and cancels any
  pending write.
- **Both desktop exits write first.** The keystroke from step 9 is on disk after
  the relaunch — a desktop app gets no pause/detach event, so the close path
  flushes explicitly. Quit and the window's close button share one path, so
  neither can lose the last few characters.
- After each save, confirm the **on-disk** file changed (open it outside the
  app).
- **Step 10 — the file is now a projection, and it must not look like it.** As
  of CRDT step 9 a save no longer writes the buffer straight to disk: it becomes
  operations on the note's document, and the file is rewritten from the result.
  Every expectation above must hold exactly as it did before — same bytes, same
  chip transitions, same flush points. The content after the relaunch is the
  content you typed, byte for byte. **Any difference you can see is a defect**,
  including a changed byte count, a stray blank line, or reordered frontmatter.
- **Step 10 — line endings are normalized to LF.** A note that was CRLF on disk
  will come back LF after its first save through the editor — and, since the
  scan adopted it (F30), was most likely LF already, because adoption
  converts the whole folder in one sweep. Either way it *is* expected
  (Decision 10): confirm it once, then do not report it. On Windows, check
  with an editor that shows line endings rather than by eye.
- **Step 10 — a second engram must not be affected.** Switch engrams, edit a
  note there, switch back. Both notes keep their own content: each engram has
  its own op-log, and switching closes one before opening the other.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ (Cmd+S) | ✓ | ✓ + **N/A** for the keyboard save unless a HW keyboard is attached — tap the chip instead | ✓ (HW keyboard optional) | ✓ (Cmd+S with keyboard; else tap chip) | ✓ but keystroke feedback is the unsolved e-ink case; step 9 has no close button and no window to close — Quit flushes and then ends the process directly, so the keystroke must still be on disk |

- **Error path:** if a write fails, the chip shows `error` and the buffer stays
  dirty for retry — hard to force manually; note it as an inspection point.
- **State survival:** the edit buffer must survive Edit↔Preview and a divider
  drag without loss; a file switch must not cross-write content onto the wrong
  file (type in A, switch to B fast — B must never get A's text).
- **E-ink:** the save-status chip changes only on discrete state transitions
  (good for the panel); the *live editor* is the open item.

### F11 — New note / new folder (H1 seed)

> Field Notebook fixture only; reset afterward with checkout + clean (see Safety).

**Steps:**

1. In a writable engram, tap **new-note** (note-add icon) in the sidebar header.
2. Enter a name; confirm **Create**.
3. Tap **new-folder** (folder icon); enter a name; **Create**.
4. Open a folder row's **⋯** menu → **New note** (and **New folder**) *inside*
   that folder.
5. Create a second note with the **same name** as an existing one.
6. **Target folder:** select a file that lives **inside a folder**, then use the
   sidebar's **new-note** button (or **Ctrl/Cmd+N**, F24). Then select a file at
   the **root** and repeat.

**Expected:** the new note opens in **Edit** mode, pre-seeded with an
`# H1` derived from the filename (`the-beginning` → `# The Beginning`); the new
folder appears in the tree even while empty; row-menu creation nests inside the
folder; a name collision is auto-resolved ("Name", "Name 2") rather than
overwriting; the tree refreshes to show the new item and selects the new note.
Step 6: creation lands **beside the open file** — inside that file's folder, and
at the root when a root file is open. (The tree selects files, not folders, so
an **empty** folder is targeted through its own ⋯ menu — step 4.)

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ | ✓ | ✓ (header/⋯ in drawer) | ✓ | ✓ | ✓ |

- **Read-only engram:** N/A — no header actions, no ⋯ column (F17).
- **A11y:** the name dialog is `AlertDialog.adaptive` (Cupertino on Apple);
  field autofocuses; keyboard "done"/submit creates.
- **State survival:** after creation the tree re-lists but must **keep** other
  folders' collapse state.

### F12 — Rename (file / folder)

> Field Notebook fixture only; reset afterward with checkout + clean (see Safety).

**Steps:**

1. Open a file so it is the current selection.
2. On that file's row, open **⋯ → Rename**; change the name; confirm.
3. Rename a **folder** that contains the currently-open file.
4. Rename a file to a name that already exists in the folder.

**Expected:** a file keeps its extension (you edit only the stem); the open
file stays selected under its **new** path (breadcrumb updates); renaming a
parent folder remaps the open file's path so it stays selected; a collision is
auto-numbered; renaming to the identical name is a no-op.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |

- **State survival:** the selection/breadcrumb must follow the rename; verify
  the reader still shows the same content, now at the new path.

### F13 — Delete with confirmation (file / folder)

> Field Notebook fixture only; reset afterward with checkout + clean (see Safety).

**Steps:**

1. On a file row, **⋯ → Delete**. Read the confirm dialog; **Cancel**.
2. Repeat and **Delete** for real.
3. Delete the folder that contains the currently-open file (confirm).

**Expected:** deletion always asks first (naming the item); Cancel changes
nothing; confirming removes the file (or the folder and everything in it); if
the open file was deleted (directly or inside a deleted folder), the reader
falls back to a sensible default (welcome/index/README, else first file), not a
broken/blank pane.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |

- **A11y:** the destructive action is colored as error; dialog is adaptive.
- **Declarative-trap probe:** after deleting the open file, confirm the reader
  actually repaints to the fallback file — not a stale frame of the deleted one.

### F14 — Move via folder picker

> Field Notebook fixture only; reset afterward with checkout + clean (see Safety).

**Steps:**

1. On a file row, **⋯ → Move**. A folder-picker dialog lists destination
   folders (and root, when the item is not already at root).
2. Tap a destination row (radio selects it); tap **Move**.
3. Move a **folder** into another folder — confirm the picker excludes that
   folder itself and its descendants (can't move into yourself).
4. Move an item into a folder that already has a same-named sibling.

**Expected:** select-then-confirm (a single mis-tap never moves anything); the
item moves, keeping its name (collision auto-numbered at the destination); an
open moved file stays selected under its new path; a folder move remaps the open
file if it lived inside.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ (this in-app picker is the intended Pi directory browser) |

- **A11y:** picker rows are indented by depth; **Move** is disabled until a
  destination is selected; dialog is adaptive.

### F15 — Engram switcher (sheet, new engram, open folder)

**Steps:**

1. Tap the engram name in the sidebar footer (or drawer footer).
2. In the bottom sheet, confirm: available engrams listed (current one checked),
   read-only built-ins shown, any **unavailable** engrams shown as disabled
   rows with an "unavailable" subtitle.
3. Tap another engram → it becomes active and the browser rebuilds.
4. Tap **New engram**; name it; confirm it is created and switched to.
5. Tap **Open folder…** (desktop, Android) and pick a folder that is
   **already** an engram (has a `.brainframe/`). For a plain folder, see F30;
   for Android's file-access prompt the first time, F39.

**Expected:** switching swaps the whole browser to the new engram (tree, reader,
title) while the app root does **not** rebuild; the switch persists across
relaunch; New engram creates and opens a writable engram; Open folder opens an
existing engram directly — **no** confirmation dialog, because nothing new is
written into a folder that is one already.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ + Open folder is the sandbox's open panel, as a sheet; the adopted folder must still open after a relaunch (F40) | ✓ | ✓ + Open folder asks for file access first (F39), then shows the system folder picker; pick the fixture pushed to `Documents/FieldNotebook` (Safety) | same as Android | ✓ + Open folder shows the Files document picker; pick the fixture copied into Files (Safety, F40) | ✓ for switch/new; **N/A** for Open folder — flutter-pi has no native dialog (in-app browser is future) |

- **New engram** is present on all seven columns — there is no platform that
  hides it (the web build that did is removed; see
  [no-web.md](design/no-web.md)).
- **State survival:** switching engrams must not leak the previous engram's
  collapse set or selection into the new one (each is keyed by engram id).
- **Declarative-trap probe:** switch A→B→A quickly; confirm the tree and reader
  show A's real content at the end, not a half-built B.

### F16 — Help overlay

**Steps:**

1. Tap the **?** (help) action in the app bar.
2. Read the floating help; tap an internal link to a sub-page.
3. Tap **Index** to return; tap **✕** (or outside) to close.

**Expected:** help opens as a floating peek **over** the current engram without
changing the active engram; navigating sub-pages works; closing returns you
exactly where you were (same engram, same file, same scroll).

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |

- **State survival:** this is the strongest "return exactly where you were"
  check — confirm the underlying reader scroll offset and selected file are
  untouched after closing help.

### F17 — Platform chrome & theming

**Steps:**

1. Compare the top bar on an **Apple** platform (iOS/macOS) vs a **Material**
   platform (Win/Lin/Android/Pi): note nav-bar vs app-bar styling.
2. Open a dialog (e.g. New note) on each — confirm adaptive (Cupertino alert on
   Apple, Material elsewhere).
3. Ensure the default theme is **System** (Settings → Appearance, F19), then
   toggle the **OS** dark mode; confirm the app follows.
4. Toggle **OS high-contrast**; confirm the high-contrast theme engages.
5. Open a **read-only** engram; confirm **no** new-note/new-folder header, **no**
   ⋯ action column, **no** Edit/Preview toggle, and a lock icon in the footer.

**Expected:** Apple platforms render `CupertinoPageScaffold` + nav bar; others
render Material `Scaffold` + app bar; dialogs and progress indicators are
`.adaptive`; with the default theme set to System, light/dark follows the OS;
high-contrast themes swap in when the OS asks; read-only engrams expose zero
edit affordances.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| Material chrome | **Cupertino** chrome | Material | Material | Material | **Cupertino** chrome | Material (high-contrast is the natural e-ink look) |

- **Theme is now in-app (F19).** As of the Settings screen, **light/dark is
  user-controllable** (Settings → Appearance), device-wide with an optional
  per-engram override; it follows the OS only while the default is left at
  "System". **High contrast** still has **no** control — OS-driven only.
  **Language/locale** and **design language** (Material vs Cupertino) still have
  no picker — platform/OS-driven only (see Not yet testable). Verify those two
  by looking for, and not finding, any such control.
- **Bold text (a11y):** enable OS bold-text → body and editor text thicken.

### F18 — Open Settings & the responsive shell

**Steps:**

1. In the browser footer (master-detail) or the drawer footer (full-panel),
   find the **gear** icon beside the engram switcher, past a short divider rule.
2. Tap it. Settings opens as a **full page** titled "Settings", with a back
   affordance.
3. Confirm a category master list grouped under **CORE**: Appearance, Engram,
   Housekeeping, About — and a detail pane showing the selected category.
4. Select each category; confirm the detail pane swaps.
5. On desktop, resize the window wide→narrow and watch the shell reflow: **≥860
   px** wide split (264 px sidebar); **540–859** medium split (212 px sidebar);
   **< 540** the list and detail **stack** — tapping a category drills into the
   detail with a back bar, and the back bar returns to the list.
6. Press **Escape** (or the app-bar back) to leave Settings.

**Expected:** a full-page settings surface; the shell reflows across three
widths driven by **its own** measured width (not the browser's mode); on the
narrow width it is a master↔detail drill-in with a back bar; Escape/back returns
to the browser exactly where you left it (same engram, file, scroll).

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ | ✓ | ✓ (gear in drawer footer; phone width → narrow drill-in shell) | ✓ (wide/medium by orientation) | ✓ (iPhone narrow drill-in; iPad wide/medium) | ✓ |

- **Modes:** the global Master-detail / Full-panel columns describe the
  *browser*; Settings is a pushed full-page route with its **own** breakpoints
  above, so it reflows correctly no matter how the browser was laid out.
- **Reachable from read-only engrams too:** the gear is always present (F19
  covers what's disabled there).
- **State survival:** category selection is **not** persisted across close/open
  — reopening Settings starts at the first category (Appearance). Confirm that's
  what happens (expected, not a bug).
- **RTL probe:** master list anchors right, detail left; the drill-in
  back-chevron mirrors (frontier — no RTL locale ships; see D3).
- **A11y:** category rows are buttons exposing selected state; the narrow-mode
  back bar is operable by screen reader and keyboard.

### F19 — Appearance: default theme & per-engram override

**Steps:**

1. Open a **writable** engram. Settings → **Appearance** → Theme.
2. Set **Default theme** = Dark. Leave Settings; confirm the **whole app** is
   dark. Set it to Light, then System.
3. Set **Engram theme** = Dark while Default = Light (or System). Confirm the app
   is dark for **this** engram.
4. Set **Engram theme** = Follow default; confirm it returns to the default.
5. Set an override on engram A, then switch to writable engram B (no override).
   Confirm B shows the **default**, not A's override.
6. Switch to a **read-only** built-in engram. Confirm the **Engram theme**
   control is **disabled** and the engram shows the device default.
7. Quit and relaunch. Confirm the **default** persists; reopen the engram that
   had an override and confirm the **override** persists.

**Expected:** the default theme is device-wide and applies live; a per-engram
override wins over the default for that engram only; Follow-default defers to the
device default; a read-only/built-in engram cannot override (disabled control)
and always shows the default. The default is stored per **device**
(`shared_preferences`); the override is stored **inside the engram**, so it
travels with the folder.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ but light/dark both render as high-contrast grayscale — the switch applies, the visual delta is subtle |

- **Declarative-trap probe:** changing the theme must repaint the **whole app**
  (surfaces, text, tree, reader), not just the visible settings pane — leave
  Settings and confirm the browser changed too.
- **State survival (D5):** device default in prefs; engram override in the
  engram folder. Advanced check — copy the engram folder to another machine (or
  clear this device's prefs) and confirm the override travels while the default
  does not.

### F20 — Reset window & layout

**Steps:**

1. On desktop, resize the window and drag the sidebar divider to a non-default
   width.
2. Settings → Appearance → **Window** → **Reset window & layout**.
3. Confirm a **snackbar** acknowledges the reset.
4. Quit and relaunch.

**Expected:** on next launch the window returns to its **default size** (and
position on X11 — not Wayland, per F1's caveat) and the sidebar returns to its
**default width**. The reset suspends geometry persistence so quitting does not
rewrite what was cleared.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ | ✓ (size + maximized; position only under X11) | ✓ but window-geometry part **N/A** (OS owns the window); no persisted sidebar width on a phone → button is effectively a no-op, just confirm the snackbar shows without error | ✓ (sidebar-width reset applies when a split is shown) | same as PixelTab | ✓ for sidebar-width; window-geometry **N/A** (fullscreen surface) |

- **State survival (D5):** after reset + relaunch, geometry and width are
  actually the defaults — verify the clear took *and* the save-on-exit didn't
  quietly rewrite it.

### F21 — Housekeeping: the note ledger, forgetting and cleaning up an engram

> Forgetting never deletes files; **cleaning up does** — it deletes the
> folder's `.brainframe/` and this device's `metadata.db` for it (never the
> notes). Run both only on a throwaway registry entry: adopt the **Field
> Notebook** fixture via **Open folder…** (F15) and act on that. Restore the
> fixture afterwards with the Safety command (`git clean -fd` is what brings
> `.brainframe/` back). Never clean up a real engram you share with another
> device — its shared map goes with it.

The pane has two parts as of CRDT step 13. The top, **Notes in “…”** (named
for the active engram), is what this device knows about that engram's notes
— the design's answer to "is this engram from another machine?", which the
app never asks and instead shows here. The bottom, **Engrams added from a
folder**, is the list of registry-backed engrams, each with **Forget** and
**Clean up**.

**Steps:**

1. With a **writable** engram open, Settings → **Housekeeping**. Read the
   ledger card and the **Recent scans** list.
2. Switch to a **built-in** engram (Tutorial); reopen Housekeeping.
3. Back in the writable engram: outside the app, delete one note and create
   an unrelated new one (as in F29 step 11), then resume or relaunch and
   reopen Housekeeping.
4. On a second install (or after copying the engram folder, with its
   `.brainframe/shared/`, to another machine): open it and read the ledger.
5. **Persistence (step 13.5):** with the step 3 card showing, quit the app
   fully, relaunch, and reopen Housekeeping. Then tap that card's
   **Dismiss**; leave and reopen Housekeeping; quit and relaunch once more.
6. Ensure at least one **registry-backed** engram exists (adopt a folder such as
   the Field Notebook fixture via Open folder…).
7. Confirm the forget list shows forgettable engrams with their on-disk path;
   built-in and container engrams do **not** appear.
8. Tap **Forget** on one; read the confirm dialog; **Cancel** — nothing changes.
9. Tap **Forget** again; confirm. The row disappears, the engram leaves the
   switcher too, and **its files on disk are untouched**.
10. If an engram's folder is missing on disk, confirm a **MISSING** badge and
    that it can still be forgotten. With nothing forgettable, confirm the
    empty state.
11. **Clean up, refused while open:** with the adopted Field Notebook fixture
    **open**, reopen Housekeeping and find its row.
12. Switch to the **Tutorial**; reopen Housekeeping. Tap **Clean up** on the
    fixture's row; read the confirm dialog; **Cancel** — nothing changes.
13. Tap **Clean up** again; confirm. Then check the fixture folder on disk,
    and this device's app-data directory (`engrams/<ULID>/`, under the path in
    the note-identity design doc's app-data table).
14. **Clean up a dangling entry:** adopt the fixture again, open it once (so
    a `metadata.db` exists), switch to the Tutorial, then rename or delete
    the fixture folder outside the app. Reopen Housekeeping; **Clean up** the
    **MISSING** row.
15. **A failure is reported, not swallowed (Linux/macOS):** adopt the fixture
    again, open it once, switch away, then `chmod 000` a subdirectory you
    create inside its `engrams/<ULID>/` store. **Clean up**; read the dialog;
    **OK**. Restore permissions and **Clean up** once more.
16. **Dismiss all:** get two cards that do not fold together. Quit the app,
    edit a note outside it, and relaunch — an "at open" card; then, with the
    app open, edit a note outside it — a "from the watcher" card. (Edits
    made while the app is open fold into one card, F29 step 19, so they
    alone give one.) Open Housekeeping and tap **Dismiss all** beside the
    **Recent scans** heading. Then relaunch and reopen Housekeeping.
17. **A failed dismissal is said (desktop):** with two or more cards
    listed, hold a write lock on this engram's `metadata.db` (in
    `engrams/<ULID>/`, see the inspection point below) from a terminal:
    `sqlite3 metadata.db`, then `BEGIN EXCLUSIVE;`. Tap one card's
    **Dismiss**, then **Dismiss all**. Type `ROLLBACK;` in the terminal and
    tap **Dismiss all** again.
18. **A card's Details (the device names design, step 3):** with the app
    open, outside it edit `about.md`, create seven new notes, and rename
    `trails/cedar-marsh.md` to `trails/cedar-marsh-loop.md` without changing
    its content; wait a moment, then open Housekeeping. On the newest card,
    tap **Details**; read it; tap one of its **Open** buttons; come back to
    Housekeeping and tap **Details** twice more. Then turn on the platform's
    reduce-motion setting and tap it again.

**Expected:**

- Step 1: five sentences — devices that have written to the engram (one, and
  it says "this one", followed by this device's name and "(this device)"),
  notes minted on this device, notes adopted from
  another device (none), deleted notes remembered, and when the last scan
  ran — every count a whole sentence with correct singular and plural. Under
  **Recent scans**, either "Nothing to show" or one card per scan that
  changed something, newest first, each headed by its date and time and
  what started it ("Sep 28, 5:16 PM · at open"), with the year only when it
  is not this year; below that a summary such as "32 created", a
  **Dismiss** button, and a **Details** toggle, closed. Cards from
  different days read in order by their dates — a later evening's card is
  never above an earlier one's. Changes
  made outside the app while it was open fold into one card per run,
  headed with a time range (F29 step 19). At the narrowest window the
  header wraps inside its card rather than overflowing it.
- Step 2: the ledger card says the engram has no note catalog; no Recent
  scans list; the forget list is unaffected.
- Step 3: the newest scan card reads "1 created, 1 deleted" and carries a
  second line in the **error colour** explaining that a note deleted and
  created in one scan may be a rename past recognition whose history stayed
  with the deleted note, naming both paths. The ledger's deleted count is 1.
- Step 4: the ledger says **two** devices have written, the notes minted on
  the first device show as **adopted, waiting for their history**, and after
  one scan Recent scans shows them as "adopted".
- Step 5: the history-loss card is **still there after the relaunch** — it is
  recorded in the engram's local database, not in memory. After Dismiss it
  is gone from the list at once, still gone when Housekeeping is reopened,
  and still gone after the relaunch; the ledger's deleted count is
  unchanged (dismissing hides the notice, it does not undo anything).
- Steps 6–10: forgetting drops the engram from BrainFrame's registry (and the
  switcher) without deleting files; a confirmation is required; missing
  entries are badged and clearable; an empty state shows when nothing is
  forgettable. The intro above the list names both actions and what each
  deletes; the empty state says "Nothing to forget or clean up".
- Step 11: the row's **Clean up** button is **disabled** and a hint under the
  path says the engram is open now and to switch to another one; **Forget**
  on the same row is still enabled. Rows for other engrams are unaffected.
- Step 12: the button is enabled. The dialog is titled "Clean up “Field
  Notebook”?", names the folder's path, says the `.brainframe` folder inside
  it and this device's history are deleted **permanently**, that the shared
  map other devices rely on goes with it, and that **your notes are not
  touched**. Cancel changes nothing.
- Step 13: the row disappears and the engram leaves the switcher. On disk the
  fixture folder has **no `.brainframe/`** and every note is still there,
  untouched; the app-data `engrams/<ULID>/` directory for it is **gone**.
  `git status` in the fixture shows only `.brainframe/` deleted. Re-adopting
  the folder now mints a **new** identity (a fresh ULID in `engram.json`).
- Step 14: the MISSING row can be cleaned up; the app-data store for it is
  gone afterwards. This is the only way to reach a deleted folder's orphaned
  `metadata.db` — Forget leaves it behind.
- Step 15: a dialog "Could not clean up “Field Notebook”" shows the
  filesystem error and says the entry stays listed for another try. The row
  is still there — badged **MISSING**, because the folder's `.brainframe/`
  went before the store refused. The retry succeeds and the row goes.
- Step 16: **Dismiss all** appears only when two or more cards are listed.
  One tap empties the list to "Nothing to show", and the button goes with
  the cards; the list is still empty after the relaunch. A scan the watcher
  records *while* the pane is open is not dismissed with the rest — it
  appears on the next visit.
- Step 17: each tap shows a message beginning "Could not dismiss:" with the
  database's own error ("database is locked"), and **every card stays
  listed** — the list does not blank. After `ROLLBACK;` Dismiss all
  succeeds.
- Step 18: the Details open **at once**, with no animation, below the
  summary: first "Taken in by *name* (this device)." — once for the card,
  never "made on" — then each kind in the summary's order under its own
  heading ("1 note updated from disk", "7 created", "1 moved"). Each kind
  lists at most **five** paths, then "2 more". The move reads
  `trails/cedar-marsh.md → trails/cedar-marsh-loop.md · identical` (an edit
  with the rename would read "similar (*N*%)"). Every updated, created, and
  moved path has an **Open** icon right after it, which opens that note — the
  moved one at its new path; a deleted note has none. The last line gives
  exact times to the second: "*N* changes, 6:03:30 PM–6:03:33 PM" for a
  folded card, "Recorded at …" for one standing alone. The toggle closes
  them and opens them again, and with reduce motion on nothing changes —
  there was no animation to turn off. A card from before this build opens
  to its paths without the sentences it has no facts for.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ step 15 N/A — no POSIX permissions; the failure path is covered by the automated tests | ✓ | ✓ | ✓ adopting the fixture through Open folder… (F39); steps 13–14 check the folder with `adb shell ls` and the store under `/data/data/tech.brainframe.app.debug/files/` with `adb shell run-as`; step 15 **N/A** — use F39 step 8 (clean-up with file access revoked) as this platform's failure path; step 17 **N/A** — no terminal can lock the app's private database; the automated tests cover the failure path | same as Android | ✓ adopting the fixture through Open folder… (F40); steps 13–14 check the folder in the Files app; steps 15 and 17 **N/A** — no way to make the store refuse a delete or lock its database; the automated tests cover the failure path | ✓ pane renders, but with no folder adoption on the Pi (F15) there may be **no forgettable engrams** — verify the empty state; step 18 ✓ with the edits made over SSH, and the Details open in one repaint, nothing animating |

- **A11y:** the Forget and Clean up buttons are each labeled with the engram
  name; Dismiss all is announced with how many scans it dismisses ("Dismiss
  all 5 recent scans"); the disabled Clean up reports as disabled; the
  confirm and failure dialogs are adaptive. A card's toggle is announced as
  a button, "Details for the scan at *the card's time*", **collapsed** or
  **expanded**, and activating it from the screen reader opens and closes
  the Details; each Open in them is announced as "Open *path*". The ledger
  is plain text and reads in order.
- **Declarative-trap probe:** after a confirmed forget or clean-up, the list
  actually re-loads (the row is gone), not just visually dimmed; after a
  failed clean-up it re-loads too (the row's badge reflects the partial
  state); after a Dismiss or Dismiss all, the list re-loads from the
  database — but not after a failed one, which leaves it as it was. The ledger's
  counts are taken when the pane opens — leave and reopen Settings to refresh
  them.
- **Inspection point (steps 13–14):** every `engrams/<ULID>/` store holds a
  one-line `path.txt` naming the folder it belongs to, written each time the
  engram opens — that is how to tell which store is which, and which one a
  MISSING row's orphan is. It goes with the store on Clean up. A debugging
  aid only: nothing in the app reads it.
- **Inspection point:** Clean up is deliberately refused for the open engram
  rather than switching away for you — its `metadata.db` is a live connection
  and its identity map is rewritten on a timer, so a delete underneath it
  would be undone. Switching first is the one extra step.
- **Retention:** ordinary scan records older than a year are pruned when the
  engram opens; a record that lost history or failed is never pruned
  automatically. Not reproducible by hand without editing `metadata.db`'s
  timestamps — an inspection point, covered by the automated tests.
- **Inspection point:** a note the editor opened before the start-up scan
  reached it is minted by the open, not the scan, so "minted on this device"
  can exceed the scan card's "created" by the notes opened that way. That is
  correct, not a miscount.

### F22 — About

**Steps:**

1. Settings → **About**.
2. Confirm: logo tile, app name, tagline, a **version pill** reading
   `v<version> · build <n>`, a links card (**Website**, **Contact**,
   **Licenses**), and a copyright footer.
3. Tap **Website** → opens `https://brainframe.tech/` in the external browser.
4. Tap **Contact** → opens a mail composer to `getbrainframe@gmail.com`.
5. Tap **Licenses** (`Open-source notices`) → an in-app page, not a browser,
   titled with the app name and version, listing every package the build
   depends on. Find **`crdt_lf (Myers diff, ported into
   bounded_myers_diff.dart)`** among them and open it: an MIT notice,
   `Copyright (c) 2025 Mattia`. That entry is not a package — it is code
   carried in this repository — and it is the reason the page exists.
   Back returns to About.

**Expected:** identity plus the real version/build (from `package_info`); links
open externally via the platform handler; the licenses page opens in-app and
carries the ported-code notice; the footer shows the founding year, or a
`2026–<year>` range once the year advances.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ for display and for step 5, which is in-app; steps 3–4 **N/A / degraded** — flutter-pi usually has no browser or mail client, so those launches may do nothing. Verify content renders; don't expect the external links to open |

- **A11y:** the version pill carries a spoken label; link rows are buttons
  labeled "Website: …" / "Contact: …" / "Licenses: …". Raise text scale →
  the card reflows.
- **By design:** the logo tile keeps a fixed near-black background in both
  themes (the PNG has a baked-in dark background) — not a high-contrast/theme
  bug.

### F23 — Desktop startup options (CLI flags)

Unlike every case above, this one is exercised **at launch from a terminal**,
not inside the running UI. Run the built desktop binary with the flag (e.g.
`./build/linux/x64/release/bundle/brainframe --help`), or in development
`flutter run -d <device> --dart-entrypoint-args "--engram=/path/to/folder"`.

**Steps:**

1. **`--help` (or `-h`):** run the binary with `--help`. Expected: usage text
   prints to the **terminal** — the app name, a `Usage:` line, the options
   (generated from the parser, so they can't drift), and the "desktop builds
   only" note — and **no window opens**; the process exits.
2. **`--engram <path>`:** run `brainframe --engram=/path/to/folder` pointing at
   a folder that is **not yet** an engram (e.g. a copy of any folder). Expected:
   the app opens with that folder as the active engram, creating a `.brainframe`
   marker in place if absent. Then quit and relaunch **without** the flag:
   expected the app opens the previously-remembered engram, **not** the
   `--engram` one — it is transient (never registered, never recorded as
   last-opened).
3. **`--ignore-config`:** first, in a normal session, change something
   persistent (set a Dark default theme in F19, resize the window, adopt an
   engram). Relaunch with `--ignore-config`. Expected: **none** of that shows —
   default theme, default window geometry, and an empty registry falling back to
   the tutorial/normal resolution — and nothing you change this session is
   written back. Relaunch once more without the flag: your earlier config is
   **intact** (it was never overwritten).
4. **`--ignore-config` hides your real engrams:** you need at least one engram
   in the **app container** (the app documents directory) for this — create one
   from the switcher in a normal session if you have none, and note its name.
   Relaunch with `--ignore-config` and open the engram switcher. Expected: the
   switcher lists the two built-ins **only** — your container engram is **not**
   named, not even as an unavailable row. Now create an engram in this session:
   it appears and works, and is gone on the next launch, having been written to
   a temporary container rather than your documents directory. Relaunch without
   the flag: your real container engram is listed again, unharmed.
   *This is the privacy case — the registry being empty is not enough, because
   discovery also scans the container directly. Anything on screen here can end
   up in a screenshot.*
5. **`--window-size <W>x<H>`:** in a normal session, resize the window to
   something distinctive and quit, so a geometry is remembered. Relaunch with
   `--window-size=1280x800`. Expected: the window opens at 1280x800, centered,
   **not** at the size you left it — and not maximized even if it was. Resize
   it again during this session, then quit and relaunch **without** the flag:
   expected the window returns to the geometry you left in the *first* step —
   neither the requested size nor the one you dragged it to while the flag was
   in force was written back.
6. **Malformed `--window-size`:** relaunch with `--window-size=1280by800`
   alongside `--ignore-config`. Expected: the bad value is ignored (default
   geometry) but `--ignore-config` still takes effect — one unparseable value
   must not discard the rest of the command line.
7. **Bad argument:** run with an unknown flag such as `--nope`. Expected: the app
   still launches normally with defaults — a stray argument never aborts it.
8. **`--window-title <text>`:** launch with `--window-title="BrainFrame A"`.
   Expected: the window's frame and its entry in the task switcher / dock read
   **BrainFrame A** from the first frame on — never the plain name flashing
   first — and stay so across an engram switch and a locale change (F17), which
   otherwise re-resolve the title. Switch to a second instance launched with
   `--window-title="BrainFrame B"` over the same folder (F36): the switcher
   tells them apart. Relaunch without the flag: the plain localized name is
   back. `--window-title=""` and `--window-title="  "` are the same as no flag.
9. **`--trace-scan`:** launch from a terminal with `--trace-scan --engram
   /path/to/a/folder` that holds a few notes, with **stderr visible**. Expected:
   as the engram opens, stderr shows `scan: start — N in catalog, M on disk`,
   then one line per note **before** anything is done to it (`scan: catalogued
   <path>`, `scan: new file <path> (<bytes> bytes)`, `scan: missing <path>`),
   then `scan: done — …` with the counts. Nothing appears in the UI. Relaunch
   without the flag: stderr is silent through the same open. The line order is
   the contract — this exists so a scan that kills the process (out of memory
   on a small board) leaves the name of the note it died on as the last line.
10. **`BRAINFRAME_ARGS`:** launch with **no** arguments but
    `BRAINFRAME_ARGS="--trace-scan --engram /path/to/a/folder"` in the
    environment. Expected: exactly as step 9 — the variable is read on every
    platform, whitespace-split. Then launch with
    `BRAINFRAME_ARGS="--engram /a" --engram /path/to/a/folder`: the folder on
    the command line opens, not `/a` (an explicit argument wins). Unset, the
    variable changes nothing.

**Expected:** summarized per step above — `--help` is terminal-only and never
starts the UI; `--engram` opens a folder transiently; `--ignore-config` is a
read-nothing/write-nothing clean-slate session that cannot see or name your real
engrams; `--window-size` sizes the window for one session without disturbing the
remembered geometry; `--window-title` names the window for one session, in the
frame and the switcher alike; `--trace-scan` narrates the open-time scan on
stderr and nowhere else; `BRAINFRAME_ARGS` is the same options by another
road, for a host that passes no argv; unparseable args degrade to defaults.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ | ✓ | **N/A** — the OS launches the app with no argv; no supported way to pass these flags | same as Android | same as Android | ✓ **via `BRAINFRAME_ARGS` only** — flutter-pi passes *nothing* to the Dart entrypoint (`dart_entrypoint_argc = 0` in its source); anything after the bundle path is an engine switch, so an app flag there is silently ignored — an earlier version of this cell claimed the opposite and was wrong. Every step here runs as `BRAINFRAME_ARGS="<the flags>" ./BrainFrame-….AppImage`; `--help` prints to the controlling terminal. Step 9 is the case the variable was written for: `BRAINFRAME_ARGS="--trace-scan" ./BrainFrame-….AppImage 2>scan.log` |

- **Modes / most probes N/A:** this is a launch-time behavior, so the global
  Master-detail / Full-panel columns and the in-UI bug-class probes don't apply.
- **`--ignore-config` is itself a testing aid:** it's the cleanest way to run the
  Settings / theme / layout cases (F19, F20, D5) without polluting — or being
  polluted by — your real saved config. It is also the flag to run under for
  **screenshots and demos**, since step 4 is what keeps a private engram's name
  out of the frame.
- **`--engram` transience is a state check:** confirm it does **not** become the
  last-opened engram, i.e. the override doesn't leak into normal resolution.
- **`--window-size` transience is the same kind of check,** and the one worth
  being careful about: step 5 fails silently if you only look at the window that
  opened. What it is really testing is that the *next* ordinary launch is
  unchanged.
- **`make run` bundles the flags** for the fixture + clean-slate case and
  pins the window to appshot's 1600x1000 at scale 1, so a screen recording
  matches the captures in `tool/appshot.sh`. It is a convenience, not a
  substitute for running the flags by hand in steps 1-7.

### F24 — Desktop menu bar & its hotkeys

> Steps 3–4 write files: Field Notebook fixture only; reset afterward with
> checkout + clean (see Safety).

The menu bar is **desktop-only**, and each desktop gets the layout its users
expect. On Windows and Linux it is an in-app strip above the app bar, with Quit
under **File** and Preferences under **Edit**. On macOS it is the **real system
menu bar**, laid out to the platform convention: About, Preferences (Cmd+,) and
Quit (Cmd+Q) live in the **BrainFrame** application menu, not under File/Edit.

**Steps:**

1. Open each menu in turn and read the items and their accelerators.
2. With a **read-only** engram open (tutorial/help), open **File**.
3. **File ▸ New note**, then **File ▸ New folder** (writable engram).
4. **Ctrl+N** and **Ctrl+Shift+N** (Cmd on macOS) with a file selected.
5. **Edit ▸ Preferences** (and **Ctrl/Cmd+,**).
6. **Help ▸ Help**, then **Help ▸ About** (macOS: **BrainFrame ▸ About**).
7. Open Settings, then open the menus again from that screen.
8. Open any dialog (e.g. the new-note name prompt) and look at the strip.
9. **File ▸ Quit**, then relaunch and quit again with **Ctrl/Cmd+Q**.

**Expected:** File holds New note / New folder / Quit; Edit holds Cut / Copy /
Paste / Select all / **Find…** / Preferences (Find sits between separators, as
it acts on the document rather than the focused field); Help holds Help / About
— with the macOS re-layout above. Every item that has an accelerator displays
it, Select all included (**Ctrl+A**, Cmd+A on macOS) and Find (**Ctrl+F**,
Cmd+F on macOS — F27).
Step 2: New note and New folder are **greyed out** for a read-only engram
(nothing can be written there), while Quit stays enabled. Steps 3–4 create
beside the open file, exactly as the sidebar buttons do (F11 step 6). Step 6
opens the help overlay (F16) and the About screen (F22). Step 7: the menus are
still there and still work — the bar is app-wide, not per-screen. Step 8: the
strip stays **above** the dialog rather than being covered by it. Step 9: quit
saves unwritten edits and the window geometry first (F10 step 9, F1).

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ (Ctrl accelerators; Alt+F4 still closes too) | ✓ but **system** menu bar at the top of the screen, Cmd accelerators, and About/Preferences/Quit in the **BrainFrame** menu | ✓ | **N/A** — no menu-bar chrome and no modifier keys; the same actions live in the sidebar header, ⋯ menus and Settings | **N/A** — as Android, even with a hardware keyboard attached | **N/A** — as Android | **N/A** — no window chrome, no keyboard, and a menu that repaints on hover is wrong for the panel |

- **Full-panel mode:** the strip does not disappear when a desktop window is
  narrowed past 720 px — only the sidebar becomes a drawer. Check both widths.
- **A11y:** every item is reachable by keyboard alone (open a menu, arrow
  through it, Enter to invoke, Escape to close), and a screen reader announces
  each item plus its enabled/disabled state.
- **Nothing swallowed:** with a read-only engram (no create command published),
  Ctrl+N must not be *consumed* — it simply does nothing, and any other handler
  for that key still sees it.

### F25 — Cut / copy / paste in the editor

**Steps:**

1. In a writable `.md` file (Edit mode), select a word and press **Ctrl+C**
   (Cmd+C on macOS), then **Ctrl/Cmd+V** at the caret. Then **Ctrl/Cmd+X**.
2. **Right-click** inside the editor.
3. **Press and hold** the primary mouse button over a word for ~half a second
   (desktop). On a touch device, do the same with a finger; with a stylus, with
   the pen.
4. Select a word, then open **Edit** in the menu bar by **clicking it with the
   mouse** (not the keyboard), and **click Copy**. Paste at the caret to confirm
   it really copied. Open **Edit ▸ Select all** and check it shows **Ctrl+A**
   (Cmd+A on macOS) and really selects the whole document.
5. Repeat step 4 with **nothing selected**, and again after clicking a **file
   row in the tree** so the editor no longer has focus.
6. Switch to **Preview** and try to select text.

**Expected:** step 1 — the standard clipboard behavior, and the text really
lands in the system clipboard (paste into another app to confirm). Steps 2–3 —
the same adaptive menu appears (Cut / Copy / Paste / Select all), styled for the
platform; press-and-hold selects the word **under the pointer** first, and one
hold opens exactly **one** menu. Step 4 — Edit ▸ Copy is enabled **and actually
copies**, acting on the field you were typing in even though the open menu now
has focus. Check both halves: looking enabled and doing nothing is a failure,
and so is greying out. Use the **mouse**, deliberately — a desktop field
unfocuses itself when a click lands outside it, so a mouse click exercises a
focus path the keyboard never touches, and both halves of this have broken there
before. Step 5
— Cut and Copy are **greyed out** with an empty selection, while Paste and
Select all stay available at a caret (Select all needs no selection, only text
to select — it greys out only in an **empty** file); with focus in the file tree
**all four** are greyed. Step 6 —
Preview text is deliberately **not** selectable (an accessibility trade-off, see
[markdown_reader.dart](../lib/engram/ui/markdown_reader.dart#L72)), so the Edit
items stay greyed there.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ (Cmd accelerators) | ✓ | ✓ for long-press and the hotkeys **only** with a hardware keyboard; **N/A** for right-click and the menu bar | ✓ as Android | ✓ as Android | ✓ for hotkey/long-press *if* input hardware allows; menu-bar row is **N/A** (F24) |

- **Why press-and-hold needed building:** Flutter's own long-press-to-menu is
  restricted to **touch**, so a desktop mouse (and a stylus anywhere) got
  nothing. Touch is still handled by the framework — hence "exactly one menu".
- **A11y:** a screen reader's own copy/cut/paste actions on the text field are
  unaffected; the added gesture must not replace them.
- **State survival:** a cut/paste is an edit like any other — the save chip goes
  `unsaved` and the autosave pipeline (F10) takes it from there.

### F26 — Engram: rename & details

> The rename is **not** destructive — it rewrites one field of
> `.brainframe/engram.json` and never touches your notes or the folder — but it
> does change what the engram is called everywhere, so use the **Field
> Notebook** fixture rather than an engram you care about.

**Steps:**

1. Settings → **Engram**. Confirm the pane describes the engram you have
   **open**: its display name in the field, and a **Details** block listing
   Identifier, Location, Created, Format version and Read-only.
2. Confirm **Location** is the engram's folder, and that **Identifier** matches
   the `id` in that folder's `.brainframe/engram.json`.
3. With the name untouched, confirm **Save** is **disabled**. Type a new name —
   it enables.
4. Clear the field to blank and press Save: an **"Enter a name."** error appears
   and nothing is written. Type again — the error clears.
5. Enter a new name and Save (or press Enter in the field). A snackbar confirms
   the rename; Save goes disabled again.
6. Leave Settings. The **switcher footer now shows the new name**, without
   reopening or switching engrams.
7. Open the switcher sheet (F15): the engram is listed under its new name.
8. On disk, confirm the folder still has its **original name**, and that
   `engram.json` has the new `displayName` with `id` and `createdUtc`
   **unchanged**.
9. Switch to the built-in **Tutorial** or **Help** and open the pane again: the
   name field is **disabled**, there is **no Save button**, and the explanation
   says built-in names come from the app's translations. Location reads
   "Bundled with the app"; Created and Format version are **absent**.
10. Press **Copy details** and paste elsewhere: a plain-text block with the same
    values, suitable for a bug report.
11. **This device — the platform's name.** Back in a writable engram, find the
    **This device** section. With both fields blank, read the hints and the
    line "Other devices see this one as …".
12. **A default name.** Type a name in **Default name (every engram)** and
    Save. Then open a *second* writable engram that has no name of its own for
    this device, and read its **This device** section.
13. **A name in this engram.** Back in the first engram, type a different name
    in **Name in this engram** and Save. Then go back to the second engram.
14. **Clearing falls back a step.** In the first engram, clear **Name in this
    engram** and Save; then clear **Default name** and Save.
15. **The limit.** Type or paste a name longer than 64 characters into either
    field.
16. **Where it is kept.** With a name set in this engram, look in the engram
    folder at `.brainframe/settings.json` and `.brainframe/shared/`.

**Expected:** the display name is editable and the change lands in the marker
file; identity (identifier, creation stamp) is shown but never editable; the
folder on disk is never renamed; the new name reaches the switcher immediately;
built-in engrams are read-only here.

- Step 11: both fields are empty, each showing what applies while it is blank
  as a hint — the platform's name for the default (the hostname on a desktop,
  without a macOS `.local`; the phone's own name on Android; "iPhone" or
  "iPad" on iOS), and that same name for this engram's field. The line says
  other devices see this one by the platform's name. A built-in engram has
  **no** This device section at all.
- Step 12: Save confirms with the name other devices now see. The second
  engram's line shows the **default** too, without anything set there — a
  default reaches every engram with no name of its own the next time that
  engram is open.
- Step 13: the first engram's line shows **its own** name; the second still
  shows the default — a name in one engram changes no other.
- Step 14: each Save falls back one step, and the line follows: this
  engram's name → the default → the platform's name. Each field's help says
  what blank falls back to, and stays right as the other changes.
- Step 15: the field stops at 64 characters, its counter at 64/64; an emoji
  or accented letter at the end is never cut in half.
- Step 16: `settings.json` holds **no** device name — it is synced, and would
  hand this name to every other device as its own. The device's own file in
  `shared/` (named for its peer ID) has a `bf_peer` table naming it, which
  `sqlite3 <file> 'SELECT * FROM bf_peer'` shows; the name itself is kept in
  this device's app-data `metadata.db`.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ | ✓ | ✓ (step 8 needs a file manager, or re-check via the pane after a restart); step 11's default is the name set in Settings › About phone, or the model; step 16 via `adb shell run-as` | same as Android | ✓ — step 8 is **N/A** without a files app that reaches the container; step 11's default is "iPhone" or "iPad", never the name given in Settings — iOS withholds it; step 16 **N/A** without a files app | ✓ — step 11's default is the Pi's hostname |

- **Why the folder is not renamed:** the name and the folder are deliberately
  independent — an engram's ULID is what everything cross-references, so it
  survives renames on either side. A test that expects the folder to follow is
  testing the wrong thing.
- **Cross-route probe:** step 6 is the interesting one. Settings is a *pushed
  route*, a sibling of the scope holding the open engram, so the new name has to
  travel back down to reach the switcher. A stale footer here is a real bug, not
  a refresh delay.
- **Declarative-trap probe:** after a rename, the Details block is **re-read**
  from disk rather than patched in place — corrupt the marker externally between
  saves and the pane should say so (see below), not keep showing stale values.
- **Broken-marker probe:** with the app closed, make `engram.json` invalid JSON
  and reopen the pane. It shows a "Could not read this engram's details" line
  and still shows the identifier it knows — a diagnostic surface that hides the
  fault would be worse than none.
- **Raised-ceiling probe (step 16):** with the engram open, add
  `"noteSizeCeilingBytes": 1000000` to its `engram.json` (a value only a newer
  build could honour) and open the pane. The error line says the engram
  allows notes larger than this version of BrainFrame can open and to
  **update BrainFrame on this device** — the one place the reason is shown.
  Now relaunch: the engram is refused the way a broken marker is, which today
  means the switcher lists it as unavailable (a registry engram) or the
  generic startup message appears (`--engram`), with the reason in the log
  only. Remove the field and relaunch; the engram is back, and `engram.json`
  has **not** gained a ceiling field of its own — opening never writes one.
  Restore the fixture afterwards with `git checkout -- test/fixtures/engram`.
- **A11y:** the name field exposes its label and enabled state; each detail row
  exposes label and value; the section headings are headers.
- **State survival:** the rename persists across an app restart, and the engram
  reopens under its new name (F1).

### F27 — Find in page (the open document)

**Steps:**

1. Open a writable `.md` file with a word that occurs several times. Click the
   **magnifying glass** in the title bar, left of Help. A **Find** bar appears
   under the editor header with the caret in it, and the glass stays lit while
   the bar is open.
2. Type a few letters. Watch the counter and the document.
3. Press **Enter** repeatedly, then **Shift+Enter** repeatedly, past both ends
   of the list.
4. Type a query that matches **nothing**.
5. Type a query in the *other* case (e.g. `MARSH` for "Marsh").
6. Press **Escape**. Look at where the caret is, and type a character.
7. Reopen find with **Ctrl+F** (Cmd+F on macOS), and again from **Edit ▸
   Find…**. Look at the query field.
8. With find open, type into the **document** so a new match appears (and so one
   disappears). Watch the counter.
9. With find open, select a **different file** in the tree.
10. Switch to **Preview**, then press **Ctrl/Cmd+F**.
11. Open an **image** or an unsupported file (F7, F8), then open **Edit** in the
    menu bar. Do the same with a **read-only** engram open.
12. Search for something far down a long file and step to it.

**Expected:**

- Every match is highlighted at once; the **current** one is highlighted
  differently from the rest, and the counter reads `3 of 12`.
- Enter steps forward, Shift+Enter back, and both **wrap** around the ends. The
  caret stays in the find field the whole time — Enter works more than once.
- No match: the counter reads **"No results"**, the ▲/▼ steppers grey out, and
  nothing in the document is highlighted.
- Matching is **case-insensitive**: `MARSH` finds "Marsh".
- Escape closes the bar and leaves the caret **on the match you stopped at**,
  selected — typing replaces it. With no match, the document is left alone.
- Reopening offers the **previous query, selected**, so typing replaces it; the
  count is recomputed against the file that is open now.
- Editing the document with find open keeps the count **current**, and the
  highlight does not drift off the text it belongs to.
- Selecting another file re-runs the same query against the new file.
- Find works on the **source**, so opening it from Preview switches back to
  **Edit** first.
- Step 11: **Edit ▸ Find…** is **greyed out** — an image, an unsupported format
  and a read-only engram have no searchable document pane. Ctrl/Cmd+F there does
  nothing (and is not swallowed).
- Step 12: stepping to an off-screen match **scrolls it into view** without
  animating (an e-ink-friendly jump).

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ (Cmd+F; menu item under **Edit**) | ✓ | ✓ via the magnifying glass; **N/A** for the menu item (no menu bar, F24) and for the hotkey unless a hardware keyboard is attached | ✓ as Android | ✓ as Android | ✓ for the button and the stepping; typing a query is the same unsolved live-keystroke case as F9 |

- **Read-only engrams:** find is deliberately **not** offered there today — the
  editor pane is what offers it, and the reader has no equivalent, so the
  title bar shows no glass. Searching a
  built-in guide (and searching a whole engram) is still in
  [Not yet testable](#not-yet-testable-the-frontier).
- **Layout switch:** narrow the window past the 720 px breakpoint with find
  open. The bar closes with the layout change; reopen it from the glass. (A
  divider drag, which does *not* cross the breakpoint, leaves it alone.)
- **A11y:** the query field announces its **Find** label; the counter is a live
  region, so a screen reader hears `3 of 12` change as you type; the glass, both
  steppers and the close button all announce a label and their enabled state,
  and the glass announces itself as **toggled** while the bar is open.
- **Declarative-trap probe:** step 8 is the interesting one — the highlights are
  painted from ranges recomputed on every keystroke, so a stale highlight
  hanging over text that has since moved is a real bug.

---

### F28 — Debug and release builds are separate installs

Unlike every case above, this one needs **two builds of the same commit**
installed side by side. It is developer-facing rather than user-facing, but it
is load-bearing: `tool/appshot.sh` targets only the debug window so a
dogfooded release build is never driven, and the CRDT design's Decision 8
requires that two live writers never share a device identity.

**Steps:**

1. Build and run a **release** (or profile) build. Settings → Appearance →
   set **Default theme** to a distinctive value (e.g. **Dark**). Quit.
2. Build and run a **debug** build of the same commit.
3. Confirm its **Default theme** is *not* the value from step 1 — the debug
   build starts from its own device settings.
4. Set the debug build's default theme to a different distinctive value. Quit.
5. Relaunch the **release** build; confirm it still shows the step 1 value.
6. Confirm the two carry different launcher/taskbar icons (the dev icon on
   debug).

**Expected:** the two builds keep entirely separate device settings and never
observe each other's.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ — the case this was written for (**#117**). Also check directly: `%APPDATA%\tech.brainframe\` holds **both** `BrainFrame\` and `BrainFrame.debug\` | ✓ (distinct bundle IDs) | ✓ (distinct GApplication ID / `WM_CLASS`) | ✓ (`applicationIdSuffix`; both install side by side) | ✓ as Android | ✓ in principle; installing both at once needs provisioning for two bundle IDs, so this may be **deferred** rather than run | ✓ for the settings separation; step 6 is **N/A** — flutter-pi has no launcher or taskbar icon |

- **Windows was the exception until #117.** `path_provider_windows` keys
  per-app storage on `CompanyName\ProductName` from the `VERSIONINFO`
  resource, and both builds set one `ProductName`, so they shared device
  settings. Step 3 failing on Windows is that bug, not a new one.
- **Reference:** [debug-build-identity.md](debug-build-identity.md) has the
  per-platform table of where each identity is set.

### F29 — External edits are reconciled (the drift scan)

As of CRDT step 10, a note's file that changes *outside* the app — another
editor, a sync client, a script — is folded back into the note's history
rather than overwritten by the next save. The scan runs at four moments: app
start (and engram switch), app resume (the window regaining focus),
immediately before a note is opened in the editor, and — since #70 — whenever
the filesystem watcher sees the folder change, focused or not. Steps 1–13
drive the first three; steps 15–18 drive the watcher. Use a **filesystem**
engram and any second editor that can write to its folder.

**Steps:**

1. Open a note **X** in Edit mode; make an edit and let it save (`saved`).
2. **Resume:** put the caret in the middle of **X**'s *last* line, then
   switch to the other editor (BrainFrame's window loses focus). Add a line
   to the **top** of **X** there and save it. Switch back to BrainFrame.
3. **Before open:** in BrainFrame select a different note **Y**. In the other
   editor, add another line to **X**. In BrainFrame, select **X** again.
4. **Start:** quit BrainFrame fully. In the other editor, add a third line to
   **X**. Relaunch; open **X**.
5. With all three lines showing, type a fourth in BrainFrame and let it save.
   Open **X** in the other editor.
6. **Line endings only:** in the other editor, convert **X** to CRLF without
   changing any text; save. Switch back to BrainFrame (resume).
7. **Unsaved buffer at resume:** type in **X** and, *within the 5 s debounce*,
   switch to the other editor; switch straight back without touching **X**.
8. **External rename (step 11):** with **Y** open in BrainFrame, rename **X**
   to `X-renamed.md` in the file manager (content untouched). Switch back;
   open `X-renamed.md`; add a line and let it save.
9. **External rename *and* edit:** rename `X-renamed.md` to `X-again.md` in
   the other editor and append a paragraph in the same go, before switching
   back. Switch back and open it.
10. **External create:** in the other editor, create `Z.md` with a few lines.
    Switch back; open **Z**; edit and let it save.
11. **External delete:** in the file manager, delete **Z**. Switch back. Then
    create a new `Z.md` in the other editor with different content; switch
    back; open it.
12. **One file per device:** look inside the engram folder at
    `.brainframe/shared/`.
13. **A replaced image (step 14):** with an image (`.png`, `.jpg`) in the
    engram, open it in BrainFrame, then switch away and overwrite the file
    with a *different* image of the same name in the file manager. Switch
    back (the resume is what notices it — an image is not reconciled on
    open the way a note is); select the image; open Settings › Housekeeping.
14. **A save merges with an edit nothing noticed (#70, step 3):** in a
    terminal, run `sleep 10; echo 'appended outside' >> X.md` in the engram
    folder. Switch straight back to BrainFrame and start adding words to the
    *first* line of **X**, a few seconds apart, until at least 15 seconds
    have passed — so the save comes *after* the append; one early keystroke
    would save before it, and prove nothing. Keep BrainFrame focused
    throughout, then stop and wait for the chip to settle at `saved`. Run
    `cat X.md` in the terminal.
15. **Live, beside BrainFrame (#70):** put BrainFrame and the other editor
    side by side, with **X** open in both and the caret in the middle of
    **X**'s last line in BrainFrame. Without clicking into BrainFrame, add a
    line to the **top** of **X** in the other editor and save it. Watch
    BrainFrame.
16. **Live, under typing:** in a terminal, run
    `sleep 5; echo 'appended live' >> X.md` in the engram folder, then
    click into BrainFrame and keep typing on **X**'s first line — a word
    every second or so — for about ten seconds. Stop, and let it save.
17. **Live, in the tree:** with BrainFrame focused and nothing clicked, run
    `echo hi > Live.md` in the terminal; a few seconds later,
    `rm Live.md`; then `mkdir -p Deep/Er && echo hi > Deep/Er/Down.md`.
18. **A burst is one scan:** run
    `for i in $(seq 1 50); do echo "n $i" > "Burst$i.md"; done` in the
    engram folder, wait a few seconds, and open Settings › Housekeeping.
19. **An editing session is one card (Decision 10 of the watcher design):**
    dismiss every card in Housekeeping. With BrainFrame open, save **X** in
    the other editor four or five times, a minute or so apart, adding a
    line each time; then save a *different* note once. Open Settings ›
    Housekeeping. Then wait more than five minutes, save **X** once more,
    and reopen Housekeeping. Tap **Dismiss** on the newest card and reopen
    Housekeeping.

**Expected:**

- Steps 2, 3 and 4: **X** shows the externally added line(s) — each within a
  moment of the trigger — with the chip at `saved` and no "unsaved" state. No
  line is duplicated and none is lost.
- Step 5: the other editor sees all four lines. The save applied *on top of*
  the external lines rather than restoring the pre-edit text — this is the
  point of the whole feature, and the one a save-only test cannot see.
- Step 6: nothing visible changes in BrainFrame, and **X** on disk is LF
  again. This is Decision 10 (as in F10) and is expected, not a defect.
- Step 7: the typed text is on disk (the resume flushes the editor before it
  scans), and the chip settles at `saved`.
- Throughout: the pane never flickers to a spinner on resume; only a note that
  actually changed on disk is reloaded. **The caret stays where it was**,
  carried through the change (#70, step 4): after step 2 it is still in the
  middle of the same last line, not at the end of the text and not on the
  line that was added above it. A defect looks like a caret thrown to the
  end, or left at the old character offset — one line too high, since the
  text above it grew. This holds for a note the instance has no history for as
  well (an adopted one — F36): it is reloaded on the same triggers, without
  a Housekeeping card, because nothing became history.
- Step 8: `X-renamed.md` appears in the tree **on the switch back**, without
  clicking anything, and **X** is gone; the note opens with its content
  intact and saves normally. Nothing visible says "this is the same note" —
  that is the point; a defect here looks like a note that opens empty, or a
  second copy.
- **Steps 8–11, the tree itself:** every file the scan creates, moves, or
  removes shows up in the tree the moment that scan finishes — the resume
  is enough, no click, no restart. The tree re-lists only when a scan
  changed *what is listed*: after step 2 (content only) it must not
  flicker or lose its scroll position. A defect looks like a new file that
  is only listed after a restart, or a tree that redraws on every switch
  back.
- Step 9: as step 8, with the appended paragraph showing. A rename *plus* a
  rewrite of most of the note is allowed to come back as a fresh note (the
  similarity cutoff, biased toward missing); an appended paragraph is not.
- Step 10: **Z** appears on the switch back, opens, and saves like any
  other note.
- Step 11: the first **Z** disappears from the tree; the second one opens
  with its own content and none of the first's.
- Step 12: exactly **one** `<peerId>.db` file per BrainFrame install that has
  ever written to this engram, and nothing else the app did not put there.
  Two installs over one synced folder show two files. It is never renamed,
  and it is small (kilobytes). **It is there even if you quit immediately:**
  open a fresh copy of a folder and quit within a second or two of the
  window appearing — inside the map writer's 5 s debounce — and the file
  must still exist, because quitting flushes it. Then delete the file by
  hand and relaunch: it is back after the first scan, rebuilt from the
  catalog, with a row per note this install minted. A defect looks like a
  folder with no file for an install that has minted notes in it — which,
  before this, was what a quick launch-and-quit left behind, and what made
  every other device mint its own identity for every note.
- Step 13: the viewer shows the new image, and Housekeeping's newest scan
  card counts it — "1 note updated from disk" — the same wording as a text
  note that changed. The file itself is byte-identical to what was copied in:
  BrainFrame never rewrites an image. A defect here looks like the card
  saying nothing (the replacement was not noticed) or the image reverting.
- Step 14: `cat` shows **both** the word typed in BrainFrame and
  `appended outside`, and so does BrainFrame's editor once the chip reads
  `saved`. With the watcher, `appended outside` usually shows up in the
  editor within a second of the append, before the save — step 16 is that
  case. Either way the caret stays on the first line, where you were typing.
  A defect looks like `appended outside` missing from the file: the save
  wrote over an edit it never saw, which is what it did before #70 step 3.
- Step 15: within about a second, and **without BrainFrame being clicked**,
  the new line appears at the top of **X** in BrainFrame. The caret stays
  in the middle of the last line — on the same word, not one line too high
  — and the chip stays at `saved`: a reload is not an edit. Housekeeping
  gains a card "from the watcher" saying "1 note updated from disk",
  **whichever way the other editor saves** — writing the file in place, or
  writing a copy and renaming it over, as many do. Before Decision 10 the
  first left no card and the second did; a defect looks like that
  difference coming back.
- Step 16: `appended live` appears at the end of **X** while you are still
  typing, **without the caret moving** and without any typed word going
  missing. After the save, the file on disk has both the words and
  `appended live`. This is the merge on reload the resume could never show:
  a defect is a word that vanishes, or the caret thrown to the end.
- Step 17: `Live.md` appears in the tree within a couple of seconds, goes
  again after the `rm`, and `Deep/Er/Down.md` appears inside its new
  folders — no click, no switch away and back.
- Step 18: all fifty notes appear in the tree, and Housekeeping's newest
  scan card is **one** card "from the watcher" counting them — not fifty.
  A burst of events is one batch, and one scan.
- Step 19: the saves are **one** card, headed with a dated time range
  ("Sep 28, 5:16 PM–5:24 PM · from the watcher"), reading "2 notes updated
  from disk" — **X** counted once however many times it was saved, and the
  other note with it. A run that crosses midnight names both dates. The
  save after the five-minute wait is a **second**, newer card headed with
  a single dated time. Dismiss on the newest card removes only that
  card; the older one is still there on reopen. A defect looks like a card
  per save, a count of saves rather than of notes, or a Dismiss that leaves
  part of its card behind.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ | ✓ | ✓ if the engram folder is reachable by a second app (a files/editor app over shared storage); otherwise **N/A** — nothing else can write into the app's private folder. Steps 14–19 also need that app to write while BrainFrame stays in the foreground — split screen — or they are **N/A** | as Android | ✓ if the engram is in a Files-visible location; otherwise **N/A** — same reason as Android. Steps 15–19 **N/A** — iOS has no folder watching, and Housekeeping says so (F41); edits made in Files are picked up on the way back | ✓ for steps 3–6 and 14–19 with the files edited over SSH — the watcher is the only live trigger here; step 2 and 7 **N/A** — flutter-pi has no window focus, so there is no resume event; step 13 via a relaunch instead of a resume, for the same reason |

- **No window of loss:** a keystroke made between a reload's trigger and the
  reload itself is merged with the external edit, not dropped (#70, step 4)
  — step 16 is that case, stretched to seconds.
- **Where the watcher is off** — iOS, or a folder it cannot watch (F41) —
  edits made while the app is focused wait for the next trigger, exactly as
  before #70, and a save made meanwhile still merges rather than overwrites
  (step 14).
- **Inspection point:** a note that fails to reconcile (an unreadable file,
  invalid UTF-8) is skipped, logged under `brainframe.engram.drift`, and tried
  again on the next scan; the rest of the engram still reconciles. There is no
  UI for it yet (Housekeeping, step 13). The same log names every note the
  scan created, moved, or tombstoned, and calls out a delete-plus-create in
  one scan — the rename-past-recognition case, whose lost history has no
  surface yet either.
- **Inspection point (step 14):** an image's history is a register of its
  hash and size, never its bytes. After step 13 the engram's `metadata.db`
  (under the app-data directory) has grown by well under a kilobyte, however
  large the image — covered by the automated tests, since the file is not
  reachable from the UI.
- **Dot-directories are not notes.** A `.obsidian/` or `.git/` folder inside
  the engram must never gain entries in `.brainframe/shared/`; the tree
  already hides them (F4), and the scan uses the same rule.
- **In-app rename, move, and delete (F12–F14) report to the same catalog**,
  so a note renamed inside BrainFrame keeps its history exactly as one renamed
  outside does — there is no visible difference to check, only the absence of
  one.

### F30 — Adopt a folder: confirmation, progress, usable while it runs

As of CRDT step 12, turning a plain folder into an engram asks first, and the
scan that brings its files into the note catalog runs behind the UI with a
progress bar rather than in front of it. The same scan runs on the **first
launch of an engram that predates the catalog**, so this case is also how an
existing engram's first open after the upgrade should look. Since #168 the
dialog is up from the moment the folder is picked — showing the folder being
listed and counted, with Cancel — and becomes the confirmation in place once
the counts are in, so a large folder never leaves the window silent. Use a
folder with a few dozen files, including a dot-directory (`.obsidian/` or a
`.git/`) and at least one CRLF file; on the Pi, a few hundred files makes the
progress bar easy to watch. Steps 9–11 want a large folder — a few thousand
files, a checkout of a big repository will do. Step 12 wants a folder with
one file much larger than the rest — a few dozen notes beside a video of a
few hundred MB.

**Steps:**

1. Engram switcher → **Open folder…** → pick a plain folder (no
   `.brainframe/`). Watch the dialog come up, then read it before touching
   it.
2. **Cancel.** Look inside the folder.
3. Repeat step 1 and choose **Adopt**. Watch the sidebar.
4. While the bar is still moving, select a note that is low in the tree —
   one the bar has plainly not reached — and type a character; let it save.
5. Let the bar finish. Look inside the folder's `.brainframe/`.
6. **Interrupt:** quit the app (or switch engrams) while the bar is still
   moving on a fresh adoption of a larger folder. Relaunch / switch back.
7. Once the bar has finished, check the CRLF file in another editor before
   opening it in BrainFrame; then open it, save an edit, and check again.
8. Open a file inside the dot-directory in another editor and look for it in
   BrainFrame.
9. **A large folder:** repeat step 1 with the folder of a few thousand files.
   Watch the dialog; move the window while it counts.
10. Repeat step 9 and, while it is still counting, **Cancel**. Look inside
    the folder; open the switcher.
11. Repeat step 9 and let it finish. **Cancel** the confirmation.
12. **A large file:** repeat step 3 with the folder holding the large file.
    Watch the sidebar bar while it is on that file.

**Expected:**

- Step 1: the dialog is up **at once** — *Looking at “name”…* over a thin
  bar, captioned *Listing its files…* and then *n of N files*, with only
  Cancel — and, for a folder this size almost immediately, becomes in the
  same dialog **Adopt this folder?** naming the folder, saying a
  `.brainframe` folder is added inside it, giving the count of files that
  become notes (**not** counting anything under a dot-directory), and — only
  when there are any — how many of them use Windows line endings and will be
  converted to LF **now**. A folder with no CRLF text files says nothing
  about line endings. A CRLF `.png` or other blob is not counted.
- Step 2: nothing written — no `.brainframe/`, the switcher unchanged.
- Step 3: the browser switches to the folder at once; a thin progress bar
  with "Adopting notes… *n* of *N*" appears at the top of the sidebar and
  advances; the tree, reader, and editor all work meanwhile. The bar's
  length follows **bytes**, not files, so it need not be at *n / N* of its
  width — the caption is the count, the bar is the work.
- Step 4: the note opens and saves normally. It does not open empty, and it
  is not duplicated when the bar reaches it.
- Step 5: the bar disappears entirely (no empty strip left behind);
  `.brainframe/` holds `engram.json` and `shared/<peerId>.db`.
- Step 6: the app comes back with no complaint, the bar resumes with the
  remaining count, and no note appears twice. Nothing is tombstoned by the
  interrupted pass.
- Step 7: the CRLF file is LF on disk as soon as the bar has passed it —
  before it is ever opened in BrainFrame. Check it in the other editor, then
  open and save it: no further change. An LF file's modification time is
  untouched by adoption; a blob's bytes are byte-identical.
- Step 8: the dot-directory's contents never appear in the tree and never
  gain a note.
- Step 9: *Looking at “name”…* stays up for as long as the folder takes: the
  bar sweeps while the folder is listed, then reads *n of N files* and
  advances in steps — not once per file — to *N of N*. The window moves and
  repaints meanwhile; nothing else on screen changes. Then the confirmation,
  in place, with its counts.
- Step 10: the dialog closes at once; no `.brainframe/` inside the folder;
  the switcher unchanged; and no **Adopt this folder?** appears afterwards.
- Step 11: as step 2.
- Step 12: the bar advances **during** the large file — in steps, for as long
  as the file takes — while the caption holds on the same *n* of *N*; the
  notes after it take the bar the rest of the way almost at once. It never
  sits still on one tick for the whole file. If the file is replaced or
  deleted while the bar is on it, the bar goes on with the remaining notes and
  disappears when they are done — it never stalls.
- On every later launch of the same engram there is **no** progress bar: the
  steady-state scan has nothing to adopt and shows nothing.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ | ✓ | ✓ once file access is granted (F39); push the test folders to the device's shared storage first (`adb push`), and check step 7's file with `adb shell cat -v` | as Android | ✓ through the Files document picker (F40); put the test folders in Files first, and check step 7's file from a Mac or with a text-viewer app | steps 1–2 and 9–11 **N/A** — no native dialog; steps 3–8 and 12 apply to the first launch of an existing engram, and this is the platform where the bar matters: minutes for a large folder, and minutes for the one file of step 12, which is where a bar that only ticks per file reads as hung |

- **Progress on e-ink:** the bar advances in discrete steps — at most a few a
  second, whether between notes or within a large file — and stops moving
  when done; no animation. Report it if the bar is redrawn while nothing is
  being adopted. The adoption dialog is held to the same
  rule: a handful of redraws while it counts, and under Reduce Motion the
  listing bar is still rather than sweeping.
- **A11y:** the bar's caption is its accessible label and is a live region, so
  a screen reader hears the count change and the finish without polling. So
  is the dialog's caption while it counts.
- **Inspection point:** the count in the dialog is the number the scan mints;
  a mismatch between the two is a bug in one filter or the other.

### F31 — The note size ceiling: a note that arrives too large

As of ceiling step 18, a text file larger than the engram's note size limit —
128 KiB on disk, the same on every device — cannot keep a character history,
so when the scan first meets it, it is tracked as a **plain file**: it opens
and saves like any note, but each save replaces the file whole (no history,
no merging), and BrainFrame says so rather than asking. The manual-testing
engram carries one such file, `reference/logger-export-full-transcript.md`
(about 136,000 bytes). This case drives that first meeting; the doors a note
can hit the limit through *after* it is tracked (editing past it, an external
edit that grows it) are later steps and are not testable yet.

**Steps:**

1. Reset the fixture engram (`git checkout -- test/fixtures/engram` and
   `git clean -fd test/fixtures/engram`), and make sure it has never been
   opened by this install — or forget it in Housekeeping first, so its
   catalog is gone. Launch with `--engram test/fixtures/engram` and wait for
   the adoption bar to finish.
2. Open **Settings › Housekeeping** and read the ledger and the newest scan
   card.
3. Open `reference/logger-export-full-transcript.md` in the editor. Add a
   line at the top and let it save (`saved`). Check the file in another
   editor.
4. Quit and relaunch; open the note again, then open Housekeeping again.
5. In another editor, append a paragraph to the same file; switch back to
   BrainFrame (resume) and open Housekeeping.
6. In the file manager, copy `daily/2026-05-02.md` to a new name; switch
   back and open Housekeeping.

**Expected:**

- Step 1: once the bar is gone, a brief notice at the bottom of the window:
  **1 file was too large to keep a history. See Settings › Housekeeping.**
  It appears once and goes away on its own; nothing else is different.
- Step 2: the ledger has a line *1 note is a plain file: it was larger than
  131,072 bytes when it arrived, so it keeps no history and its saves replace
  each other whole.* The newest card reads "*N* created, **1 too large to
  keep history**" and carries an emphasised line naming the path and ending
  *To keep a history, move some of the content into another note.*
- Step 3: the note opens in the editor like any other and saves normally —
  the chip reaches `saved`, and the other editor sees the added line. The
  status bar at the bottom says *Plain file — edits are saved whole; no
  history or merging* in place of any size warning (F33).
- Step 4: the edit is still there. Housekeeping's ledger still says **1**
  plain file — it stays one — and no new scan card appeared for a clean
  relaunch.
- Step 5: the newest card says "1 note updated from disk" — an external
  change to a plain file is recorded like any other — and the file keeps the
  paragraph exactly as written.
- Step 6: the copied daily note is "1 created", **not** too large: an
  ordinary note under the limit is tracked with a history as before.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ | ✓ | ✓ if the engram folder is reachable by a second app; step 1's `--engram` **N/A** — adopt the folder through the app instead | as Android | as Android | ✓ with the file edited over SSH; step 5's resume **N/A** — relaunch instead; the notice, if it animates, is the Reduce Motion question of D2 |

- **Never asked, only told:** there is no dialog at step 1. A file that
  arrives over the limit has no history to lose, so tracking it as a plain
  file is reported, not consented to (ceiling design, Decision 6). Report a
  dialog here as a defect.
- **Irreversible:** trimming the note under the limit does **not** make it a
  history-keeping note again — that is by design (Decision 3). The path to a
  history is a new note with the content.
- **A11y:** the notice is read by a screen reader as it appears; the ledger
  and card lines are plain text in reading order.
- **Declarative-trap probe:** after step 3 the ledger count is unchanged
  because the note is *still* a plain file, not because the pane is stale —
  leave and reopen Housekeeping to confirm.
- **Inspection point:** the file is never read whole to decide its size; the
  decision is a `stat`. Not observable by hand; covered by the automated
  tests with a store that refuses to read the file.

### F32 — The note size ceiling: a note that grows too large outside the app

As of ceiling step 20, a note BrainFrame already tracks — one with a history
— that is edited *outside* the app past the 128 KiB limit is not converted
behind the user's back and not read into memory. It waits: the file is left
exactly as found, the note opens read-only, and Settings › Housekeeping
offers two ways out — **Reconstruct** the last version BrainFrame saved
(keeping the larger file beside it) or **Convert** it to a plain file. This
case drives both. Use the fixture engram and any editor that can write to
its folder; the appended text can be anything, as long as the file ends up
over 131,072 bytes.

**Steps:**

1. Open `about.md` in BrainFrame and make a small edit; let it save. Quit.
2. In another editor, append enough text to `about.md` to take it past
   131,072 bytes (paste a long paragraph fifty times). Relaunch BrainFrame.
3. Select `about.md` in the tree. Try to type in it.
4. Open **Settings › Housekeeping** and read the section above *Recent
   scans*, then the newest scan card.
5. Tap **Reconstruct**. Read the pane, then go back and look at the tree
   and at the folder in the file manager.
6. Select `about.md`; then select `about (oversized).md`.
7. **Convert:** repeat steps 1–2 with `gear/checklist.md`; in Housekeeping,
   tap **Convert to a plain file**. Then open `gear/checklist.md`, edit it,
   and let it save; check the file in the other editor.
8. **Trimmed outside:** repeat steps 1–2 with `daily/2026-05-09.md`, then —
   before opening Housekeeping — trim the appended text away in the other
   editor and switch back to BrainFrame (resume).
9. **Restart:** repeat steps 1–2 with `maps/overview.md` and quit BrainFrame
   *without* opening Housekeeping. Relaunch and open Housekeeping.

**Expected:**

- Step 3: the note shows in the reader, not the editor, under a banner:
  *This note grew past the size limit outside BrainFrame and is read-only
  until you decide what to do with it: use "Over the size limit" below, or
  Settings › Housekeeping.* No Edit/Preview toggle, no save chip; typing
  does nothing. The status bar at the bottom shows the file's counts with
  the limit beside the bytes and a red **Over the size limit** button (F34
  drives it). The file on disk is untouched.
- Step 4: an **Awaiting your decision** section with one card: *about.md is
  now N bytes; the limit is 131,072.* — N being the size the other editor
  shows — then a line explaining both choices, naming `about (oversized).md`,
  and two buttons. The newest scan card reads "1 awaiting a decision" with
  an emphasised line naming the path.
- Step 5: the section disappears at once (not greyed, gone); a new card
  "*time* · by request — 1 reconstructed" says `about.md` was restored and
  the larger file is kept as `about (oversized).md`. The tree and the folder
  both show `about (oversized).md` beside `about.md`; the folder's
  `about.md` is the version from step 1, and `about (oversized).md` is
  byte-for-byte the file from step 2.
- Step 6: `about.md` opens in the **editor** again with the step 1 content,
  and edits save. `about (oversized).md` opens in the editor too — it is a
  plain file now (F31), and the ledger's plain-file count went up by one
  after the scan that found it (resume or relaunch).
- Step 7: the card goes; a "by request — 1 made a plain file" card appears;
  the file is byte-for-byte the step 2 version; it opens in the editor and
  saves; the other editor sees the edit; the ledger's plain-file count is
  one higher. No `(oversized)` copy is made.
- Step 8: no card ever appears for it, and Housekeeping's newest card says
  "1 note updated from disk": trimmed back under the limit, it is ordinary
  drift, and the trim is now part of its history.
- Step 9: the section is there after the relaunch, exactly as in step 4 —
  the state is kept in the engram's database, not in memory.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ | ✓ | ✓ if the engram folder is reachable by a second app; otherwise **N/A** | as Android | as Android | ✓ with the file edited over SSH; step 8's resume **N/A** — relaunch instead |

- **Never automatic:** nothing here happens without a tap on one of the two
  buttons, except step 8's return to normal — which loses nothing. Report a
  conversion or a reconstruction that happened on its own.
- **Nothing destroyed:** Reconstruct keeps the larger file; Convert keeps it
  in place. A test that ends with the appended text gone from every file is
  a defect.
- **A11y:** the banner is a live region; each button is labeled with the
  note's path ("Reconstruct about.md", "Convert about.md to a plain file").
- **Declarative-trap probe:** after either button the section re-reads from
  the catalog — a card that stays until the pane is reopened is a bug.
- **Inspection point:** the oversized file is never read whole at any point
  — the decision is a `stat` and Reconstruct is a rename. Not observable by
  hand; the automated tests use a store that refuses to read it.

### F33 — The editor's status bar: counts, the size warning, the regime

As of ceiling step 21, the editor has a status bar along its bottom edge:
the note's size in **bytes as it will be on disk**, its **words**, and its
**lines**, each labeled. Within 10 % of the note size limit (117,965 of
131,072 bytes) a **Near the size limit** button appears beside them and
opens an explanation; for a note that is a plain file (F31, F32) the same
slot says so instead. The fixture engram carries a note exactly one byte
under the warning, `reference/point-count-tally-near-limit.md`.

**Steps:**

1. Open `index.md` in Edit mode. Read the bar. Type a word; wait a moment;
   read it again. Delete the word.
2. Open `reference/point-count-tally-near-limit.md`. Read the bar. Type one
   character at the very end. Delete it.
3. With the character typed again, tap **Near the size limit**. Read the
   dialog; tap **OK**.
4. Open `reference/logger-export-full-transcript.md` (the plain file from
   F31). Read the bar.
5. Open `daily/2026-05-02.md`; switch to **Preview**; read the bar. Switch
   back.
6. With a screen reader on (VoiceOver, TalkBack, NVDA), repeat step 2 and
   listen at the moment the character is typed; then focus the button.
7. Increase the system text size two steps and repeat step 2.

**Expected:**

- Step 1: *Bytes: 1,562 · Words: 182 · Lines: 47* for the unmodified
  fixture; after the typed word the bytes and words are higher within a
  fraction of a second — not on every keystroke, but by the time you look —
  and back after the delete. No limit is shown and no warning.
- Step 2: *Bytes: 117,964 · Words: … · Lines: …* and no warning. After one
  character: *Bytes: 117,965 of 131,072 · …* and an amber **⚠ Near the size
  limit** at the right. After the delete: the limit and the button are gone.
  The change is a repaint, not an animation.
- Step 3: a dialog titled **Approaching the size limit**: *This note is
  117,965 bytes; the limit for a note that keeps its history is 131,072.
  Above it, BrainFrame cannot keep the note's edit history or merge changes
  from other devices.* — then what to do (move content to another note or
  trim it) and what happens past the limit (you will be asked to undo or to
  keep it as a plain file). OK closes it; nothing else changes.
- Step 4: the counts, and in the warning's slot *Plain file — edits are
  saved whole; no history or merging.* Never a warning here, however large
  the note.
- Step 5: the bar stays under the preview, with the same counts — it counts
  the buffer, not the view.
- Step 6: the button is announced as it appears (a live region) and reads
  *Near the size limit: 117,965 of 131,072 bytes. Opens an explanation.* The
  counts read in order as plain text.
- Step 7: the bar's text scales; the counts stay on one line with the button
  beside them or, if there is no room, the counts truncate with an ellipsis
  and the button stays whole and tappable.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ | ✓ | ✓; step 7 via Accessibility › Font size | as Android | ✓; step 7 via Dynamic Type | ✓; the bar repaints on the next push — after a typed character it is right by the next screen refresh, not before |

- **The unit is bytes on disk, not characters** (ceiling Decision 1): type a
  CJK character or an emoji and the byte count rises by 3 or 4, not 1.
  Words are runs of non-whitespace — `#` on its own is a word, and a CJK
  sentence without spaces is one word; that is by design.
- **Never per keystroke:** the bar lags a burst of typing by up to ~150 ms
  and then shows the final count. Report it if the editor stutters while
  typing in the large note — that is what the coalescing exists to prevent.
- **Declarative-trap probe:** after the delete in step 2 the limit and the
  button must actually disappear, not linger greyed.
- **Inspection point:** the warning threshold is the engram's ceiling × 0.9,
  rounded up; an engram whose `engram.json` records a lower ceiling (F26's
  probe) warns at 90 % of that instead.

### F34 — The wall: typing or pasting past the limit, and the external door

As of ceiling step 22, a note that goes past the 128 KiB limit *in the
editor* is never saved as it is and never converted without asking. Typing
past it is allowed, but the save is withheld — the chip says **Too large to
save** — until the user rolls back or converts. A paste that would cross
the line is refused at the paste and the user is asked. And a note that
grew past the limit outside the app (F32) offers its two choices on the
same status bar. Use the fixture's near-limit note,
`reference/point-count-tally-near-limit.md` (117,964 bytes; the limit is
131,072, so there is room for ~13 KB of typing before the wall, and one
pasted paragraph of that size crosses it).

**Steps:**

1. Open the near-limit note. Paste a paragraph of about 14,000 bytes at the
   end (any text; a copy of the note's own header lines fifty times over
   will do). Read the dialog. Choose **Undo the paste**.
2. Paste the same paragraph again; choose **Convert to a plain file**.
   Read the chip and the bar; check the file in another editor.
3. Reset the fixture. Open the near-limit note again and, at the end, hold
   a key down until the byte count passes 131,072. Wait ten seconds. Read
   the chip and the bar; check the file in another editor.
4. Tap the chip (or the bar's button). Read the dialog. Choose **Cancel**;
   then open it again and choose **Roll back**.
5. Type past the limit again; this time choose **Convert to a plain file**.
   Check the file in another editor; open Housekeeping.
6. Reset the fixture. Type past the limit; without choosing, select another
   note in the tree. **Cancel.** Then select it again and **Roll back**.
7. Type past the limit again; without choosing, quit — once each way: the
   close button, Ctrl/Cmd+Q, File › Exit. **Cancel** each time. Then quit
   again and **Convert to a plain file**; relaunch and open the note.
8. Type past the limit again; open the engram switcher and pick another
   engram. **Cancel.**
9. Grow `about.md` past the limit outside the app as in F32 step 2; relaunch;
   select `about.md`; tap **Over the size limit** on the bar. Choose
   **Reconstruct**. Then repeat with `gear/checklist.md` and choose
   **Convert to a plain file** from the bar's dialog.

**Expected:**

- Step 1: the pasted text vanishes from the field at once and a dialog
  **Over the size limit** says *The pasted text would make this note N
  bytes; the limit … is 131,072. The paste has not been applied.* with
  **Undo the paste** and **Convert to a plain file**. After Undo the note is
  exactly as before, the chip says `Saved`, and nothing was written.
- Step 2: the pasted text reappears at the end, the chip goes to `Saved`,
  the bar's slot says *Plain file — edits are saved whole; no history or
  merging*, and the other editor shows the file with the paragraph.
- Step 3: the wall arrives one character at a time: at 131,073 bytes the
  chip turns red — **⊘ Too large to save** — and the bar reads *Bytes:
  131,073 of 131,072* with a red **⊘ Over the size limit**. Typing keeps
  working. After ten seconds nothing has been written: the other editor
  still shows 117,964 bytes.
- Step 4: the dialog says *This note is now N bytes … It cannot be saved as
  it is.* with **Cancel**, **Roll back**, **Convert to a plain file**.
  Cancel leaves the wall standing. Roll back puts the field back to the last
  saved text — the typed run is gone — the chip says `Saved`, and still
  nothing was written.
- Step 5: the typed text stays, the chip goes to `Saved`, the file in the
  other editor holds the typed text, the bar shows the plain-file line, and
  Housekeeping's newest card reads "*time* · by request — 1 made a plain
  file".
- Step 6: the **Over the size limit** dialog opens *before* the selection
  changes; after Cancel the same note is still open with the typed run
  intact and the chip still red. The second time, Roll back closes the
  dialog and the other note opens. Nothing was written either time.
- Step 7: each quit opens the same dialog and **Cancel keeps the window
  open** — the app is still running, the note still on screen, the typed
  run still there. Convert closes the dialog, the app quits, and after the
  relaunch the note holds the typed text as a plain file (the bar says so).
- Step 8: the dialog opens and Cancel leaves the engram where it was.
- Step 9: for `about.md` the dialog says *This note grew to N bytes outside
  BrainFrame … Reconstruct restores … "about (oversized).md" … Convert keeps
  this file as it is …* with **Cancel**, **Reconstruct**, **Convert to a
  plain file**. Reconstruct: the note opens in the **editor** at its saved
  text, and the tree shows `about (oversized).md`. Convert (checklist): the
  note opens in the editor with the grown text, the bar shows the plain-file
  line, and no `(oversized)` copy is made.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ | ✓ | step 7 **N/A** — no quit gesture; step 9 needs a second app over the folder | as Android | as Android | step 7 via the menu bar only; step 9 with the file edited over SSH; the chip and bar update on the next push |

- **Paste vs typing:** a paste is "more than one character at once, crossing
  the line". A hardware key held down crosses one character at a time and
  reaches the wall; an IME that commits several characters at once may be
  treated as a paste — report it if that happens for ordinary CJK input.
- **Never fights the keyboard:** typing past the wall is never blocked, only
  the save. Report a keystroke that is swallowed.
- **A11y:** the chip is a button labeled *Too large to save*; the bar's
  button reads *Over the size limit: N of M bytes. Opens the choices.* and is
  a live region, so the moment of crossing is announced.
- **Declarative-trap probe:** after Roll back, the field's text must actually
  change (the typed run disappears), not just the chip.
- **Nothing lost without a choice:** the only ways to lose an over-limit
  buffer are a crash and a power cut. A file switch, an engram switch, or a
  quit that happens without the dialog — or with it, after Cancel — is a
  defect.
- **External edit under the wall:** with the wall up, change the same file in
  another editor and switch back. The buffer is kept (not replaced by the
  file); after Roll back the note shows the other editor's version.

### F35 — Housekeeping: raising the note size limit, and Open on a notice

As of ceiling step 23, Housekeeping shows the engram's note size limit and
this build's capability, and — when the limit is below the capability, as
it is for an engram last changed by an older build — offers the one change
there is a reason for: raising it to the capability, with a confirmation
that says what will happen first. There is no lowering and no menu of
values. And every notice that names a note carries an **Open** button that
goes straight to it. Use the fixture engram, fresh (reset it, forget it in
Housekeeping if this install has seen it, and launch with
`--engram test/fixtures/engram`). Today's build cannot produce an engram
below its own capability, so the probe stands in for the older build by
hand.

**Steps:**

1. Open **Settings › Housekeeping** and read the **Note size limit** card.
2. Open `daily/2026-05-02.md`, paste enough text to take it to about 70,000
   bytes (the status bar shows the count), and let it save. Quit.
3. **The older build, by hand:** edit `.brainframe/engram.json` to record
   `"noteSizeCeilingBytes": 65536`. Relaunch; open Housekeeping and read the
   pane.
4. Tap **Open** on the awaiting card for `daily/2026-05-02.md`.
5. Back in Housekeeping, tap **Raise to 131,072**. Read the dialog;
   **Cancel**.
6. Tap **Raise to 131,072** again; tap **Raise the limit**. Read the pane.
   Look at `engram.json` in the file manager.
7. On the newest scan card, tap the **Open** button naming the note.
8. Quit and relaunch; open Housekeeping.
9. **The other side:** with the app closed, edit `engram.json` to record
   `"noteSizeCeilingBytes": 1000000` and relaunch (F26's probe).

**Expected:**

- Step 1: *Text notes up to 131,072 bytes keep their edit history on this
  engram; every device that opens it enforces the same limit. This
  BrainFrame can open notes up to 131,072 bytes.* — and **no button**: at
  the capability there is nothing to change to.
- Step 3: the card says *Text notes up to 65,536 bytes …* and *This
  BrainFrame can open notes up to 131,072 bytes*, with one button, **Raise
  to 131,072**; an **Awaiting your decision** section lists
  `daily/2026-05-02.md` at its size with the limit 65,536; the launch scan's
  card says "1 awaiting a decision" and names it.
- Step 4: Settings closes and the note is open, read-only, with the bar's
  **Over the size limit** (F34 step 9's surface). Nothing was changed.
- Step 5: **Raise the limit to 131,072 bytes?** — *1 note waiting for your
  decision will be editable again. Every device that opens this engram will
  enforce the new limit; a device running a BrainFrame that cannot open
  notes this large will refuse to open the engram until it is updated.*
  Cancel changes nothing: the card still says 65,536 and still offers the
  raise.
- Step 6: a brief notice, *The note size limit is now 131,072 bytes.* The
  awaiting section is gone (the note is back under the limit and live) —
  without leaving the pane; a new scan card "*time* · by request" appears;
  the card says 131,072 and the button is gone. `engram.json` now contains
  `"noteSizeCeilingBytes": 131072`.
- Step 7: Settings closes and the note opens in the **editor**, its text
  intact, chip `Saved`.
- Step 8: the limit is still 131,072 — it lives in the engram, not the
  session — and the card is a statement again.
- Step 9: refused as F26 describes — the reason the raise dialog warned of,
  seen from the device that cannot follow.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ | ✓ | ✓ | ✓; steps 3 and 6 need a files app over the folder | as Android | as Android | ✓; the confirmation dialog is one push, the result another |

- **Counted before, not after:** the number in the raise dialog is the
  number of waiting notes that then go live. A waiting note larger than
  131,072 itself is not counted and stays where it is. Report a mismatch.
- **Never automatic:** nothing changes without **Raise the limit**; a
  scan, a launch, or a rename must never alter the limit (F26's rename
  probe) or invent the field. And never downward: no control on this card
  lowers the limit.
- **A11y:** the raise button is labeled *Raise the note size limit to
  131,072 bytes*; each Open button *Open &lt;path&gt;*; the confirmation is an
  adaptive dialog with Cancel first.
- **Inspection point:** older scan cards state the limit as it is *now* —
  after step 6, a card from step 3's launch reads "Larger than 131,072
  bytes" for a note that was judged against 65,536. The record keeps no
  per-scan limit. Known, not a defect.

### F36 — Two BrainFrames over one folder (a second device, before sync)

There is no sync transport yet, but the *local* half of sync is real, and on
Linux it can be exercised with two instances of the app acting as two
devices: each gets its own app-data directory — so its own `metadata.db` and
its own peer ID — and the engram folder is the only thing they share. That
is exactly the pre-sync state of two machines over a Dropbox-style folder,
and it shows what the design calls "identity is shared, history is not": the
second instance to open the folder **adopts** every note's ULID from the
first's identity map but has no history for any of them, so it edits them
as plain files until a log arrives (**#67**). Two things must nevertheless
hold: nothing is lost across the two, and neither editor sits on stale text.

Set-up (Linux). Two terminals, one shared folder, two data homes:

```bash
cp -r test/fixtures/engram /tmp/shared-engram
XDG_DATA_HOME=/tmp/deviceA flutter run -d linux \
  --dart-entrypoint-args=--engram --dart-entrypoint-args=/tmp/shared-engram \
  --dart-entrypoint-args=--ignore-config \
  --dart-entrypoint-args=--window-title --dart-entrypoint-args="BrainFrame A"
XDG_DATA_HOME=/tmp/deviceB flutter run -d linux \
  --dart-entrypoint-args=--engram --dart-entrypoint-args=/tmp/shared-engram \
  --dart-entrypoint-args=--ignore-config \
  --dart-entrypoint-args=--window-title --dart-entrypoint-args="BrainFrame B"
```

The titles (F23 step 8) are what let you tell the two windows apart in the
switcher; the rest of this case calls them **A** and **B**.

Start **A** first and let it settle before starting **B**. **Never** run
two instances with the *same* `XDG_DATA_HOME`: that is two writers on one
`metadata.db` with one peer ID, which the design forbids and nothing
guards against.

**Steps:**

1. In **A**, open `index.md`. Switch focus to **B** and open `index.md` there.
2. In **B**, add a line and let it save (`saved`). Switch focus to **A**.
3. In **A**, with the new line showing, add a line of your own and let it
   save. Switch focus to **B**.
4. **The stale-buffer trap:** in **B**, with `index.md` still open, add a
   line and switch to **A** *within the 5 s debounce*. In **A**, without
   touching `index.md`, switch straight back to **B**.
5. In **B**, create a new note `Something New.md` with a line of text; let
   it save. Switch to **A**.
6. In **A**, open `Something New.md`, add a line, let it save. Switch to
   **B**; then back to **A** once more.
7. In **B**, with `Something New.md` open, switch to **A**; in **A**, edit
   the note and let it save; switch back to **B**.
8. In the file manager, rename `Something New.md` to `Renamed.md` while
   both apps are unfocused. Focus **A**, then **B**; open `Renamed.md` in
   each.
9. Open **Settings › Housekeeping** in each instance and read the scan
   cards.
10. **History arrives (optional, needs the monitor):** quit **B**. Run
    `dart run bin/bfmon.dart deliver /tmp/deviceA /tmp/deviceB` from the
    repo root, then relaunch **B** and open `index.md`. Add a line in **B**
    and let it save. Switch to **A**.
11. **Each device names itself.** In **A**, Settings › Engram › This device,
    set **Name in this engram** to `jdoe A` and Save; in **B**, `jdoe B`.
    Then, in a terminal, run:

    ```bash
    for f in /tmp/shared-engram/.brainframe/shared/*.db; do
      sqlite3 "$f" 'SELECT peer, name FROM bf_peer'
    done
    ```

    Quit both, relaunch them (same commands), and run it again.
12. **The names in Housekeeping.** With the names from step 11 set, open
    **Settings › Housekeeping** in **B**. Read the ledger, then open the
    **Details** of a card that says "adopted".
13. **A retirement (the device names design, *Why now*).** Unfocus both.
    In **A**, create `Twin.md` with a line of text and let it save; then,
    **within 5 seconds** — before A's identity map is written — focus **B**,
    so B's scan finds the file before A's claim and mints its own identity.
    Wait 10 seconds. Focus **A**, then **B**, and open Housekeeping in
    **B**; open the Details of the newest card.

**Expected:**

- Step 2: **A** shows B's line within a moment of regaining focus, at
  `saved`. The resume scan reconciled B's plain-file write into A's history
  (A minted `index.md`, so A has a history for it).
- Step 3: **B** shows both lines. B has no history for `index.md` — it
  adopted A's ULID — so nothing was reconciled; B's editor was told the
  file changed underneath it and reloaded. Same appearance as step 2, by a
  different route, and that is the point: **a note this instance cannot
  reconcile still reloads when its file changes.** A defect looks like B
  showing only its own line until you click away and back.
- Step 4: the line typed in **B** is on disk *before* **A** scans — losing
  the window flushes the editor (F10 step 6b) — so **A** shows it on that
  first switch, not the second. A defect looks like A missing the line on
  the first switch and picking it up on the next.
- Step 5: **A** lists `Something New.md` as soon as it regains focus — no
  click, no restart. Usually A adopts B's ULID outright; if A's scan raced
  B's map write, A minted its own and the *next* scan retires it in favour
  of the lower ULID (Decision 9) — either way, by the end of step 6 the
  note has one identity on both sides.
- Step 6: **B** shows A's line. **A**, on the second switch, shows nothing
  new and nothing lost.
- Step 7: **B** reloads A's edit while holding the note open, as step 3.
- Step 8: both instances list `Renamed.md` and neither lists
  `Something New.md`; the note opens in each with its content intact. The
  instance that holds it *without* a history matched the rename by the
  file's hash — a defect looks like a tombstone and a second copy of the
  note in Housekeeping's ledger.
- Step 9: every card describes a change to *that* instance's history —
  "updated from disk", created, moved. **No card is made for a reload that
  made no history** (steps 3 and 7 on **B**): the editor was told, the
  ledger was not.
- Step 10: `deliver` prints one line per note, `promoted historyPending →
  live` for each note A minted, and **B** relaunches with everything exactly
  as it was — nothing visible changes in the window, which is the point: B
  now holds the *history*, not just the files. B's new line reaches **A** as
  before, but in the monitor it now appears on **B's** side too, as
  `+change B@…` — B's own operation, on top of A's. `bfmon log /tmp/deviceB
  index.md` lists A's operations followed by B's. The monitor's own `watch`
  may stay running: the command names it and goes ahead. A defect looks
  like the command refusing with "open in another process: pid N
  (brainframe)" while B is quit (report it, with the pid's process), or B's
  `index.md` opening with different content than before.
- Step 11: two lines, one per map file, each naming **its own file's**
  device: `jdoe A` beside A's peer ID, `jdoe B` beside B's — never a file
  naming the other device. Both names survive the relaunch: each is kept in
  that instance's own app-data `metadata.db`, so `--ignore-config` does not
  lose it. (A **default** name, by contrast, lives in the device preferences
  `--ignore-config` replaces, so it does not survive a relaunch here.)
  Before step 11 each file already named its device by the hostname — the
  same for both instances, since they run on one machine, which is exactly
  what a name of one's own is for.
- Step 12: the ledger's first line names both devices, this one first: "2
  devices have written to this engram, including this one: jdoe B (this
  device) and jdoe A." The adopted card's Details say, per note, "took the
  identity jdoe A seeded at *time*" — with A's current name, even on a card
  recorded before step 11 renamed it.
- Step 13: **B**'s newest card reads "1 identity retired", and its Details
  tell the whole story with no database open: "Twin.md — jdoe A seeded this
  note first (*time*, *N* seconds earlier), so this device's identity for
  it was retired." then "Nothing was lost: it held only its first snapshot,
  and the file is unchanged." `Twin.md` opens in both with its line intact,
  and **A** shows no retirement — its identity won. If B's scan was too
  late and adopted A's identity instead, B's card says "adopted" and its
  Details "took the identity jdoe A seeded at …": repeat the step, quicker.
- Throughout: every line typed on either side is on disk at the end, and
  none is duplicated. If a line vanishes, note which instance saved last
  and what the other one was showing at the time.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| **N/A** — the app-data root comes from the Known Folders API, which no environment variable redirects; a second install is a second peer (F28), but two of those are two *builds*, not two of one | **N/A** — `~/Library/Application Support` is fixed per bundle id, same reason | ✓ | **N/A** — one install, one private data directory | as Android | as Android | **N/A** — one app per device, and no window focus to drive the resume |

- **What this is not:** a test of merging under sync. Through step 9 every
  note has a history on exactly one side, so what converges is *files*, not
  operations; step 10 puts one note's history on both sides by hand, with
  the monitor's `deliver` standing in for #67's transport. The transport
  itself is what stays untestable.
- **The third window:** run the store monitor beside the two instances —
  `dart run bin/bfmon.dart watch /tmp/deviceA /tmp/deviceB`
  ([docs/bfmon.md](bfmon.md)) — and every step above narrates itself as it
  happens: the adoption in step 1, B's `observed` and A's `reconciled` plus
  the `+change A@… +"…"` line in step 2, the reload on B in step 3 as an
  `observed` line with **no** change and no scan card, the election in
  step 5 if it races, the `moved` line in step 8. It never writes, so it is
  safe to leave running. What to look for: the *same hash* on both sides
  after each round trip, `changes` growing only on the side that holds a
  history, and every change authored by the device that ingested the edit.
- **Inspection point:** without the monitor, each instance's `metadata.db`
  (under `$XDG_DATA_HOME/tech.brainframe.app.debug/engrams/<engram ULID>/`)
  tells the same story: `bf_catalog.state` is `live` for notes the instance
  minted and `historyPending` for adopted ones, `bf_scan_event` names what
  each scan did, and `changes` grows only on the side that has a history. A
  note reloaded without history changes nothing but the row's recorded hash.

### F37 — Keystrokes stay out of the console (flutter-pi AppImage)

This is a Pi-only case, and the one place in the matrix where the thing under
test is the **packaging**, not the app: the flutter-pi AppImage
([docs/appimage.md](appimage.md), "Keystrokes and the console") runs the app
under a guard that turns the console's keyboard off while it runs. Without
it, everything typed into the app is also queued on the console's tty and
handed to the shell when the app exits — a username and password typed into a
note became a console login, which is what this case was written for.

**Setup:** a Pi with no desktop environment, a keyboard attached, and the
flutter-pi AppImage copied onto it. Log in **on the Pi's own console**
(tty1), not over SSH.

**Steps:**

1. From the console login shell, run the AppImage with no arguments. Confirm
   the app comes up and that the launcher printed **no** warning about the
   console keyboard before it did (nothing on the screen but the app).
2. Open an engram and a note; enter edit mode. Type a distinctive line that
   would be harmful as a shell command if it leaked — e.g.
   `echo LEAKED > /tmp/leaked.txt` — followed by **Enter**. Confirm it lands
   in the note.
3. Press **Ctrl+C** with the editor focused. Confirm the app keeps running
   (the console never saw it).
4. Press **Ctrl+Alt+F2**. Confirm the console does **not** switch (the
   kernel ignores VT switching while the keyboard is off) and the app keeps
   running.
5. Quit the app from inside it. Back at the shell prompt, confirm **no
   command ran**: `ls /tmp/leaked.txt` reports no such file, and the shell
   shows nothing queued (no stray characters at the prompt, nothing in
   `history` beyond what you typed at the prompt yourself).
6. Confirm the keyboard works at the prompt again (the guard restored the
   mode): type a command and run it.
7. Repeat step 1 **over SSH** instead. Confirm the launcher prints the
   warning that it cannot turn the console keyboard off, and that the app
   still comes up on the Pi's screen. (The leak is real in this shape and
   is documented; the point of the step is that it is *announced*, never
   silent.)
8. Optional: `BRAINFRAME_CONSOLE_GUARD=0` and repeat steps 1–5 from the
   console. This should reproduce the leak — `/tmp/leaked.txt` exists after
   quitting — which proves the guard is what prevents it, not the app.

**Expected:** steps 1–6 leave the console untouched; step 7 warns; step 8
leaks.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| **N/A** — no console underneath a desktop app | **N/A** | **N/A** — the desktop AppImage's GTK embedder runs inside a compositor, which owns the keyboard | **N/A** | **N/A** | **N/A** | ✓ — the case this was written for. Also holds for any DRM/KMS launch without the desktop environment, e-ink or HDMI |

- **Why the guard, not the app:** flutter-pi reads input through libinput
  and never sets the VT's keyboard mode
  ([flutter-pi #298](https://github.com/ardera/flutter-pi/issues/298));
  the app has no way to reach that layer from Dart. Every KMS compositor
  does this itself; the guard does it for flutter-pi until upstream does.
- **If step 6 fails** — the keyboard is dead at the prompt — the guard did
  not get to restore the mode (killed outright, most likely). From another
  machine, `sudo kbd_mode -u -C /dev/tty1` recovers it. That is a bug in
  the guard's exit path if the app quit normally.

### F38 — Text is not corrupted by editing it (flutter-pi AppImage)

Pi-only, and packaging rather than app code: the AppImage carries a
**patched flutter-pi**, because the stock one's JSON parser never decodes
string escapes and so corrupts every text field it touches
([docs/appimage.md](appimage.md), "The text-input corruption"). This case is
what proves the binary in the image is the patched one.

**Setup:** a Pi with no desktop environment and the flutter-pi AppImage on
it. Make a throwaway engram so nothing real is at risk, with a note that has
both of the characters at issue — a newline and a double quote:

```bash
mkdir -p ~/bs-test
printf 'line one\nline two\nsay "hello" here\nlast line\n' > ~/bs-test/probe.md
```

**Steps:**

1. From a login on the console, run
   `BRAINFRAME_ARGS="--engram /home/pi/bs-test" ./BrainFrame-….AppImage`.
2. Open `probe.md`. Confirm it shows **four lines**, with `say "hello" here`
   reading as typed — quotes as quotes, no stray `\n`, no tabs.
3. Click at the **end of the last line**, press **backspace once**, and quit.
4. On disk: `od -c ~/bs-test/probe.md`. Expected — **exactly one character
   gone, the final `e`**: `last line` → `last lin`. Every `\n` in the dump is
   a real newline (byte 0a), the two `"` are still `"`, and the file is one
   byte shorter (44).
5. Press backspace a few more times, quit, and check again: the file loses
   one character per press and gains nothing.

**Expected:** editing removes exactly what was asked for and changes nothing
else. Any of these means the image has the **stock** binary, not ours:
newlines rendering or saving as literal `\n`; the file *growing* after a
backspace; the wrong character disappearing (off by one per newline before
the caret); the quotes becoming tabs.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| **N/A** — the corruption is flutter-pi's JSON codec; no other platform uses it | **N/A** | **N/A** | **N/A** | **N/A** | **N/A** | ✓ — the case this was written for |

- **To see the bug it fixes**, rebuild with an empty
  `FLUTTER_PI_BINARY` (`make pi3-release FLUTTER_PI_BINARY=`) to take the
  bundle's stock binary, and run steps 1–4 again: the newlines
  become `\n`, then `\\n` on the next edit, and the caret drifts.
- **Why it mattered:** a note left to double this way reached 8190 bytes of
  backslashes, and reconciling that against its trimmed version needed about
  a gigabyte in the diff — which is what was killing the app on open before
  [bounded_myers_diff.dart](../lib/engram/crdt/bounded_myers_diff.dart)
  bounded it (F29 covers the scan itself).

### F39 — Android: open a folder outside the app's storage (file access)

Android-only: opening a folder on the device's shared storage asks for broad
file access first — **All files access** from Android 11 (API 30), the storage
permission below it — then uses the system folder picker, and reaches the
folder by its ordinary path ([design](design/sandboxed-folder-adoption.md),
Decisions 4 and 6). Run it on a fresh install, or with the access turned off
(step 7's settings screen). Test on one device or emulator of each kind:
API 30 or later, and one below it.

**Setup:** push the fixture and a plain folder to the device:

```bash
adb push test/fixtures/engram /sdcard/Documents/FieldNotebook
adb shell mkdir -p /sdcard/Documents/Plain
adb shell 'echo hello > /sdcard/Documents/Plain/a.md'
```

**Steps:**

1. Engram switcher → **Open folder…**. Read the dialog; **Cancel**.
2. **Open folder…** → **Continue**. On the system screen, go **back**
   without turning anything on (below API 30, **Deny** the prompt).
3. **Open folder…** → **Continue** → turn access **on** (below API 30,
   **Allow**) → back to the app. In the picker that opens, go to
   `Documents/FieldNotebook` and choose **Use this folder** (and **Allow** if
   asked).
4. **Open folder…** again. Pick `Documents/Plain`.
5. **Open folder…** again. In the picker's side menu, choose a root that is
   not the device's own storage — a cloud provider's folder (Google Drive, if
   installed and signed in) or, where the picker lets you select it,
   **Downloads** — and select it.
6. **An SD card:** on a device or emulator with one, push a folder to it and
   open it the same way.
7. **Revoke:** switch to the Tutorial. In system Settings → Apps →
   BrainFrame → **All files access** (below API 30: **Permissions** →
   **Storage**), turn it **off**. Return to the app (relaunch it if Android
   closed it); open the switcher.
8. Settings → **Housekeeping** → **Clean up** the Field Notebook row;
   confirm. Read the dialog; **OK**.
9. Engram switcher → tap the **Field Notebook** row → **Continue** → turn
   access back on → back.

**Expected:**

- Step 1: a dialog **Allow access to your files?** says why access is needed
  and what Android shows next. Cancel closes it; no system screen, no
  picker, nothing adopted.
- Step 2: Android's own screen (API 30+: this app's **All files access**
  toggle; below: a storage permission prompt). Back in the app nothing else
  happens — no picker, nothing adopted.
- Step 3: the picker opens on its own once access is on. The fixture opens
  **directly** as an engram (it already is one, so there is no **Adopt this
  folder?**) and the browser shows its notes.
- Step 4: no explanation this time — the picker opens at once — and the F30
  confirmation follows, naming `Plain`. **Adopt** it and it opens.
- Step 5: a dialog **This folder can’t be opened** says only a folder on the
  device's own storage can be opened, naming a cloud drive and the Downloads
  list as examples of what cannot. OK changes nothing; no `content://` or
  other internal text anywhere.
- Step 6: the SD-card folder opens like any other; its path in Housekeeping
  starts with `/storage/` and the card's ID, not `/sdcard`. On a system that
  does not expose the card under `/storage/` at all — the stock API 27
  emulator image mounts its virtual card only at `/mnt/media_rw/` — step 5's
  dialog is the right answer instead: no app can reach that card by path.
- Step 7: the Field Notebook and Plain rows show a **lock** icon and
  **Needs access to your files — tap to grant**, and are **not** greyed out.
  They are not shown as *Unavailable*, and nothing on disk has changed.
- Step 8: before Clean up, both rows carry a **NO ACCESS** badge — never
  **MISSING**. **Could not clean up “Field Notebook”** says, in words, that
  BrainFrame no longer has permission to reach the folder and how to grant
  it, and that the entry stays listed. No `FolderAccessException` or other
  internal text. On disk (`adb shell ls -a /sdcard/Documents/FieldNotebook`)
  the `.brainframe/` is **still there**.
- Step 9: after the explanation and the system screen, the **Field Notebook
  opens** by itself; the switcher lists it (and Plain) normally again.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| **N/A** — no permission to ask for; the folder dialog returns a usable path at once (F15) | **N/A** — no permission to ask for; the open panel is the grant, and a bookmark keeps it (F40) | **N/A** — as Win | ✓ — on API 30+ and once below it; Android may **close the app** when access is revoked in step 7, which is expected | same as Android | **N/A** — no permission to ask for; the document picker is the grant, and a bookmark keeps it (F40) | **N/A** — no native folder dialog |

- **A11y (TalkBack):** both dialogs read title then body, and each button by
  its label. The needs-access row reads as a **button** with the engram's
  name and the "tap to grant" line; the *Unavailable* rows still read as
  disabled.
- **Reasons are load-bearing:** a row that shows *Unavailable* in step 7,
  rather than *Needs access*, or **MISSING** in step 8, rather than **NO
  ACCESS**, is the bug this case exists for — a revoked permission must never
  look like a deleted folder.

### F40 — iOS and macOS: a picked folder, kept by its bookmark

> **Designed, unverified on hardware.** The Swift behind this case was
> written without a Mac or an iPhone to run it on (the storage design's
> Decision 3). The first run of this case is its first run anywhere; a
> failure here is a finding, not a regression.

The sandboxed Apple builds reach a picked folder only for the launch it was
picked in. A **security-scoped bookmark**, stored with the engram's registry
row, is what reaches it again in the next one
([design](design/sandboxed-folder-adoption.md), Decisions 3 and 5). So the
case that matters is the **relaunch**, not the pick. There is no permission
to ask for: the picker is the grant.

**Setup:** the fixture in a folder the picker can reach — on iOS, in the
Files app (Safety); on macOS, anywhere, e.g. `~/Documents/FieldNotebook`
(`cp -R test/fixtures/engram ~/Documents/FieldNotebook`). On iOS, a second
copy in **iCloud Drive** is wanted for step 7.

**Steps:**

1. Engram switcher → **Open folder…**. Read what appears; **Cancel**.
2. **Open folder…** again; choose the fixture folder (iOS: open it and tap
   **Open**; macOS: select it and click **Open**).
3. Edit a note and let it save. Quit the app fully (iOS: swipe it away;
   macOS: Cmd+Q).
4. **The case this exists for:** relaunch. Open the switcher; open the
   fixture if it is not already open.
5. **Move the folder** within the same volume (Files app, or Finder) — into
   another folder, or rename it. Relaunch; open the switcher, then
   Settings → **Housekeeping**.
6. **Delete** (or, macOS, move to the Trash and empty it) the folder.
   Relaunch; open the switcher, then Housekeeping, then **Clean up** its row.
7. iOS: adopt the **iCloud Drive** copy as in step 2; relaunch as in step 4.
8. macOS only: on a build from **before** this change, adopt a folder; then
   run this build. Open the switcher.
9. iOS only: in the Files app, make a plain folder with a note in it under
   **On My iPhone › BrainFrame** (the app's own shared storage). **Open
   folder…**, choose it, **Adopt**; relaunch as in step 4.

**Expected:**

- Step 1: no explanation dialog and no permission prompt — the system's own
  picker (iOS: the Files document picker, folders only; macOS: an open panel
  as a sheet on the window). Cancel adopts nothing and shows nothing.
- Step 2: the fixture opens directly (it is an engram already), notes read
  and the tree fills.
- Step 3: the save lands on disk (check it in Files / Finder).
- Step 4: the fixture **is still in the switcher as available** and opens
  with the edit from step 3. This is the step that failed on macOS before
  this change: the path alone was refused by the sandbox after a relaunch.
- Step 5: the engram still opens; Housekeeping shows its **new** path. The
  bookmark followed the folder and the row followed the bookmark.
- Step 6: the switcher row is disabled and reads **Its folder can’t be found
  — open it again with Open folder…** — or *Unavailable*, if the system still
  resolves the bookmark to the path the folder had (record which: it decides
  whether the reason is load-bearing here). Housekeeping shows **MISSING**;
  Clean up removes the row and this device's store without an error.
- Step 7: the iCloud folder opens after the relaunch too. Files not yet
  downloaded are absent from the tree until they are, never an error
  (materializing them is later work; see the design's Decision 7).
- Step 8: the old row has no bookmark, so the switcher says **Its folder
  can’t be found — open it again with Open folder…** — never a crash, and
  never an engram that opens empty. Opening the same folder with **Open
  folder…** keeps its identity and fixes the row.
- Step 9: the folder is **adopted**, not refused — no *This folder can’t be
  opened* — and it opens again after the relaunch. (A folder in the app's own
  storage needs no security scope, and the system says so by refusing to
  start one; that refusal must not be read as "no access".)

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| **N/A** — not sandboxed; a plain path stays reachable (F15) | ✓ — steps 7 and 9 **N/A** (iCloud is covered by iOS; the app's storage is not offered in the open panel); the sandbox is the reason this case exists here | **N/A** — as Win | **N/A** — access is a permission, not a bookmark (F39) | **N/A** — as Android | ✓ — step 8 **N/A** (iOS never adopted folders before this change) | **N/A** — no native folder dialog |

- **Which folders are supported** (the design's Decision 7): on-device
  folders are; iCloud Drive is expected to work but is unproven — step 7 is
  its first evidence; folders served by **another app** (Dropbox, Google
  Drive, OneDrive, via Files or the open panel) are **not** supported yet and
  are not tested here — see *Not yet testable*. The picker still offers them.
- **If the picker itself fails** — it never appears, or the app gets no
  answer from it — a dialog **Couldn’t choose a folder** says so in words, and
  nothing is adopted. It cannot be provoked on purpose; if it is ever seen,
  that is a finding, and the device log holds the system's own error.

- **A11y (VoiceOver):** the pickers are the system's own; check that focus
  returns to the switcher (or the opened engram) when they close, and that
  the *can’t be found* row reads as disabled.
- **Reasons are load-bearing:** in steps 6 and 8, a row must never say
  *Needs access to your files* — that is Android's reason, and tapping it
  here would ask for a permission iOS and macOS do not have.

### F41 — Housekeeping says when live updates are off

Where BrainFrame cannot watch an engram's folder (issue #70's filesystem
watcher), it carries on with the scans it always had — on open, on resume, and
before a note opens — and says so **once**, as a line in Settings ›
Housekeeping, never as a dialog or a notice on every open. Use a
**throwaway** engram — a copy of the testing fixture — since step 2 deletes
its folder.

**Steps:**

1. Open the engram. Open Settings › Housekeeping.
2. **A watch that fails:** close Settings. In a terminal, delete the engram's
   folder entirely (`rm -r` it). Reopen Settings › Housekeeping.
3. **The system's watch limit (Linux and the Pi only, optional):** on a
   machine where nothing else matters — the Pi, or a VM — note the current
   limit (`cat /proc/sys/fs/inotify/max_user_watches`), lower it below what
   the engram needs with `sudo sysctl fs.inotify.max_user_watches=20`, then
   open an engram with more than twenty folders and open Settings ›
   Housekeeping. Restore the old value afterwards.
4. **A platform with no watching (iOS):** open any engram, then Settings ›
   Housekeeping.

**Expected:**

- Step 1: no line about live updates at all — they are on, and saying so
  would be noise.
- Step 2: one line under the ledger's introduction: "Live updates are off
  for this engram: watching the folder failed. Changes made outside
  BrainFrame are still picked up when it opens, when it comes back to the
  front, and when you open a note." Nothing else interrupted you when the
  folder went: no dialog, no snackbar.
- Step 3: the same line, but "the system's limit on watched folders is
  reached". Editing still works, and an edit made over SSH still arrives on
  the next open or relaunch. A defect is a watcher that quietly watches only
  some of the folders — an edit in one folder showing up live and one in
  another never arriving.
- Step 4: the same line, "this device cannot watch folders". Edits made in
  the Files app arrive when BrainFrame comes back to the front.
- Throughout: the line is plain text, read in full by a screen reader, with
  no icon that would need a label of its own.

| Win | Mac | Lin | Android | PixelTab | iOS | Pi/eink |
| --- | --- | --- | --- | --- | --- | --- |
| ✓ steps 1–2; step 3 **N/A** — no inotify; step 4 **N/A** — Windows watches | ✓ steps 1–2; step 3 **N/A** — no inotify; step 4 **N/A** — macOS watches | ✓ steps 1–3; step 4 **N/A** — Linux watches | ✓ step 1; step 2 for a folder outside the app's storage (F39), deleted over `adb shell` — **N/A** for one in its private storage, which nothing outside the app can delete while it runs; step 3 over `adb shell` on a rooted device; step 4 **N/A** — Android watches | as Android | ✓ steps 1 and 4; steps 2–3 **N/A** — no terminal to delete the folder or change a kernel limit | ✓ steps 1–3 over SSH; step 4 **N/A** — the Pi watches; the line is on the Pi's own screen, since the e-ink panel has no screen reader |

---

## Bug-class deep-dives

Run these as focused sweeps; they cut across features and are cheaper to do once
than to repeat per row.

### D1 — Declarative-model trap (built ≠ painted)

The trap: a `build()` ran and produced a new widget description, but the panel
did not actually change — or a repaint happened with no real delta. Probes:

1. **Rapid file A→B→A** (F5): the final on-screen content must be A's, not a
   stale B. Do it fast enough to overlap the keyed `FutureBuilder` reads.
2. **Delete-open-file** (F13): the reader must repaint to the fallback file, not
   hold the deleted file's last frame.
3. **Edit→Preview→Edit** (F9): the buffer text must be identical each Edit
   entry; Preview must show the latest edit (flush-before-preview).
4. **Divider drag** (F2): only the split repaints; the tree above must not
   reload/flicker (a reload is a spurious rebuild propagating too far).
5. **Ink bleed** (F4): a row wider than the sidebar must clip its highlight to
   the tree viewport — a bleed onto the reader is paint escaping its intended
   region.

### D2 — E-ink push timing (mostly frontier)

**Reality check:** there is **no e-ink frame-push logic in the repo yet.** The
embedder that would own the panel, the partial/full-refresh driver, and the
"editor is active" refresh-policy signal are all unbuilt (see
[docs/design/markdown-editing.md](design/markdown-editing.md)
"E-ink open item", and
[docs/design/eink-embedder.md](design/eink-embedder.md) for why that embedder
is not flutter-pi). So the literal test — "does the panel refresh on the
deliberate action and not on internal rebuilds?" — cannot be executed today; it
belongs in [Not yet testable](#not-yet-testable-the-frontier).

What you **can** test today, as the standing proxy for the panel's discrete
model, is that the app already avoids continuous-rendering assumptions:

1. **Reduce Motion = the e-ink code path.** Enable OS Reduce Motion on any
   platform. Confirm: the drawer opens/closes instantly (F3); the editor caret
   does not blink-fade (F9). These are the exact branches
   (`MediaQuery.disableAnimations`) the e-ink target will set.
2. **Discrete-only state changes.** Confirm the save-status chip, folder
   collapse, and selection highlight change only on discrete user actions —
   nothing animates or ticks on its own (the caret blink is the one known timer,
   documented as unavoidable).
3. When the embedder lands, this section gains real cases: page/file open →
   refresh; pen lift → refresh; idle rebuild → **no** refresh.

### D3 — RTL geometry (currently unreachable through the UI)

**Reality check:** only `en` and the `en_XA` **pseudo-locale** ship
(`lib/l10n/app_en.arb`, `app_en_XA.arb`). `en_XA` accents and pads text (LTR) —
it is **not** a bidi/RTL locale, and there is **no in-app locale switcher**. So
today the app never resolves to RTL and the sidebar-flip cannot be exercised
through normal use. This is a silently-untestable dimension worth surfacing.

- **To make it testable:** add a real RTL locale (e.g. Arabic, or the `ar_XB`
  RTL pseudo-locale) *or*, for a dev-only spot check, temporarily wrap the app
  `home` in `Directionality(textDirection: TextDirection.rtl, …)`.
- **When RTL is reachable, verify:** the master-detail sidebar moves to the
  **right** and the reader to the left; the divider drag direction and its
  ←/→ keyboard nudge still map intuitively; the full-panel **menu button and
  drawer** anchor to the **right** with the scrim/slide flipped; breadcrumbs and
  tree indentation mirror; nothing assumes a left-origin refresh region.

Until a locale lands, keep this in Not yet testable and re-open it the moment the
first RTL translation is added.

### D4 — Accessibility sweep

Per [.claude/rules/accessibility.md](../.claude/rules/accessibility.md), run
each on at least one platform per family (one Material, one Cupertino):

1. **Screen reader** (VoiceOver iOS/macOS, TalkBack Android, NVDA Windows):
   swipe through the browser. Every interactive element announces a role and
   label — file/folder rows (with expanded/selected), the divider slider (with
   width), the save chip (as a button when saveable), the menu/help/new
   actions, engram switcher, dialogs, and the folder picker. No unlabeled tap
   targets (the reader is deliberately non-selectable to avoid them).
2. **Text scaling:** max OS font scale → tree rows keep ≥ 48 px, names don't
   clip (horizontal scroll reaches them), the reader column reflows, the editor
   text scales.
3. **High contrast:** OS high-contrast → the high-contrast theme engages
   (F17.4).
4. **Reduce Motion:** as D2.1.
5. **Bold text:** OS bold-text → body and monospace editor text thicken.

### D5 — State-survival sweep

Confirm nothing that should persist is lost across a rebuild:

| State | How to disturb it | Must survive |
| --- | --- | --- |
| Active engram | Quit & relaunch | Same engram reopens (F1) |
| Divider width | Quit & relaunch | Same width (F2) |
| Folder collapse set | Quit & relaunch; switch engram & back | Per-engram (F4, F15) |
| File selection / breadcrumb | Rename/move the open file | Follows to new path (F12, F14) |
| Edit buffer | Edit↔Preview, divider drag, file switch | Never lost / never cross-written (F9, F10) |
| Reader scroll | Open & close help overlay | Unchanged (F16) |
| Fit/actual image mode | Switch to another image | Resets to fit (F7) |
| Device default theme | Set in Settings; quit & relaunch | Persists device-wide (F19) |
| Per-engram theme override | Set it; switch engram & back; move the folder | Travels with the engram, not the device (F19) |
| Window + sidebar width | Reset via Settings; quit & relaunch | Both return to default (F20) |

---

## Not yet testable (the frontier)

Designed and/or named in the vision but **not in `lib/` today**. Listed so the
gap between "shipped" and "roadmap" is explicit. Do **not** write pass/fail
cases for these until the code exists.

| Feature | Why it's not testable yet |
| --- | --- |
| **E-ink panel refresh (full/partial), page-turn/pen-lift push** | No panel embedder or refresh driver in the repo; the app only *respects* `disableAnimations`. flutter-pi cannot supply this — see [eink-embedder.md](design/eink-embedder.md). Use the D2 proxy meanwhile. |
| **Live editing on e-ink** | The keystroke-per-frame vs panel-push tension is an explicitly-recorded open item owned by the embedder work, not solved. |
| **RTL / right-to-left** | No RTL locale bundled and no in-app locale switcher — the sidebar-flip can't be reached through the UI (D3). |
| **Handwriting / stylus annotation** | Core to the Supernote-style vision (CLAUDE.md) but no capture/ink surface exists. Requires touch/stylus hardware too. |
| **PDF viewer** | Falls through to the unsupported placeholder (F8); no PDF renderer wired into `buildFileViewer`'s seam. |
| **EPUB reader** | As PDF — unsupported placeholder only. |
| **Wikilinks `[[…]]` & backlinks** | Explicitly out of scope in the markdown-editing plan; only relative-path Markdown links resolve (F6). |
| **Graph view** | Obsidian-style graph is vision-level; no widget exists. |
| **Tagging** | No tag parsing, tag UI, or tag index in code. |
| **Engram-wide search / full-text index** | Find-in-page now searches the **open document** (F27), but there is still no search field or index across an engram's files — and no find at all in the read-only reader, which does not offer one to the title bar. |
| **Live Markdown preview (side-by-side) & syntax highlighting** | Out of scope in the current plan; Edit/Preview is a discrete toggle (F9), source is plain monospace. |
| **Design-language & locale pickers** | Settings now drives **theme** (F19), but there is still no UI for `AppSettings.designOverride` (Material vs Cupertino) or the app locale — both stay platform/OS-driven (F17). |
| **Sync / multi-device** | No sync layer; engrams are local folders. The *local* half exists — saves become CRDT operations (F10 step 10), external edits are reconciled into history (F29), two instances over one folder can be driven as two devices on Linux (F36), and the monitor's `deliver` can carry one device's operations into the other's store by hand (F36 step 10, [docs/bfmon.md](bfmon.md)). What stays untestable is the transport itself: operations arriving while the app runs, and what it does at that moment. |
| **"Open folder" on the Pi** | Every other platform adopts folders today (F15, F39, F40). The Pi has no native dialog; the reusable folder picker (F14) is earmarked as its in-app directory browser. |
| **Other apps' cloud folders on iOS / macOS** (Dropbox, Google Drive, OneDrive via Files or the open panel) | The picker offers them, but the app reads and writes them without file coordination and does not recognize their placeholders, so writes may never upload and undownloaded files may list as unreadable notes ([design](design/sandboxed-folder-adoption.md), Decision 7). Not supported until the coordination and placeholder work is designed and built; iCloud Drive's first evidence is F40 step 7. |

When any of these lands, move its row up into the matrix with concrete steps and
per-platform verdicts, and delete it from this table.
