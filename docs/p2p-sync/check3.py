"""Merged completeness checklist (own pass + independent review).

Usage: python3 -I check3.py MODEL.json
"""
import json
import os
import re
import subprocess
import sys

path = sys.argv[1]
model = json.load(open(path))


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
here = os.path.dirname(os.path.abspath(__file__))


def norm(s):
    return re.sub(r'\s+', ' ', s or '').strip().lower()


def short(s, n=70):
    s = re.sub(r'\s+', ' ', s or '').strip()
    return (s[:n] + '...') if len(s) > n else (s or '(empty)')


class D:
    def __init__(self, title):
        g = next(g for g in model['detail']['diagrams']
                 if g['title'] == title)
        self.by = {c['id']: c for c in g['cells']}
        nm = lambda i: norm(self.by.get(i, {}).get('data', {}).get('name'))
        self.els = {norm(c['data'].get('name')): c for c in g['cells']
                    if c['shape'] != 'flow'
                    and c['data'].get('type') != 'tm.Text'}
        self.notes = [norm(c['data'].get('name')) for c in g['cells']
                      if c['data'].get('type') == 'tm.Text']
        self.fl = [(nm(c['source'].get('cell')), nm(c['target'].get('cell')),
                    c) for c in g['cells'] if c['shape'] == 'flow']

    def flow(self, s, t, pred=None):
        for a, b, c in self.fl:
            ok_s = pred(a) if pred and s is None else a == norm(s) if s else 1
            ok_t = pred(b) if pred and t is None else b == norm(t) if t else 1
            if ok_s and ok_t:
                return c
        return None

    def label(self, s, t):
        # Label and flow description both count: detail may live in either.
        c = self.flow(s, t)
        return None if c is None else \
            c['data'].get('name', '') + ' | ' + \
            (c['data'].get('description') or '')

    def desc(self, e):
        c = self.els.get(norm(e))
        return None if c is None else c['data'].get('description', '')

    def kind(self, e):
        c = self.els.get(norm(e))
        return None if c is None else c['data'].get('type')


H = D('Hosted Sync Service')
L = D('Hosted Sync Service - Logging & Monitoring')
SP = D('Standalone Peer')
BP = D('Blind Peer')


def has(text, *words):
    return text is not None and all(w in norm(text) for w in words)


def oos(c):
    return c is not None and c['data'].get('outOfScope') and \
        c['data'].get('reasonOutOfScope')


out, done, total = [], 0, 0


def item(tag, ok, text, now=None):
    global done, total
    total += 1
    done += bool(ok)
    out.append(f"{'[x]' if ok else '[ ]'} {tag} {text}"
               + ('' if ok or now is None else f'  [now: {now}]'))


def section(name):
    out.append('\n' + name)


first = subprocess.run([sys.executable, '-I', os.path.join(here, 'svccheck.py'),
                        path], capture_output=True, text=True).stdout
item('E.', first.startswith('27/27'), 'All 27 items from the first list',
     first.splitlines()[0] if first else 'checker failed')

section('HOSTED SYNC SERVICE: text on existing elements (no new arrows)')
op_store = any('operator' in k and v['data'].get('type') == 'tm.Store'
               and H.flow(k, 'Admin Console') for k, v in H.els.items())
item('H1.', (has(H.label('Accounts', 'Admin Console'), 'operator')
             and has(H.desc('Accounts'), 'operator')) or op_store,
     'Accounts -> Admin Console: add "operator credentials"; Accounts '
     'description: add "Includes operator accounts, with an admin role."',
     short(H.label('Accounts', 'Admin Console')))
item('H2.', has(H.label('Admin Console', 'Service Operator'), 'alert',
                'keeper'),
     'Admin Console -> Service Operator: "Logs, statistics, alerts, keeper '
     'and peer data (legal exports)"',
     short(H.label('Admin Console', 'Service Operator')))
item('H3.', has(H.label('Web Frontend', 'BrainFrame Email Provider'),
                'recovery'),
     'Web Frontend -> BrainFrame Email Provider: "Verification and recovery '
     'email requests"')
item('H4.', has(H.label('BrainFrame Email Provider', 'Keeper N'), 'recovery'),
     'BrainFrame Email Provider -> Keeper N: "Sends verification and recovery '
     'emails"')
item('H5.', has(H.label('Web Frontend', 'Keeper N'), 'checkout', 'session',
                'fingerprint'),
     'Web Frontend -> Keeper N: "Usage reports, confirmations, session '
     'cookie, checkout and OIDC redirects, blind peer ID, fingerprint and '
     'address"', short(H.label('Web Frontend', 'Keeper N')))
item('H6.', has(H.label('Keeper N', 'Web Frontend'), 'checkout', 'link'),
     'Keeper N -> Web Frontend: add "return from checkout, recovery link"')
item('H7.', has(H.label('Provisioning', 'Billing and Matching'),
                'fingerprint'),
     'Provisioning -> Billing and Matching: add "blind peer ID, fingerprint, '
     'address"')
item('H8.', has(H.label('Billing and Matching', 'Web Frontend'),
                'fingerprint'),
     'Billing and Matching -> Web Frontend: add "blind peer ID, fingerprint, '
     'address"')
item('H9.', has(H.label('Admin Console', 'Provisioning'), 'delet'),
     'Admin Console -> Provisioning: "Update status, engram deletion"')
item('H10.', has(H.label('CI/CD System', 'Deployment'), 'code'),
     'CI/CD System -> Deployment: "Secrets, code, configuration"')
c = H.flow('Peer Secret Store', 'Blind Peer N') or \
    H.flow('Blind Peer N', 'Peer Secret Store')
item('H11.', c is not None and c['data'].get('isBidirectional')
     and has((c['data'].get('name') or '') + ' ' + (c['data'].get('description') or ''), 'key pair')
     and has(H.desc('Peer Secret Store'), 'key pair'),
     'Peer Secret Store <-> Blind Peer N: make bidirectional, label "Storage '
     'credentials; per-engram key pairs"; Peer Secret Store description: add '
     '"per-engram blind peer key pairs"')
item('H12.', any('implementation' in n for n in H.notes),
     'Note: "Blind Peer N is the service\'s own implementation of a blind '
     'peer, not a copy of the Blind Peer diagram; its flows are analysed '
     'here."')

section('HOSTED SYNC SERVICE: drawing')
dep = {a if b == 'deployment' else b for a, b, c in H.fl
       if 'deployment' in (a, b) and c['data'].get('isBidirectional')}
item('H13.', any(H.kind(x) == 'tm.Actor' and x != 'ci/cd system' for x in dep),
     'NEW actor "Infrastructure Providers (cloud, DNS, certificate '
     'authority)"; Deployment <-> it, bidirectional: "Creates '
     'infrastructure, DNS records, certificates"')
c = H.flow('Keeper N', 'Service Operator')
item('H14.', oos(c) and has((c['data'].get('name') or '') + ' ' + (c['data'].get('description') or ''), 'delet'),
     'NEW Keeper N -> Service Operator: "Support requests: MFA reset, account '
     'recovery, engram deletion" (out of scope, reason "Human to human")')
item('H15.', oos(H.flow('Service Operator', 'Keeper N')),
     'NEW Service Operator -> Keeper N: "Ownership confirmation" (out of '
     'scope, reason "Human to human")')
item('H16.', H.flow('Accounts', 'Provisioning') is not None,
     'NEW Accounts -> Provisioning: "Account verified / suspended"')
item('H17.', H.flow('Deployment', 'CI/CD System') is not None,
     'NEW Deployment -> CI/CD System: "Plan/apply output (job logs)"')
item('H18.', H.flow('Peer Secret Store', 'Usage Metering') is not None,
     'NEW Peer Secret Store -> Usage Metering: "Read-only storage '
     'credentials"')
item('H19.', H.flow('Peer Secret Store', 'Admin Console') is not None,
     'NEW Peer Secret Store -> Admin Console: "Read-only storage '
     'credentials"')

section('LOGGING & MONITORING')
exempt = {'member peer n', 'standalone peer n', 'deployment'}
procs = sorted(k for k, v in H.els.items()
               if v['data'].get('type') == 'tm.Process' and k not in exempt)
writers = {a for a, b, _ in L.fl if b == 'service logs'}
miss = [p for p in procs if p not in writers]
item('L1.', not miss, 'Copy in Payment Processor Webhook (-> Service Logs: '
     '"Events received, signature failures") and Reconciliation (-> Service '
     'Logs: "Corrections made")', 'missing: ' + ', '.join(miss))
pairs = {(a, b) for a, b, _ in H.fl}
dups = sorted({f'{a} -> {b}' for a, b, _ in L.fl if (a, b) in pairs})
item('L2.', not dups, 'Delete Service Operator and its two arrows '
     '(duplicates of the service diagram)', ', '.join(dups))
item('L3.', L.flow('Service Logs', 'Retention') is not None,
     'NEW Service Logs -> Retention: "Expired entries, deletion counts"')

section('STANDALONE PEER')
member = lambda x: x != 'peer' and ('member' in x or 'other peer' in x)
item('P1.', SP.flow('peer', None, member) is not None
     and SP.flow(None, 'peer', member) is not None,
     'NEW process "Member Peers" (any type, including blind peers). Peer -> '
     'Member Peers: "Signed records, agreement records, membership records, '
     'key-packages". Member Peers -> Peer: "Records it does not have, '
     'refusals (e.g. over quota)"')
join = lambda x: 'joining' in x
item('P2.', SP.flow(None, 'peer', join) is not None
     and SP.flow('peer', None, join) is not None,
     'NEW process "Joining Peer". Joining Peer -> Peer: "Invitation '
     'acceptance"; Peer -> Joining Peer: "Missing records"')
rem = [k for k in SP.els if 'removed' in k]
item('P3.', bool(rem) and SP.kind(rem[0]) == 'tm.Actor'
     and SP.flow(rem[0], 'peer') is not None,
     'NEW actor "Removed Peer" (an actor, since it is no longer a member). '
     'Removed Peer -> Peer: "Records (quarantined on a writing UI peer, '
     'otherwise dropped)"')
host = [k for k in SP.els if 'host' in k]
item('P4.', bool(host) and SP.flow(host[0], 'peer') is not None,
     'NEW actor "Any Network Host (LAN or internet)". Any Network Host -> '
     'Peer: "Connection attempts, fake discovery answers"')
item('P5.', bool(host) and SP.flow('peer', host[0]) is not None,
     'NEW Peer -> Any Network Host: "Discovery broadcast (mDNS): service, '
     'version, peer ID, device name"')
item('P6.', has(SP.label('Keeper', 'Peer'), 'cloud'),
     'Keeper -> Peer: add "cloud API keys"', short(SP.label('Keeper', 'Peer')))
item('P7.', has(SP.desc('Peer'), 'log'),
     'Peer description: add "Writes diagnostic logs to stderr (note names '
     'with --trace-scan); the operating system is out of scope."')

section('BLIND PEER')
item('B1.', any('member' in k and has(BP.desc(k), 'blind') for k in BP.els),
     'Rename "Standalone Peer" to "Member Peer", description "Any current '
     'member, including other blind peers" (skip if decision 2 is "no")')
item('B2.', BP.flow('Operator', 'Blind Peer') is not None,
     'NEW Operator -> Blind Peer: "Invitation (ensemble ID, admitting peer\'s '
     'fingerprint, where to connect)"')
item('B3.', BP.flow('Blind Peer', 'Operator') is not None,
     'NEW Blind Peer -> Operator: "Peer ID, public-key fingerprint"')
item('B4.', BP.flow('Blind Peer', 'Removed Peer') is not None
     or BP.kind('Removed Peer') == 'tm.Actor',
     'NEW Blind Peer -> Removed Peer: "Connection refused" (or make Removed '
     'Peer an actor)')
bhost = [k for k in BP.els if 'host' in k]
item('B5.', bool(bhost) and BP.flow('Blind Peer', bhost[0]) is not None,
     'Rename "Any other internet host" to "Any Network Host (LAN or '
     'internet)"; NEW Blind Peer -> it: "Discovery broadcast (mDNS)"')
item('B6.', has(BP.desc('Blind Peer'), 'log'),
     'Blind Peer description: add "Writes diagnostic logs to stderr; the '
     'operating system is out of scope."')

section('STRUCTURE (automatic)')
for name, ds in (('Hosted + Logging together', (H, L)), ('Standalone Peer',
                                                         (SP,)),
                 ('Blind Peer', (BP,))):
    ins, outs, kinds, loose, noreason = {}, {}, {}, [], []
    for d in ds:
        for k, v in d.els.items():
            kinds[k] = v['data'].get('type')
        for a, b, c in d.fl:
            s, t = c['source'].get('cell'), c['target'].get('cell')
            if s not in d.by or t not in d.by:
                loose.append(short(c['data'].get('name')))
                continue
            outs[a] = outs.get(a, 0) + 1
            ins[b] = ins.get(b, 0) + 1
            if c['data'].get('isBidirectional'):
                ins[a] = ins.get(a, 0) + 1
                outs[b] = outs.get(b, 0) + 1
            if c['data'].get('outOfScope') and \
                    not c['data'].get('reasonOutOfScope'):
                noreason.append(short(c['data'].get('name')))
            if c['data'].get('outOfScope') is not True and \
                    kinds.get(a) == kinds.get(b) == 'tm.Actor':
                noreason.append('actor-to-actor not out of scope: '
                                f'{a} -> {b}')
    bad = [k for k, t in kinds.items() if t in ('tm.Process', 'tm.Store')
           and (not outs.get(k) or not ins.get(k))]
    item('', not loose and not bad and not noreason,
         f'{name}: no loose ends; every process/store has a flow in and out; '
         f'out-of-scope flows have reasons',
         f'loose {loose}; in/out missing {bad}; {noreason}')

print(f'{done}/{total} done')
print('\n'.join(out))
