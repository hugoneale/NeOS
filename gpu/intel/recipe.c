/* gpu/intel/recipe.c: everything an Intel graphics chip has to be told that does not change from picture to picture, worked out ahead of time.
 * Built inside a Mesa source tree by gpu/intel/build.sh (Mesa is MIT licensed); none of it is part of NeOS. It reads the desktop's shaders
 * as SPIR-V (gpu/shaders.py), compiles them with Mesa's compiler for one generation of chips and packs the state commands from Mesa's
 * description of the hardware. The result is a text file of numbers (gpu/intel/gen9.txt), which gpu/gen.py turns into P-Type;
 * gpu/intel.p copies these blocks into its command buffer and fills in the few places that change.
 * Use: recipe-90 PLATFORM FOLDER_OF_SPV NAME:CONSTS:SAMPLERS ... > gen9.txt      (the first name is the vertex shader) */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "util/ralloc.h"
#include "compiler/spirv/nir_spirv.h"
#include "compiler/nir/nir.h"
#include "compiler/nir/nir_builder.h"
#include "intel/compiler/brw_compiler.h"
#include "intel/compiler/brw_nir.h"
#include "intel/compiler/brw_disasm.h"
#include "intel/compiler/brw_eu.h"
#include "intel/common/intel_l3_config.h"
#include "intel/common/intel_l3_config.h"
#include "intel/dev/intel_debug.h"
#include "intel/dev/intel_device_info.h"
#include "intel/isl/isl.h"

#define must(c) do { if (!(c)) { fprintf(stderr, "recipe.c:%d: not so: %s\n", __LINE__, #c); exit(1); } } while (0)
#define __gen_address_type uint64_t
#define __gen_user_data void
static uint64_t __gen_combine_address(void *d, void *at, uint64_t a, uint32_t delta) { return a + delta; }
#include "intel/genxml/gen_macros.h"
#include "intel/genxml/genX_pack.h"
#include "intel/common/intel_genX_state_brw.h"

/* the chip's own addresses, the same in gpu/intel.p (I9_*) */
#define HEAP   0x00200000u           /* kernels and states that stay; base of instructions and of dynamic state */
#define TABLES 0x00300000u           /* surface states and binding tables */
#define QUADS  0x00600000u           /* GQI */
#define MARK   0x002ff000u           /* where the end of a picture is noted */
#define S_ADDR 0x5a5a5000u           /* stands for an address filled in later */

static uint32_t heap[1 << 16]; static unsigned heap_n;       /* words */
static uint32_t out[1 << 14]; static unsigned out_n;
static uint32_t MOCS, MOCS_OUT;

static unsigned place(const void *p, unsigned bytes, unsigned align) {
   unsigned at = (heap_n * 4 + align - 1) & ~(align - 1);
   memcpy((char *)heap + at, p, bytes); heap_n = (at + bytes + 3) / 4; return at;
}
static uint32_t *grow(unsigned n) { uint32_t *p = out + out_n; memset(p, 0, n * 4); out_n += n; return p; }
#define LEN(cmd) cmd##_length
#define HEAD(cmd) cmd##_header
#define PACK(cmd) cmd##_pack
#define emit(cmd, name) for (struct cmd name = { HEAD(cmd) }, *_d = (void *)grow(LEN(cmd)); _d; ({ PACK(cmd)(NULL, _d, &name); _d = NULL; }))
#define plain(cmd, name) for (struct cmd name = { 0 }, *_d = (void *)grow(LEN(cmd)); _d; ({ PACK(cmd)(NULL, _d, &name); _d = NULL; }))
#define state(cmd, name, align, at) for (struct cmd name = { 0 }, *_d = (void *)1; _d; ({ uint32_t _w[LEN(cmd)]; PACK(cmd)(NULL, _w, &name); at = place(_w, sizeof _w, align); _d = NULL; }))
static void block(const char *name) {
   printf("%s", name); for (unsigned i = 0; i < out_n; i++) printf(" %x", out[i]); printf("\n"); out_n = 0;
}
static void where(const char *name, uint32_t v) {            /* the word of the open block that holds v */
   for (unsigned i = 0; i < out_n; i++) if (out[i] == v) { printf("const %s %u\n", name, i); return; }
   fprintf(stderr, "no %x for %s\n", v, name); exit(1);
}
static uint32_t fbits(float f) { uint32_t u; memcpy(&u, &f, 4); return u; }

static bool tex_slots(nir_builder *b, nir_tex_instr *t, void *d) {
   nir_variable *v = nir_deref_instr_get_variable(nir_src_as_deref(t->src[nir_tex_instr_src_index(t, nir_tex_src_texture_deref)].src));
   t->texture_index = v->data.binding + 1;                   /* place 0 of the table is the picture drawn to */
   t->sampler_index = v->data.binding;
   nir_tex_instr_remove_src(t, nir_tex_instr_src_index(t, nir_tex_src_texture_deref));
   nir_tex_instr_remove_src(t, nir_tex_instr_src_index(t, nir_tex_src_sampler_deref));
   return true;
}

static nir_shader *load(const struct brw_compiler *c, void *mem, const char *dir, const char *name, gl_shader_stage stage, unsigned consts) {
   char path[512]; snprintf(path, sizeof path, "%s/%s.spv", dir, name);
   FILE *f = fopen(path, "rb"); if (!f) { perror(path); exit(1); }
   static uint32_t w[1 << 18]; size_t n = fread(w, 4, 1 << 18, f); fclose(f);
   struct spirv_to_nir_options so = { .environment = NIR_SPIRV_VULKAN, .ubo_addr_format = nir_address_format_32bit_index_offset,
      .push_const_addr_format = nir_address_format_32bit_offset };
   nir_shader *s = spirv_to_nir(w, n, NULL, 0, stage, "main", &so, c->nir_options[stage]);
   ralloc_steal(mem, s);
   NIR_PASS(_, s, nir_lower_variable_initializers, nir_var_function_temp);
   NIR_PASS(_, s, nir_lower_returns);
   NIR_PASS(_, s, nir_inline_functions);
   NIR_PASS(_, s, nir_opt_deref);
   nir_remove_non_entrypoints(s);
   NIR_PASS(_, s, nir_lower_variable_initializers, ~0);
   NIR_PASS(_, s, nir_split_var_copies);
   NIR_PASS(_, s, nir_split_per_member_structs);
   NIR_PASS(_, s, nir_lower_io_vars_to_temporaries, nir_shader_get_entrypoint(s), true, false);
   struct brw_nir_compiler_opts o = { 0 };
   brw_preprocess_nir(c, s, &o);
   NIR_PASS(_, s, nir_shader_tex_pass, tex_slots, nir_metadata_control_flow, NULL);
   NIR_PASS(_, s, nir_lower_explicit_io, nir_var_mem_push_const, nir_address_format_32bit_offset);
   NIR_PASS(_, s, nir_opt_constant_folding);
   NIR_PASS(_, s, nir_remove_dead_variables, nir_var_shader_in | nir_var_shader_out | nir_var_uniform | nir_var_mem_push_const, NULL);
   nir_shader_gather_info(s, nir_shader_get_entrypoint(s));
   s->num_uniforms = consts * 16;
   return s;
}

static void logf_(void *d, unsigned *id, const char *fmt, ...) { }

int main(int argc, char **argv) {
   struct intel_device_info dev;
   int id = !strncmp(argv[1], "0x", 2) ? strtol(argv[1], NULL, 16) : intel_device_name_to_pci_device_id(argv[1]);
   if (id < 0 || !intel_get_device_info_from_pci_id(id, &dev)) return fprintf(stderr, "unknown platform\n"), 1;
   must(dev.verx10 == GFX_VERx10);
   process_intel_debug_variable();
   void *mem = ralloc_context(NULL);
   struct brw_compiler *c = brw_compiler_create(mem, &dev);
   c->shader_debug_log = logf_; c->shader_perf_log = logf_;
   struct isl_device isl; isl_device_init(&isl, &dev);
   MOCS = isl_mocs(&isl, 0, false); MOCS_OUT = isl_mocs(&isl, 0, true);
   glsl_type_singleton_init_or_ref();
   printf("# made by gpu/intel/recipe.c with Mesa %s for %s (%s, generation %d.%d); do not edit\n", PACKAGE_VERSION, argv[1], dev.name, dev.verx10 / 10, dev.verx10 % 10);

   int n = argc - 3; char name[32][32]; unsigned consts[32], samplers[32], kern[32];
   for (int i = 0; i < n; i++) if (sscanf(argv[3 + i], "%31[^:]:%u:%u", name[i], &consts[i], &samplers[i]) != 3) return 1;
   bool dis = getenv("DIS") != NULL;

   /* the vertex shader */
   nir_shader *vs = load(c, mem, argv[2], name[0], MESA_SHADER_VERTEX, consts[0]);
   struct brw_vs_prog_data *vp = rzalloc(mem, struct brw_vs_prog_data);
   vp->inputs_read = vs->info.inputs_read;
   vp->base.base.nr_params = consts[0] * 4; vp->base.base.param = rzalloc_array(mem, uint32_t, consts[0] * 4 + 1);
   brw_compute_vue_map(&dev, &vp->base.vue_map, vs->info.outputs_written, INTEL_VUE_LAYOUT_FIXED, 1);
   struct brw_vs_prog_key vk = { 0 };
   struct brw_compile_vs_params va = { .base = { .mem_ctx = mem, .nir = vs }, .key = &vk, .prog_data = vp };
   const unsigned *code = brw_compile_vs(c, &va);
   if (!code) return fprintf(stderr, "vs: %s\n", va.base.error_str), 1;
   must(!vp->base.base.total_scratch);
   kern[0] = place(code, vp->base.base.program_size, 64);
   if (dis) { fprintf(stderr, "== vs at %x\n", kern[0]); brw_disassemble_with_errors(&c->isa, code, 0, NULL, stderr); }

   /* states that stay */
   uint32_t bl[1 + 2 * 8], cc_vp, cc, s_near, s_lin, blend[2];
   for (int over = 0; over < 2; over++) {
      memset(bl, 0, sizeof bl);
      struct GENX(BLEND_STATE) b = { 0 }; GENX(BLEND_STATE_pack)(NULL, bl, &b);
      for (int i = 0; i < 8; i++) {
         struct GENX(BLEND_STATE_ENTRY) e = { .PreBlendColorClampEnable = true, .PostBlendColorClampEnable = true, .ColorClampRange = COLORCLAMP_RTFORMAT,
            .ColorBufferBlendEnable = over, .SourceBlendFactor = BLENDFACTOR_ONE, .SourceAlphaBlendFactor = BLENDFACTOR_ONE,
            .DestinationBlendFactor = over ? BLENDFACTOR_INV_SRC_ALPHA : BLENDFACTOR_ZERO, .DestinationAlphaBlendFactor = over ? BLENDFACTOR_INV_SRC_ALPHA : BLENDFACTOR_ZERO,
            .ColorBlendFunction = BLENDFUNCTION_ADD, .AlphaBlendFunction = BLENDFUNCTION_ADD };
         GENX(BLEND_STATE_ENTRY_pack)(NULL, bl + GENX(BLEND_STATE_length) + i * GENX(BLEND_STATE_ENTRY_length), &e);
      }
      blend[over] = place(bl, sizeof bl, 64);
   }
   state(GENX(CC_VIEWPORT), v, 32, cc_vp) { v.MinimumDepth = 0; v.MaximumDepth = 1; }
   state(GENX(COLOR_CALC_STATE), v, 64, cc) { }
   for (int lin = 0; lin < 2; lin++) {
      struct GENX(SAMPLER_STATE) s = { .MipModeFilter = MIPFILTER_NONE, .MagModeFilter = lin ? MAPFILTER_LINEAR : MAPFILTER_NEAREST, .MinModeFilter = lin ? MAPFILTER_LINEAR : MAPFILTER_NEAREST,
         .TCXAddressControlMode = TCM_CLAMP, .TCYAddressControlMode = TCM_CLAMP, .TCZAddressControlMode = TCM_CLAMP, .MaximumAnisotropy = RATIO21,
         .RAddressMinFilterRoundingEnable = lin, .RAddressMagFilterRoundingEnable = lin, .VAddressMinFilterRoundingEnable = lin, .VAddressMagFilterRoundingEnable = lin,
         .UAddressMinFilterRoundingEnable = lin, .UAddressMagFilterRoundingEnable = lin };
      GENX(SAMPLER_STATE_pack)(NULL, grow(GENX(SAMPLER_STATE_length)), &s);
      block(lin ? "SAMP_LIN" : "SAMP_NEAR");
   }
   int32_t corner[8] = { 0, 0, 1, 0, 0, 1, 1, 1 };
   unsigned corners = place(corner, sizeof corner, 64);

   /* registers that only the kernel's side may set; they go into the ring */
   const struct intel_l3_config *l3 = intel_get_default_l3_config(&dev);
#define reg(r, name) for (struct GENX(r) name = { 0 }, *_d = (void *)1; _d; ({ uint32_t *w = grow(3); w[0] = 0x11000001; w[1] = GENX(r##_num); GENX(r##_pack)(NULL, w + 2, &name); _d = NULL; }))
#if GFX_VER == 9
   reg(L3CNTLREG, r) { r.SLMEnable = l3->n[INTEL_L3P_SLM]; r.URBAllocation = l3->n[INTEL_L3P_URB]; r.ROAllocation = l3->n[INTEL_L3P_RO]; r.DCAllocation = l3->n[INTEL_L3P_DC]; r.AllAllocation = l3->n[INTEL_L3P_ALL]; }
   reg(CACHE_MODE_1, r) { r.FloatBlendOptimizationEnable = r.FloatBlendOptimizationEnableMask = true; r.MSCRAWHazardAvoidanceBit = r.MSCRAWHazardAvoidanceBitMask = true; r.PartialResolveDisableInVC = r.PartialResolveDisableInVCMask = true; }
   reg(CS_DEBUG_MODE2, r) { r.CONSTANT_BUFFERAddressOffsetDisable = r.CONSTANT_BUFFERAddressOffsetDisableMask = true; }
#endif
   block("REGS");

#define pipe(...) emit(GENX(PIPE_CONTROL), p) { p = (struct GENX(PIPE_CONTROL)) { GENX(PIPE_CONTROL_header), __VA_ARGS__ }; }
   /* the ring, before the picture's commands: forget old translations of addresses. The chip's own note goes beside the mark */
   emit(GENX(PIPE_CONTROL), p);
   pipe(.TLBInvalidate = true, .InstructionCacheInvalidateEnable = true, .TextureCacheInvalidationEnable = true, .ConstantCacheInvalidationEnable = true, .StateCacheInvalidationEnable = true, .VFCacheInvalidationEnable = true,
        .CommandStreamerStallEnable = true, .PostSyncOperation = WriteImmediateData, .Address = MARK + 64);
   block("FRESH");

   /* the start of every picture's commands */
   pipe(.CommandStreamerStallEnable = true, .RenderTargetCacheFlushEnable = true, .DCFlushEnable = true, .DepthCacheFlushEnable = true);
   emit(GENX(PIPE_CONTROL), p);                                                 /* generation 9 wants an empty one before the vertex cache is emptied */
   pipe(.TextureCacheInvalidationEnable = true, .ConstantCacheInvalidationEnable = true, .StateCacheInvalidationEnable = true, .InstructionCacheInvalidateEnable = true, .VFCacheInvalidationEnable = true, .CommandStreamerStallEnable = true, .StallAtPixelScoreboard = true);
   emit(GENX(PIPELINE_SELECT), p) { p.MaskBits = GFX_VER >= 12 ? 0x13 : 3; p.PipelineSelection = _3D; }
   emit(GENX(STATE_BASE_ADDRESS), b) {
      b.GeneralStateMOCS = b.SurfaceStateMOCS = b.DynamicStateMOCS = b.IndirectObjectMOCS = b.InstructionMOCS = b.StatelessDataPortAccessMOCS = b.BindlessSurfaceStateMOCS = MOCS;
      b.GeneralStateBaseAddressModifyEnable = b.SurfaceStateBaseAddressModifyEnable = b.DynamicStateBaseAddressModifyEnable = b.IndirectObjectBaseAddressModifyEnable = b.InstructionBaseAddressModifyEnable = b.BindlessSurfaceStateBaseAddressModifyEnable = true;
      b.SurfaceStateBaseAddress = TABLES; b.DynamicStateBaseAddress = HEAP; b.InstructionBaseAddress = HEAP;
      b.GeneralStateBufferSize = b.DynamicStateBufferSize = b.IndirectObjectBufferSize = b.InstructionBufferSize = 0xfffff;
      b.GeneralStateBufferSizeModifyEnable = b.DynamicStateBufferSizeModifyEnable = b.IndirectObjectBufferSizeModifyEnable = b.InstructionBuffersizeModifyEnable = true;
   }
   pipe(.TextureCacheInvalidationEnable = true, .ConstantCacheInvalidationEnable = true, .StateCacheInvalidationEnable = true, .CommandStreamerStallEnable = true, .StallAtPixelScoreboard = true);
   emit(GENX(3DSTATE_AA_LINE_PARAMETERS), x);
   emit(GENX(3DSTATE_DRAWING_RECTANGLE), r) { r.ClippedDrawingRectangleXMax = r.ClippedDrawingRectangleYMax = 0xffff; }
   emit(GENX(3DSTATE_WM_CHROMAKEY), x);
   emit(GENX(3DSTATE_RASTER), r) { r.APIMode = DX101; r.CullMode = CULLMODE_NONE; r.FrontFaceFillMode = r.BackFaceFillMode = FILL_MODE_SOLID; }
   emit(GENX(3DSTATE_MULTISAMPLE), m) { m.PixelLocation = CENTER; }
   emit(GENX(3DSTATE_WM_HZ_OP), x);
   emit(GENX(3DSTATE_SAMPLE_PATTERN), s) { s._1xSample0XOffset = s._1xSample0YOffset = 0.5; }
   emit(GENX(3DSTATE_SAMPLE_MASK), m) { m.SampleMask = 1; }
   emit(GENX(3DSTATE_POLY_STIPPLE_OFFSET), x);
   emit(GENX(3DSTATE_LINE_STIPPLE), x);
   emit(GENX(3DSTATE_DEPTH_BUFFER), d) { d.SurfaceType = SURFTYPE_NULL; d.SurfaceFormat = D32_FLOAT; d.MOCS = MOCS; }
   emit(GENX(3DSTATE_STENCIL_BUFFER), d) { d.MOCS = MOCS; }
   emit(GENX(3DSTATE_HIER_DEPTH_BUFFER), d) { d.MOCS = MOCS; }
   emit(GENX(3DSTATE_CLEAR_PARAMS), x);
   emit(GENX(3DSTATE_PUSH_CONSTANT_ALLOC_VS), p) { p.ConstantBufferOffset = 0; p.ConstantBufferSize = 8; }
   emit(GENX(3DSTATE_PUSH_CONSTANT_ALLOC_HS), x);
   emit(GENX(3DSTATE_PUSH_CONSTANT_ALLOC_DS), x);
   emit(GENX(3DSTATE_PUSH_CONSTANT_ALLOC_GS), x);
   emit(GENX(3DSTATE_PUSH_CONSTANT_ALLOC_PS), p) { p.ConstantBufferOffset = 8; p.ConstantBufferSize = 24; }
   struct intel_urb_config urb = { .size = { vp->base.urb_entry_size, 1, 1, 1 } }; enum intel_urb_deref_block_size deref; bool constrained;
   intel_get_urb_config(&dev, l3, false, false, &urb, &deref, &constrained);
   for (int i = 0; i < 4; i++)
      emit(GENX(3DSTATE_URB_VS), u) { u._3DCommandSubOpcode += i; u.VSURBStartingAddress = urb.start[i]; u.VSURBEntryAllocationSize = urb.size[i] - 1; u.VSNumberofURBEntries = urb.entries[i]; }
   uint32_t *ve = grow(1 + 5 * 2);
   struct GENX(3DSTATE_VERTEX_ELEMENTS) veh = { GENX(3DSTATE_VERTEX_ELEMENTS_header) }; veh.DWordLength = 9;
   GENX(3DSTATE_VERTEX_ELEMENTS_pack)(NULL, ve, &veh);
   for (int i = 0; i < 5; i++) {
      struct GENX(VERTEX_ELEMENT_STATE) e = { .VertexBufferIndex = i > 0, .Valid = true, .SourceElementFormat = i ? ISL_FORMAT_R32G32B32A32_SINT : ISL_FORMAT_R32G32_SINT, .SourceElementOffset = i ? (i - 1) * 16 : 0,
         .Component0Control = VFCOMP_STORE_SRC, .Component1Control = VFCOMP_STORE_SRC, .Component2Control = i ? VFCOMP_STORE_SRC : VFCOMP_STORE_0, .Component3Control = i ? VFCOMP_STORE_SRC : VFCOMP_STORE_0 };
      GENX(VERTEX_ELEMENT_STATE_pack)(NULL, ve + 1 + i * 2, &e);
   }
   for (int i = 0; i < 5; i++) emit(GENX(3DSTATE_VF_INSTANCING), v) { v.VertexElementIndex = i; v.InstancingEnable = i > 0; v.InstanceDataStepRate = i > 0; }
   uint32_t *vb = grow(1 + 2 * 4);
   struct GENX(3DSTATE_VERTEX_BUFFERS) vbh = { GENX(3DSTATE_VERTEX_BUFFERS_header) }; vbh.DWordLength = 7;
   GENX(3DSTATE_VERTEX_BUFFERS_pack)(NULL, vb, &vbh);
   for (int i = 0; i < 2; i++) {
      struct GENX(VERTEX_BUFFER_STATE) b = { .VertexBufferIndex = i, .AddressModifyEnable = true, .BufferPitch = i ? 64 : 8, .BufferStartingAddress = i ? QUADS : HEAP + corners, .BufferSize = i ? 1 << 20 : 32, .MOCS = MOCS };
      GENX(VERTEX_BUFFER_STATE_pack)(NULL, vb + 1 + i * 4, &b);
   }
   where("II_QUADS", QUADS);
   emit(GENX(3DSTATE_VF_STATISTICS), x);
   emit(GENX(3DSTATE_VF_SGVS), x);
   emit(GENX(3DSTATE_VF), x);
   emit(GENX(3DSTATE_VF_TOPOLOGY), t) { t.PrimitiveTopologyType = _3DPRIM_TRISTRIP; }
   emit(GENX(3DSTATE_VS), v) {
      v.Enable = true; v.KernelStartPointer = kern[0]; v.DispatchGRFStartRegisterForURBData = vp->base.base.dispatch_grf_start_reg;
      v.VertexURBEntryReadLength = vp->base.urb_read_length; v.MaximumNumberofThreads = dev.max_vs_threads - 1; v.SIMD8DispatchEnable = true;
   }
   emit(GENX(3DSTATE_HS), x);
   emit(GENX(3DSTATE_TE), x);
   emit(GENX(3DSTATE_DS), x);
   emit(GENX(3DSTATE_GS), x);
   emit(GENX(3DSTATE_STREAMOUT), x);
   emit(GENX(3DSTATE_CLIP), v) { v.ClipEnable = true; v.APIMode = APIMODE_D3D; v.ViewportXYClipTestEnable = true; v.GuardbandClipTestEnable = true; v.ClipMode = CLIPMODE_NORMAL; v.MaximumPointWidth = 255.875; v.MinimumPointWidth = 0.125; }
   emit(GENX(3DSTATE_SF), v) { v.ViewportTransformEnable = true; }
   emit(GENX(3DSTATE_VIEWPORT_STATE_POINTERS_CC), v) { v.CCViewportPointer = cc_vp; }
   emit(GENX(3DSTATE_CC_STATE_POINTERS), v) { v.ColorCalcStatePointer = cc; v.ColorCalcStatePointerValid = true; }
   emit(GENX(3DSTATE_WM_DEPTH_STENCIL), x);
   emit(GENX(3DSTATE_CONSTANT_HS), x) { x.MOCS = MOCS; }
   emit(GENX(3DSTATE_CONSTANT_DS), x) { x.MOCS = MOCS; }
   emit(GENX(3DSTATE_CONSTANT_GS), x) { x.MOCS = MOCS; }
   block("INIT");

   /* how the picture drawn to lies: numbers of the viewport and the two blocks that point at it */
   plain(GENX(SF_CLIP_VIEWPORT), v) { v.ViewportMatrixElementm00 = 101; v.ViewportMatrixElementm11 = 102; v.ViewportMatrixElementm22 = 1; v.ViewportMatrixElementm30 = 103; v.ViewportMatrixElementm31 = 104;
      v.XMinClipGuardband = 105; v.XMaxClipGuardband = 106; v.YMinClipGuardband = 107; v.YMaxClipGuardband = 108; v.XMinViewPort = 0; v.XMaxViewPort = 109; v.YMinViewPort = 0; v.YMaxViewPort = 110; }
   const char *vn[] = { "IV_M00", "IV_M11", "IV_M30", "IV_M31", "IV_GX0", "IV_GX1", "IV_GY0", "IV_GY1", "IV_X1", "IV_Y1" };
   for (int i = 0; i < 10; i++) where(vn[i], fbits(101 + i));
   block("VIEW");
   emit(GENX(3DSTATE_VIEWPORT_STATE_POINTERS_SF_CLIP), v) { v.SFClipViewportPointer = S_ADDR; }
   where("IT_VIEW", S_ADDR);
   emit(GENX(3DSTATE_CONSTANT_VS), v) { v.MOCS = MOCS; v.ConstantBody.ReadLength[3] = 1; v.ConstantBody.Buffer[3] = S_ADDR + 0x1000; }
   where("IT_CONST", S_ADDR + 0x1000);
   emit(GENX(3DSTATE_BINDING_TABLE_POINTERS_VS), x);        /* constants take effect with this one */
   block("TARGET");

   /* between drawing into a picture and reading it */
   pipe(.RenderTargetCacheFlushEnable = true, .CommandStreamerStallEnable = true);
   pipe(.TextureCacheInvalidationEnable = true, .CommandStreamerStallEnable = true, .StallAtPixelScoreboard = true);
   block("SETTLE");

   /* the tables and constants of a draw */
   emit(GENX(3DSTATE_CONSTANT_PS), v) { v.MOCS = MOCS; v.ConstantBody.ReadLength[3] = 0x7a; v.ConstantBody.Buffer[3] = S_ADDR; }
   where("IU_CONST", S_ADDR); printf("const IU_LEN 2\n"); must(out[2] == 0x7a0000); out[2] = 0;       /* length of buffer 3: the upper half of word 2 */
   emit(GENX(3DSTATE_SAMPLER_STATE_POINTERS_PS), v) { v.PointertoPSSamplerState = S_ADDR + 0x1000; }
   where("IU_SAMP", S_ADDR + 0x1000);
   emit(GENX(3DSTATE_BINDING_TABLE_POINTERS_PS), v) { v.PointertoPSBindingTable = 0xa5a0; }
   where("IU_TABLE", 0xa5a0);
   block("USE");

   emit(GENX(3DPRIMITIVE), v) { v.VertexAccessType = SEQUENTIAL; v.PrimitiveTopologyType = _3DPRIM_TRISTRIP; v.VertexCountPerInstance = 4; v.InstanceCount = 0x11223344; v.StartInstanceLocation = 0x55667788; }
   where("ID_N", 0x11223344); where("ID_FIRST", 0x55667788);
   block("DRAW");

   pipe(.RenderTargetCacheFlushEnable = true, .DCFlushEnable = true, .DepthCacheFlushEnable = true, .CommandStreamerStallEnable = true);
   pipe(.CommandStreamerStallEnable = true, .RenderTargetCacheFlushEnable = true, .PostSyncOperation = WriteImmediateData, .Address = MARK, .ImmediateData = 0x77665544);
   where("IE_MARK", 0x77665544);
   emit(GENX(MI_BATCH_BUFFER_END), x);
   if (out_n & 1) grow(1);
   block("END");

   for (int over = 0; over < 2; over++) {
      emit(GENX(3DSTATE_BLEND_STATE_POINTERS), v) { v.BlendStatePointer = blend[over]; v.BlendStatePointerValid = true; }
      emit(GENX(3DSTATE_PS_BLEND), v) { v.HasWriteableRT = true; v.ColorBufferBlendEnable = over; v.SourceBlendFactor = v.SourceAlphaBlendFactor = BLENDFACTOR_ONE;
         v.DestinationBlendFactor = v.DestinationAlphaBlendFactor = over ? BLENDFACTOR_INV_SRC_ALPHA : BLENDFACTOR_ZERO; }
      block(over ? "BLEND1" : "BLEND0");
   }

   /* textures, by the numbers of gt_fmt */
   const unsigned fmt[] = { ISL_FORMAT_B8G8R8A8_UNORM, ISL_FORMAT_R8_UNORM, ISL_FORMAT_R32G32_FLOAT, ISL_FORMAT_R16G16B16A16_FLOAT };
   for (int i = 0; i < 4; i++) {
      plain(GENX(RENDER_SURFACE_STATE), s) { s.SurfaceType = SURFTYPE_2D; s.SurfaceFormat = fmt[i]; s.SurfaceVerticalAlignment = VALIGN_4; s.SurfaceHorizontalAlignment = HALIGN_4; s.TileMode = LINEAR; s.MOCS = MOCS;
         s.Width = 0; s.Height = 0; s.SurfacePitch = 0; s.SurfaceBaseAddress = S_ADDR;
         s.ShaderChannelSelectRed = SCS_RED; s.ShaderChannelSelectGreen = SCS_GREEN; s.ShaderChannelSelectBlue = SCS_BLUE; s.ShaderChannelSelectAlpha = SCS_ALPHA; }
      if (!i) where("IS_ADDR", S_ADDR);
      char b[16]; sprintf(b, "SURF%d", i); block(b);
   }

   /* the pixel shaders */
   for (int i = 1; i < n; i++) {
      nir_shader *fs = load(c, mem, argv[2], name[i], MESA_SHADER_FRAGMENT, consts[i]);
      struct brw_wm_prog_data *wp = rzalloc(mem, struct brw_wm_prog_data);
      wp->base.nr_params = consts[i] * 4; wp->base.param = rzalloc_array(mem, uint32_t, consts[i] * 4 + 1);
      struct brw_wm_prog_key k = { .nr_color_regions = 1, .color_outputs_valid = 1, .input_slots_valid = vp->base.vue_map.slots_valid };
      struct brw_compile_fs_params a = { .base = { .mem_ctx = mem, .nir = fs }, .key = &k, .prog_data = wp, .vue_map = &vp->base.vue_map, .allow_spilling = false, .max_polygons = 1 };
      code = brw_compile_fs(c, &a);
      if (!code) return fprintf(stderr, "%s: %s\n", name[i], a.base.error_str), 1;
      must(!wp->base.total_scratch && !wp->base.has_ubo_pull && !wp->uses_kill);
      kern[i] = place(code, wp->base.program_size, 64);
      if (dis) { fprintf(stderr, "== %s at %x\n", name[i], kern[i]); brw_disassemble_with_errors(&c->isa, code, 0, NULL, stderr); }
      fprintf(stderr, "%-8s %6u bytes, 8 wide %d, 16 wide %d, 32 wide %d, %u inputs\n", name[i], wp->base.program_size, wp->dispatch_8, wp->dispatch_16, wp->dispatch_32, wp->num_varying_inputs);
      emit(GENX(3DSTATE_WM), w) { w.BarycentricInterpolationMode = wm_prog_data_barycentric_modes(wp, 0); }
      emit(GENX(3DSTATE_PS), p) {
         p.SamplerCount = GFX_VER == 11 ? 0 : (samplers[i] + 3) / 4; p.BindingTableEntryCount = samplers[i] + 1; p.MaximumNumberofThreadsPerPSD = dev.max_threads_per_psd - 1;
         p.PushConstantEnable = consts[i] > 0; p.VectorMaskEnable = wp->uses_vmask; p.PositionXYOffsetSelect = POSOFFSET_NONE;
         intel_set_ps_dispatch_state(&p, &dev, wp, 1, 0);
         p.DispatchGRFStartRegisterForConstantSetupData0 = brw_wm_prog_data_dispatch_grf_start_reg(wp, p, 0);
         p.DispatchGRFStartRegisterForConstantSetupData1 = brw_wm_prog_data_dispatch_grf_start_reg(wp, p, 1);
         p.DispatchGRFStartRegisterForConstantSetupData2 = brw_wm_prog_data_dispatch_grf_start_reg(wp, p, 2);
         p.KernelStartPointer0 = kern[i] + brw_wm_prog_data_prog_offset(wp, p, 0);
         p.KernelStartPointer1 = kern[i] + brw_wm_prog_data_prog_offset(wp, p, 1);
         p.KernelStartPointer2 = kern[i] + brw_wm_prog_data_prog_offset(wp, p, 2);
      }
      emit(GENX(3DSTATE_PS_EXTRA), p) { p.PixelShaderValid = true; p.AttributeEnable = wp->num_varying_inputs > 0; }
      uint32_t first, length, varyings, prim = 0, flat;
      brw_compute_sbe_per_vertex_urb_read(&vp->base.vue_map, false, false, wp, &first, &length, &varyings, &prim, &flat);
      emit(GENX(3DSTATE_SBE), s) {
         s.AttributeSwizzleEnable = true; s.ConstantInterpolationEnable = flat; s.NumberofSFOutputAttributes = varyings;
         s.VertexURBEntryReadOffset = first; s.VertexURBEntryReadLength = length; s.ForceVertexURBEntryReadOffset = s.ForceVertexURBEntryReadLength = true;
         for (int j = 0; j < 32; j++) s.AttributeActiveComponentFormat[j] = ACF_XYZW;
      }
      emit(GENX(3DSTATE_SBE_SWIZ), s) {
         for (int j = 0; j < wp->urb_setup_attribs_count; j++) { int at = wp->urb_setup_attribs[j]; s.Attribute[wp->urb_setup[at]].SourceAttribute = vp->base.vue_map.varying_to_slot[at] - 2 * first; }
      }
      char b[16]; sprintf(b, "PS%d", i); block(b);
   }
   memcpy(out, heap, heap_n * 4); out_n = heap_n; must(heap_n < ARRAY_SIZE(out)); block("HEAP");
   return 0;
}
