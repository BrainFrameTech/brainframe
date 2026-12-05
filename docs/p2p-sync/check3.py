"""Structure checks for the sync data-flow diagrams in BrainFrameSync.json.

Usage, from the repository root:

    python3 -I docs/p2p-sync/check3.py docs/p2p-sync/BrainFrameSync.json

Checks every diagram for the rules of a data-flow diagram, without knowing
any element's name, so renaming things never breaks it:

- every arrow is attached at both ends;
- every element has at least one arrow;
- every process and store has an arrow in and an arrow out;
- every out-of-scope arrow has a reason;
- no arrow appears in two diagrams.

Diagrams whose titles start with "Hosted Sync Service" are one system split
across several diagrams, with copies of elements on each seam, so they are
checked as one: an element's arrows in and out may sit in different diagrams.

Exits 0 when everything passes, 1 otherwise.
"""
import json
import re
import sys

GROUP_PREFIX = 'Hosted Sync Service'


def norm(s):
    return re.sub(r'\s+', ' ', s or '').strip()


def kind(cell):
    return cell.get('data', {}).get('type', '')[3:]  # 'tm.Process' -> 'Process'


model = json.load(open(sys.argv[1]))
diagrams = model['detail']['diagrams']

groups = {}
for g in diagrams:
    key = GROUP_PREFIX if g['title'].startswith(GROUP_PREFIX) else g['title']
    groups.setdefault(key, []).append(g)

failed = False
for key, members in groups.items():
    problems = []
    kinds = {}           # element name -> type
    ins, outs = set(), set()
    seen_arrows = {}     # (source, target, label) -> diagram title
    for g in members:
        cells = {c['id']: c for c in g['cells']}
        name = lambda i: norm(cells.get(i, {}).get('data', {}).get('name'))
        used = set()
        for c in g['cells']:
            if c['shape'] == 'flow':
                continue
            k = kind(c)
            if k in ('Process', 'Store', 'Actor'):
                kinds[norm(c['data'].get('name'))] = k
        for c in g['cells']:
            if c['shape'] != 'flow':
                continue
            d = c.get('data', {})
            label = norm(d.get('name')) or '(unlabelled)'
            src_id = c.get('source', {}).get('cell')
            dst_id = c.get('target', {}).get('cell')
            if src_id not in cells or dst_id not in cells:
                problems.append(f'{g["title"]}: arrow "{label}" is not '
                                'attached at both ends')
                continue
            s, t = name(src_id), name(dst_id)
            used.update((src_id, dst_id))
            outs.add(s)
            ins.add(t)
            if d.get('isBidirectional'):
                outs.add(t)
                ins.add(s)
            arrow = (s, t, label)
            if arrow in seen_arrows:
                problems.append(f'{s} -> {t} "{label}" is in both '
                                f'{seen_arrows[arrow]} and {g["title"]}')
            seen_arrows[arrow] = g['title']
            oos = d.get('outOfScope')
            if oos and not norm(d.get('reasonOutOfScope')):
                problems.append(f'{s} -> {t} "{label}" is out of scope '
                                'with no reason')
        for c in g['cells']:
            if (c['shape'] != 'flow'
                    and kind(c) in ('Process', 'Store', 'Actor')
                    and c['id'] not in used):
                problems.append(f'{g["title"]}: {kind(c).lower()} '
                                f'"{norm(c["data"].get("name"))}" has no '
                                'arrows')
    for n, k in sorted(kinds.items()):
        if k in ('Process', 'Store'):
            if n not in ins:
                problems.append(f'{k.lower()} "{n}" has no arrow in')
            if n not in outs:
                problems.append(f'{k.lower()} "{n}" has no arrow out')
    titles = ', '.join(g['title'] for g in members)
    if problems:
        failed = True
        print(f'[ ] {key} ({len(members)} diagram(s): {titles})')
        for p in sorted(set(problems)):
            print(f'      {p}')
    else:
        print(f'[x] {key} ({len(members)} diagram(s))')

sys.exit(1 if failed else 0)
