"""The glass strip with real soda, in Blender: the quality target for the live background.
   python3 strip.py bake RES FRAMES      simulate the soda (Mantaflow FLIP) into /tmp/bl/cache
   python3 strip.py still FRAME OUT W SPP
   python3 strip.py film A B DIR W SPP
World as in gpu/logo.py: x across the screen, y up, z towards the eye."""
import bpy, bmesh, sys, math, os
import numpy as np
from mathutils import Vector

CACHE = '/tmp/bl/cache'
CORE = .68
T0, T1 = -2.32, 2.32

def frame(t):
    c = np.stack([t + .26 * np.sin(3 * t), .34 * np.sin(2.1 * t + .6) + .09 * np.sin(4.3 * t + 1), .20 * np.cos(2.6 * t)], 1)
    d = np.stack([1 + .78 * np.cos(3 * t), .714 * np.cos(2.1 * t + .6) + .387 * np.cos(4.3 * t + 1), -.52 * np.sin(2.6 * t)], 1)
    D = d / np.linalg.norm(d, axis=1)[:, None]
    up = np.array([0, 0, 1.]) - D * D[:, 2:]; up /= np.linalg.norm(up, axis=1)[:, None]
    side = np.cross(D, up)
    tw = (t * 2.7 + .5)[:, None]
    A = side * np.cos(tw) + up * np.sin(tw); B = np.cross(D, A)
    r0 = .25 + .02 * np.sin(5 * t); r1 = np.full(len(t), .105)
    return c, D, A, B, r0, r1

def sweep(name, ta, tb, n, scale=1.0, grow=0.0, m=40, fill=None, flip=False):
    """a closed tube along the strip from ta to tb. fill: only the part of the cut under that height (-1..1 of the cut's own height)"""
    t = np.linspace(ta, tb, n); c, D, A, B, r0, r1 = frame(t)
    th = np.arange(m) / m * 2 * np.pi
    a = (r0 * scale + grow)[:, None] * np.cos(th)[None]; b = (r1 * scale + grow)[:, None] * np.sin(th)[None]
    p = c[:, None] + A[:, None] * a[..., None] + B[:, None] * b[..., None]
    if fill is not None:
        # level in each cut: the height in the world (y) that leaves the wanted share of the cut's height under it
        y = p[..., 1]; lo = y.min(1, keepdims=True); hi = y.max(1, keepdims=True); lev = lo + (hi - lo) * fill
        # squash what is above the level down onto it, along the up direction of the cut
        g = A[:, None, 1] * a + B[:, None, 1] * b                               # height above the middle
        ua = A[:, 1] * (r0 * scale + grow); ub = B[:, 1] * (r1 * scale + grow)
        un = np.sqrt(ua ** 2 + ub ** 2)[:, None]
        over = np.maximum(y - lev, 0)
        # move in the cut along its steepest direction
        ga = (A[:, 1] / np.maximum(A[:, 1] ** 2 + B[:, 1] ** 2, 1e-9))[:, None]; gb = (B[:, 1] / np.maximum(A[:, 1] ** 2 + B[:, 1] ** 2, 1e-9))[:, None]
        p = p - (A[:, None] * (ga * over)[..., None] + B[:, None] * (gb * over)[..., None])
    bm = bmesh.new()
    vs = [[bm.verts.new(p[i, j]) for j in range(m)] for i in range(n)]
    for i in range(n - 1):
        for j in range(m):
            k = (j + 1) % m
            f = (vs[i][j], vs[i][k], vs[i + 1][k], vs[i + 1][j])
            bm.faces.new(f[::-1] if flip else f)
    bm.faces.new(vs[0] if not flip else vs[0][::-1]); bm.faces.new(vs[-1][::-1] if not flip else vs[-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for q in me.polygons: q.use_smooth = True
    ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
    return ob

def join(name, obs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]; bpy.ops.object.join(); obs[0].name = name
    return obs[0]

def shell(name, s_in, g_in, s_out, g_out, n=700):
    """glass: a closed wall between an inner and an outer tube"""
    return join(name, [sweep(name, T0, T1, n, s_out, g_out), sweep(name + 'i', T0 + .02, T1 - .02, n, s_in, g_in, flip=True)])

def fluid(ob, kind):
    m = ob.modifiers.new('fluid', 'FLUID'); m.fluid_type = kind; return m

def build(res=160, frames=120):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene; sc.frame_start = 1; sc.frame_end = frames; sc.render.fps = 30
    sc.gravity = (0, -9.81, 0)
    # what stops the soda: a fat wall, its inside a little wider than the glass we see, so the soda reaches into the glass and no gap of air shows
    wall = shell('wall', CORE, .010, 1.0, .09)
    e = fluid(wall, 'EFFECTOR').effector_settings; e.effector_type = 'COLLISION'; e.surface_distance = 0.0; e.use_plane_init = False
    wall.hide_render = True
    # the soda that is there at the start: every cut a little over half full
    first = sweep('first', T0 + .06, T1 - .06, 500, CORE, .004, fill=.55)
    f = fluid(first, 'FLOW').flow_settings; f.flow_type = 'LIQUID'; f.flow_behavior = 'GEOMETRY'
    first.hide_render = True
    # the pump: soda comes in at the left end, off the screen, and leaves at the right end
    pump = sweep('pump', T0 + .06, T0 + .16, 8, CORE, .0, fill=.75)
    f = fluid(pump, 'FLOW').flow_settings; f.flow_type = 'LIQUID'; f.flow_behavior = 'INFLOW'
    c, D, *_ = frame(np.array([T0 + .1])); f.use_initial_velocity = True; f.velocity_coord = tuple(D[0] * 1.4)
    pump.hide_render = True
    drain = sweep('drain', T1 - .14, T1 - .06, 8, CORE, .0)
    f = fluid(drain, 'FLOW').flow_settings; f.flow_type = 'LIQUID'; f.flow_behavior = 'OUTFLOW'
    drain.hide_render = True
    # the room of the simulation
    bpy.ops.mesh.primitive_cube_add(size=1); dom = bpy.context.object; dom.name = 'soda'
    dom.scale = (5.3, 1.7, 1.2)
    bpy.ops.object.transform_apply(scale=True)
    d = fluid(dom, 'DOMAIN').domain_settings
    d.domain_type = 'LIQUID'; d.resolution_max = res; d.use_mesh = True; d.mesh_scale = 2
    d.use_adaptive_timesteps = True; d.cfl_condition = 3; d.timesteps_min = 1; d.timesteps_max = 6
    d.cache_type = 'ALL'; d.cache_directory = CACHE; d.cache_frame_start = 1; d.cache_frame_end = frames
    d.particle_radius = 1.2; d.mesh_particle_radius = 2.0; d.mesh_smoothen_pos = 2; d.mesh_smoothen_neg = 2
    d.use_viscosity = False; d.time_scale = .55
    d.use_collision_border_front = d.use_collision_border_back = d.use_collision_border_left = d.use_collision_border_right = True
    d.cache_data_format = 'OPENVDB' if 'OPENVDB' in [x.identifier for x in d.bl_rna.properties['cache_data_format'].enum_items] else d.cache_data_format
    return sc, dom

def bake(res, frames):
    sc, dom = build(res, frames)
    bpy.context.view_layer.objects.active = dom; dom.select_set(True)
    os.makedirs(CACHE, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath='/tmp/bl/strip.blend')
    print(bpy.ops.fluid.bake_all())
    bpy.ops.wm.save_as_mainfile(filepath='/tmp/bl/strip.blend')

def mat(name, nodes_fn):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear(); nodes_fn(nt); return m

def glassmat(nt):
    o = nt.nodes.new('ShaderNodeOutputMaterial'); g = nt.nodes.new('ShaderNodeBsdfGlass')
    g.inputs['IOR'].default_value = 1.5; g.inputs['Roughness'].default_value = 0; g.inputs['Color'].default_value = (1, 1, 1, 1)
    v = nt.nodes.new('ShaderNodeVolumeAbsorption'); v.inputs['Color'].default_value = (.95, .86, .86, 1); v.inputs['Density'].default_value = 1.0
    nt.links.new(g.outputs[0], o.inputs['Surface']); nt.links.new(v.outputs[0], o.inputs['Volume'])

def sodamat(nt):
    o = nt.nodes.new('ShaderNodeOutputMaterial'); g = nt.nodes.new('ShaderNodeBsdfGlass')
    g.inputs['IOR'].default_value = 1.34; g.inputs['Roughness'].default_value = 0
    v = nt.nodes.new('ShaderNodeVolumeAbsorption'); v.inputs['Color'].default_value = (1.0, .50, .46, 1); v.inputs['Density'].default_value = 1.0
    nt.links.new(g.outputs[0], o.inputs['Surface']); nt.links.new(v.outputs[0], o.inputs['Volume'])

def look(w, spp):
    bpy.ops.wm.open_mainfile(filepath='/tmp/bl/strip.blend')
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'
    cy = sc.cycles; cy.samples = spp; cy.use_denoising = True; cy.max_bounces = 16; cy.transmission_bounces = 16; cy.glossy_bounces = 8
    cy.caustics_refractive = True; cy.caustics_reflective = False; cy.use_adaptive_sampling = True; cy.adaptive_threshold = .03
    sc.render.resolution_x = w; sc.render.resolution_y = w * 9 // 16; sc.render.resolution_percentage = 100
    sc.render.threads_mode = 'FIXED'; sc.render.threads = 4
    sc.view_settings.view_transform = 'Standard'
    glass = shell('glass', CORE, 0.0, 1.0, 0.0)
    glass.data.materials.append(mat('glass', glassmat))
    dom = bpy.data.objects['soda']; dom.data.materials.clear(); dom.data.materials.append(mat('sodam', sodamat))
    cam = bpy.data.cameras.new('cam'); cam.sensor_fit = 'VERTICAL'; cam.angle_y = 2 * math.atan(.1); cam.clip_end = 100
    co = bpy.data.objects.new('cam', cam); co.location = (0, 0, 10.3); sc.collection.objects.link(co); sc.camera = co
    # the pale room: a soft warm wall all round, a big soft lamp up left towards the eye, a weaker one right
    wd = bpy.data.worlds.new('room'); sc.world = wd; wd.use_nodes = True
    nt = wd.node_tree; bg = nt.nodes['Background']
    tc = nt.nodes.new('ShaderNodeTexCoord'); sx = nt.nodes.new('ShaderNodeSeparateXYZ'); ramp = nt.nodes.new('ShaderNodeValToRGB')
    mp = nt.nodes.new('ShaderNodeMapRange'); mp.inputs[1].default_value = -1; mp.inputs[2].default_value = 1
    nt.links.new(tc.outputs['Generated'], sx.inputs[0]); nt.links.new(sx.outputs['Y'], mp.inputs[0]); nt.links.new(mp.outputs[0], ramp.inputs[0])
    ramp.color_ramp.elements[0].color = (.86, .62, .60, 1); ramp.color_ramp.elements[1].color = (1.0, .93, .91, 1)
    nt.links.new(ramp.outputs[0], bg.inputs['Color']); bg.inputs['Strength'].default_value = 1.0
    for loc, size, power in (((-2.5, 3.2, 4.0), 3.0, 260), ((3.5, 1.0, 3.0), 2.0, 90), ((0, -2.5, 2.0), 4.0, 40)):
        l = bpy.data.lights.new('l', 'AREA'); l.size = size; l.energy = power; l.color = (1, .97, .95)
        lo = bpy.data.objects.new('l', l); lo.location = loc; sc.collection.objects.link(lo)
        lo.rotation_euler = (Vector((0, 0, 0)) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    # the wall behind, far enough to stay soft
    bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, -2.5)); back = bpy.context.object
    def backm(nt):
        o = nt.nodes.new('ShaderNodeOutputMaterial'); b = nt.nodes.new('ShaderNodeBsdfDiffuse'); b.inputs['Color'].default_value = (.93, .78, .76, 1)
        nt.links.new(b.outputs[0], o.inputs['Surface'])
    back.data.materials.append(mat('back', backm))
    return sc

if __name__ == '__main__':
    a = sys.argv[1:]
    if a[0] == 'bake': bake(int(a[1]), int(a[2]))
    if a[0] == 'still':
        sc = look(int(a[3]), int(a[4])); sc.frame_set(int(a[1])); sc.render.filepath = a[2]; bpy.ops.render.render(write_still=True)
    if a[0] == 'film':
        sc = look(int(a[4]), int(a[5])); sc.render.image_settings.file_format = 'JPEG'; sc.render.image_settings.quality = 95
        for f in range(int(a[1]), int(a[2]) + 1):
            out = '%s/%04d.jpg' % (a[3], f)
            if os.path.exists(out): continue
            sc.frame_set(f); sc.render.filepath = out; bpy.ops.render.render(write_still=True)
