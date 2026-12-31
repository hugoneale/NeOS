#!/usr/bin/env python3
"""Generate build/agenttexts.p for the Bedrock agents: P-Type has no string literals, so every message is packed into stores.
   fn ag_msg k -> length: writes message k into the static AG_MSG. Every message also gets `const M_<NAME> k`.
   Tool names (the T_* messages) are exactly what a language model has to write to call a tool."""
import sys

MSG = [
 # agent names and their panic lines (shown in the Activity tab when a task fails)
 ("N_ECHO", "echo"), ("N_QUACK", "Quack"), ("N_GREMLIN", "Gremlin"), ("N_WRENCH", "Wrench"), ("N_HERALD", "Town Crier"), ("N_KESTREL", "Sparkplug"),
 ("P_ECHO", "Echo failed."), ("P_QUACK", "Explaining it to the duck."), ("P_GREMLIN", "Breaking it so you don't have to."),
 ("P_WRENCH", "Turning it off and on again."), ("P_HERALD", "Muting myself."), ("P_KESTREL", "Unloading the module. It had it coming."),
 # tool names
 ("T_ECHO", "echo"), ("T_CRASH", "crash"), ("T_DANGER", "danger"),
 ("T_JOURNAL", "journal_read"), ("T_REPRO", "repro"), ("T_BISECT", "bisect"),
 ("T_TESTRUN", "test_run"), ("T_FUZZ", "fuzz"), ("T_GATE", "gate"),
 ("T_SVCSTAT", "svc_status"), ("T_SVCRESTART", "svc_restart"), ("T_PKGINSTALL", "pkg_install"), ("T_PKGREMOVE", "pkg_remove"), ("T_SANDBOX", "sandbox"),
 ("T_NOTIFY", "notify"), ("T_SUMMARISE", "summarise"),
 ("T_DIAGNOSE", "diagnose"), ("T_DRAFT", "draft_driver"), ("T_STAGE", "stage_driver"), ("T_MODPROBE", "modprobe"),
 # tool descriptions, used in the model prompt
 ("D_ECHO", "returns its argument"), ("D_CRASH", "always fails (harness test)"), ("D_DANGER", "changes the system (harness test)"),
 ("D_JOURNAL", "last N lines of the kernel log"), ("D_REPRO", "read the last panic bundle, name the faulting module, write a reproduction recipe and a direction for FORGE"),
 ("D_BISECT", "compare the known-good and the current Bedrock manifest and name the changed files"),
 ("D_TESTRUN", "run the on-device self tests (0 = all)"), ("D_FUZZ", "mutational fuzzer, argument is the target (1 panic parser, 2 source checker)"), ("D_GATE", "gate a staged driver draft: source check plus self tests"),
 ("D_SVCSTAT", "list system services (service N, or all of them without a number)"), ("D_SVCRESTART", "restart service N"), ("D_PKGINSTALL", "install the staged bundle after checking its SHA-256 (always asks)"),
 ("D_PKGREMOVE", "remove installed app N"), ("D_SANDBOX", "recommend a sandbox profile for the permissions bitmask"),
 ("D_NOTIFY", "show a notification (held back while Do Not Disturb is on)"), ("D_SUMMARISE", "daily brief from the ledger, services and drivers"),
 ("D_DIAGNOSE", "explain driver N from its crash record and firmware needs"), ("D_DRAFT", "write a P-Type driver draft from the device description"),
 ("D_STAGE", "stage the gated draft for the inactive slot (always asks)"), ("D_MODPROBE", "two numbers N M: driver N, then M: 0 off, 1 on (asks if it crashed before), 2 status"),
 # prompt pieces
 ("PR_HEAD", "You are "), ("PR_ROLE", ", an agent in NeOS. You can only act by calling one tool. Read the request, pick the one tool below whose description fits it best, and answer with exactly one line: TOOL name number. Tools:"),
 ("PR_TOOL", "TOOL "), ("PR_TASK", "Task: "),
 ("PR_SAY", ", an agent in NeOS. Below is a report from one of your tools. Tell the user what it means in two short plain sentences. Say nothing that is not in the report."), ("R_RESTARTASK", "asked the system to start service "), ("R_NOLIMIT", ", no limit set"), ("R_MODASKOFF", "asked the system to take out driver "), ("R_MODASKON", "asked the system to load driver "),
 ("R_LASTRUN", "from the record the kernel left on the drive before this restart:"), ("R_SELFSTOP", "the kernel stopped itself, reason "),
 ("R_CALLED", "called from:"), ("R_RPT", "the kernel stopped before the last restart, in "),
 # what each agent's Run button asks it (shell/agentui.p): the language model chooses the tool for it, the fixed steps are the fallback
 ("Q_QUACK", "Look at the last crash and tell me what went wrong."), ("Q_GREMLIN", "Run all the self tests."), ("Q_WRENCH", "Show me the system services."),
 ("Q_HERALD", "Give me today's brief."), ("Q_KESTREL", "Explain what is wrong with driver 1."),
 # report pieces
 ("R_ECHO", "echo "), ("R_NOLOG", "kernel log is empty"), ("R_LINES", " log lines"),
 ("R_NOPANIC", "no panic bundle in the kernel log"), ("R_PANIC", "panic: vector "), ("R_PF", "page fault"), ("R_UD", "invalid opcode"), ("R_GP", "general protection"), ("R_DF", "double fault"), ("R_OTHER", "exception"),
 ("R_AT", " at rip="), ("R_CR2", " cr2="), ("R_IN", " in "), ("R_UNKNOWN", "an unknown module (no symbol covers that address)"),
 ("R_GUARD", "cr2 is next to a guard page: a stack or buffer overrun"), ("R_NULL", "cr2 is in the null page: a missing pointer check"),
 ("R_RECIPE", "repro: boot with fault injection at "), ("R_DIRECTION", "direction for FORGE: fix the access in "), ("R_QUOTE", "log: "),
 ("R_NOCHANGE", "the two manifests are identical"), ("R_CHANGED", "changed since known good: "), ("R_SUSPECT", " (matches the faulting module)"),
 ("R_PASS", "PASS "), ("R_FAIL", "FAIL "), ("R_SELF", " self tests, failed: "),
 ("S_LEDGER", "ledger chain"), ("S_POLICY", "policy matrix"), ("S_PCHECK", "source checker"), ("S_KLOG", "log ring"), ("S_SHA", "sha-256 known answer"),
 ("R_FUZZ", "fuzz target "), ("R_FUZZRUNS", " runs, faults: "), ("R_FUZZBAD", "BLOCKED: the target would trap on some input"), ("R_FUZZOK", "no input made the target trap"),
 ("R_GATEOK", "gate passed: source check and self tests are clean"), ("R_GATENO", "gate blocked: "), ("R_NODRAFT", "there is no draft to gate"),
 ("R_SVC", "service "), ("R_RUNNING", " running"), ("R_STOPPED", " stopped"), ("R_FAILED", " FAILED"), ("R_RESTARTS", ", restarts "), ("R_LIMIT", ", limit KiB "),
 ("R_NOSVC", "no such service"), ("R_RESTARTED", "restarted service "),
 ("R_INSTALLED", "installed app "), ("R_BADHASH", "refused: the bundle does not match its SHA-256 (no signature check yet: ML-DSA is not built)"), ("R_NOBUNDLE", "no staged bundle"),
 ("R_REMOVED", "removed app "), ("R_NOAPP", "no such app"), ("R_PERMS", "permissions: "),
 ("R_PROF_NONE", "profile: strict, no network, no home folder, 16 MiB"), ("R_PROF_NET", "profile: network only to its own manifest hosts, ask on first use, 64 MiB"), ("R_PROF_CAP", "profile: capture or audio needs a prompt on every start, 64 MiB"),
 ("R_TOAST", "toast: "), ("R_HELD", "held, Do Not Disturb is on: "),
 ("R_BRIEF", "brief: "), ("R_ACTIONS", " actions, "), ("R_DENIED", " denied, "), ("R_ASKED", " asked, "), ("R_FAULTS", " faults; services failed "), ("R_DRVCRASH", ", drivers crashed "),
 ("R_NODRV", "no such driver"), ("R_DRV", "driver "), ("R_CRASHED", " crashed "), ("R_TIMES", " times, last at rip="), ("R_KEEPOFF", ". It stays off unless you turn it on. Keep it disabled?"),
 ("R_FW", ". It needs firmware /firmware/"), ("R_DRVOK", " has no crash record"), ("R_ON", " is on"), ("R_OFF", " is off"),
 ("R_DRAFTED", "drafted driver "), ("R_BYTES", " bytes, source check clean. Not loaded. Run gate, then stage_driver."),
 ("R_BADDESC", "refused: the device description is incomplete or unsafe ("), ("R_NONAME", "bad name"), ("R_NOREG", "no registers"), ("R_ALIGN", "register offset not aligned to its width"), ("R_WIDTH", "register width must be 8, 16 or 32"),
 ("R_STAGED", "staged for the inactive slot, the active slot is untouched: "), ("R_NOGATE", "refused: the draft has not passed the gate"), ("R_DRAFTCHG", "refused: the draft changed after the gate, gate it again"),
 ("R_ERRLINE", " problem at line "), ("R_OKSRC", "source check clean"),
 ("R_ASKING", "waiting for the user: "), ("R_NOTOWN", "tool does not belong to this agent"),
 ("R_NOTCIRC", "refused: a circuit is running and this is not its current step"),
 ("R_AGFAULT", "The agent's process failed and was ended. The agent is asleep; nothing else was touched."),
 ("R_AGLONG", "The agent's process ran on without asking for anything and was stopped."),
 ("R_AGMANY", "The agent's process kept asking beyond its limit and was stopped."),
 ("R_AGNOPROC", "The agent's process could not be started."),
 ("R_NOTARGET", "that fuzz target is not enabled"), ("R_FWPUT", " (put the file there, then turn the driver on)"),
 # ---- manifests and circuits (ai/circuit.p): the keys an agent is named by in a data file, the keywords, the named values
 ("AK_ECHO", "echo"), ("AK_QUACK", "quack"), ("AK_GREMLIN", "gremlin"), ("AK_WRENCH", "wrench"), ("AK_HERALD", "towncrier"), ("AK_KESTREL", "sparkplug"),
 ("KW_AGENT", "agent"), ("KW_MANDATE", "mandate"), ("KW_STEPS", "steps"), ("KW_MEMORY", "memory"), ("KW_TOOL", "tool"),
 ("KW_CIRCUIT", "circuit"), ("KW_TITLE", "title"), ("KW_WORDS", "words"), ("KW_LIMIT", "limit"),
 ("KW_STEP", "step"), ("KW_CHECK", "check"), ("KW_CLEAN", "clean"), ("KW_SAY", "say"), ("KW_GATE", "gate"),
 ("F_FAILEDSVC", "failed-service"), ("F_CRASHEDDRV", "crashed-driver"), ("F_NREPAIR", "note-repair"), ("F_NDRIVER", "note-driver"), ("F_NCHECK", "note-check"),
 ("X_NREPAIR", "The repair has finished. Its report is in the Agents tab."), ("X_NDRIVER", "A driver draft is staged for the trial slot. Nothing was loaded."),
 ("X_NCHECK", "The system check has finished."),
 # the circuit's report (AC_OUT) and why a circuit stopped
 ("CR_SEP", ": "), ("CR_DOT", " > "), ("CR_SKIP", "nothing to do, skipped"), ("CR_ASK", "waiting for your yes"),
 ("CR_LM", "(language model) "), ("CR_NOLM", "no language model in this build: the report above stands as it is"),
 ("CR_DONE", "Finished."), ("CR_STOP", "Stopped: "),
 ("CW_NO", "you said no at the gate."), ("CW_CHECK", "this step did not pass, so the rest was not run."), ("CW_FAULT", "the tool failed."),
 ("CW_REFUSED", "the harness refused the call."), ("CW_LIMIT", "the circuit's step limit was reached."), ("CW_SWITCH", "all agents are paused."),
 ("CW_WAKE", "the agent could not be woken."), ("CW_CANCEL", "you stopped it."), ("CW_PROC", "the agent's process failed or was stopped."),
 ("CW_BUDGET", "the agent's step budget ran out."),
 # the usage log (roadmap C.2): one line an event, readable as it stands
 ("U_JOB", "job "), ("U_AT", " at "), ("U_CIRC", " circuit "), ("U_BYRULE", " by rule: "), ("U_BYASK", " by asking: "), ("U_BYHAND", " by hand: "),
 ("U_STEP", " step "), ("U_EQ", " = "), ("U_MS", "ms"), ("U_ASKED", " asked: "), ("U_YES", "yes"), ("U_NO", "no"),
 ("U_SAY", " say "), ("U_MODEL", " model "), ("U_TOK", " tokens "), ("U_NOMODEL", " no model"), ("U_SKIP", " skipped"),
 ("U_END", " end "), ("U_DONE", "done"), ("U_STOPPED", "stopped "), ("U_STEPS", " steps "), ("U_CALLS", " model calls "),
 ("U_ROUTE", "asked which circuit: "), ("U_LOST", "lines lost "),
 ("C_LDX", " w "), ("C_STX", " w "), ("C_STV", " v"),
 # the panic bundle keys the kernel writes (docs/KERNEL.md)
 ("K_PANIC", "NEOS-PANIC"), ("K_ENDP", "END-PANIC"), ("K_VEC", "vec="), ("K_ERR", "err="), ("K_RIP", "rip="), ("K_CR2", "cr2="),
 # sample inputs of the self tests and the fuzzer (a real bundle, a good source and a bad one)
 ("X_PANIC", "NEOS-PANIC 1\nvec=0e #PF page fault err=0000000000000002\nrip=0000000000204a31 cs=0008 rflags=0000000000010046 rsp=000000000027ff40\ncr0=0000000080010033 cr2=0000000000000010 cr3=0000000000101000 cr4=0000000000000020\ntick=16\nbt: 0000000000204b02 0000000000203300\nEND-PANIC\n"),
 ("X_GOODSRC", "; HW: reads one port\nfn rd p:i64 -> i64 !hw\n  v = inb p\n  ret v\nendfn\n\nfn up x:i64 -> i64\n  y = add x 1\n  if gt y 5\n    y = 5\n  end\n  ret y\nendfn\n"),
 ("X_BADSRC", "fn bad x:i64 -> i64\n  y = add x 1\n  ret y\n"),
 ("X_UPDATE", "An update is ready for the inactive slot."), ("X_BATT", "Battery is low."),
 ("X_BOOT1", "[boot] kernel up, 4 cpus\n"), ("X_BOOT2", "[nvme] queue pair ready\n"), ("X_BOOT3", "[sched] policy table loaded\n"),
 # driver source pieces (the draft driver)
 ("C_DRAFT", "; DRAFT by Sparkplug (KESTREL). Not reviewed, not loaded. The register map is exactly the description it was given; nothing was guessed."),
 ("C_DEV", "; Device (vendor:device) "), ("C_BAR", "; The registers live in BAR "),
 ("C_HW1", "; HW: PCI configuration space is the only way to find this device."), ("C_HW2", "; HW: maps this device's BAR and enables bus mastering, nothing else."),
 ("C_HW3", "; HW: one memory-mapped register of this device, inside its BAR window."),
 ("C_STATIC", "static "), ("C_WORDS", "_s 64"), ("C_WORDSDOC", "; words: 0 bdf, 1 bar base, 2 ready"),
 ("C_FN", "fn "), ("C_PROBE", "_probe -> i64 !hw"), ("C_INIT", "_init bdf:i64 -> i64 !hw"),
 ("C_PROBEBODY1", "  bdf = call pci_find_id "), ("C_RET_BDF", "  ret bdf"),
 ("C_INITBODY1", "  base = call pci_bar bdf "), ("C_INITBODY2", "  if eq base 0\n    ret 0\n  end\n  call pci_enable bdf\n  s = static "),
 ("C_INITBODY3", "_s\n  st64 s 0 bdf\n  st64 s 1 base\n  st64 s 2 1\n  ret 1"),
 ("C_ENDFN", "endfn"), ("C_R", "_r_"), ("C_W", "_w_"), ("C_RTAIL", " -> i64 !hw"), ("C_WTAIL", " v:i64 !hw"),
 ("C_BODY1", "  s = static "), ("C_BODY2", "_s\n  base = ld64 s 1\n  w = phys base 4096"), ("C_LD", "  v = ld"), ("C_ST", "  st"), ("C_RETV", "  ret v"),
 ("C_RO", "; read only"), ("C_WO", "; write only"),
 # ---- the bridge to an online AI service (ai/bridge.p). The three services, in the order Settings lists them: where each is,
 # the model NeOS names when the user typed none, and the header its key goes in. Then the pieces of the request and of the answer
 ("B_H1", "api.anthropic.com"), ("B_H2", "api.openai.com"), ("B_H3", "generativelanguage.googleapis.com"),
 ("B_M1", "claude-opus-5-6"), ("B_M2", "gpt-6.3-astra"), ("B_M3", "gemini-3.8-flash"),
 ("B_K1", "\r\nanthropic-version: 2026-10-21\r\nx-api-key: "), ("B_K2", "\r\nAuthorization: Bearer "), ("B_K3", "\r\nx-goog-api-key: "),
 ("B_POST", "POST "), ("B_P1", "/v1/messages"), ("B_P2", "/v1/responses"), ("B_P3A", "/v1beta/models/"), ("B_P3B", ":generateContent"),
 ("B_HTTP", " HTTP/1.1\r\nHost: "), ("B_CT", "\r\nUser-Agent: NeOS\r\nContent-Type: application/json\r\nConnection: close\r\nContent-Length: "), ("B_END", "\r\n\r\n"),
 ("B_JA", "{\"model\":\""), ("B_J1B", "\",\"max_tokens\":4096,\"messages\":[{\"role\":\"user\",\"content\":\""), ("B_J1C", "\"}]}"),
 ("B_J2B", "\",\"store\":false,\"input\":\""), ("B_J2C", "\"}"),
 ("B_J3A", "{\"contents\":[{\"parts\":[{\"text\":\""), ("B_J3C", "\"}]}]}"),
 ("B_CHUNK", "chunked"), ("B_KTEXT", "text"), ("B_KMSG", "message"),
 ("B_TI1", "input_tokens"), ("B_TO1", "output_tokens"), ("B_TI3", "promptTokenCount"), ("B_TO3", "candidatesTokenCount"),
 ("T_SEND", "send_online"),
 ("BW_1", "no address was found for its name"), ("BW_2", "no connection"), ("BW_3", "its certificate was refused"), ("BW_4", "no answer came"),
 ("BW_5", "it answered with status "), ("BW_6", "its answer held no words"), ("BW_7", "the message does not fit"),
 ("CR_SENT", "sent, with your yes, to "), ("CR_NOSEND", "not sent to the online service: you said no"), ("CR_BFAIL", "the online service gave no words: "),
 ("U_ONLINE", " online "), ("U_SENT", " sent "), ("U_GOT", " got "), ("U_STATUS", " status "),
]

names = {}
out = sys.argv[1]
GROUP = 8
with open(out, 'w') as f:
    f.write('; generated by tools/genagents.py\nstatic AG_MSG 640\n')
    for i, (nm, s) in enumerate(MSG):
        assert nm not in names and len(s.encode()) < 600, nm
        names[nm] = i
        f.write('const M_%s %d\n' % (nm, i))
    ng = (len(MSG) + GROUP - 1) // GROUP
    for g in range(ng):
        f.write('fn ag_msg_%d k:i64 -> i64\n  m = static AG_MSG\n' % g)
        for i in range(g * GROUP, min(len(MSG), (g + 1) * GROUP)):
            b = MSG[i][1].encode()
            f.write('  if eq k %d\n' % i)
            for j in range(0, len(b), 8):
                chunk = b[j:j + 8].ljust(8, b'\0')
                f.write('    st64 m %d 0x%s\n' % (j // 8, chunk[::-1].hex()))
            f.write('    ret %d\n  end\n' % len(b))
        f.write('  ret -1\nendfn\n')
    f.write('fn ag_msg k:i64 -> i64\n')
    for g in range(ng):
        f.write('  if lt k %d\n    r = call ag_msg_%d k\n    ret r\n  end\n' % ((g + 1) * GROUP, g))
    f.write('  ret 0\nendfn\n')
