#!/usr/bin/env python3
"""The registers the driver for AMD graphics uses, by name, and the lists Linux's amdgpu driver writes when it starts the chip, read from that
driver's own files (MIT licence; the lists are from gfx_v9_0.c and clearstate_gfx9.h). Only needed again when a register is added.
Use: start.py LINUX_SOURCE > gpu/amd/renoir-start.txt      (a Linux source tree with drivers/gpu/drm/amd)
const RA_NAME: where the register lies in the window of registers, in bytes. GOLD: triples register, bits kept as they are, bits set.
CLEAR: packets that tell the front end what a cleared state is."""
import os, re, sys
T = sys.argv[1] + '/drivers/gpu/drm/amd/'
inc = lambda f: open(T + 'include/' + f).read()
def defs(t): return {m[1]: int(m[2].rstrip('L'), 0) for m in re.finditer(r'^#define (\w+)\s+(0x[0-9a-fA-F]+L?|\d+)\s*(?:/\*.*)?$', t, re.M)}
base = defs(inc('renoir_ip_offset.h'))
BLOCK = {'GC': ('GC', 'asic_reg/gc/gc_9_0'), 'MMHUB': ('MMHUB', 'asic_reg/mmhub/mmhub_1_0'), 'MP0': ('MP0', 'asic_reg/mp/mp_12_0_0'),
         'DCN': ('DMU', 'asic_reg/dcn/dcn_2_1_0'), 'NBIO': ('NBIF0', 'asic_reg/nbio/nbio_7_0'), 'ATHUB': ('ATHUB', 'asic_reg/athub/athub_1_0')}
off = {k: defs(inc(f + '_offset.h')) for k, (_, f) in BLOCK.items()}
off['GC'].update({k: v for k, v in defs(open(T + 'amdgpu/gfx_v9_0.c').read()).items() if k not in off['GC']})      # a few stand in the driver itself
def reg(block, name):
    o = off[block]; a = (base['%s_BASE__INST0_SEG%d' % (BLOCK[block][0], o['mm%s_BASE_IDX' % name])] + o['mm' + name]) * 4
    if a >= 0x80000: raise SystemExit('%s lies outside the window: %x' % (name, a))
    return a
HUB = '''MC_VM_FB_LOCATION_BASE MC_VM_FB_LOCATION_TOP MC_VM_FB_OFFSET MC_VM_AGP_BASE MC_VM_AGP_BOT MC_VM_AGP_TOP MC_VM_SYSTEM_APERTURE_LOW_ADDR MC_VM_SYSTEM_APERTURE_HIGH_ADDR
MC_VM_SYSTEM_APERTURE_DEFAULT_ADDR_LSB MC_VM_SYSTEM_APERTURE_DEFAULT_ADDR_MSB MC_VM_MX_L1_TLB_CNTL VM_L2_CNTL VM_L2_CNTL2 VM_L2_CNTL3 VM_L2_CNTL4 VM_CONTEXT0_CNTL
VM_CONTEXT0_PAGE_TABLE_BASE_ADDR_LO32 VM_CONTEXT0_PAGE_TABLE_BASE_ADDR_HI32 VM_CONTEXT0_PAGE_TABLE_START_ADDR_LO32 VM_CONTEXT0_PAGE_TABLE_START_ADDR_HI32
VM_CONTEXT0_PAGE_TABLE_END_ADDR_LO32 VM_CONTEXT0_PAGE_TABLE_END_ADDR_HI32 VM_L2_PROTECTION_FAULT_DEFAULT_ADDR_LO32 VM_L2_PROTECTION_FAULT_DEFAULT_ADDR_HI32
VM_L2_PROTECTION_FAULT_STATUS VM_L2_PROTECTION_FAULT_ADDR_LO32 VM_L2_PROTECTION_FAULT_CNTL VM_L2_PROTECTION_FAULT_CNTL2 VM_INVALIDATE_ENG17_REQ VM_INVALIDATE_ENG17_ACK
VM_INVALIDATE_ENG17_ADDR_RANGE_LO32 VM_INVALIDATE_ENG17_ADDR_RANGE_HI32'''.split()
GC = '''GRBM_STATUS GRBM_STATUS2 GRBM_CNTL GRBM_GFX_CNTL GRBM_GFX_INDEX GRBM_SOFT_RESET SH_MEM_CONFIG SH_MEM_BASES GB_ADDR_CONFIG CC_RB_BACKEND_DISABLE CC_GC_SHADER_ARRAY_CONFIG
RLC_CNTL RLC_STAT RLC_CGCG_CGLS_CTRL RLC_CSIB_ADDR_HI RLC_CSIB_ADDR_LO RLC_CSIB_LENGTH RLC_SRM_CNTL RLC_SERDES_CU_MASTER_BUSY RLC_SERDES_NONCU_MASTER_BUSY RLC_SPM_MC_CNTL RLC_GPM_STAT
CP_INT_CNTL_RING0 CP_ME_CNTL CP_MEC_CNTL CP_RB_WPTR_DELAY CP_RB_VMID CP_RB0_CNTL CP_RB0_WPTR CP_RB0_WPTR_HI CP_RB0_RPTR CP_RB0_RPTR_ADDR CP_RB0_RPTR_ADDR_HI CP_RB_WPTR_POLL_ADDR_LO
CP_RB_WPTR_POLL_ADDR_HI CP_RB0_BASE CP_RB0_BASE_HI CP_RB_DOORBELL_CONTROL CP_RB_DOORBELL_RANGE_LOWER CP_RB_DOORBELL_RANGE_UPPER CP_MAX_CONTEXT CP_DEVICE_ID CP_STAT CP_BUSY_STAT
CP_STALLED_STAT1 CP_STALLED_STAT2 CP_STALLED_STAT3 CP_IB1_BASE_LO CP_IB1_BUFSZ SCRATCH_REG0'''.split()
MP0 = ['MP0_SMN_C2PMSG_%d' % i for i in (33, 35, 58, 64, 67, 69, 70, 71, 81)]
DCN = ['%s%s' % (a.replace('#', '0'), b) for a, b in (('HUBP#_', 'DCHUBP_CNTL'), ('HUBP#_', 'DCSURF_SURFACE_CONFIG'), ('HUBP#_', 'DCSURF_TILING_CONFIG'), ('HUBP#_', 'DCSURF_PRI_VIEWPORT_DIMENSION'),
    ('HUBPREQ#_', 'DCSURF_SURFACE_PITCH'), ('HUBPREQ#_', 'DCSURF_PRIMARY_SURFACE_ADDRESS'), ('HUBPREQ#_', 'DCSURF_PRIMARY_SURFACE_ADDRESS_HIGH'), ('HUBPREQ#_', 'DCSURF_FLIP_CONTROL'),
    ('HUBPREQ#_', 'DCSURF_SURFACE_EARLIEST_INUSE'), ('HUBPREQ#_', 'DCSURF_SURFACE_EARLIEST_INUSE_HIGH'))]
print("# made by gpu/amd/start.py from Linux's amdgpu driver; do not edit")
for b, l, pre in (('GC', GC, ''), ('GC', HUB, 'GC_'), ('MMHUB', HUB, 'MM_'), ('MP0', MP0, ''), ('DCN', DCN, ''), ('NBIO', ['RCC_CONFIG_MEMSIZE'], '')):
    for n in l: print('const RA_%s%s %d' % (pre, n.replace('MP0_SMN_', '').replace('DCSURF_', ''), reg(b, n)))
# the next of the four parts that read a picture lies this far behind the one before
step = {reg('DCN', n.replace('0_', '%d_' % i, 1)) - reg('DCN', n.replace('0_', '%d_' % (i - 1), 1)) for n in DCN for i in (1, 2, 3)}
if len(step) != 1: raise SystemExit('the parts of the display are not evenly spaced')
print('const RA_HUBP_STEP %d' % step.pop())
for b, pre in (('GC', 'GC_'), ('MMHUB', 'MM_')):
    d = defs(inc(BLOCK[b][1] + '_default.h'))
    for n in ('VM_L2_CNTL3', 'VM_L2_CNTL4'): print('const RD_%s%s %d' % (pre, n, d['mm%s_DEFAULT' % n]))
g = []
for f, name in (('amdgpu/gfx_v9_0.c', 'golden_settings_gc_9_1_rn'), ('amdgpu/gmc_v9_0.c', 'golden_settings_athub_1_0_0')):
    t = open(T + f).read(); t = t[t.index(name + '[] ='):]; t = t[:t.index('};')]
    l = re.findall(r'SOC15_REG_GOLDEN_VALUE\((\w+), 0, mm(\w+), (0x\w+), (0x\w+)\)', t)
    for b, n, mask, v in l: g += [reg(b, n), ~int(mask, 16) & 0xffffffff, int(v, 16) & int(mask, 16)]
if len(g) != 14 * 3: raise SystemExit('%d golden registers' % (len(g) // 3))
print('GOLD', *['%x' % x for x in g])
t = open(T + 'amdgpu/clearstate_gfx9.h').read(); arr = {m[1]: [int(x, 0) for x in re.sub(r'//.*', '', m[2]).replace('\n', ' ').split(',') if x.strip()] for m in re.finditer(r'unsigned int (\w+)\[\] =\s*\{(.*?)\};', t, re.S)}
out = [0xc0004a00, 2 << 28, 0xc0012800, 0x80000000, 0x80000000]                                  # PREAMBLE_CNTL: here begins what "clear" means; CONTEXT_CONTROL
for n, at, k in re.findall(r'\{(gfx9_SECT_CONTEXT_def_\d+), (0x\w+), (\d+)', t):
    at, k = int(at, 16), int(k); w = arr[n][:k]
    if len(w) != k: raise SystemExit('%s has %d words, not %d' % (n, len(w), k))
    out += [3 << 30 | k << 16 | 0x6900, at - 0xa000] + w
out += [0xc0004a00, 3 << 28, 0xc0001200, 0]                                                      # here it ends; CLEAR_STATE
out += [0xc0021100, 3, 0x8000, 0x8000]                                                            # SET_BASE: the constant engine's part of memory
print('CLEAR', *['%x' % x for x in out])
