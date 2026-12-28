#!/usr/bin/env python3
"""Bedrock agent tests. Builds tests/agent_main.p (harness + Quack, Gremlin, Wrench, Town Crier, Sparkplug, all P-Type), runs it and checks
what the agents did. Then compiles the driver Sparkplug drafted into the REAL kernel build, to prove the draft is valid P-Type.
Run: python3 tests/test_agents.py   (PTYPE=path/to/P-Language, default ../P-Language)"""
import os, re, subprocess, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
PTYPE = os.environ.get('PTYPE', '../P-Language')
env = dict(os.environ, PTYPE=PTYPE)
subprocess.run(['tools/build_agents.sh'], check=True, env=env, stdout=subprocess.DEVNULL)
out = subprocess.run(['build/agent-test'], capture_output=True, check=True).stdout.decode()
V, R, S, P = {}, {}, '', ''
for m in re.finditer(r'^V (\d+) (-?\d+)$', out, re.M): V[int(m[1])] = int(m[2])
for m in re.finditer(r'^R (\d+)\n(.*?)\n?^\.$', out, re.M | re.S): R[int(m[1])] = m[2]
S = re.search(r'^S\n(.*?)\n?^\.$', out, re.M | re.S)[1]
P = re.search(r'^P\n(.*?)\n?^\.$', out, re.M | re.S)[1]
fails = 0
def ok(name, cond):
    global fails
    print(('PASS ' if cond else 'FAIL ') + name)
    if not cond: fails += 1

# harness (statuses: 0 ok, 1 asks the user, 2 denied, 3 not active, 4 not owner, 6 tool fault, 8 budget)
ok('echo agent: wake, task, tool call, result, sleep', V[2] == 1 and V[3] == 2 and V[4] == 0 and V[5] == 7 and R[6].startswith('echo 7') and V[7] == 0)
ok('a sleeping agent cannot act', V[8] == 3)
ok('budget exhaustion stops the task cleanly after 6 steps', V[10] == 8 and V[11] == 6)
ok('a crashing tool is contained: panic line shown, next task runs', V[12] == 6 and V[13] == 0 and V[14] == 1 and V[15] == 0 and V[16] == 9)
ok('mandate: a level-4 tool is refused to a level-2 agent; another agent\'s tool is refused', V[20] == 2 and V[21] == 4)
ok('memory pool: the 6th agent does not fit until another sleeps', V[30] == 1 and V[31] == 1 and V[34] == 0 and V[35] == 288 and V[36] == 0 and V[37] == 1)
# Quack
ok('Quack reads the kernel log', 'tick=16' in R[41] and 'END-PANIC' in R[41])
ok('Quack names the faulting module from the panic bundle', 'page fault at rip=0000000000204a31 in nvme_exec' in R[43] and 'null page' in R[43])
ok('Quack quotes the log and writes a recipe and a direction for FORGE', 'log: rip=0000000000204a31' in R[43] and 'repro: boot with fault injection at nvme_exec 0e' in R[43] and 'direction for FORGE: fix the access in nvme_exec' in R[43])
ok('Quack bisects: nvme.p changed and matches the fault, e1000.p is new, sched.p is not named', 'nvme.p (matches the faulting module), e1000.p' in R[45] and 'sched' not in R[45])
# Gremlin
ok('Gremlin: all 5 self tests pass', V[50] == 0 and V[52] == 0 and 'FAIL' not in R[51] and R[51].count('PASS') == 5)
ok('Gremlin fuzzes the real parsers and nothing traps', V[53] == 0 and V[54] == 0 and V[55] == 0 and V[56] == 0)
ok('Gremlin: the seeded bug is found and blocks the gate', V[57] == 0 and 'not enabled' in R[58] and V[59] > 0 and 'BLOCKED' in R[60] and V[61] == 2)
ok('Gremlin: nothing to gate without a draft', 'no draft' in R[62])
# Wrench
ok('Wrench lists services', 'service netd running' in R[71] and 'storaged FAILED' in R[71] and V[70] == 0)
ok('Wrench restarts a service', V[72] == 0 and V[74] == 1 and 'restarted service storaged' in R[73])
ok('installing asks first, then installs after approval', V[75] == 1 and V[77] == 4 and 'waiting for the user: pkg_install' in R[76] and V[78] == 0 and 'installed app calc' in R[79] and V[80] == 1)
ok('a tampered bundle is refused even though the user approved', V[82] == 0 and 'does not match its SHA-256' in R[81])
ok('the user can say no to a removal; yes removes it', V[83] == 2 and V[84] != 0 and V[85] == 0)
ok('sandbox profiles follow the permissions', 'network only' in R[86] and V[87] == 3 and V[88] == 1)
# Town Crier
ok('Do Not Disturb holds the toast back, turning it off shows it', 'held' in R[90] and V[91] == 0 and V[92] == 1)
ok('without Do Not Disturb a toast shows at once', 'toast: Battery is low.' in R[93] and V[94] == 2)
ok('the brief is built from the ledger and stored', R[95].startswith('brief: ') and 'faults' in R[95] and V[96] > 40)
# Sparkplug
ok('Sparkplug explains a crash record and offers to keep it off', 'rtl8139 crashed 2 times, last at rip=0000000000205120' in R[100] and 'Keep it disabled' in R[100])
ok('Sparkplug explains missing firmware with the exact file name', '/firmware/wifi-fw.bin' in R[101])
ok('turning a crashed driver on asks; a no keeps it off; an ordinary driver switches without asking', V[102] == 1 and V[103] == 2 and V[104] == 2 and V[105] == 0)
ok('Sparkplug drafts a driver; the draft passes its own source check', V[110] == 0 and 'vtimer: ' in R[111] and 'source check clean' in R[111])
ok('the draft holds exactly the described registers, with justification comments', all(x in S for x in ['fn vtimer_r_ctrl', 'fn vtimer_w_ctrl', 'fn vtimer_r_status', 'fn vtimer_w_kick', 'ld32 w 1', 'st16 w 4 v', '0x56781234']) and 'fn vtimer_w_status' not in S and 'fn vtimer_r_kick' not in S and S.count('; HW:') == S.count('!hw'))
ok('staging before the gate is refused, even when the user approves', V[112] == 1 and V[113] == 0 and 'not passed the gate' in R[114] and V[115] == 0)
ok('the gate passes a clean draft', 'gate passed' in R[117] and V[118] == 1)
ok('an edit after the gate is caught at staging', 'changed after the gate' in R[120])
ok('the user declines staging, then approves it; only then is the draft staged', V[121] == 0 and 'staged for the inactive slot' in R[122] and V[123] > 1000)
ok('bad descriptions are refused: unaligned register, unsafe name, no registers', 'not aligned' in R[125] and 'bad name' in R[128] and 'no registers' in R[129])
# the model's side
ok('prompt lists only the agent\'s own tools', 'You are Quack' in P and 'journal_read:' in P and 'repro:' in P and 'bisect:' in P and 'test_run' not in P and 'TOOL name number' in P)
ok('an answer "TOOL journal_read 12" becomes that call; another agent\'s tool and prose are ignored', V[131] == 4 and V[132] == 12 and V[133] == 0 and V[134] == 0)
ok('an answer "journal_read 7" without the word TOOL is that call too, for the agent that owns the tool only', V[135] == 4 and V[136] == 7 and V[137] == 0)
ok('a tool the model chose asks first, a reading one too; a no runs nothing, a yes runs it once; the fixed steps are as before', V[230] == 2 and V[231] == 1 and V[232] == 0 and V[233] == 2 and V[234] == 0 and V[235] == 1 and V[238] == 0 and V[239] == 1 and V[240] == 0 and V[236] == 0 and V[237] == 1)
ok('idle agents go back to sleep', V[140] == 0)
# ledger
ok('the ledger chain verifies, counted entries, denials, questions, approvals, faults', V[150] == 0 and V[151] > 80 and V[152] >= 1 and V[153] >= 4 and V[154] >= 3 and V[155] == 1)
ok('rewriting an old ledger entry breaks the chain at the next one; restoring it heals', V[156] == 2 and V[157] == 0)

# the drafted driver builds inside the real kernel (before main.p), with and without a call site
open('build/draft_vtimer.p', 'w').write(S + '\n')
parts = [l.strip() for l in open('kernel/PARTS') if l.strip()]
parts.insert(parts.index('main.p'), 'build/draft_vtimer.p')
subprocess.run([sys.executable, 'kernel/gen.py'], stdout=open('build/kgen.p', 'w'), check=True)
subprocess.run([sys.executable, 'kernel/gen_usb.py'], stdout=open('build/usbgen.p', 'w'), check=True)
files = [p if p.startswith(('build/', 'boot/')) else 'kernel/' + p for p in parts]
pc = os.path.join(PTYPE, 'bootstrap/pc-x86_64')
src = ''.join(open(f).read() for f in files)
r = subprocess.run([pc], input=src.encode(), capture_output=True)
ok('the drafted driver compiles inside the real kernel build', r.returncode == 0 and len(r.stdout) > 100000)
print('FAILED %d' % fails if fails else 'all agent tests passed')
sys.exit(1 if fails else 0)
