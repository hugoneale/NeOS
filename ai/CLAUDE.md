# ai/

`docs/AGENTS.md` has the table of files and the harness rules; `docs/AI.md` covers VEGA and the model. Integer only.
The model and Reflex libraries are in P-Language (`lib/lm.p`, `lib/rx.p`), not here.

| Job | Files | Test |
|---|---|---|
| Harness: mandates, approval, ledger | `agent.p agents.p` | `tests/test_agents.py`, `tests/test_rules.py` |
| An agent's tools | `agents_debug.p` (Quack, Gremlin), `agents_sys.p` (Wrench, Town Crier), `agents_drv.p` (Sparkplug) | `tests/test_agents.py` |
| The model proposing a tool | `agent_lm.p` | `tests/test_agent_model.py` |
| VEGA, Reflex | `vega.p bed.p` | `tests/test_os.py` |
| The model's memory, thread and faults (`docs/MEMORY.md`) | `model.p` (full image), `model_sync.p` (simulator, NeBoot alone, test programs) | `tests/test_os_model.py` |
| Desktop side | `shell/agentui.p`, `shell/agentproc.p`, `prog/agent.p` | `tests/test_os_agents.py`, `tests/test_programs.py` |

Nothing here calls `lm_feed`, `lm_init` or `lm_reset` itself: `mdl_feed` (it returns -1 until the pass is back), `mdl_init`, `mdl_reset`.
All agent texts come from `tools/genagents.py`, VEGA's from `tools/genvega.py`. `docs/RULES.md` binds this folder: a model only
proposes, and approval comes from one place. `tests/test_rules.py` checks it by reading the source, so run it after any change here.
