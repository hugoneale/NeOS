#!/usr/bin/env python3
"""The desktop's shaders as SPIR-V files in a folder, for gpu/intel/recipe.c; prints name:constants:textures of each. Needs glslangValidator.
trace, flow and lamp drew the old lava lamp and are not used by gpu/exec.p any more, so they are left out (gpu/intel.p draws nothing for them)."""
import os, subprocess, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from shaders import SHADERS
from shader_ir import glsl
SKIP = ('trace', 'flow', 'lamp')
def use(): return [(i, n, s) for i, (n, s) in enumerate(SHADERS) if n not in SKIP]
if __name__ == '__main__':
    for i, n, s in use():
        f = '%s/%s.%s' % (sys.argv[1], n, 'vert' if s.stage == 'vs' else 'frag')
        open(f, 'w').write(glsl(s))
        subprocess.run(['glslangValidator', '-V', '--quiet', f, '-o', '%s/%s.spv' % (sys.argv[1], n)], check=True, stdout=sys.stderr)
        print('%s:%d:%d' % (n, s.used_consts, s.samplers))
