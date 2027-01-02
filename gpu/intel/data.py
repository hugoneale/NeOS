#!/usr/bin/env python3
"""What gpu/intel.p knows about the chips, as P-Type: gen9.txt (made by gpu/intel/build.sh) and the lists below, in one table of 32-bit words.
i9_data b fills it; I9_<block> is where a block starts, I9_<block>_N how many words it has. Run: gpu/intel/data.py OUT.p

The numbers in the lists come from Linux's i915 driver (drivers/gpu/drm/i915, MIT licence, Copyright Intel Corporation: gt/intel_workarounds.c,
gt/intel_mocs.c, gt/intel_gtt.c, gt/intel_lrc.c, include/drm/i915_pciids.h); the names are the ones it uses, so that they can be looked up."""
import os, struct, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from spv import use, SHADERS

# generation 9 with the processor's last cache: Skylake, Kaby Lake, Coffee Lake, Whiskey Lake, Comet Lake, Amber Lake (Core of 2015 to 2020)
IDS = [0x1902, 0x1906, 0x190a, 0x190b, 0x190e, 0x1912, 0x1913, 0x1915, 0x1916, 0x1917, 0x191a, 0x191b, 0x191d, 0x191e,
       0x1921, 0x1923, 0x1926, 0x1927, 0x192a, 0x192b, 0x192d, 0x1932, 0x193a, 0x193b, 0x193d, 0x3e90, 0x3e91, 0x3e92,
       0x3e93, 0x3e94, 0x3e96, 0x3e98, 0x3e99, 0x3e9a, 0x3e9b, 0x3e9c, 0x3ea0, 0x3ea1, 0x3ea2, 0x3ea3, 0x3ea4, 0x3ea5,
       0x3ea6, 0x3ea7, 0x3ea8, 0x3ea9, 0x5902, 0x5906, 0x5908, 0x590a, 0x590b, 0x590e, 0x5912, 0x5913, 0x5915, 0x5916,
       0x5917, 0x591a, 0x591b, 0x591c, 0x591d, 0x591e, 0x5921, 0x5923, 0x5926, 0x5927, 0x593b, 0x87c0, 0x87ca, 0x9b21,
       0x9b41, 0x9ba2, 0x9ba4, 0x9ba5, 0x9ba8, 0x9baa, 0x9bac, 0x9bc2, 0x9bc4, 0x9bc5, 0x9bc6, 0x9bc8, 0x9bca, 0x9bcc,
       0x9be6, 0x9bf6]
on = lambda *bits: sum(1 << b for b in bits) * 0x10001                           # a register whose upper half says which bits are meant
off = lambda *bits: sum(1 << b for b in bits) << 16
# set in the context, by its first commands
CTX = [(0x7014, on(13)),                 # COMMON_SLICE_CHICKEN2: WaCompressedResourceSamplerPbeMediaNewHashMode
       (0xe194, on(8, 4, 2)),            # GEN9_HALF_SLICE_CHICKEN7: the same, WaEnableYV12BugFixInHalfSliceChicken7, WaEnableSamplerGPGPUPreemptionSupport
       (0xe4f0, on(15, 8)),              # GEN8_ROW_CHICKEN: WaClearFlowControlGpgpuContextSave, WaDisablePartialInstShootdown
       (0x7004, on(6, 1)),               # CACHE_MODE_1: Wa4x4STCOptimizationDisable, WaDisablePartialResolveInVc
       (0xe188, off(3)),                 # GEN9_HALF_SLICE_CHICKEN5: WaCcsTlbPrefetchDisable
       (0x7300, on(5, 15, 4)),           # HDC_CHICKEN0: WaForceContextSaveRestoreNonCoherent, WaForceEnableNonCoherent
       (0xe184, on(1)),                  # GEN8_HALF_SLICE_CHICKEN3: WaDisableSamplerPowerBypassForSOPingPong
       (0xe180, on(13)),                 # HALF_SLICE_CHICKEN2: WaDisableSTUnitPowerOptimization
       (0x2580, off(0, 1, 2) | 4)]       # GEN8_CS_CHICKEN1: WaDisable3DMidCmdPreemption, WaDisableGPGPUMidCmdPreemption
# ... and on everything after Skylake
CTX2 = [(0x7014, on(8)),                 # WaToEnableHwFixForPushConstHWBug
        (0xe100, on(4))]                 # GEN8_HALF_SLICE_CHICKEN1: WaDisableSbeCacheDispatchPortSharing
# set once by the processor: register, bits to clear, bits to set
GT = [(0x4090, 0, 1 << 25 | 1 << 8),     # GAM_ECOCHK: WaDisableHDCInvalidation, WaDisableKillLogic
      (0x4ddc, 0, 1 << 31 | 1 << 27),    # MMCD_MISC_CTRL: WaCompressedResourceSamplerPbeMediaNewHashMode
      (0x940c, 0, 1 << 14),              # GEN7_UCGCTL4: WaDisableGafsUnitClkGating
      (0x4ab0, 0, 1 << 18),              # GEN9_GAMT_ECO_REG_RW_IA: WaInPlaceDecompressionHang
      (0xb004, 0, 1 << 7),               # GEN8_GARBCNTL: WaEnableGapsTsvCreditFix
      (0xb11c, 0, 1 << 2),               # BDW_SCRATCH1: WaEnableLbsSlaRetryTimerDecrement
      (0xb118, 1 << 22, 1 << 21),        # GEN8_L3SQCREG4: WaOCLCoherentLineFlush, no atomics in L3
      (0xb008, 1 << 0, 0),               # GEN9_SCRATCH_LNCF1: no atomics in L3
      (0x20e0, 0, on(14)),               # GEN7_FF_SLICE_CS_CHICKEN1: GEN9_FFSC_PERCTX_PREEMPT_CTRL
      (0x20d4, 0, on(2)),                # GEN9_CSFE_CHICKEN1_RCS: WaContextSwitchWithConcurrentTLBInvalidate
      # the kinds of memory a page table entry can name (bdw_setup_private_ppat), 4 is what processor and chip share, 3 is not cached
      (0x40e0, 0xffffffff, 0x00 << 24 | 0x03 << 16 | 0x09 << 8 | 0x07), (0x40e4, 0xffffffff, 0x3b << 24 | 0x2b << 16 | 0x1b << 8 | 0x0b)]
# the kinds of caching a command can name (skl_mocs_table); all others are as number 1
MOCS = {0: 1 | 2 << 2, 1: 3 << 4, 2: 3 | 2 << 2 | 3 << 4, 63: 3 | 1 << 2 | 3 << 4}
L3CC = {0: 1 << 4, 1: 3 << 4, 2: 3 << 4, 63: 1 << 4}
GT += [(0xc800 + 4 * i, 0xffffffff, MOCS.get(i, MOCS[1])) for i in range(64)]
GT += [(0xb020 + 4 * i, 0xffffffff, L3CC.get(2 * i, 3 << 4) | L3CC.get(2 * i + 1, 3 << 4) << 16) for i in range(32)]

def context():
    """the registers' page of a context, as gen9_rcs_offsets lays it out (set_offsets): lists of register and value, as commands"""
    w = [0] * 256; at = 1; base = 0x2000
    def lri(n, posted, regs):
        nonlocal at
        assert len(regs) == n
        w[at] = 0x11000000 | 2 * n - 1 | (1 << 12 if posted else 0); at += 1
        for r in regs: w[at] = base + r; at += 2
    lri(14, 1, [0x244, 0x34, 0x30, 0x38, 0x3c, 0x168, 0x140, 0x110, 0x11c, 0x114, 0x118, 0x1c0, 0x1c4, 0x1c8]); at += 3
    lri(9, 1, [0x3a8, 0x28c, 0x288, 0x284, 0x280, 0x27c, 0x278, 0x274, 0x270]); at += 13
    lri(1, 0, [0xc8]); at += 13
    lri(44, 1, [0x28, 0x9c, 0xc0, 0x178, 0x17c, 0x358, 0x170, 0x150, 0x154, 0x158, 0x41c] + [0x600 + 4 * i for i in range(32)] + [0x68])
    w[at] = 0x05000000                                                           # the end, until the chip has written the rest itself
    w[3] = on(3) | on(0) | off(2, 1)                                             # CTX_CONTEXT_CONTROL: nothing to bring back the first time
    w[0x54 + 1] = off(8)                                                         # RING_MI_MODE: not stopped
    return w

def lri(regs): return [x for r, v in regs for x in (0x11000001, r, v)]

if __name__ == '__main__':
    blocks, consts = [], []
    for l in open(HERE + '/gen9.txt'):
        f = l.split()
        if l[0] == '#': continue
        if f[0] == 'const': consts.append((f[1], int(f[2])))
        else: blocks.append((f[0], [int(x, 16) for x in f[1:]]))
    u = use(); d = dict(blocks)
    index = [0] * 64                                                             # for each shader: where its block starts, and lengths << 16: words, constants in registers
    data = [('SHADERS', index), ('CTX', context()), ('LRI', lri(CTX)), ('LRI2', lri(CTX2)), ('GT', [x for t in GT for x in t])] + blocks
    at, start = 0, {}
    for n, w in data: start[n] = at; at += len(w)
    from shader_ir import glsl
    for k, (i, n, s) in enumerate(u):
        glsl(s)
        if k: index[i * 2], index[i * 2 + 1] = start['PS%d' % k], len(d['PS%d' % k]) | (s.used_consts + 1) // 2 << 16
    flat = [x for _, w in data for x in w]
    flat += [0] * (len(flat) % 2)
    out = ['; generated by gpu/intel/data.py', 'static I9D %d' % (len(flat) * 4)]
    for n, w in data:
        if not n.startswith('PS'): out += ['const I9_%s %d' % (n, start[n]), 'const I9_%s_N %d' % (n, len(w))]
    out += ['const %s %d' % c for c in consts]
    part = 1024
    q = struct.unpack('<%dQ' % (len(flat) // 2), struct.pack('<%dI' % len(flat), *flat))
    for p in range(0, len(q), part):
        out += ['fn i9_data_%d b:buf' % (p // part)] + ['  st64 b %d 0x%x' % (p + i, v) for i, v in enumerate(q[p:p + part]) if v] + ['endfn']
    out += ['fn i9_data', '  b = static I9D'] + ['  call i9_data_%d b' % (p // part) for p in range(0, len(q), part)] + ['endfn']
    # is this a chip of the family? 0 no, 1 Skylake, 2 later
    out += ['fn i9_knows id:i64 -> i64', '  r = 0']
    for x in IDS: out += ['  if eq id 0x%x' % x, '    r = %d' % (1 if x >> 8 == 0x19 else 2), '  end']
    out += ['  ret r', 'endfn']
    open(sys.argv[1], 'w').write('\n'.join(out) + '\n')
    print('intel: %d words, %d chips' % (len(flat), len(IDS)))
