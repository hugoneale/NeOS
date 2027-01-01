# AI in NeOS: VEGA, the Bedrock repair agent and the Reflex Engine

All of it is P-Type. The runtimes live in P-Language ([docs/AP-LM.md](https://github.com/hugoneale/P-Language/blob/claude/project-thread-h649sq/docs/AP-LM.md)):
`lib/lm.p` (language model) and `lib/rx.p` (Reflex model). `ai/vega.p` is the NeOS glue.

## Memory, processor time and faults

Since the release after 0.14 the model is checked before it is used, a pass runs in a thread below everything else, its caches
are taken when it loads and given back when memory is short, and a pass that faults ends the model and not NeOS:
[MEMORY.md](MEMORY.md), `ai/model.p`, `tests/test_os_model.py`. Where this page says a pass runs once per shell tick in the
desktop's thread, that page is the newer word.

## Which models (design document 2.3, 2.4, 2.11)

| job | model | licence | size |
|---|---|---|---|
| VEGA (chat, in the shell) and Quack, the Bedrock repair agent | **Qwen2.5-Coder-1.5B-Instruct**, re-quantised to 4-bit layers and an 8-bit tied embedding/head | Apache-2.0 (redistribution allowed, keep the licence text) | 996 MB (`NEM1`) |
| Reflex Engine (scheduling and memory reflexes, anomaly signal) | JEPA-style encoder, predictor and head, 3,731 weights, **trained here** on synthetic workloads | ours | 4k weights, compiled into the image |
| Loom WEAVER's training, Rusty's `coder-14b` and the other specialists | not bundled: too large for an image that loads into RAM; the design's fallback is the cloud model router (Hive Bridge, needs networking) | | |

The source GGUF is Ollama's `qwen2.5-coder:1.5b` (Q4_K_M with Q6_K embedding), from the project owner's own machine, because Hugging Face is
not reachable from the build sandboxes. A 0.5B Qwen2.5-Instruct would make VEGA about three times faster and the image about 600 MB smaller;
the same tools convert it (same architecture), it only needs downloading.

## What runs where

* **VEGA window** (`shell/ui.p` app 6, `shell/input.p` routes keys to it while it has focus): type a question, Enter. One forward pass per
  shell tick keeps the desktop drawing. The prompt is the Qwen chat template with VEGA's system line; no history between questions yet.
  What the user told VEGA to remember goes in after the system line, the memories that fit the question first ([ENGRAM.md](ENGRAM.md)).
  Without a model (the standard ISO) the window says so.
* **Bedrock** (`boot/main.p` `bed_tick`, `ai/bed.p`): when the three responders have finished, Quack builds a prompt from the real check results
  (header, volume signatures, Bedrock partition hash) and the local model's two-sentence answer scrolls into the trace, a line at a time.
  Bedrock stays read-only; the model cannot write anything.
* **Reflex** (`ai/vega.p`): once a second the model sees 8 telemetry features and shows its proposal (class, time slice, prefetch depth,
  alert) on the VEGA window's status line. The kernel's trace ring and Policy Gate are not in this branch, so the telemetry is derived from shell
  activity (input rate, open windows, whether the model is running) and **nothing applies the proposals yet**. When the kernel core merges,
  `rx_tick` should be fed from the trace ring and `rx_get 3/4/5` handed to the Policy Gate.

## Building the NeOS-AI image

```sh
python3 P-Language/tools/aplm/mkmodel.py qwen2.5-coder-1.5b-instruct.gguf models/qwen2.5-coder-1.5b-q4.nem --ctx 512
AI_MODEL=models/qwen2.5-coder-1.5b-q4.nem tools/build-iso-ai.sh      # build/neos-ai.iso
```

`AI_MODEL` makes the model the first static of the loader (address 0x648000) and the RAM disk the second; `tools/mkiso_ai.py` writes both into the
multiboot kernel file, so GRUB loads them into RAM with the kernel. Use at least **2 GB of RAM**. Without `AI_MODEL` the build is the standard
image (a 4 KiB empty model slot; VEGA says no model is installed).
`tools/mkiso_py.py` builds the ISO with `grub-mkimage` and pycdlib when xorriso is not installed (that is how the first NeOS-AI ISO was made).

## The Reflex Engine in the running OS

One step is one second of wall time (`vega_clock`, fed by the kernel's 100 Hz tick), whatever the frame rate. It used to be 30 shell
ticks, which under emulation is most of a minute. Input is scaled so that about 3 key presses a second or more reads as interactive.
Each change of decision is one kernel log line, `rfx <workload> <slice ms> <prefetch> <anomaly>` (`agx_reflex` in `shell/agentui.p`).
`tests/test_iso.py` checks that a quiet desktop reads as idle with no anomaly and that steady typing reads as interactive.
The run queue, memory and other inputs are still estimates made by the shell, and nothing applies the proposals yet.

On fresh synthetic data the predictor's error is 0.029, against 0.057 for "the next window equals this one" and 0.028 for linear
regression. It is not yet better than a simple method, so it should not control anything before it is.

## Status and honest limits

* Verified: the P-Type runtime against a float reference (tiny random model in `tests/test_aplm.py`, and the real model token for token), VEGA
  answering through the real model in the Linux shell simulator (`tools/build_sim.sh` with `AI_MODEL`, model read from `/tmp/neos.nem`),
  ISO structure (multiboot header, model at 0x648000, drive marker at 0x3b7cc000).
* **Verified in a VM: the ISO with the model, started through GRUB** (`AI_MODEL=model.nem tools/build-iso.sh`, then
  `tests/test_iso_model.py`; QEMU with 4 GB and no hardware virtualisation, so every instruction is emulated). GRUB read the 1 GB
  kernel file and NeOS started 72 s after power-on. Asked "what is a kernel" in its panel, VEGA answered: *"A kernel is the core of a
  computer operating system, responsible for managing system resources and providing a common interface for applications. It acts
  as a bridge between the hardware and software, enabling the system to run various programs and services. The kernel is responsible
  for tasks such as process management, memory allocation, device drivers, and system calls."* 43 tokens read and 66 written in 644 s
  by the OS's own clock, **5.9 s a step** emulated (kernel log line `vlm 43 66 644350`).
  Not verified: a real processor, and the Bedrock agent on hardware or in a VM.
* Speed: about 1 s a step natively on one core of the build machine (measured on the agents' requests, [AGENTS.md](AGENTS.md)); about
  6 s a step in the emulated VM. An answer of 60 words therefore takes over a minute on a PC and ten in the VM. It runs on one core
  with no vector instructions: both are the obvious next gains, and a 0.5B model would be about three times faster again.
* The kernel-core work (memory above 4 GiB, a page allocator) must treat [0x100000, bss end) as reserved: the model is inside it.

## More agents

The Bedrock agents beyond VEGA (Quack, Gremlin, Wrench, Town Crier, Sparkplug the driver agent) and their harness are described in [AGENTS.md](AGENTS.md).
