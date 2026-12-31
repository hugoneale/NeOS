"""renders the solver's soda in the glass strip with Cycles: python3 render.py SIMDIR OUTDIR W SPP A B [STEP]"""
import bpy, sys, os, math
import numpy as np
from scipy import ndimage
from skimage import measure
from mathutils import Vector
sys.path.insert(0, '/tmp/bl'); sys.argv = sys.argv[:1] + sys.argv[1:]
import strip
SIM, OUT, W, SPP, FA, FB = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5]), int(sys.argv[6])
STEP = int(sys.argv[7]) if len(sys.argv) > 7 else 1
NIGHT = bool(os.environ.get('NIGHT')); BACK = float(os.environ.get('BACK', '60'))

with open('/tmp/bl/geo.bin', 'rb') as f:
    N = np.fromfile(f, np.int32, 3); H, OX, OY, OZ = np.fromfile(f, np.float32, 4); phs = np.fromfile(f, np.float32, N.prod()).reshape(N[2], N[1], N[0])
clip = np.clip((-phs + 1.2 * H) / (1.6 * H), 0, 1) * 255                                 # the soda reaches half a cell into the glass, so no skin of air shows between

def setmesh(ob, v, f):
    me = bpy.data.meshes.new(ob.name); me.vertices.add(len(v)); me.vertices.foreach_set('co', v.ravel())
    me.loops.add(f.size); me.loops.foreach_set('vertex_index', f.ravel()); me.polygons.add(len(f))
    me.polygons.foreach_set('loop_start', np.arange(len(f)) * 3); me.polygons.foreach_set('loop_total', np.full(len(f), 3))
    me.polygons.foreach_set('use_smooth', np.ones(len(f), bool)); me.update()
    old = ob.data; mats = list(old.materials); ob.data = me
    for m in mats: me.materials.append(m)
    bpy.data.meshes.remove(old)

def soda(fr):
    a = np.fromfile('%s/f%04d.bin' % (SIM, fr), np.uint8).reshape(N[2], N[1], N[0]).astype(np.float32)
    a = ndimage.gaussian_filter(a, 1.5); a = ndimage.gaussian_filter(np.minimum(a, clip), .8)
    v, f, _, _ = measure.marching_cubes(a, 100.0)
    return np.stack([OX + (v[:, 2] + .5) * H, OY + (v[:, 1] + .5) * H, OZ + (v[:, 0] + .5) * H], 1).astype(np.float32), f[:, ::-1].astype(np.int32)

def ico():
    import bmesh
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0); bm.verts.ensure_lookup_table()
    v = np.array([q.co[:] for q in bm.verts], np.float32); f = np.array([[q.index for q in p.verts] for p in bm.faces], np.int32); bm.free(); return v, f
IV, IF = ico()

def bubbles(fr):
    vs, fs = [], []; n = 0
    for l in open('%s/b%04d.txt' % (SIM, fr)):
        q = [float(x) for x in l.split()]; p = np.array(q[1:4]); r = q[4]; vel = np.array(q[5:8]); sp = np.linalg.norm(vel)
        # a rising bubble is pressed flat across its way, the more the larger it is (a sphere when small)
        flat = 1 + min(.6, 900 * r * r * sp * 4)
        d = vel / sp if sp > 1e-4 else np.array([0, 1., 0])
        v = IV * r * flat ** (1 / 3); along = (v @ d)[:, None] * d; v = v - along + along / flat ** 1.0
        vs.append(v + p); fs.append(IF + n); n += len(IV)
    if not vs: return np.zeros((3, 3), np.float32), np.array([[0, 1, 2]], np.int32)
    return np.concatenate(vs).astype(np.float32), np.concatenate(fs)

def gasmat(nt):
    o = nt.nodes.new('ShaderNodeOutputMaterial'); g = nt.nodes.new('ShaderNodeBsdfGlass')
    g.inputs['IOR'].default_value = 1 / 1.34; g.inputs['Roughness'].default_value = 0
    nt.links.new(g.outputs[0], o.inputs['Surface'])

def scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'
    cy = sc.cycles; cy.samples = SPP; cy.use_denoising = True; cy.max_bounces = 40; cy.transmission_bounces = 40; cy.glossy_bounces = 24; cy.diffuse_bounces = 2
    cy.caustics_refractive = False; cy.caustics_reflective = False; cy.use_adaptive_sampling = True; cy.adaptive_threshold = .02; cy.blur_glossy = .5
    sc.render.resolution_x = W; sc.render.resolution_y = W * 9 // 16; sc.render.threads_mode = 'FIXED'; sc.render.threads = 4
    sc.view_settings.view_transform = 'Standard'; sc.view_settings.look = 'None'
    glass = strip.shell('glass', strip.CORE, 0.0, 1.0, 0.0, n=900); glass.data.materials.append(strip.mat('glass', strip.glassmat))
    obs = {}
    for name, m in (('soda', strip.mat('sodam', strip.sodamat)), ('gas', strip.mat('gasm', gasmat))):
        me = bpy.data.meshes.new(name); me.materials.append(m); ob = bpy.data.objects.new(name, me); sc.collection.objects.link(ob); obs[name] = ob
    cam = bpy.data.cameras.new('cam'); cam.sensor_fit = 'VERTICAL'; cam.angle_y = 2 * math.atan(.1); cam.clip_end = 100
    co = bpy.data.objects.new('cam', cam); co.location = (0, 0, 10.3); sc.collection.objects.link(co); sc.camera = co
    wd = bpy.data.worlds.new('room'); sc.world = wd; wd.use_nodes = True; nt = wd.node_tree; bg = nt.nodes['Background']
    geo = nt.nodes.new('ShaderNodeNewGeometry'); sx = nt.nodes.new('ShaderNodeSeparateXYZ'); ramp = nt.nodes.new('ShaderNodeValToRGB')
    mp = nt.nodes.new('ShaderNodeMapRange'); mp.inputs[1].default_value = -1; mp.inputs[2].default_value = 1
    nt.links.new(geo.outputs['Incoming'], sx.inputs[0]); nt.links.new(sx.outputs['Y'], mp.inputs[0]); nt.links.new(mp.outputs[0], ramp.inputs[0])
    ramp.color_ramp.elements[0].color = (.80, .56, .54, 1); ramp.color_ramp.elements[1].color = (1.0, .93, .91, 1)
    if NIGHT:                                                                   # the same room at night: a dark wall, cool white lamps
        ramp.color_ramp.elements[0].color = (.010, .007, .009, 1); ramp.color_ramp.elements[1].color = (.045, .032, .040, 1)
    nt.links.new(ramp.outputs[0], bg.inputs['Color']); bg.inputs['Strength'].default_value = .62
    for loc, size, power in (((-2.5, 3.2, 4.0), 3.0, 120), ((3.5, 1.0, 3.0), 2.0, 45), ((0, -2.5, 2.0), 4.0, 14)):
        l = bpy.data.lights.new('l', 'AREA'); l.size = size; l.energy = power; l.color = (.925, .957, 1.0) if NIGHT else (1, .97, .95)
        lo = bpy.data.objects.new('l', l); lo.location = loc; sc.collection.objects.link(lo)
        lo.rotation_euler = (Vector((0, 0, 0)) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    if NIGHT:
        # a long soft lamp behind the strip, which the eye sees only through the glass: it is what makes the soda glow
        l = bpy.data.lights.new('behind', 'AREA'); l.shape = 'RECTANGLE'; l.size = 5.2; l.size_y = 1.5; l.energy = BACK; l.color = (1.0, .96, .93)
        lo = bpy.data.objects.new('behind', l); lo.location = (0, 0, -1.6); sc.collection.objects.link(lo); lo.visible_camera = False
        lo.rotation_euler = (math.pi, 0, 0)
    bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, -2.2)); back = bpy.context.object
    def backm(nt):
        o = nt.nodes.new('ShaderNodeOutputMaterial'); b = nt.nodes.new('ShaderNodeBsdfDiffuse'); b.inputs['Color'].default_value = (.030, .021, .026, 1) if NIGHT else (.93, .74, .72, 1)
        nt.links.new(b.outputs[0], o.inputs['Surface'])
    back.data.materials.append(strip.mat('back', backm))
    return sc, obs

sc, obs = scene(); os.makedirs(OUT, exist_ok=True)
sc.render.image_settings.file_format = 'PNG'
for fr in range(FA, FB + 1, STEP):
    out = '%s/%04d.png' % (OUT, fr)
    if os.path.exists(out): continue
    setmesh(obs['soda'], *soda(fr)); setmesh(obs['gas'], *bubbles(fr))
    sc.render.filepath = out; bpy.ops.render.render(write_still=True)
