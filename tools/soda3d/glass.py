"""the still glass strip, path traced three ways for the live background: python3 glass.py OUTDIR [SPP]
   E  the strip with air in it        Fc  full of clear soda        Fk  full of soda that lets no light through (what reaches
   the eye without passing through soda)        B  the room alone.   1920 x 1080, as the screen."""
import sys, os
out = sys.argv[1]; spp = sys.argv[2] if len(sys.argv) > 2 else '64'
sys.argv = ['render.py', 'none', out, '1920', spp, '1', '0']
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, render, strip
sc, obs = render.sc, render.obs
full = strip.sweep('full', strip.T0 + .03, strip.T1 - .03, 900, strip.CORE, .004)
def mat(color, density):
    def f(nt):
        o = nt.nodes.new('ShaderNodeOutputMaterial'); g = nt.nodes.new('ShaderNodeBsdfGlass'); g.inputs['IOR'].default_value = 1.34; g.inputs['Roughness'].default_value = 0
        nt.links.new(g.outputs[0], o.inputs['Surface'])
        if density:
            v = nt.nodes.new('ShaderNodeVolumeAbsorption'); v.inputs['Color'].default_value = color; v.inputs['Density'].default_value = density; nt.links.new(v.outputs[0], o.inputs['Volume'])
    return strip.mat('m', f)
clear, black = mat(None, 0), mat((0, 0, 0, 1), 400.0)
glass = bpy.data.objects['glass']
for name, show_glass, m in (('B', False, None), ('E', True, None), ('Fc', True, clear), ('Fk', True, black)):
    glass.hide_render = not show_glass; full.hide_render = m is None
    if m: full.data.materials.clear(); full.data.materials.append(m)
    for o in obs.values(): o.hide_render = True
    sc.render.filepath = '%s/%s.png' % (out, name); bpy.ops.render.render(write_still=True)
