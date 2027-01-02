#!/bin/sh
# Make gpu/amd/renoir.txt again. Only needed when gpu/shaders.py, gpu/logo.py or gpu/amd/recipe.c change; the result is in the repository.
# Use: gpu/amd/build.sh MESA_SOURCE     a Mesa 25.2.8 source tree with gpu/amd/mesa.patch applied (patch -p1), set up with:
#   meson setup build-amd -Dbuildtype=release -Dvulkan-drivers=amd -Dgallium-drivers= -Dplatforms= -Dglx=disabled -Degl=disabled -Dgbm=disabled
# The patch lets Mesa's driver pretend to have a Renoir chip and write down what it would have sent.
set -e
cd "$(dirname "$0")/../.."
M=$1
ninja -C "$M/build-amd" src/amd/vulkan/libvulkan_radeon.so > /tmp/neos-recipe.log 2>&1 || { tail -30 /tmp/neos-recipe.log; exit 1; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
cc -O1 -o "$T/recipe" -I"$M/include" gpu/amd/recipe.c -ldl
L=$(python3 gpu/intel/spv.py "$T")
for s in "small 64 48" "large 1920 1080"; do set -- $s
  NEOS_BASE=0xf400000000 RADV_FORCE_FAMILY=renoir NEOS_DUMP="$T/$1" "$T/recipe" "$M/build-amd/src/amd/vulkan/libvulkan_radeon.so" "$T" "$2" "$3" $L
done
python3 gpu/amd/pick.py "$M/src/amd/registers/gfx9.json" "$T/small" "$T/large" renoir > "$T/out"
cp "$T/out" "${OUT:-gpu/amd/renoir.txt}"
