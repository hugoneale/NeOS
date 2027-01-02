#!/usr/bin/env python3
"""The eight rules of docs/RULES.md, each checked as far as it can be checked today. What a rule still lacks is listed in
docs/RULES.md and printed here as 'OPEN', so that a pass is never read as more than it is.
  part 1  the agent harness as a Linux program (build/agent-test, the same run as tests/test_agents.py)
  part 2  the source: who may approve, who may set a mandate, what each image is built from
  part 3  the installer in QEMU: nothing is written to a drive before the user has typed ERASE
  part 4  the desktop in QEMU with a network: every packet it sends is recorded, and none leaves the local network
Run: python3 tests/test_rules.py [--quick]      --quick: parts 1 and 2 only (seconds; parts 3 and 4 take some minutes)"""
import hashlib, os, re, struct, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
PTYPE = os.environ.get('PTYPE', '../P-Language')
env = dict(os.environ, PTYPE=PTYPE)
QUICK = '--quick' in sys.argv
fails = []
def ok(rule, name, cond):
    print('%s rule %d: %s' % ('PASS' if cond else 'FAIL', rule, name), flush=True)
    if not cond: fails.append(name)
def still_open(rule, what): print('OPEN rule %d: %s' % (rule, what), flush=True)

# ------------------------------------------------------------------ part 1: the harness
subprocess.run(['tools/build_agents.sh'], check=True, env=env, stdout=subprocess.DEVNULL)
out = subprocess.run(['build/agent-test'], capture_output=True, check=True).stdout.decode()
V = {int(m[1]): int(m[2]) for m in re.finditer(r'^V (\d+) (-?\d+)$', out, re.M)}
R = {int(m[1]): m[2] for m in re.finditer(r'^R (\d+)\n(.*?)\n?^\.$', out, re.M | re.S)}

ok(2, 'a draft that has not passed the test gate is not staged, even when the user approves', V[112] == 1 and V[113] == 0 and 'not passed the gate' in R[114] and V[115] == 0)
ok(2, 'a draft changed after the gate is refused at staging', 'changed after the gate' in R[120])
ok(2, 'staging waits for the user: a no stages nothing, a yes stages it for the inactive slot', V[121] == 0 and 'staged for the inactive slot' in R[122] and V[123] > 1000)
ok(2, 'a package whose contents do not match its hash is refused after approval too', V[82] == 0 and 'does not match its SHA-256' in R[81])
ok(2, 'the trial start, the signed update and the repair from the disc have their tests in the build (tests/test_slots.py, test_update.py, test_repair.py, each a group on every change)', all(os.path.exists('tests/' + t) and t in open('.github/workflows/test.yml').read() for t in ('test_slots.py', 'test_update.py', 'test_repair.py')))
still_open(2, 'packages are not signed yet (roadmap 5.11), and an agent\'s staged draft ends in memory, not in the second slot')

ok(3, 'an agent is refused a tool two levels above its mandate, and any tool of another agent', V[20] == 2 and V[21] == 4)
ok(3, 'a tool one level above the mandate asks the user and runs only after a yes', V[75] == 1 and V[78] == 0 and V[83] == 2)
ok(3, 'no mandate changed during the whole run (sum of the six: %d before, %d after)' % (V[199], V[222]), V[199] == V[222] == 16)
still_open(3, 'a grant with a scope and an expiry does not exist yet (release 14); today a mandate is a fixed level set at build time')

ok(4, 'a tool call is written to the ledger before the tool runs, and its result after', V[200] == 3 and V[201] == 8)
ok(4, 'with no room left in the ledger the call is refused, not run unrecorded', V[202] == 5 and V[203] == 0)
ok(4, 'a rewritten ledger entry is found, and the chain is whole at the end of the run', V[156] == 2 and V[157] == 0 and V[221] == 0)
still_open(4, 'an entry is written in memory before the tool runs and reaches the file on the sealed drive at the desktop\'s next tick, not before the tool runs; the file holds the last 256 entries')

ok(5, 'the one switch: no tool runs while it is on (status 9, the tool was not called)', V[210] == 9 and V[211] == 0 and V[216] == 9 and V[217] == 1)
ok(5, 'the one switch: no agent wakes while it is on', V[212] == 0)
ok(5, 'the one switch: a yes to a waiting question is not taken, nothing is staged, the question stays', V[209] == 1 and V[213] == 9 and V[214] == 6 and V[215] == 0)
ok(5, 'the switch is in the ledger, and turning it off lets agents work again', V[220] >= 5 and V[218] == 2 and V[219] == 0)
ok(5, 'installing, removing and staging always ask at the time, whatever the mandate', V[75] == 1 and V[83] == 2 and V[112] == 1)
ok(8, 'a tool the language model chose is a proposal: nothing runs before the user\'s yes, and a no runs nothing', V[230] == 2 and V[231] == 1 and V[232] == 0 and V[233] == 2 and V[234] == 0)
ok(8, 'that holds for a tool that only reads too; after a yes it runs once, and the fixed steps run the same tools unasked as before', V[235] == 1 and V[238] == 0 and V[239] == 1 and V[240] == 0 and V[236] == 0 and V[237] == 1)
still_open(5, 'undo exists for a look VEGA applied and for files in the recycle bin, not yet for every agent action')

# the Engram contracts (tests/test_contracts.py has the whole of it): an intent is a claim, and it cannot be the user's own word
subprocess.run(['tools/build_contracts.sh'], check=True, env=env, stdout=subprocess.DEVNULL)
def contract(mode): return subprocess.run(['build/contract-test'], input=mode, capture_output=True)
good = contract(b'g')
ok(6, 'an intent event cannot be written as stated by the user or as coming from the user\'s own words: the program stops',
   good.returncode == 0 and b'V 14 1' in good.stdout and contract(b'b').returncode == -4 and contract(b'c').returncode == -4)
ok(6, 'an intent event carries its expiry, and is not live once it has passed', b'V 15 0' in good.stdout and contract(b'd').returncode == -4)

# ------------------------------------------------------------------ part 2: the source
def src(path): return open(path).read()
def files(*dirs):
    for d in dirs:
        for f in sorted(os.listdir(d)):
            if f.endswith('.p'): yield os.path.join(d, f)
CODE = list(files('ai', 'apps', 'shell', 'boot', 'kernel', 'gpu', 'install', 'user', 'prog', 'svc'))
def users(pattern, skip=()):
    rx = re.compile(pattern)
    return sorted({f for f in CODE if f not in skip and any(rx.search(l) and not l.lstrip().startswith(';') for l in src(f).split('\n'))})

# rule 3: one place sets a mandate, and it is the table built at start
sets = [l for f in CODE for l in src(f).split('\n') if re.search(r'aga_set\b.*\bAGA_MAND\b', l)]
ok(3, 'one line in the whole system sets a mandate: the table built at start (found %d)' % len(sets), len(sets) == 1 and 'aga_set id AGA_MAND mand' in sets[0])

# rules 2, 3, 4, 5 and 7, release 7: manifests, circuits, the kept ledger and the usage log
defs = users(r'\bcall ag_def\b')
ok(3, 'an agent gets its mandate and its tools from its manifest, read in one place at start (%s)' % ', '.join(defs), defs == ['ai/circuit.p'])
mans = sorted(f for f in os.listdir('ai/manifests') if f.endswith('.agent'))
levels = [int(m[1]) for f in mans for m in re.finditer(r'^mandate (\d+)', open('ai/manifests/' + f).read(), re.M)]
ok(3, 'no manifest in the image gives a mandate above 3: installing, removing and staging ask every agent (%s)' % ', '.join(map(str, levels)), len(levels) == len(mans) == 6 and max(levels) <= 3)
begins = users(r'\bcall ac_begin\b', skip=('ai/circuit.p',))
ok(5, 'a circuit is started from one place, the desktop bridge (%s)' % ', '.join(begins), begins == ['shell/agentui.p'])
starts = users(r'\bagc_(start|ask|pick|pick1)\b', skip=('shell/agentui.p', 'shell/agentui_stub.p'))
ok(5, 'and the bridge is asked to start one only from the Terminal, the Task Manager and the search in Start, where a person types or clicks (%s)' % ', '.join(starts),
   starts == ['apps/taskmgr.p', 'apps/terminal.p', 'shell/smart.p'])
# the search reads every line at every key: what it reads must stay a row until Enter or a click (ds_do) takes it
def owners(path, call):
    fn, out = '', []
    for l in src(path).split('\n'):
        fn = l.split()[1] if l.startswith('fn ') else fn
        if re.search(call, l) and not l.lstrip().startswith((';', 'fn ')): out.append(fn)
    return sorted(set(out))
ok(5, 'the search in Start does nothing while a line is typed: what starts a job or writes is iq_do, and only Enter or a click on the row calls it',
   owners('shell/smart.p', r'\bagc_ask\b') == ['iq_do'] and users(r'\biq_do\b', skip=('shell/smart.p',)) == ['shell/find.p']
   and owners('shell/find.p', r'\biq_do\b') == ['ds_do'] and owners('shell/smart.p', r'\biq_(do|put|setto)\(') == ['iq_do'])
gated = [c for c in sorted(os.listdir('ai/circuits')) if re.search(r'^(step|check|clean) \w+ (svc_restart|stage_driver|pkg_install|pkg_remove|modprobe)\b', open('ai/circuits/' + c).read(), re.M)]
ungated = [c for c in gated if not re.search(r'^gate\n(step|check|clean) \w+ (svc_restart|stage_driver|pkg_install|pkg_remove|modprobe)\b', open('ai/circuits/' + c).read(), re.M)]
ok(2, 'every circuit in the image that restarts a service, stages a draft, installs, removes or switches a driver has a gate right before that step (%s)' % ', '.join(gated), gated and not ungated)
resume = users(r'\bag_led_resume\b', skip=('ai/agent.p', 'shell/agentui_stub.p'))
ok(4, 'the kept ledger is handed back to the harness from one place, the store on the sealed drive (%s)' % ', '.join(resume), resume == ['apps/agentstore.p'])
takers = users(r'\bau_take\b', skip=('ai/circuit.p', 'shell/agentui_stub.p'))
ok(7, 'the usage log is taken from memory by one file, which writes it to the sealed drive and nowhere else (%s)' % ', '.join(takers),
   takers == ['apps/agentstore.p'] and not re.search(r'\b(tcp_|udp_|tls_|https_|nc_|SYS_WEB|SYSW)', src('apps/agentstore.p')))
# rules 5 and 7, the bridge to an online AI service (roadmap 5.7; ai/bridge.p). What it does is tested in tests/test_bridge.py and
# tests/test_os_bridge.py; here: who can touch which end of it
STUB = 'shell/agentui_stub.p'
yes = users(r'\bbridge_decide\b', skip=('ai/bridge.p', STUB))
tm = src('apps/taskmgr.p')
ok(5, 'a message for the online service is allowed in one place, the window that shows it, and there only once its last page is shown (%s)' % ', '.join(yes),
   yes == ['apps/taskmgr.p'] and tm.count('bridge_decide(1)') == 1
   and re.search(r'if as_get\(win, K_BEND\) >= bridge_text_len\(\)\n      bridge_decide\(1\)', tm) is not None)
offer = users(r'\bbridge_offer\b', skip=('ai/bridge.p',))
ui = src('shell/agentui.p')
ok(7, 'words are offered to it from one place, and they are the report of the step before in a circuit (%s)' % ', '.join(offer),
   offer == ['shell/agentui.p'] and ui.count('call bridge_offer') == 1 and re.search(r'n = call agx_report t 1024\n(?:(?!endfn)[\s\S])*?call bridge_offer id t', ui) is not None)
says = {m[1] for f in os.listdir('ai/circuits') for m in re.finditer(r'^say (\w+)', src('ai/circuits/' + f), re.M)}
inner = src('ai/bridge.p') + src('boot/bridge.p')
ok(7, 'no memory, no log of the user\'s work, no usage log and no file goes near it: neither of its two files reads one, and the agents whose reports can be offered (%s) have no tool that does' % ', '.join(sorted(says)),
   not re.search(r'\b(eg_|engram|tr_|hb_|afs_|vfs_|au_take|au_log|brain|SYSW|clip)', re.sub(r';.*', '', inner), re.I)
   and all(not re.search(r'engram|memory_read|traces|file', re.sub(r'(?m)^\s*;.*$', '', src('ai/manifests/%s.agent' % a))) for a in says))
sender = users(r'\bhttps_send\b', skip=('kernel/https.p',))
ok(7, 'the only code that sends a body to a web address is the bridge\'s own, in the network thread (%s), and it does nothing before the user\'s Allow' % ', '.join(sender),
   sender == ['boot/bridge.p'] and src('boot/bridge.p').index('if ne st 2\n    ret') < src('boot/bridge.p').index('call https_send') and users(r'\bcall bridge_round\b') == ['boot/os.p'])
cells = users(r'\bstatic BRG\b')
ok(7, 'that Allow is written down in one line, in the bridge, and the bridge\'s state is out of everybody else\'s reach (%s)' % ', '.join(cells),
   cells == ['ai/bridge.p', 'boot/bridge.p'] and len(re.findall(r'(?m)^\s*call bs 1 2$', src('ai/bridge.p'))) == 1 and 'st64 g 1 2' not in inner and users(r'\bcall bs \d') == ['ai/bridge.p'])
keys = users(r'\bbridge_key_set\b|\bbridge_service_set\b', skip=('ai/bridge.p', STUB))
ok(7, 'the service and its key are set in Settings only (%s)' % ', '.join(keys), keys == ['apps/settings.p'])
kept = users(r'\bbridge_(un)?pack\b', skip=('ai/bridge.p', STUB))
ok(7, 'the key is handed out for one purpose besides sending, to be kept on the sealed drive (%s)' % ', '.join(kept),
   kept == ['apps/bridgestore.p'] and users(r'\bstatic BRK\b') == ['ai/bridge.p'])
may_br = [l.split()[0] for l in src('prog/PROGS').split('\n') if l.strip() and not l.startswith('#') and 'br' in l.split()[2].split(',')]
brcalls = [l.split() for l in src('prog/desk.txt').split('\n') if l.startswith('bridge_')]
ok(7, 'two programs may ask the desktop about it (%s), every such call needs that right, and no package can be given it' % ', '.join(may_br),
   may_br == ['taskmgr', 'settings'] and len(brcalls) == 12 and all(r[2] == 'br' for r in brcalls) and "'br'" not in src('tools/mkpkg.py'))
subprocess.run([sys.executable, 'tools/genbridgetest.py', '/tmp/rules-bridge.p'], check=True, env={k: v for k, v in os.environ.items() if k != 'BRIDGE_TEST'})
plain = src('/tmp/rules-bridge.p').split('\n')
ok(7, 'an image built as usual goes to the services\' own names and trusts no certificate of a test', [l for l in plain if l and not l.startswith(';')] == ['fn bridge_test_to', 'endfn', 'fn bridge_test_root !hw', 'endfn'] and users(r'\bx509_add_root\b', skip=('kernel/x509.p', 'kernel/tlstest.p')) == [])

# rule 6: only the user's own key or click reaches an approval. The Reflex Engine and the models are read, never obeyed
low = users(r'\bag_approve\b', skip=('ai/agent.p',))
ok(6, 'the harness takes an approval from one place only, the desktop bridge (%s)' % ', '.join(low), low == ['shell/agentui.p'])
high = users(r'\bagx_approve\b', skip=('shell/agentui.p', 'shell/agentui_stub.p'))
ok(6, 'the bridge is called only from the windows where the user presses Allow or Deny (%s)' % ', '.join(high), set(high) <= {'apps/taskmgr.p', 'apps/panels.p', 'shell/notelist.p'} and high)
note = src('shell/notelist.p')
ok(6, 'in the list behind the bell only a press on one of the two buttons answers (notes_click)',
   note.count('agx_approve(') == 2 == note[note.index('fn notes_click'):].split('endfn')[0].count('agx_approve('))
rx = users(r'\brx_get\b')
ok(6, 'the Reflex Engine is read in two places, the log line and the Task Manager (%s)' % ', '.join(rx), rx == ['apps/tasks.p', 'shell/agentui.p'])
brains = [f for f in ('ai/vega.p', 'ai/agent_lm.p', 'ai/bed.p', 'ai/bridge.p') if re.search(r'\bagx?_approve\b|\bag_stop_all\b|\bagx_pause', src(f))]
ok(6, 'no model code (VEGA, the agents\' model, Bedrock) can approve, or touch the one switch', not brains)
# the model's answer reaches the harness as one script entry and nothing else: the brain files never run a tool themselves
direct = [f for f in ('ai/vega.p', 'ai/agent_lm.p', 'ai/bed.p') if any(re.search(r'\b(ag_call|ag_exec|ag_dispatch|ag_run|aga_set|agt_set|ag_led_add|ag_def|ag_led_resume|ac_begin|ac_settle|ac_abort|ac_note_answer|ar_route|agc_start|agc_ask|agc_pick)\b', l) and not l.lstrip().startswith(';') for l in src(f).split('\n'))]
ok(6, 'no model code runs a tool, writes the ledger, changes a mandate, starts a circuit, moves one on or chooses one: its answer is one entry in a script the harness checks, or the words of a step', not direct)
lmadd = users(r'\bag_script_add_lm\b', skip=('ai/agent.p',))
ok(6, 'a model\'s choice enters in one place, marked as the model\'s (%s)' % ', '.join(lmadd), lmadd == ['ai/agent_lm.p'])

# rule 8: a learned part controls nothing today
pol = users(r'\bstatic SPOL\b')
ok(8, 'the scheduler\'s policy table is touched by the scheduler alone: the Reflex Engine\'s proposals stay proposals (%s)' % ', '.join(pol), pol == ['kernel/sched.p'])
wk = users(r'\b(tr_guess|tr_guesses|tr_pick)\b|\bstatic TRG\b')
ok(8, 'the guess at the next step of the user\'s work is made, scored against two simple guesses and shown in one file; nothing else in NeOS reads it to open, prepare or allow anything (%s)' % ', '.join(wk), wk == ['apps/traces.p'])
wf = users(r'\bAT_TR_FILE\b|\btr_file\b')
ok(7, 'the log of the user\'s work is opened by one file, which has no way to the network (%s)' % ', '.join(wf), wf == ['apps/traces.p'] and not re.search(r'\b(net_|link_|web_|tls)', src('apps/traces.p')))
steps = users(r'\btr_step\b', skip=('apps/traces.p',))
ok(7, 'a step of work is noted from three places: an app opened, a file opened, and a save a program reports for a file it was given; no key, word or window content reaches the log (%s)' % ', '.join(steps), steps == ['apps/apps.p', 'shell/deskcalls.p', 'shell/wm.p'])
still_open(8, 'the language model\'s tool choice was measured (16 of 20 right, a simple word match 18: tests/test_agent_model.py) and stays a proposal; a measurement on unseen requests, and baselines for the Reflex Engine are still owed. The habit and work guesses are scored against simple guesses as they are made, but only on scripted use so far: weeks of real use on a real machine are owed before either may do more than be shown')

# rule 1: the code that writes a partition table and a boot loader exists in the installer image only
def built_from(script):
    return set(re.findall(r'install/\w+\.p', src(script)))
ok(1, 'the desktop image is built without the installer: it has no code that can put NeOS on a drive', not built_from('tools/build-os.sh') and 'install/inst.p' in built_from('tools/build-installer.sh'))
agents_inst = [f for f in files('ai') if re.search(r'\binst_\w+', src(f))]
ok(1, 'no agent can call the installer', not agents_inst)

# rule 7: who can open a connection at all. The network is a service of its own (svc/net.p); the kernel only asks it (kernel/netcli.p).
# Outside those two it is the link between paired devices and nothing else, and no program is let near the service
NETCODE = tuple(f for f in CODE if f.startswith('kernel/') or f.startswith('svc/'))
net = users(r'\b(nc_)?(tcp_connect|tcp_listen|udp_send|udp_open|dns_resolve|tls_connect|tls_open)\b|\bnc_resolve\b', skip=NETCODE)
ok(7, 'outside the network service and the kernel three files reach the network: the link between paired devices, the page fetch and lookup and ping in the Terminal; no agent, model or app does (%s)' % ', '.join(net), net == ['boot/link.p', 'boot/netask.p', 'boot/tlsio.p'])
# lookup and ping, typed in the Terminal: a name's address and one ping, in the network thread, asked for through one call with the right tm
na = '\n'.join(l.split(';')[0] for l in src('boot/netask.p').split('\n'))
askcalls = [l.split() for l in src('prog/desk.txt').split('\n') if l.startswith('mc_')]
ok(7, 'of these one asks for the address of a name and sends a ping, and opens no connection: what a person types as lookup or ping in the Terminal',
   set(re.findall(r'call (nc_\w+|tl_\w+|https\w+)', na)) == {'nc_cached', 'nc_resolve', 'nc_ping'} and users(r'\bmc_net_ask\b') == ['apps/cm_sys.p', 'boot/netask.p']
   and len(askcalls) == 4 and all(r[2] == 'tm' for r in askcalls))
# the page fetch (release 5, HTTPS): one caller, in the network thread, and one place that asks for it: the Terminal's `fetch`,
# which a person types. What leaves the machine is the address typed and nothing else (web_round gives https_get nothing more)
getters = users(r'\bhttps_get\b|\btl_(connect|resolve|send)\b', skip=('kernel/https.p', 'kernel/tls.p', 'kernel/tlsio.p', 'kernel/tlstest.p', 'boot/tlsio.p'))
ok(7, 'a page is fetched from one place only (%s)' % ', '.join(getters), getters == ['boot/web.p'])
askers = users(r'\bSYS_WEB\b|\bSYSW\b')
ok(7, 'and asked for from one place only, the command a person types in the Terminal; no agent or model can ask (%s)' % ', '.join(askers),
   askers == ['apps/terminal.p', 'boot/web.p', 'shell/deskcalls.p', 'shell/pstbump.p'] and users(r'\bweb_ask\b') == ['apps/terminal.p'])
# the Terminal is a program of its own (release 4), so its request passes through the desktop (prog/desk.txt): three calls that
# need the right `tm`, which one program has. The desktop's own file names the cell once, behind that right, and can only clear it
# after an answer: it cannot start a fetch
rows = lambda path: [l.split() for l in src(path).split('\n') if l.strip() and not l.startswith('#')]
webcalls = [r for r in rows('prog/desk.txt') if r[1].startswith('web_')]
may_tm = [r[0] for r in rows('prog/PROGS') if 'tm' in r[2].split(',')]
dk = [l.strip() for l in src('shell/deskcalls.p').split('\n')]
gate, cell = dk.index('if uv_get(pid, UV_MAY) & MAY_TERM == 0'), dk.index('if k == SYS_WEB')
ok(7, 'the Terminal\'s program asks through the desktop, which lets one program ask (%s) and can itself only clear a finished answer' % ', '.join(may_tm),
   sorted(r[1] for r in webcalls) == ['web_ask', 'web_code', 'web_text'] and all(r[2] == 'tm' for r in webcalls) and may_tm == ['terminal']
   and dk.index('fn ud_sys_set pid:i64 k:i64 v:i64') < gate < cell and dk[gate + 1:gate + 3] == ['ret', 'end']
   and dk[cell + 1:cell + 8] == ['if v == 0', 'if cur >= 10', 'sys_set(k, 0)', 'end', 'end', 'end', 'endfn'])
# the browser (apps/web.p) is the second thing that asks for pages, and it asks for more than a person types: where a page sends the
# reader on, and the links pressed. So it is a program with that right and the right to show a picture, and no other: no files, no settings, no other windows, no
# agents. What a page can make it send is an https address, one line of visible ASCII, and nothing of the user's, because the program
# can reach nothing of the user's. Its request has a cell of its own (WPQ, WPB) that only the desktop's calls and the fetch touch
pagecalls = [r for r in rows('prog/desk.txt') if r[1].startswith('ud_web_')]
may_nw = [r for r in rows('prog/PROGS') if 'nw' in r[2].split(',')]
ok(7, 'the browser\'s fourteen calls need the right nw, one program has it (%s), and besides it only the rights to show a picture and to be heard, not the microphone\'s, and no folder' % ', '.join(r[0] for r in may_nw),
   sorted(r[0] for r in pagecalls) == ['page_add', 'page_ask', 'page_first', 'page_keep', 'page_part', 'page_random', 'page_save', 'page_shelf', 'page_shelve', 'page_shelved', 'page_site', 'page_sites', 'page_size', 'page_state'] and all(r[2] == 'nw' and (r[3] == 'p' or r[0] in ('page_shelf', 'page_sites')) for r in pagecalls)
   and [r[:4] for r in may_nw] == [['browser', 'A_BROWSER', 'nw,px,sn', '-']])
pagecell = users(r'\bWPQ\b|\bWPB\b')
ask = dk[dk.index('fn ud_web_ask pid:i64 s:buf -> i64'):]
ask = ask[:ask.index('endfn')]
# two windows of the browser are two programs with one way out: ud_web_held says whose turn it is and only reads the request, and
# ud_web_ask sends nothing when what was put with it is another window's
turn = dk[dk.index('fn ud_web_held pid:i64 -> i64'):]; turn = turn[:turn.index('endfn')]
held = (not any(re.match(r'[qx]\.?\w*\[.*\] = |st64 ', l) for l in turn) and any(ask[i:i + 3] == ['x = static WPX', 'if x.u64[0] != pid', 'ret 0'] for i in range(len(ask)))
        and ask.index('x = static WPX') < ask.index('q.u64[0] = 1'))
ok(7, 'its request is written in one place, which takes an https address of visible ASCII and nothing else, and fetched in one (%s)' % ', '.join(pagecell),
   pagecell == ['boot/web.p', 'shell/deskcalls.p'] and users(r'\bwebp_round\b') == ['boot/os.p', 'boot/web.p']
   and 'if s.u64[0] != 0x2f2f3a7370747468' in ask and 'if c < 33' in ask and 'if c > 126' in ask
   and sum('q = static WPQ' in l for l in dk) == 8 and sum(bool(re.search(r'\bWPB\b', l)) and not l.startswith(';') for l in dk) == 3)
# what goes with the browser's request besides its address (cookies a site gave it, a form the person sends): written by one function, each
# byte visible ASCII so that it cannot start a line of its own; used by the browser's fetch alone, once, and empty after it
add = dk[dk.index('fn ud_web_add pid:i64 k:i64 s:buf -> i64'):]; add = add[:add.index('endfn')]
bw = [l.strip() for l in src('boot/web.p').split('\n')]
wr, wp = bw[bw.index('fn web_round !hw'):], bw[bw.index('fn webp_round !hw'):]
wr, wp = wr[:wr.index('endfn')], wp[:wp.index('endfn')]
hf = [l.strip() for l in src('kernel/https.p').split('\n')]; hf = hf[hf.index('fn https_fetch host:i64 hn:i64 port:i64 path:i64 pn:i64 dst:i64 -> i64 !hw'):]
ok(7, 'cookies and a form go with the browser\'s request only: one function writes them, no byte of them can end a line, they are used once, and the Terminal\'s fetch carries none',
   users(r'\bWPX\b') == ['boot/web.p', 'shell/deskcalls.p'] and users(r'\bhttps_with\b') == ['boot/web.p', 'kernel/https.p']
   and not any('https_with' in l or 'WPX' in l for l in wr) and sum('https_with' in l for l in wp) == 1 and all('st64 wx %d 0' % i in wp for i in range(7))
   and hf.index('xa = ld64 h 8') + 1 == hf.index('st64 h 8 0') and sum(bool(re.search(r'\bWPX\b', l)) and not l.startswith(';') for l in dk) == 3 and held
   and 'if c < low' in add and 'if c > high' in add and [l for l in add if l.startswith('high = ')] == ['high = 126', 'high = 255'] and add[add.index('if k == 6'):].count('high = 255') == 1 and {l for l in add if l.startswith('low = ')} == {'low = 32', 'low = 33', 'low = 65', 'low = 0'} and add.index('if u == 2') < add.index('x = static WPX'))
# a page's script may choose more of its request: a method, lines of its own and a body of any bytes, whose length the kernel writes in front of
# it. What the lines may not be, the desktop itself refuses, whatever the browser's program lets through: a name is small letters, digits and
# dashes, never one of those that say where a request goes, how long it is, whose it is or from where it comes
def fnv(n):
    v = 0xcbf29ce484222325
    for c in n.encode(): v = ((v ^ c) * 0x100000001b3) & (1 << 64) - 1
    return v
CLOSED = ['host', 'connection', 'cookie', 'origin', 'referer', 'user-agent', 'content-length', 'te', 'trailer', 'transfer-encoding', 'upgrade', 'expect', 'keep-alive', 'via']
wl = src('shell/deskcalls.p'); part = lambda f: wl[wl.index('fn %s ' % f):].split('endfn')[0]
ok(7, 'a script cannot write the lines of a request that are the browser\'s own (%d names, and all that begin with sec- or proxy-), nor use the methods that open a tunnel or echo' % len(CLOSED),
   sorted(int(x, 16) for x in re.findall(r'ret (0x\w+)', part('ud_web_closed'))) == sorted(map(fnv, CLOSED)) and re.search(r'^const WLN_N %d$' % len(CLOSED), wl, re.M)
   and 'h == ud_web_closed(i)' in part('ud_web_line') and 'p4 == 0x%x' % int.from_bytes(b'sec-', 'little') in part('ud_web_line') and 'p4 == 0x%x' % int.from_bytes(b'prox', 'little') in part('ud_web_line')
   and 'if ud_web_method(s) == 0' in add and 'r = ud_web_line(s)' in add)
# what sites left there (cookies with an end, what they store) is put away in one file of the system's, whose path the desktop alone writes, and
# which nothing else names: not under /home, so no folder, no program and no agent gets to it; and nothing of a private tab is in it
sk, ps, jarw = src('apps/webkeep.p'), part('ud_web_site'), ['0x%x' % int.from_bytes(b, 'little') for b in (b'/etc/bro', b'wser.jar')]
ok(7, 'what sites left in the browser is put away in one file of the system\'s that nothing but the desktop\'s three functions names, and private tabs leave nothing in it',
   users(jarw[0]) == ['shell/deskcalls.p'] and users(jarw[1]) == ['shell/deskcalls.p'] and users(r'\bUJB\b') == ['shell/deskcalls.p'] and users(r'\bpage_sites?\b') == ['apps/webkeep.p']
   and 'if w.u64[0] != pid' in ps and 'vfs_open' not in ps and part('ud_web_sites').count('vfs_open(p, 16, 1)') == 1 and 'cj(i, 6) == 0' in sk.split('fn sk_make')[1].split('endfn')[0].replace('if cj(i, 6) == 0', 'cj(i, 6) == 0'))
# the jar's file asks the desktop for nothing at all, and one function of the window sends them
desk_calls = '|'.join(r[0] for r in rows('prog/desk.txt'))
ok(7, 'cookies go to no one else: the jar calls nothing of the desktop\'s, and what it gives out goes to the request that is theirs, and to the site\'s own scripts without those it keeps from them',
   not re.search(r'\b(%s)\(' % desk_calls, src('apps/webjar.p')) and users(r'\bck_line\b') == ['apps/web.p', 'apps/webjar.p', 'apps/webwin.p'] and all(len(re.findall(r'\bck_line\(', src(f))) == 1 for f in ('apps/web.p', 'apps/webwin.p'))
   and 'ck_line(s, 8)' in src('apps/webwin.p') and 'cj(i, 4) & 8 != 0' in src('apps/webjar.p'))
# a file from the web: the desktop writes it, into Downloads only, under a name it cleans, never over another, once for each press
sv = dk[dk.index('fn ud_web_save pid:i64 s:buf o:buf -> i64'):]; sv = sv[:sv.index('endfn')]
ok(7, 'a file from the web is written by the desktop: into Downloads, as a new file, once for each key or click given to that window',
   'pn = atext(AT_P_DOWN)' in sv and 'P_DOWN|/home/neo/Downloads' in src('apps/strings.txt') and 'if vfs_find(dir, nm) == 0' in sv
   and sv.index('if u.u64[0] != pid') < sv.index('u.u64[0] = 0') < sv.index('dir = afs_resolve(1, ps)')
   and '      if ge a 212\n        if le a 213\n          k = 0' in src('shell/usrwin.p').split('call ud_pressed pid k')[0][-160:]
   and users(r'\bud_pressed\b') == ['shell/deskcalls.p', 'shell/usrwin.p'] and users(r'\bUDPR\b') == ['shell/deskcalls.p'])
# bookmarks and history: two text files on the user's drive. The browser says which of the two, never a name or a folder
fnb = lambda head: dk[dk.index(head):][:dk[dk.index(head):].index('endfn')]
sf, sg, sp, sd = fnb('fn ud_shelf_file k:i64 mk:i64 -> i64'), fnb('fn ud_web_shelf k:i64 off:i64 o:buf -> i64'), fnb('fn ud_web_shelve pid:i64 k:i64 off:i64 s:buf -> i64'), fnb('fn ud_web_shelved pid:i64 k:i64 -> i64')
names = src('apps/strings.txt')
ok(7, 'the browser\'s bookmarks and history are two files of fixed names the desktop keeps for it: it names no file, and writes plain text only',
   'F_BROWSER|Browser\nF_BMARKS|Bookmarks.txt\nF_BHIST|History.txt\n' in names and 'pn = atext(AT_P_HOME)' in sf and 'n = atext(AT_F_BMARKS + k)' in sf
   and all('if k u> 1' in f for f in (sg, sp)) and 'if w.u64[1] != k' in sd and sum('ud_shelf_file(' in l and not l.startswith('fn') for l in dk) == 2
   and 'if c > 126' in sp and 'if c != 9' in sp and 'if c != 10' in sp and 'afs_put' not in ' '.join(sp))
# what the search hands to the browser is what the person typed into it: one function writes it, when that row is chosen
handed = [l.strip() for l in src('shell/find.p').split('\n')]
dw = handed[handed.index('fn dr_web'):]; dw = dw[:dw.index('endfn')]
ok(7, 'the search hands the browser only what was typed into it, from one place (dr_web), and it is read once',
   users(r'\bDRWEB\b') == ['shell/deskcalls.p', 'shell/find.p'] and sum('DRWEB' in l and not l.startswith(';') for l in handed) == 2
   and 'q = static QB' in dw and 'd[8 + i] = q[i]' in dw and sum('DRWEB' in l and not l.startswith(';') for l in dk) == 1 and 'd.u64[0] = 0' in dk)
dsb = handed[handed.index('fn ds_build'):]; dsb = dsb[:dsb.index('endfn')]
dsd = handed[handed.index('fn ds_do i:i64'):]; dsd = dsd[:dsd.index('endfn')]
ok(7, 'the search reaches the web by its own row only, which is the last and never the one Enter takes unasked: words that match nothing stay on the machine',
   sum('dr_web(' in l for l in handed) == 1 and dsd[dsd.index('dr_web()') - 1] == 'if k == DS_WEB'
   and sum(bool(re.search(r'=.*\bDS_WEB\b', l)) and not l.startswith(('if ', ';')) for l in handed) == 1
   and dsb.index('l.u64[r] = DS_ASK') < dsb.index('l.u64[r] = DS_WEB') and dsb[dsb.index('l.u64[r] = DS_WEB') - 1] == 'if web != 0'
   and sum('call gset G_DSEL 0' in l for l in src('shell/input.p').split('\n')) == 2)
browser_src = ' '.join(src(f) for f in rows('prog/PROGS')[[r[0] for r in rows('prog/PROGS')].index('browser')][5:] if os.path.exists(f)) + src('prog/browser.p')
# a function that a later file defines again is not in the program (tools/prog_pick.py): the player of media/play.p reads a file through
# md_pull, and the browser's own md_pull gives it the pieces that came from the network
fns = re.findall(r'^fn (\w+).*?^endfn', browser_src, re.M | re.S); left = {f: fns.count(f) for f in fns}
def last(m): left[m[1]] -= 1; return m[0] if left[m[1]] == 0 else ''
browser_src = re.sub(r'^fn (\w+).*?^endfn', last, browser_src, flags=re.M | re.S)
ok(7, 'the browser\'s sources ask the desktop for pages and for nothing else that needs a right',
   not re.search(r'\b(afs_read|afs_write|afs_put|vfs_\w+|d_vn_part|sys_set|ss_put|wm_open|launch|agx_\w+|d_wget|acct_\w+)\(', browser_src))
asks = users(r'\bnc_rpc\b|\bkl_link\b', skip=('kernel/umsg.p',))
# the kernel links to five services: the network from netcli.p, the disk service from blkcli.p, the files service from vfscli.p and
# volsrv.p, sound from sndcli.p, USB from usbcli.p. Only netcli.p names /run/net
NETNAME = '0x74656e2f6e75722f'
named = [f for f in CODE if NETNAME in src(f)]
ok(7, 'requests reach the network service from one file, the kernel\'s client (links: %s; names the network service: %s)' % (', '.join(asks), ', '.join(named)),
   asks == ['kernel/blkcli.p', 'kernel/netcli.p', 'kernel/sndcli.p', 'kernel/usbcli.p', 'kernel/vfscli.p', 'kernel/volsrv.p'] and named == ['kernel/netcli.p']
   and not any('nc_rpc' in src(f) for f in asks if f != 'kernel/netcli.p'))
# Links from programs to services: one service only, sound, and only for an app whose app.txt asks for it (Hugo's decision, 31 December
# 2026: playing with the right sn; the microphone is a right of its own, mi). The desktop's one place is held word for word; any other
# grant, in any file, breaks the rule
grants = [f + ': ' + l.strip() for f in CODE if not re.match(r'kernel/ktest', f) for l in src(f).split('\n')
          if re.search(r'\busrv_grant\b', l) and not re.search(r'\bfn usrv_grant\b|\b(1|2|3|8|MAY_ANSWER)\s*$', l) and not l.lstrip().startswith(';')]
SOUNDGRANT = """sn = and m 32768
if ne sn 0
st64 rp 0 0x756f732f6e75722f
st64 rp 1 0x646e
rs = slice rp 0 10
sg = call usrv_grant pid rs 10 MAY_LINK
mi = and m 1048576
if ne mi 0
sg = call usrv_grant pid rs 10 MAY_HEAR
end
end
"""
uw = '\n'.join(l.strip() for l in src('shell/usrwin.p').split('\n') if l.strip() and not l.lstrip().startswith(';')) + '\n'
ok(7, 'a program may link to one service only, sound, and only with the right sn; nothing else in the system grants a link (%s)' % '; '.join(grants),
   grants == ['shell/usrwin.p: sg = call usrv_grant pid rs 10 MAY_LINK', 'shell/usrwin.p: sg = call usrv_grant pid rs 10 MAY_HEAR'] and uw.count(SOUNDGRANT) == 1
   and struct.pack('<QH', 0x756f732f6e75722f, 0x646e) == b'/run/sound')
ears = [d for d in sorted(os.listdir(os.path.join(ROOT, 'pkg'))) if os.path.exists(os.path.join(ROOT, 'pkg', d, 'app.txt'))
        and any('mi' in re.split(r'[ ,]+', l.strip())[1:] for l in open(os.path.join(ROOT, 'pkg', d, 'app.txt')) if l.startswith('rights '))]
ears += [l.split()[0] for l in open(os.path.join(ROOT, 'prog/PROGS')) if len(l.split()) > 2 and not l.startswith(('#', ';')) and 'mi' in l.split()[2].split(',')]
ok(7, 'and one app may hear the microphone, Recorder (%s)' % ', '.join(ears), ears == ['recorder'])

if QUICK:
    print('quick run: the QEMU checks for rules 1 and 7 were skipped')
    print('FAILED %d' % len(fails) if fails else 'all rule checks passed')
    sys.exit(1 if fails else 0)

# ------------------------------------------------------------------ part 3: the installer changes nothing before ERASE
import test_install as ti        # its Serial class and drive arguments; importing it runs nothing
subprocess.run(['tools/build-iso.sh'], check=True, env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
IMG = 'build/rules-disk.img'
def fresh():
    """a drive that already holds somebody's data: every sector is different, so one stray write shows"""
    with open(IMG, 'wb') as f:
        for i in range(96): f.write(hashlib.sha256(b'neos-rules-%d' % i).digest() * 32768)          # 96 MiB
    return hashlib.sha256(open(IMG, 'rb').read()).hexdigest()
def installer(steps):
    args = ['-m', '512', '-kernel', 'build/installer.bin', '-initrd', ','.join(os.path.join('build', m) for m in ti.MODS)] + ti.drive_args('ahci', IMG)
    s = ti.Serial(args)
    try: steps(s)
    finally: s.close()
    return hashlib.sha256(open(IMG, 'rb').read()).hexdigest()

before = fresh()
def idle(s): s.expect('Press Enter to continue.', 180); time.sleep(20)
ok(1, 'the installer left alone at its first screen writes nothing to the drive', installer(idle) == before)
def backs_out(s):
    s.expect('Press Enter to continue.', 180); time.sleep(0.3); s.send('\r')
    s.expect('Disks found:'); s.expect('1) ')
    s.line('Install on disk number', '1')
    s.line('anything else changes nothing:', 'erase')            # not the word in capitals
    s.expect('Press Enter to continue.'); s.send('\r')
    s.line('anything else changes nothing:', 'yes')
    s.expect('Press Enter to continue.'); s.send('\r')
    s.line('anything else changes nothing:', '\x1b')             # back to the list of disks
    s.expect('Install on disk number'); time.sleep(5)
ok(1, 'a disk chosen but not confirmed with ERASE is byte for byte what it was', installer(backs_out) == before)
still_open(1, 'the installer does not yet ask for the device by name, and a port to another device does not exist (release 12)')

# ------------------------------------------------------------------ part 4: what the desktop sends
from qemu_driver import Q
subprocess.run(['tools/build-os.sh'], check=True, env=env, stdout=subprocess.DEVNULL)
DISK, PCAP = 'build/rules-os.img', 'build/rules-net.pcap'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
if os.path.exists(PCAP): os.remove(PCAP)
PW, ACC = 'NeOS-Quantum-2026', 'hugopass123'
q = Q(DISK, kernel='build/neos-os.bin', extra=['-device', 'virtio-net-pci,netdev=n0', '-netdev', 'user,id=n0', '-object', 'filter-dump,id=f0,netdev=n0,file=' + PCAP])
MAC = bytes.fromhex('525400123456')                                # QEMU's default for the first adapter
try:
    q.wait_for('B', 1, 180); time.sleep(1)
    q.typ(PW); q.press('ret'); time.sleep(1); q.typ(PW); q.press('ret')
    q.wait_for('p1', 1, 300); time.sleep(12)
    q.press('ret', settle=1); q.typ('hugo'); q.press('ret', settle=1)
    q.typ(ACC); q.press('ret', settle=1)
    for _ in range(4): q.press('ret', settle=1)
    q.sign_in(ACC, timeout=240)
    q.key('ctrl', 'spc'); time.sleep(6); q.typ('hello vega'); q.press('ret', settle=1)        # ask VEGA something: it must answer from the machine
    time.sleep(45)
finally:
    open('build/rules-os.log', 'w').write(q.dbg())
    q.close()

def frames(path):
    d = open(path, 'rb').read()
    at = 24
    while at + 16 <= len(d):
        n = struct.unpack('<I', d[at + 8:at + 12])[0]
        yield d[at + 16:at + 16 + n]; at += 16 + n
sent, away, kinds = 0, [], {}
for f in frames(PCAP):
    if f[6:12] != MAC: continue
    sent += 1
    et = struct.unpack('>H', f[12:14])[0]
    if et == 0x0806: kinds['ARP'] = kinds.get('ARP', 0) + 1
    elif et == 0x0800:
        dst, proto = f[30:34], f[23]
        ihl = (f[14] & 15) * 4; dport = struct.unpack('>H', f[14 + ihl + 2:14 + ihl + 4])[0] if proto in (6, 17) else 0
        local = dst == b'\xff\xff\xff\xff' or dst[:3] == b'\x0a\x00\x02'            # broadcast, or QEMU's own 10.0.2.0/24
        name = 'DHCP' if proto == 17 and dport == 67 else 'DNS' if proto == 17 and dport == 53 else {1: 'ping', 6: 'TCP', 17: 'UDP'}.get(proto, 'IP %d' % proto)
        kinds[name] = kinds.get(name, 0) + 1
        if not local or name in ('DNS', 'TCP'): away.append('%s to %s:%d' % (name, '.'.join(map(str, dst)), dport))
    elif et == 0x86dd:
        dst = f[38:54]; local = dst[0] == 0xff or dst[:2] == b'\xfe\x80'             # multicast on the link, or link-local
        kinds['IPv6'] = kinds.get('IPv6', 0) + 1
        if not local: away.append('IPv6 to ' + dst.hex())
    else:
        kinds['type %04x' % et] = kinds.get('type %04x' % et, 0) + 1; away.append('unknown frame type %04x' % et)
print('the desktop sent %d frames from start to a question to VEGA: %s' % (sent, ', '.join('%d %s' % (n, k) for k, n in sorted(kinds.items()))))
ok(7, 'the network is up and the recording works (an address was asked for)', kinds.get('DHCP', 0) >= 1)
ok(7, 'nothing left the local network: no name looked up, no connection opened' + (' (%s)' % '; '.join(away[:5]) if away else ''), not away)
still_open(7, 'the bridge to an online AI service has only ever spoken to a stand-in (tests/test_os_bridge.py), never to a real service with a real key. tests/test_os_circuits.py records the traffic with it off')

print('FAILED %d: %s' % (len(fails), '; '.join(fails)) if fails else 'all rule checks passed')
sys.exit(1 if fails else 0)
