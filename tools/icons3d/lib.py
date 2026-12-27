import bpy, math, sys
from mathutils import Vector
D = bpy.data

def hexc(h):
    h = h.lstrip('#'); r, g, b = [int(h[i:i+2], 16) / 255 for i in (0, 2, 4)]
    f = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (f(r), f(g), f(b), 1)

_m = {}
def mat(h, rough=0.38, coat=0.35, sss=0.12, emit=0.0, metal=0.0):
    k = (h, rough, coat, sss, emit, metal)
    if k in _m: return _m[k]
    m = D.materials.new(h); m.use_nodes = True
    p = m.node_tree.nodes['Principled BSDF']; c = hexc(h)
    p.inputs['Base Color'].default_value = c
    p.inputs['Roughness'].default_value = rough
    p.inputs['Metallic'].default_value = metal
    for n, v in (('Coat Weight', coat), ('Coat Roughness', 0.12), ('Subsurface Weight', sss), ('Subsurface Scale', 0.08), ('Emission Strength', emit)):
        if n in p.inputs: p.inputs[n].default_value = v
    if emit and 'Emission Color' in p.inputs: p.inputs['Emission Color'].default_value = c
    if 'Subsurface Radius' in p.inputs: p.inputs['Subsurface Radius'].default_value = (1, 0.6, 0.5)
    _m[k] = m; return m

def _fin(o, m, bevel=0, seg=6, rot=None):
    if rot: o.rotation_euler = [math.radians(a) for a in rot]
    o.data.materials.append(m)
    if bevel and o.type == 'MESH':
        b = o.modifiers.new('b', 'BEVEL'); b.width = bevel; b.segments = seg; b.limit_method = 'ANGLE'; b.angle_limit = math.radians(40)
    if o.type == 'MESH':
        for p in o.data.polygons: p.use_smooth = True
    return o

def rbox(x, y, z, sx, sy, sz, r, m, rot=None):
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, y, z))
    o = bpy.context.object; o.scale = (sx, sy, sz)
    bpy.ops.object.transform_apply(scale=True)
    return _fin(o, m, min(r, min(sx, sy, sz) * 0.49), 8, rot)

def cyl(x, y, z, r, d, m, rot=(90, 0, 0), bevel=0.04, verts=64, r2=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=d, location=(x, y, z))
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r2, depth=d, location=(x, y, z))
    o = _fin(bpy.context.object, m, bevel, 6, rot)
    if verts < 16:
        for p in o.data.polygons: p.use_smooth = False
    return o

def ball(x, y, z, r, m, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=32, radius=r, location=(x, y, z))
    o = _fin(bpy.context.object, m); o.scale = scale; return o

def torus(x, y, z, R, r, m, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, major_segments=96, minor_segments=16, location=(x, y, z))
    return _fin(bpy.context.object, m, 0, 0, rot)

def chaikin(pts, n=2):
    for _ in range(n):
        q = []
        for i in range(len(pts)):
            a, b = pts[i], pts[(i + 1) % len(pts)]
            q.append((a[0] * .75 + b[0] * .25, a[1] * .75 + b[1] * .25))
            q.append((a[0] * .25 + b[0] * .75, a[1] * .25 + b[1] * .75))
        pts = q
    return pts

def shape(polys, depth, bevel, m, x=0, y=0, z=0, rot=(90, 0, 0), smooth=0, scale=1):
    """2D outline(s) in the icon plane, pushed out and rounded. Extra outlines cut holes."""
    c = D.curves.new('s', 'CURVE'); c.dimensions = '2D'; c.fill_mode = 'BOTH'
    c.extrude = depth / 2; c.bevel_depth = bevel; c.bevel_resolution = 6
    for pts in polys:
        if smooth: pts = fillet(pts, {1: .07, 2: .16}.get(smooth, smooth))
        s = c.splines.new('POLY'); s.points.add(len(pts) - 1); s.use_cyclic_u = True
        for p, (u, v) in zip(s.points, pts): p.co = (u, v, 0, 1)
    o = D.objects.new('s', c); bpy.context.collection.objects.link(o)
    o.location = (x, y, z); o.scale = (scale,) * 3
    return _fin(o, m, rot=rot)

def circle(r, n=64, cx=0, cz=0):
    return [(cx + r * math.cos(2 * math.pi * i / n), cz + r * math.sin(2 * math.pi * i / n)) for i in range(n)]

def rrect(w, h, r, cx=0, cz=0, n=8):
    pts = []
    for (sx, sz, a0) in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            pts.append((cx + sx * (w / 2 - r) + r * math.cos(a), cz + sz * (h / 2 - r) + r * math.sin(a)))
    return pts

def group(objs, rot=None, loc=None, scale=None):
    e = D.objects.new('g', None); bpy.context.collection.objects.link(e)
    for o in objs: o.parent = e
    if rot: e.rotation_euler = [math.radians(a) for a in rot]
    if loc: e.location = loc
    if scale: e.scale = (scale,) * 3
    return e

def setup(res=512, samples=96):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _m.clear()
    s = bpy.context.scene
    s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.cycles.samples = samples
    s.cycles.use_denoising = True; s.render.film_transparent = True
    s.render.resolution_x = s.render.resolution_y = res
    s.render.image_settings.file_format = 'PNG'; s.render.image_settings.color_mode = 'RGBA'
    s.view_settings.view_transform = 'Standard'; s.view_settings.look = 'None'
    s.cycles.max_bounces = 6; s.render.threads_mode = 'AUTO'
    w = D.worlds.new('w'); s.world = w; w.use_nodes = True
    bg = w.node_tree.nodes['Background']; bg.inputs[0].default_value = (1, .96, .95, 1); bg.inputs[1].default_value = 0.38
    cam = D.cameras.new('c'); cam.type = 'ORTHO'; cam.ortho_scale = 2.75
    co = D.objects.new('c', cam); s.collection.objects.link(co); s.camera = co
    az, el, dist = math.radians(-24), math.radians(20), 10
    co.location = (dist * math.sin(az) * math.cos(el), -dist * math.cos(az) * math.cos(el), dist * math.sin(el))
    co.rotation_euler = (Vector((0, 0, 0)) - co.location).to_track_quat('-Z', 'Y').to_euler()
    def light(loc, size, power, col=(1, 1, 1)):
        l = D.lights.new('l', 'AREA'); l.size = size; l.energy = power; l.color = col
        o = D.objects.new('l', l); s.collection.objects.link(o); o.location = loc
        o.rotation_euler = (Vector((0, 0, 0)) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    light((-4, -5, 6), 6, 520)                     # key, upper left
    light((5, -4, 1), 5, 160, (1, .9, .92))        # warm rose fill, the Soda Fluid tint
    light((2, 5, 4), 4, 350, (.92, .95, 1))        # cool rim from behind
    return s

def render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)

def tube(pts, r, m, y=0, caps=True, cyclic=False):
    """A round stroke through points in the icon plane."""
    c = D.curves.new('t', 'CURVE'); c.dimensions = '3D'; c.bevel_depth = r; c.bevel_resolution = 6; c.use_fill_caps = True
    s = c.splines.new('POLY'); s.points.add(len(pts) - 1); s.use_cyclic_u = cyclic
    for p, (u, v) in zip(s.points, pts): p.co = (u, y, v, 1)
    o = D.objects.new('t', c); bpy.context.collection.objects.link(o); o.data.materials.append(m)
    out = [o]
    if caps and not cyclic:
        for (u, v) in (pts[0], pts[-1]): out.append(ball(u, y, v, r, m))
    return out

def arc(cx, cz, r, a0, a1, n=32):
    return [(cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cz + r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]

def fillet(pts, r, n=6):
    """Round each corner of an outline by a fixed radius."""
    out = []; N = len(pts)
    for i in range(N):
        a, b, c = pts[i - 1], pts[i], pts[(i + 1) % N]
        def toward(p, q):
            d = math.hypot(q[0] - p[0], q[1] - p[1]) or 1e-9; k = min(r, d * .45) / d
            return (p[0] + (q[0] - p[0]) * k, p[1] + (q[1] - p[1]) * k)
        p0, p1 = toward(b, a), toward(b, c)
        for j in range(n + 1):
            t = j / n; u = 1 - t
            out.append((u * u * p0[0] + 2 * u * t * b[0] + t * t * p1[0], u * u * p0[1] + 2 * u * t * b[1] + t * t * p1[1]))
    return out
