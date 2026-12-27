# The rules NeOS holds itself to

NeOS is meant to adapt, search and explore. That is only safe if the rules sit below the part that adapts. These eight rules are
to be enforced by the kernel, the boot chain and the permission gateway, not by the agents' good behaviour, and no agent, model or
Engram may edit them. They come from the [NeOS and Engram timeline](https://claude.ai/artifact/HVSrhbZo9TdzUh4w52VztW) and stand as
written there until Hugo changes them.

`python3 tests/test_rules.py` checks every rule as far as it can be checked today, on every change. It prints `PASS` for what holds,
and `OPEN` for what a rule still lacks, so that a pass is never read as more than it is. This page says the same thing in words.
A release that builds one of the open parts adds its check to that test.

| # | Rule | Enforced today by | Still open |
|---|---|---|---|
| 1 | **NeOS never spreads by itself.** It installs only on a device Hugo owns and has approved by name, one device at a time, with Hugo present at that device. Finding a device is allowed. Installing on it without that approval is not. | The code that writes a partition table and a boot loader is in the installer image only; the desktop image and the agents do not contain it. The installer writes nothing until a disk is chosen and `ERASE` is typed. | The installer asks for a word, not yet for the device by name. A port to another device does not exist (release 12). |
| 2 | **One path for every change to the system.** Draft, test gate, Hugo's approval, inactive slot, trial boot, keep or roll back. For drivers, models, agents and a port to a new device alike. | A drafted driver cannot be staged before Gremlin's gate has passed it, nor after one byte of it changed, nor without a yes from the user. A package that does not match its hash is refused. On an installed drive a changed system file is refused at start, on BIOS, UEFI and Secure Boot (`tests/test_signed.py`). | There is no inactive slot on the drive and no trial boot (roadmap 5.10), and packages are not signed (5.11). Staging ends in memory. |
| 3 | **Autonomy is granted, never taken.** Each grant names one agent, one kind of action, a scope and an expiry. Only Hugo grants. An agent may propose a grant for another agent, never for itself. | An agent's mandate is a fixed level set in one line when the harness starts; nothing else in the system writes it. A tool above the mandate asks the user or is refused. | Grants with a scope and an expiry, and proposals for another agent, are release 14. |
| 4 | **Everything an agent does can be seen.** It is written to the tamper-evident ledger on the sealed drive before it takes effect. | Every tool call is appended to the hash-chained ledger before the tool runs, and its result after. With no room left in the ledger the call is refused. A rewritten entry is found. | The ledger lives in memory and is lost at shut down. Keeping it, and the hash of its newest entry, on the sealed drive is roadmap 5.3. |
| 5 | **Everything an agent does can be switched off or undone.** One switch stops all agents. An action that cannot be undone, such as sending a message, spending money or erasing data, always needs approval at the time, at every autonomy level. | One switch in the gateway every agent call passes (`ag_stop_all`): while it is on no agent wakes, no tool runs and no approval is taken, whoever asks. Pausing all agents in the Agents panel turns it on. Installing, removing and staging always ask. | Undo exists for a look VEGA applied and for deleted files. It does not exist yet for every agent action. |
| 6 | **A prediction is not permission.** A guess from the Reflex Engine, the Engram or a brain sensor never counts as Hugo's approval for anything with consequences. | An approval reaches the harness from one function, and that function is called only from the two windows where the user presses Allow or Deny. No model code can call it or touch the switch, and no model code runs a tool: a model's answer becomes one entry in an agent's script, marked as the model's, which the harness checks like any other. The Reflex Engine is read only to be shown and logged. An intent event (`apps/contracts.p`) cannot be written as stated by the user or as coming from the user's own words, and it carries an expiry. | Nothing sends an intent event yet, and brain sensors do not exist. Their checks join with them (releases 10 and 16). |
| 7 | **Hugo's data stays on Hugo's devices.** Memories, usage logs and any brain signals stay on the sealed drive. The bridge to cloud models is off until Hugo turns it on, and brain signals never cross it. | No agent, model or app can open a network connection; outside the kernel only the link between paired devices can. From start-up to a question put to VEGA, the desktop's network traffic is recorded: it asks for an address and sends nothing off the local network. | The memory, the usage log and the bridge are not in the ISO yet. Each brings its own check (releases 1, 3 and 7). |
| 8 | **Measured before trusted.** A learned part controls something only after it beats a simple baseline on data it has not seen. Otherwise it is reported as not working and stays advisory. | Nothing learned controls anything: the scheduler's policy table is written by the scheduler alone, and the Reflex Engine's proposals are shown, not applied. The language model's choice of an agent's tool has been measured: right for 16 of 20 fixed requests, against 18 for a simple word match ([AGENTS.md](AGENTS.md)). It did not beat the simple method, so a tool it names is a proposal that runs only after the user's Allow, reading tools included. | The 20 requests are few and the prompt was tuned on them: a measurement on requests the model has not seen is still owed. The Reflex Engine and the habit guesses have their own baselines to beat (releases 10 and 14). |

"Search and explore" therefore has a precise meaning: an agent may look, read, measure and draft on its own within its grant.
Changing the system or reaching a new device goes through rules 1 and 2 every time.

## What the checks do not prove

* The agents still run in the kernel's address space (roadmap 5.9). The gateway holds for every call made through it, and every agent
  tool is called through it, but a fault in agent code is not yet stopped by the processor. Release 4 moves the agents out.
* Several checks read the source: they find who calls a function, and fail when a new caller appears. They are a tripwire for
  changes, not a proof.
* The network check covers one start-up and one question to VEGA in a virtual machine, not everything the desktop can do.

## Changing a rule

Only Hugo changes a rule. A change is made here and in the timeline in the same pull request, with the check that goes with it.
