"""Checklist for the Hosted Sync Service diagram.

Usage: python3 -I svccheck.py MODEL.json
"""
import json
import re
import sys

model = json.load(open(sys.argv[1]))


# The Hosted Sync Service diagram was split into five on 2026-12-03. Merge
# them back into one virtual diagram: copies of an element share its cell ID,
# and each arrow lives in exactly one of the five.
HOSTED_PARTS = ['Hosted Sync Service - Keeper Accounts',
                'Hosted Sync Service - Billing',
                'Hosted Sync Service - Peer Hosting',
                'Hosted Sync Service - Service Operator',
                'Hosted Sync Service - Infrastructure']


def _merge_hosted(model):
    titles = [g['title'] for g in model['detail']['diagrams']]
    if 'Hosted Sync Service' in titles:
        return
    missing = [t for t in HOSTED_PARTS if t not in titles]
    if missing:
        sys.exit(f'missing split diagrams: {missing}')
    cells, seen = [], set()
    for g in model['detail']['diagrams']:
        if g['title'] in HOSTED_PARTS:
            for c in g['cells']:
                if c['id'] not in seen:
                    seen.add(c['id'])
                    cells.append(c)
    model['detail']['diagrams'].append(
        {'title': 'Hosted Sync Service', 'cells': cells})


_merge_hosted(model)
diagram = next(g for g in model['detail']['diagrams']
               if g['title'] == 'Hosted Sync Service')
cells = diagram['cells']
by_id = {c['id']: c for c in cells}


def norm(s):
    return re.sub(r'\s+', ' ', s or '').strip().lower()


def name(cell_id):
    return norm(by_id.get(cell_id, {}).get('data', {}).get('name'))


elements = {norm(c['data'].get('name')): c for c in cells
            if c['shape'] != 'flow' and c['data'].get('type') != 'tm.Text'}
flows = [c for c in cells if c['shape'] == 'flow']


def find_flow(src, tgt, reverse_bidir=True):
    src, tgt = norm(src), norm(tgt)
    for f in flows:
        s, t = name(f['source'].get('cell')), name(f['target'].get('cell'))
        if (s, t) == (src, tgt):
            return f
        if reverse_bidir and (s, t) == (tgt, src) and \
                f['data'].get('isBidirectional'):
            return f
    return None


def has_all(text, words):
    text = norm(text)
    return all(any(w in text for w in alts.split('|')) for alts in words)


OK, TODO = '[x]', '[ ]'
lines = []
done = total = 0


def item(ok, text):
    global done, total
    total += 1
    done += bool(ok)
    lines.append(f'{OK if ok else TODO} {text}')


def short(s, n=90):
    s = re.sub(r'\s+', ' ', s or '').strip()
    return (s[:n] + '...') if len(s) > n else (s or '(empty)')


lines.append('NEW FLOWS')
new_flows = [
    ('Payment Processor', 'Web Frontend', 'checkout session URL', False),
    ('Web Frontend', 'Billing and Matching',
     'registers engram, invitation', False),
    ('Blind Peer N', 'Provisioning', 'peer ID, public key, status', False),
    ('Provisioning', 'Billing and Matching',
     'records which blind peer serves which engram', False),
    ('Usage records', 'Admin Console', 'usage statistics', False),
    ('Admin Console', 'Accounts', 'suspend accounts, reset MFA', False),
    ('Any Internet Host', 'Payment Processor Webhook',
     'attempts to access', False),
    ('Service Operator', 'Payment Processor',
     'refunds, disputes (OUT OF SCOPE + reason)', True),
    ('Usage records', 'Provisioning', 'per-engram usage', False),
]
for i, (s, t, label, oos) in enumerate(new_flows, 1):
    f = find_flow(s, t)
    ok = f is not None
    if ok and oos:
        ok = bool(f['data'].get('outOfScope')) and \
            bool(f['data'].get('reasonOutOfScope'))
    item(ok, f'F{i}. {s} -> {t}: "{label}"')

notes = [c for c in cells if c['data'].get('type') == 'tm.Text']
item(any('deploy' in norm(c['data'].get('name')) and
         'every' in norm(c['data'].get('name')) for c in notes),
     'N1. Text note: "Deployment deploys code and configuration to every '
     'process in the service."')

lines.append('')
lines.append('LABELS (current text shown)')
label_items = [
    ('Keeper N', 'Web Frontend', ['login', 'plan', 'invitation'],
     'add "login, plan selection, engram invitation"'),
    ('Web Frontend', 'Payment Processor', ['checkout', 'cancel'],
     '"Create checkout, change or cancel subscription"'),
    ('Payment Processor', 'Payment Processor Webhook',
     ['renew', 'fail', 'cancel', 'refund'],
     '"Subscription events: created, renewed, failed, changed, cancelled, '
     'refunded"'),
    ('Payment Processor Webhook', 'Provisioning', ['change'],
     '"New subscription, plan changes"'),
    ('Billing and Matching', 'Provisioning', ['engram|registration',
                                              'invitation'],
     '"Subscriptions, engram registrations, invitations"'),
    ('Provisioning', 'Blind Peer N', ['invitation', 'quota', 'tear'],
     '"Provisions with invitation, sets the keeper\'s quota state, '
     'tears down"'),
    ('Legal System', 'Service Operator', ['keeper'],
     '"Demands keeper and peer data"'),
    ('Service Operator', 'Legal System', ['keeper'],
     '"Provides keeper and peer data"'),
]
for i, (s, t, words, want) in enumerate(label_items, 1):
    f = find_flow(s, t, reverse_bidir=False)
    cur = (f['data'].get('name', '') + ' | ' + (f['data'].get('description') or '')) if f else None
    ok = f is not None and has_all(cur, words)
    item(ok, f'L{i}. {s} -> {t}: {want}'
         + ('' if ok else f'  [now: {short(cur) if f else "ARROW MISSING"}]'))

lines.append('')
lines.append('DESCRIPTIONS (current text shown)')
desc_items = [
    ('Blind Peer N', ['quota', 'snapshot', 'agreement', 'removal'],
     'enforces the keeper\'s quota state from Provisioning; over quota, '
     'refuses new records except snapshot, agreement and membership-removal '
     'records, up to a bounded allowance; keeps serving reads'),
    ('Provisioning', ['keeper', 'usage'],
     'adds up each keeper\'s usage across their engrams, tells all of that '
     'keeper\'s blind peers when the pool is used up or freed; enforcement '
     'lags by the metering interval, bounded allowance caps the overshoot'),
    ('Terraform State', ['secret'],
     'plain-text copies of every secret Deployment creates'),
    ('Billing and Matching', ['invitation'],
     'unused invitations grant membership, so treat them as secrets'),
    ('Billing and Matching', ['limit', 'keeper'],
     'plan limits, disk and network, belong to the keeper\'s account; all '
     'their engrams share them'),
    ('Admin Console', ['internet'], 'not reachable from the internet'),
]
for i, (el, words, want) in enumerate(desc_items, 1):
    c = elements.get(norm(el))
    cur = c['data'].get('description', '') if c else None
    ok = c is not None and has_all(cur, words)
    item(ok, f'D{i}. {el}: {want}'
         + ('' if ok else f'  [now: {short(cur) if c else "ELEMENT MISSING"}]'))

lines.append('')
lines.append('STRUCTURE (automatic)')
ins, outs = {}, {}
loose = []
for f in flows:
    s, t = f['source'].get('cell'), f['target'].get('cell')
    if s not in by_id or t not in by_id:
        loose.append(f['data'].get('name', '(unnamed)'))
        continue
    outs[s] = outs.get(s, 0) + 1
    ins[t] = ins.get(t, 0) + 1
    if f['data'].get('isBidirectional'):
        ins[s] = ins.get(s, 0) + 1
        outs[t] = outs.get(t, 0) + 1
item(not loose, 'No loose flow ends'
     + ('' if not loose else f'  [loose: {", ".join(map(short, loose))}]'))
bad = [norm(c['data']['name']) for c in cells
       if c['data'].get('type') in ('tm.Process', 'tm.Store')
       and (not ins.get(c['id']) or not outs.get(c['id']))]
item(not bad, 'Every process and store has a flow in and a flow out'
     + ('' if not bad else f'  [missing: {", ".join(bad)}]'))
noreason = [short(f['data'].get('name')) for f in flows
            if f['data'].get('outOfScope')
            and not f['data'].get('reasonOutOfScope')]
item(not noreason, 'Every out-of-scope flow has a reason'
     + ('' if not noreason else f'  [missing: {", ".join(noreason)}]'))

print(f'{done}/{total} done  '
      f'({sum(1 for _ in flows)} flows, {len(elements)} elements)')
print('\n'.join(lines))

# Flows that are neither in the 17:47 baseline nor on the list.
import os
base = set(open(os.path.join(os.path.dirname(__file__),
                             'baseline-pairs.txt')).read().split('\n'))
listed = {f'{norm(s)} -> {norm(t)}' for s, t, _, _ in new_flows}
listed |= {f'{norm(t)} -> {norm(s)}' for s, t, _, _ in new_flows}
extra = []
for f in flows:
    pair = f"{name(f['source'].get('cell'))} -> {name(f['target'].get('cell'))}"
    if pair not in base and pair not in listed:
        extra.append(f"{pair}: {short(f['data'].get('name'))}")
print('\nUNEXPECTED FLOWS (not in the baseline or on the list)')
print('\n'.join(extra) if extra else '(none)')
