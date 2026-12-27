# Bedrock agents beyond VEGA

All P-Type, integer only, in `ai/`. Design document 2.4 and prompt pack G10, G14 to G25 (roster, mandates, "the model only chooses between tools").
Tests: `python3 tests/test_agents.py` (builds `tools/build_agents.sh`, runs the agents as a Linux program, checks every behaviour listed here, then compiles the
driver Sparkplug drafted into the real kernel build).

| file | what |
|---|---|
| `ai/agent.p` | harness: registry, lifecycle, mandate policy, hash-chained ledger, script runner, model prompt and answer parser |
| `ai/agents_debug.p` | Quack and Gremlin tools, kernel log ring, panic bundle parser, the P-Type source checker, the fuzzer, self tests |
| `ai/agents_sys.p` | Wrench (services, install, sandbox) and Town Crier (notify, brief) |
| `ai/agents_drv.p` | Sparkplug (crash diagnosis, modprobe, **driver drafting**, staging) |
| `ai/agents.p` | tool dispatch |
| `ai/agent_lm.p` | language-model brain: builds the prompt, starts VEGA's generation loop, reads the answer |
| `tools/genagents.py` | all texts (P-Type has no string literals) |

## Harness rules

* **Lifecycle.** Dormant until woken (`ag_wake`); an active agent holds its memory budget from a shared pool (320 KiB by default, so Sparkplug
  does not fit next to four others); idle agents go back to sleep (`ag_tick`).
* **Mandates.** A tool needs level 2 (read and report), 3 (change the agent's own staging area) or 4 (change the system). An agent with mandate M runs
  tools up to M, **asks the user** for M+1, and is refused above. Some tools always ask (`pkg_install`, `pkg_remove`, `stage_driver`); enabling a driver that
  crashed before always asks. Asking parks the call (`ag_pending`); `ag_approve 1|0` answers it.
* **Ledger.** Every wake, call, question, answer, denial, fault and budget stop is appended to a 1,024-entry log; each 64-byte entry carries the SHA-256 of
  the one before. `ag_led_verify` finds a rewritten entry. The head hash lives in memory: persisting it on the sealed volume is still to do.
* **The one switch.** `ag_stop_all 1` stops every agent: no wake, no tool call and no approval is taken until it is turned off, and both
  changes are in the ledger. A question already asked stays open. Pausing all agents in the Agents panel turns it on (docs/RULES.md, rule 5).
* **Containment.** Step budget per task, a failing tool stops the task and shows the agent's panic line, bad arguments are reported rather than trapped.
* **The model only chooses.** `ag_prompt` lists the agent's own tools; the answer must contain `TOOL <name> <number>` for a tool that agent owns, else no call.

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

* **A live model has not been run on the agents** (the Qwen file cannot be downloaded from the build sandbox: huggingface.co is blocked there). With `AI_MODEL=...` the ISO carries it; the Agents tab still uses the scripted brain, and `ai/agent_lm.p` is not connected to the tab yet. The prompt builder and the answer parser are tested with text; `ai/agent_lm.p` compiles into the full shell build but the
  Qwen model is not in the build sandbox. Expect a 1.5B model to need the one-line format reinforced; a bad answer simply gives no call.
* The shell simulator build was only compile-checked with the agents linked in (`boot/crypto.p` reuses the static name `HDR`, which `sim_linux.p` also uses; the
  combined-image work should rename one). No UI window for the roster exists yet; the harness API (`ag_state`, `ag_pending`, `ag_approve`, the report in `AG_OUT`) is what a
  Specialists tab would read.
* **Wired since the combined image (docs/INTEGRATION.md):** the kernel's console bytes reach Quack's ring and the Task Manager has an Agents tab. Still
  host-filled: the symbol table (`aq_sym_add`, needs a build-time symbol map), manifests, and the service and driver tables. Earlier note: the kernel did not yet feed the agents: the log ring, symbol table (`aq_sym_add`), manifests, service and driver tables are filled by the host (tests do it). Wiring
  the kernel's serial output into `ag_klog_put` and a build-time symbol map are the next steps.
* Containment is cooperative: the agents run in one address space. Process isolation needs the user-space work (ring 3, syscalls).
* `pkg_install` checks a hash only. There is no signature check (ML-DSA is not built), and the report says so.
* Coders, WEAVER, Pigeon and the other specialists are not built; they sit on this harness.
