"""The two pictures people see most, VEGA's star and the Browser's globe, built as soft inflated bodies."""
import math, numpy as np, bpy
from lib import *
from icons import P, W
def M(c, **k): return mat(c, **k)
def fade(stops, rough=.24, coat=.8, soft=.1, lo=(-.8, -.8), hi=(.8, .8), emit=0):
    """a glossy colour that runs from one corner (x, z) to the other"""
    m = bpy.data.materials.new('fade'); m.use_nodes = True; n, l = m.node_tree.nodes, m.node_tree.links
    p = n['Principled BSDF']; g = n.new('ShaderNodeTexCoord'); v = n.new('ShaderNodeVectorMath'); v.operation = 'DOT_PRODUCT'
    d = (hi[0] - lo[0], hi[1] - lo[1]); q = d[0] ** 2 + d[1] ** 2
    v.inputs[1].default_value = (d[0] / q, 0, d[1] / q); a = n.new('ShaderNodeMath'); a.operation = 'ADD'; a.inputs[1].default_value = -(lo[0] * d[0] + lo[1] * d[1]) / q
    r = n.new('ShaderNodeValToRGB'); e = r.color_ramp; e.interpolation = 'EASE'
    while len(e.elements) < len(stops): e.elements.new(.5)
    for el, (t, c) in zip(e.elements, stops): el.position = t; el.color = hexc(c)
    l.new(g.outputs['Object'], v.inputs[0]); l.new(v.outputs['Value'], a.inputs[0]); l.new(a.outputs[0], r.inputs[0]); l.new(r.outputs[0], p.inputs['Base Color'])
    for k, x in (('Roughness', rough), ('Coat Weight', coat), ('Coat Roughness', soft), ('Subsurface Weight', .1), ('Subsurface Scale', .08)): p.inputs[k].default_value = x
    if emit: l.new(r.outputs[0], p.inputs['Emission Color']); p.inputs['Emission Strength'].default_value = emit
    return m
def star_r(n=360, waist=.58, tip=6):
    """how far a four-pointed star reaches in each direction. waist: how deep the sides curve in; tip: how round the points are, in degrees"""
    t = np.radians(np.arange(n) * 360 / n); r = (np.abs(np.cos(t)) ** waist + np.abs(np.sin(t)) ** waist) ** (-1 / waist)
    d = np.arange(n); d = np.minimum(d, n - d); g = np.exp(-.5 * (d * 360 / n / tip) ** 2); g /= g.sum()
    r = np.real(np.fft.ifft(np.fft.fft(r) * np.fft.fft(g))); return list(r / r.max())
_sr = {}
def star(r, thick, m, x=0, y=0, z=0, rot=0, waist=.58, tip=6):
    key = (waist, tip); R = _sr.setdefault(key, star_r(waist=waist, tip=tip)); n, K = len(R), 40
    vs, fs = [], []
    for s in (-1, 1):
        base = len(vs); vs.append((0, s * thick, 0))
        for k in range(1, K + 1):
            p = math.sin(k / K * math.pi / 2)
            for i in range(n):
                a = 2 * math.pi * i / n; q = R[i] * p
                # thick in the middle, and over each arm a round back that thins toward the tip
                h = thick * math.sqrt(max(0, 1 - p * p)) * (.42 + .58 * (1 - q * q) ** 1.5)
                vs.append((r * q * math.cos(a), s * h, r * q * math.sin(a)))
        for i in range(n): f = (base, base + 1 + i, base + 1 + (i + 1) % n); fs.append(f if s > 0 else f[::-1])
        for k in range(K - 1):
            for i in range(n):
                j = (i + 1) % n; a0 = base + 1 + k * n; f = (a0 + i, a0 + n + i, a0 + n + j, a0 + j); fs.append(f if s > 0 else f[::-1])
    me = bpy.data.meshes.new('star'); me.from_pydata(vs, [], fs); me.validate()
    o = bpy.data.objects.new('star', me); bpy.context.collection.objects.link(o); o.data.materials.append(m)
    bpy.context.view_layer.objects.active = o; o.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.remove_doubles(threshold=.0005); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT')
    for p in me.polygons: p.use_smooth = True
    o.location = (x, y, z); o.rotation_euler = (0, math.radians(rot), 0); return o
# land as round caps (longitude seen from the front, latitude, radius in degrees)
LAND = [(-52, 46, 21), (-36, 30, 15), (-66, 30, 14), (-40, 12, 8), (-22, -10, 15), (-16, -30, 13), (-10, -46, 8),
        (34, 52, 17), (56, 44, 20), (82, 50, 22), (30, 14, 17), (44, 0, 15), (40, -18, 11), (104, 30, 18), (112, -26, 15), (160, 40, 20), (190, 5, 17), (230, -20, 18), (255, 30, 15), (8, 74, 12)]
def globe(r, sea, land, spin=0, high=.055, x=0, y=0, z=0):
    s = ball(0, 0, 0, r, sea)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=288, ring_count=144, radius=1); o = bpy.context.object; me = o.data
    v = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', v); v = v.reshape(-1, 3); v /= np.linalg.norm(v, axis=1)[:, None]
    f = np.zeros(len(v))
    for lo, la, rad in LAND:
        a, b = math.radians(lo - 90), math.radians(la); c = np.array([math.cos(b) * math.cos(a), math.cos(b) * math.sin(a), math.sin(b)])
        d = np.degrees(np.arccos(np.clip(v @ c, -1, 1))) / rad; f += np.exp(-2.2 * d * d)
    t = np.clip((f - .17) / .3, 0, 1); t = np.sqrt(1 - (1 - t) ** 2)                # a round shore, then flat
    me.vertices.foreach_set('co', (v * (r - .02 + (high + .02) * t)[:, None]).ravel()); o.data.materials.append(land)
    for p in me.polygons: p.use_smooth = True
    return group([s, o], rot=(0, 0, spin), loc=(x, y, z))

VIO = [(0, '#8F7CF0'), (.5, '#B9A4FB'), (1, '#F7B3D2')]
SEA = [(0, '#6FA6EE'), (1, '#A6DBFF')]
PEACH = [(0, '#F58FB0'), (1, '#FFD3A0')]
S = lambda a: math.sin(2 * math.pi * a)
# h: how far the picture has answered the pointer, 0 to 1. a: where the loop of the window in front is, 0 to 1, when on
VEGA_SIZE = .76
def vega(h=0, a=0, on=False):
    """a plump violet star that turns rose at the top, and a small peach one beside it"""
    k = 1 + .05 * h + (.035 * S(a) if on else 0)
    big = group([star(1.18, .36, fade(VIO), waist=.54, tip=7)], rot=(-10, 0, -13 - 8 * h), loc=(-.14, 0, -.12), scale=k)
    t = 1 + .22 * h + (.2 * S(a + .25) if on else 0)
    small = group([star(.44, .2, fade(PEACH, lo=(-.3, -.3), hi=(.3, .3)))], rot=(-10, 28 * h + (16 * S(a) if on else 0), -13), loc=(.78 - .03 * h, -.2, .74 - .03 * h), scale=t)
    # the whole picture at three quarters: a star's points reach far, so at full size it stands over its neighbours in the dock
    group([big, small], scale=VEGA_SIZE, loc=(-.02, 0, -.03))
def browser(h=0, a=0, on=False):
    """the globe with soft land, and an amber bead going round it on a ring"""
    spin = 26 * h + (12 * S(a) if on else 0)
    globe(.88, fade(SEA, rough=.45, coat=.5, soft=.45), M('#86D9AE', rough=.5, coat=.15), spin=-24 + spin, x=-.02, z=.01)
    w = math.radians(-62 + 50 * h + (360 * a if on else 0))
    group([torus(0, 0, 0, 1.24, .085, fade([(0, '#F2809C'), (1, '#FFBFA0')], lo=(-1, -1), hi=(1, 1))), ball(1.24 * math.cos(w), 1.24 * math.sin(w), 0, .17, M('#FFCF7A', rough=.25, coat=.8))], rot=(-4, -24, 0))
# craters, as LAND: longitude from the front, latitude, radius in degrees
PITS = [(-30, 30, 25), (18, 50, 14), (-6, -14, 15), (38, 12, 20), (-52, -12, 14), (-26, -46, 16), (30, -32, 13),
        (76, 36, 16), (92, -12, 20), (130, 30, 22), (170, -20, 20), (215, 20, 22), (262, -24, 18), (276, 34, 16)]
def moonball(r, stops, floor, spin=0, x=0, y=0, z=0):
    """a ball with round craters: a soft rim, a bowl, and a floor of a deeper colour"""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=384, ring_count=192, radius=1); o = bpy.context.object; me = o.data
    v = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', v); v = v.reshape(-1, 3); v /= np.linalg.norm(v, axis=1)[:, None]
    up = np.zeros(len(v)); deep = np.zeros(len(v))
    for lo, la, rad in PITS:
        a, b = math.radians(lo - 90), math.radians(la); c = np.array([math.cos(b) * math.cos(a), math.cos(b) * math.sin(a), math.sin(b)])
        d = np.degrees(np.arccos(np.clip(v @ c, -1, 1))) / rad; s = rad / 20
        up += .035 * s * np.exp(-((d - 1) / .2) ** 2) - .1 * s * np.clip(1 - d ** 4, 0, 1)
        deep = np.maximum(deep, 1 / (1 + np.exp((d - .84) / .05)))
    me.vertices.foreach_set('co', (v * (r + up * r)[:, None]).ravel())
    at = me.color_attributes.new('deep', 'FLOAT_COLOR', 'POINT'); at.data.foreach_set('color', np.repeat(deep[:, None], 4, 1).ravel())
    m = fade(stops, rough=.5, coat=.2, soft=.4); n, l = m.node_tree.nodes, m.node_tree.links; p = n['Principled BSDF']; old = p.inputs['Base Color'].links[0].from_socket
    k = n.new('ShaderNodeVertexColor'); k.layer_name = 'deep'; mx = n.new('ShaderNodeMix'); mx.data_type = 'RGBA'; mx.inputs[7].default_value = hexc(floor)
    l.new(k.outputs['Color'], mx.inputs[0]); l.new(old, mx.inputs[6]); l.new(mx.outputs[2], p.inputs['Base Color']); o.data.materials.append(m)
    for q in me.polygons: q.use_smooth = True
    return group([o], rot=(0, 0, spin), loc=(x, y, z))
MOON = dict(stops=[(0, '#8E9CC4'), (.55, '#CCD5EA'), (1, '#FFF8EA')], floor='#8A97C0')
def moon(h=0, a=0, on=False, c=None, ringc=('#8F7CF0', '#F7B3D2')):
    """the globe's partner for the torrent browser: a moon with craters, and three beads on its ring, pieces on their way from many people"""
    c = c or MOON; spin = 26 * h + (12 * S(a) if on else 0)
    moonball(.88, c['stops'], c['floor'], spin=-4 + spin, x=-.02, z=.01)
    w = math.radians(-62 + 50 * h + (360 * a if on else 0)); o = [torus(0, 0, 0, 1.24, .085, fade([(0, ringc[0]), (1, ringc[1])], lo=(-1, -1), hi=(1, 1)))]
    for i, k in enumerate(('#FFCF7A', '#FF9DB0', '#86D9AE')): o.append(ball(1.24 * math.cos(w + i * 2.0944), 1.24 * math.sin(w + i * 2.0944), 0, .17, M(k, rough=.25, coat=.8)))
    group(o, rot=(-4, -24, 0))
