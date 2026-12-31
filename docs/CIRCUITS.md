# Circuits, manifests and the Coordinator

Release 7. An agent in NeOS does not decide what to do next. A job is a **circuit**: a fixed list of steps in a text file, each
step one agent and one tool. The harness runs the list, and every call still passes the same gateway, ledger and switch as before
([AGENTS.md](AGENTS.md), [RULES.md](RULES.md)). The **Coordinator** is the small set of rules that picks a circuit for a request in
words, or asks when it is not sure. A language model is called only for a step that needs words.

## Manifests (roadmap 5.6)

`ai/manifests/<agent>.agent`, one file per agent, read once at start:

```
agent wrench
mandate 3
steps 12
memory 128
tool svc_status
tool svc_restart
```

An agent has the tools its manifest lists and no others: a call to any other tool is refused and written to the ledger. A mandate
above 3 is refused when the file is read, so installing, removing and staging ask every agent. The line that sets a mandate is the
only one in the system, and it is reached from this reader alone (`tests/test_rules.py`).

## Circuits (roadmap C.1)

`ai/circuits/<name>.circuit`:

```
circuit repair
title Repair after a crash
words crash crashed panic froze ...
limit 12
step quack journal_read 12
step quack repro
say quack
step quack bisect
step wrench svc_status -1
gate
step wrench svc_restart failed-service
clean gremlin test_run 0
step towncrier summarise
step towncrier notify note-repair 1
```

| Line | Meaning |
|---|---|
| `step agent tool [a] [b]` | run the tool; the circuit goes on whatever it answers |
| `check ...` | the same, but a result of 0 or less stops the circuit |
| `clean ...` | the same, but any result other than 0 stops it (a test run with failures) |
| `say agent` | the one kind of step that calls a language model: it puts the report of the step before into plain words. With no model in the build the step is passed over and the report stands as it is |
| `gate` | the next step waits for Allow or Deny, whatever the agent's mandate |
| `limit n` | at most n calls in one run |
| `words ...` | the words the Coordinator knows the job by |

An argument can be a named value: `failed-service` is the first service the kernel has left down, `crashed-driver` the first
driver module in that state. When there is none, the step is passed over and its gate asks nothing.

While a circuit runs, a tool that is not the current step is refused, for every agent, with the reason in the ledger. A gate
cannot be passed by running on, by asking for the next step, by calling the tool directly or by running the agent's own task.
A step whose process fails stops the circuit. The image carries five circuits: `brief`, `check`, `driver`, `repair`, `services`.

**In the desktop.** Task Manager has a Circuits tab: a field for a request, the list of jobs, and the chosen job as a diagram
with the step it is at lit, the question of a gate with Allow and Deny, and the report. In the Terminal: `circuit` lists the
jobs, `circuit <name>` starts one, `circuit status`, `circuit stop`, `circuit log`, `circuit forget`, and `ask <words>` gives a
request to the Coordinator.

## The Coordinator's rules (roadmap C.3)

A request is cut into words; a circuit scores one for each of its `words` that appears (a longer word that starts with a listed
word of four letters or more counts). The best circuit is chosen when it leads the second by enough; otherwise the Coordinator
asks which job was meant, offers the two nearest and starts nothing. No model is called.

**Measured.** `tests/router_requests.txt` holds 50 requests with the circuit each should reach, written and committed before the
rules existed. 25 of them (set A) were used while the word lists were written, 25 (set B) were not looked at.

| | Right | Asked back although a circuit was meant | Sent to a wrong circuit |
|---|---|---|---|
| Set A, seen | 25 of 25 | 0 | 0 |
| Set B, not seen | 21 of 25 (84 %) | 4 | 0 |
| All 50 | 46 (92 %) | 4 | 0 |

The four requests meant to be unclear were all asked back. The number that counts is set B's: 84 %, with every miss a question
and none a wrong job. 50 requests written by one author are few; a week of real requests in the usage log is the next measure.

## The usage log (roadmap C.2 and C.4)

`/home/neo/Agents/usage.txt` on the sealed drive, plain text:

```
job 2 at 1767027000 circuit repair by rule: the machine crashed last night
 step 1 quack journal_read 12 = 8 0ms
 say 3 quack no model
 step 6 wrench svc_restart 0 asked: yes
 step 6 wrench svc_restart 0 = 1 0ms
 end done 9 steps 0ms model calls 0 0ms
asked which circuit: paint the fence blue
```

Each job has the time, the circuit, how it was chosen (by rule, by hand, after a question) and the request; each step its agent,
tool, argument, result and time; each question its answer; the end has the steps, the time, and the model calls with their time.
A job with no `say` step makes no model call, and the log shows it. `tests/test_circuits.py` replays a made-up week from the log
alone. `circuit log` shows the last lines, `circuit forget` empties the file and what is in memory. Nothing else reads the file,
and the one file that writes it has no way to the network.

## Real inputs and the kept ledger (roadmap 5.3)

* **Services and drivers.** Every tick the shell hands the kernel's own service table and module table to the tables Wrench and
  Sparkplug read. A restart Wrench asks for, after its gate, is done by the kernel (`svc_revive`); loading a module or taking it
  out likewise. The agents' tables no longer pretend: they show what the kernel shows at the next look.
* **Kernel symbols.** P-Type writes the kernel's functions by address when it builds the image (`map`, P-Type's
  `selfhost/README.md`). `tools/mkksyms.py` packs the list and `tools/mkdisk.py` puts it on the drive outside the file system
  (256 sectors from 32256). It is used for names only, is checked to belong to this kernel, and a changed list can do no more
  than put a wrong name in a report.
* **A stop, named after the restart.** The kernel's report (`kernel-<n>.txt`, [REPORTS.md](REPORTS.md)) gains `function:` and
  `called from, by name:`. The record also goes to Quack: with no stop in this run's log, `repro` reads the record of the run
  before, names the function and the callers, and Quack files `Quack-<n>.txt` in the same format. `tests/test_os_quack.py` makes
  the kernel stop by a real fault, restarts, and compares the name with the build's own list.
* **The ledger.** `/home/neo/Agents/ledger.bin` holds the last 256 entries as one chain of hashes over all runs: a new run links
  its first entry to the head of the kept file. A file that does not check is set aside as `ledger-set-aside.bin` and a new one
  started; `circuit log` says so.

## The bridge to an online AI service (roadmap 5.7)

A `say` step needs a language model. When NeOS has none of its own, and only then, the bridge can put the step's words to a
service on the internet. It is off as NeOS comes. Settings, Network, Online AI service: choose **Claude, OpenAI or Google
Gemini**, paste your own key for it, press Enter. The service, the keys and the model names are kept in
`/home/neo/Agents/bridge.bin` on the sealed drive. Off, or Remove at the key, ends it. The services charge for use, to the key's owner.

**Nothing goes without a yes to that one message.** The step's message is a fixed sentence and the report of the step before,
plain text of at most about 1,450 signs. It waits, the bell shows that something waits, and the Task Manager's Circuits tab
shows every sign of it with the name of the machine it would go to. A message longer than the window has pages, and Allow is there
only under the last. Allow is a click or Ctrl and Enter; a plain key cannot allow it. What is shown is what is sent, byte for byte.
After Deny, or when sending fails, the job goes on without the words and its report says why. There is no "always allow".

What leaves is one HTTPS request with that text, the model's name and the key in its header; its certificate is checked up to a
root NeOS carries, and a server that fails the check never sees the key. The answer joins the report marked as a model's words
and can do nothing. Asked, allowed and refused are ledger entries (`send_online`), and the usage log gets the service's name,
bytes, status, tokens and time, never the text or the key. Engram's memories, the log of your work and the usage log have no way
into it (`tests/test_rules.py`).

| Part | Where |
|---|---|
| message, question, the three services' requests and answers, key | `ai/bridge.p` |
| the one place that sends, in the network thread | `boot/bridge.p`, `https_send` in `kernel/https.p` |
| kept on the sealed drive | `apps/bridgestore.p` |
| Settings and the question | `apps/settings.p`, `apps/taskmgr.p`; right `br` in `prog/PROGS`, which no package can be given |

A further service is a host name, a path, the header its key goes in and the text around the message (`B_` lines in
`tools/genagents.py`, `bridge_body` and `bridge_head`). Tests: `tests/test_bridge.py` (requests, answers, damaged answers),
`tests/test_bridge_ui.py` (clicked through in the simulator), `tests/test_os_bridge.py` (booted system and a stand-in service:
one request answered, Deny, a forged certificate, a restart, every frame on the wire recorded).

## Honest limits

* **The bridge (5.7) has spoken to a stand-in only.** No real service was reached and no real key was used: the requests and the
  answers have the shapes of the three services' documentation as of December 2026. The model names NeOS brings along age; Settings takes another.
* The bridge carries the words of a `say` step, which today is one step of one circuit (`repair`). Choosing a tool, routing a
  request and VEGA's own window do not use it. The answer is asked for whole, not word by word, and is cut at 1000 signs.
* The key is on the sealed drive, encrypted like every file there, and in memory while NeOS runs. The kernel and the desktop can
  read it; no program outside them can ask for it back.
* **A drafted driver does not run (5.13).** The `driver` circuit drafts, fuzzes, gates, asks and stages, but a draft is P-Type
  source and NeOS cannot compile it until the compiler runs inside NeOS (5.14). In the booted system nobody describes a device to
  Sparkplug yet, so the circuit stops at its first check, which the test shows.
* An entry is in the ledger in memory before its tool runs, and in the file at the desktop's next tick: not on the drive before
  the tool runs. In memory a run still holds 1024 entries and refuses calls after that.
* The symbol list is on drives made by `tools/mkdisk.py`. The installer does not copy it yet, so an installed machine reports a
  stop by address. A build with a P-Type that has no `map` does the same.
* With the network service left down the desktop answers slowly (several seconds a key). That was there before and is not
  repaired here; the repair circuit brings the service back.
* The usage log and the ledger are read in the Terminal. Settings has no page for them yet.
* With the bridge the image needs the P-Type that allows 15 MB of code (P-Type PR 17): it is 4,971,177 bytes there, and with the P-Type
  before that it is over the 5,238,784 its layout allowed.
* No language model was available for these tests: every `say` step was passed over. The path that hands a report to the model
  and takes its words is built and has run in the harness with a fixed text only.
