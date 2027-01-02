#!/bin/sh
# Make gpu/intel/gen9.txt again. Only needed when gpu/shaders.py, gpu/logo.py or gpu/intel/recipe.c change; the result is in the repository.
# Use: gpu/intel/build.sh MESA_SOURCE     a Mesa 25.2 source tree, set up with: meson setup build -Dvulkan-drivers=intel -Dgallium-drivers= -Dtools=intel
set -e
cd "$(dirname "$0")/../.."
M=$1; D=$M/src/intel/compiler
cp gpu/intel/recipe.c "$D/neos_recipe.c"
grep -q neos_recipe "$D/meson.build" || cat >> "$D/meson.build" <<'X'

foreach v: ['90']
  executable('neos-recipe-' + v, ['neos_recipe.c', gen_xml_pack], include_directories: [inc_include, inc_src, inc_intel],
    c_args: [no_override_init_args, sse2_args, '-DGFX_VERx10=' + v],
    dependencies: [idep_nir, idep_mesautil, idep_intel_dev, idep_intel_compiler_brw, idep_genxml, idep_vtn, dep_thread], link_with: [libisl, libintel_common])
endforeach
X
ninja -C "$M/build" src/intel/compiler/neos-recipe-90 > /tmp/neos-recipe.log 2>&1 || { tail -30 /tmp/neos-recipe.log; exit 1; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
L=$(python3 gpu/intel/spv.py "$T")
"$M/build/src/intel/compiler/neos-recipe-90" ${PLATFORM:-0x1902} "$T" $L > "$T/gen9.txt"
cp "$T/gen9.txt" "${OUT:-gpu/intel/gen9.txt}"
