# Bedrock agents beyond VEGA

All P-Type, integer only, in `ai/`. Design document 2.4 and prompt pack G10, G14 to G25 (roster, mandates, "the model only chooses between tools").
Tests: `python3 tests/test_agent_model.py` (the model's choices, scored), `python3 tests/test_agents.py` (builds `tools/build_agents.sh`, runs the agents as a Linux program, checks every behaviour listed here, then compiles the
driver Sparkplug drafted into the real kernel build).
`python3 tests/test_hive.py` presses the Hive panel's buttons with the real agents behind it (`tools/build_sim_agents.sh`) and reads the ledger: Allow runs the
step once, Deny runs nothing, and with the one switch off nothing runs.

| file | what |
|---|---|
| `ai/agent.p` | harness: registry, lifecycle, mandate policy, hash-chained ledger, script runner, model prompt and answer parser |
| `ai/agents_debug.p` | Quack and Gremlin tools, kernel log ring, panic bundle parser, the P-Type source checker, the fuzzer, self tests |
| `ai/agents_sys.p` | Wrench (services, install, sandbox) and Town Crier (notify, brief) |
| `ai/agents_drv.p` | Sparkplug (crash diagnosis, modprobe, **driver drafting**, staging) |
| `ai/agents.p` | tool dispatch |
| `ai/agent_lm.p` | language-model brain: builds the prompt, starts VEGA's generation loop, reads the answer. It cannot run a tool |
| `shell/agentui.p` | the desktop's side: `agx_ask` gives a request to the model, `agx_tick` hands its answer to the harness, the fixed steps as fallback |
| `apps/panels.p` | the Hive panel (docs/DESIGN.md, section 13a): the one place people meet the agents. It reads the harness through `agx_` calls only, and says tools and ledger entries in plain words (`HV_W`, `HV_D` in `apps/strings.txt`) |
| `tools/genagents.py` | all texts (P-Type has no string literals) |

**Since release 7** an agent's tools and mandate come from its manifest, jobs run as circuits, the tables the agents read are the kernel's own, and the ledger is kept on the sealed drive: [CIRCUITS.md](CIRCUITS.md). Where this page says a table is filled by the host or the ledger lives in memory, that page is the newer word.

## Harness rules

* **Lifecycle.** Dormant until woken (`ag_wake`); an active agent holds its memory budget from a shared pool (320 KiB by default, so Sparkplug
  does not fit next to four others); idle agents go back to sleep (`ag_tick`).
* **Mandates.** A tool needs level 2 (read and report), 3 (change the agent's own staging area) or 4 (change the system). An agent with mandate M runs
  tools up to M, **asks the user** for M+1, and is refused above. Some tools always ask (`pkg_install`, `pkg_remove`, `stage_driver`); enabling a driver that
  crashed before always asks. Asking parks the call (`ag_pending`); `ag_approve 1|0` answers it.
* **Ledger.** Every wake, call, question, answer, denial, fault and budget stop is appended to a 1,024-entry log; each 64-byte entry carries the SHA-256 of
  the one before. `ag_led_verify` finds a rewritten entry. The head hash lives in memory: persisting it on the sealed volume is still to do.
* **The one switch.** `ag_stop_all 1` stops every agent: no wake, no tool call and no approval is taken until it is turned off, and both
  changes are in the ledger. A question already asked stays open. The switch at the top of the Hive panel turns it on (docs/RULES.md, rule 5).
* **Containment.** Step budget per task, a failing tool stops the task and shows the agent's panic line, bad arguments are reported rather than trapped.
* **The model only proposes.** `ag_prompt` lists the agent's own tools; the answer must name a tool that agent owns, else no call. A call the model chose asks the user first, whatever the tool and the mandate.

## An agent's task is a process (roadmap 5.9)

In the NeOS image an agent does not run inside the desktop. For every task the desktop starts `/apps/agent` (`prog/agent.p`) in ring 3,
in its own address space, with no window and no files. The process holds the agent's steps. All it can do is ask, through system call
21 ([PROGRAMS.md](PROGRAMS.md)): who am I (`ag_me`), the step a model chose (`ag_step`), run this tool (`ag_tool`), I have ended
(`ag_end`). The harness answers on the desktop's side (`shell/agentproc.p`): the mandate, the question to the user, the ledger and the
one switch are where they were, and they bind the process to the one agent it was started for. It cannot speak for another agent, and
a program that is not the agent process of the task that runs now is not answered at all.

A process that misbehaves is stopped, the agent is put to sleep, the ledger gets the entry and the desktop carries on:

| What it does | What happens |
|---|---|
| fails (any processor fault) | the kernel ends it; ledger entry `fault`, the agent's fail count goes up |
| runs on without asking, for two seconds not counting the time its tools take | ended; ledger entry `stopped` |
| asks more than 40 times in one task (for tools of its own or not) | each call past an agent's step budget is refused; then ended; ledger entry `stopped` |
| asks for a tool that is not its own | refused, with a ledger entry each time |

When a task waits for the user's answer its process ends; after the answer a new process goes on from the next step. The desktop waits
for the process while it runs, as it waited for the steps before, so a process that runs on holds the desktop for those two seconds.
Where there are no programs (the simulator, the agents as a Linux program, a start without a drive) the steps run in place as before.

The Terminal runs a task with `agent <1 to 5>` and says how the last one ended with `agent last`. For testing, `agent crash`,
`agent spin` and `agent grab` make the next process fail, run on, or keep asking for another agent's tool. `tests/test_programs.py`
uses them: each is stopped, the next ordinary task still runs, and the Terminal still answers.

## The language model as the agents' brain (roadmap 5.2)

A request in words (the job button on an agent's page in the Hive panel, the Run button in the Task Manager's Agents tab, or a line typed to an agent in its conversation) goes
to the on-device model with the list of that agent's own tools. The model is asked for one line, `TOOL name number`.

1. `agx_ask` (`shell/agentui.p`) starts it: `aglm_begin` builds the prompt and VEGA's generation loop runs one step a shell tick, so the
   desktop keeps drawing. The row says "Choosing a tool".
2. `aglm_poll` cuts generation at the end of the first line. `ag_parse_action` reads it: `TOOL journal_read 12`, or the bare name as the
   first word (`journal_read 12`, `svc_restart: 2`, `modprobe 0 0`). A tool of another agent, or prose, is nothing.
3. The tool goes into the agent's script through `ag_script_add_lm`, the one entry for a model's choice, and the harness treats it as a
   **proposal**: the tab shows "The language model proposes: journal_read 10" with Allow and Deny, and nothing runs before Allow. That
   holds for tools that only read as well.
4. **Fallback.** With no model in the build, with the model busy, or when its line names no tool of that agent, the agent's fixed
   steps run as before, and the tab says which of the two happened. The footer counts both.

Each finished request is one kernel log line, `alm agent who tool number tokens-read tokens-written ms`; VEGA's answers give `vlm`.

### Measured

`AI_MODEL=model.nem JOBS=3 python3 tests/test_agent_model.py` runs the 20 requests of `tests/agent_requests.txt` (four or five for each
agent, written before the model was run on them and not changed since) through the same code as the desktop, as a Linux program.
Qwen2.5-Coder-1.5B, 4-bit:

| | right tool | right tool and number | no tool named | wrong tool |
|---|---|---|---|---|
| first run | 12 of 20 | 10 | 1 | 7 |
| after one rewording of the prompt and a parser that takes `name: 2` | **16 of 20** | 13 | 0 | 4 |
| always the fixed steps' tool (no model) | 7 of 20 | | | |
| the tool that shares most words with the request (no model) | 18 of 20 | | | |

* The second row was tuned on these same 20 requests, so it flatters the model; the requests were also written with the tool
  descriptions in view, which flatters the word match. Neither number says how it does on requests in Hugo's own words.
* The wrong picks matter: asked which sandbox an app should get, the model answered `svc_restart: 4`, a tool that changes the system. Asked
  about a crash it reads the log (`journal_read 10`) where `repro` was wanted. It leaves numbers out (`fuzz`, `diagnose`).
* **Speed:** about 1.0 s a step on one core of the build machine (x86-64, no GPU, integer only); a request is 100 to 150 steps, almost
  all of them reading the prompt, so **about 2 minutes** before the proposal appears. In a VM without hardware virtualisation a step is
  about 6 s (below), so a request takes 10 to 15 minutes there.
* By rule 8 of [RULES.md](RULES.md) a learned part controls something only after it beats a simple method on data it has not seen. The
  model does not beat the word match, so it stays advisory, and `tests/test_rules.py` checks that a model's choice cannot run unasked.
  The word match is only in the test today; using it as the first chooser, with the model for what it cannot place, is the router of
  roadmap C.3 and C.4.

In the booted OS, started from the ISO through GRUB (`tests/test_iso_model.py`): pressing Run for Quack in the Task
Manager's Agents tab gave the model its standing request. It proposed `journal_read 10` (`repro` was the better tool) after 128 tokens
read and 5 written, 728 s by the OS clock, 5.5 s a step with every instruction emulated. The tab showed the proposal with Allow and
Deny; after Allow the tool ran and the kernel log appeared in the report (kernel log line `alm 0 1 4 10 128 5 727620`).

## The agents

| agent | mandate | tools |
|---|---|---|
| Quack | 3 | `journal_read` (last N lines of the kernel log), `repro` (parses the newest `NEOS-PANIC` bundle, names the faulting module from the symbol table, quotes the log, writes a repro recipe and a direction for FORGE), `bisect` (known-good vs current manifest, flags the file that matches the faulting module) |
| Gremlin | 3 | `test_run` (5 self tests incl. ledger tamper detection and a SHA-256 known answer), `fuzz` (panic parser, source checker, a seeded-bug parser), `gate` (source check, self tests; records the draft's hash) |
| Wrench | 3 | `svc_status`, `svc_restart`, `pkg_install` (asks; SHA-256 check of the bundle), `pkg_remove` (asks), `sandbox` (profile from permission bits) |
| Town Crier | 2 | `notify` (held back under Do Not Disturb, shown when it ends), `summarise` (brief from the ledger, services, drivers) |
| Sparkplug | 3 | `diagnose` (crash record, missing firmware with the exact file name), `modprobe`, `draft_driver`, `stage_driver` (asks) |

## How a driver gets written

1. The device description (vendor, device, class, BAR, registers with offset, width, access, name) goes in with `akd_dev_set` / `akd_dev_reg`.
2. `draft_driver` fills a template. **The model does not write the code**: every offset and register name comes from the description, so nothing is invented.
   Unaligned or oversized registers, unsafe names and empty descriptions are refused. The draft carries a `; HW:` justification before every `!hw` function.
3. The draft must pass the P-Type source checker (`ap_check`: block balance, hardware operations only in `!hw` functions, justification comments).
4. `gate` (Gremlin) must pass; the draft's hash is recorded. Any edit afterwards makes staging refuse.
5. `stage_driver` asks the user, then copies into the staging buffer for the **inactive** slot. Nothing is loaded and the active slot is never touched.

The test compiles a drafted driver with the real `pc` inside the full kernel build.

## Honest limits

* **The language model proposes, it does not decide.** See the section above: it picked the right tool for 16 of 20 fixed requests, a
  simple word match for 18, so every tool it names waits for Allow. Without a model in the build (the standard ISO) the fixed steps run.
* The shell simulator build was only compile-checked with the agents linked in (`boot/crypto.p` reuses the static name `HDR`, which `sim_linux.p` also uses; the
  combined-image work should rename one). No UI window for the roster exists yet; the harness API (`ag_state`, `ag_pending`, `ag_approve`, the report in `AG_OUT`) is what a
  Specialists tab would read.
* **Wired since the combined image (docs/INTEGRATION.md):** the kernel's console bytes reach Quack's ring and the Task Manager has an Agents tab. Still
  host-filled: the symbol table (`aq_sym_add`, needs a build-time symbol map), manifests, and the service and driver tables. Earlier note: the kernel did not yet feed the agents: the log ring, symbol table (`aq_sym_add`), manifests, service and driver tables are filled by the host (tests do it). Wiring
  the kernel's serial output into `ag_klog_put` and a build-time symbol map are the next steps.
* Containment: an agent's task runs in a process of its own (below). The tools themselves still run on the desktop's side, in one address space with it, after the harness has allowed them: a tool that goes wrong is caught by the harness's own checks (`AGS_FAULT`), not by the processor. The language model also runs on the desktop's side; what it writes is only ever read as the name of a tool.
* `pkg_install` checks a hash only. There is no signature check (ML-DSA is not built), and the report says so.
* Coders, WEAVER, Pigeon and the other specialists are not built; they sit on this harness.
