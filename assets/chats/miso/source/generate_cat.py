"""Blender 5.3 - Miso, Ronce, family and fox, original procedural models (CC0).
blender -b --factory-startup --python-exit-code 1 -P generate_cat.py -- --coat=miso --out=miso.glb
The sketch and IK operate in cm, +X towards the nose, +Y towards the cat's left.
"""
import argparse
import json
import struct
import sys
from math import cos, sin, sqrt, pi, tau, radians
from pathlib import Path

import bpy
from mathutils import Vector as V, Matrix

parser = argparse.ArgumentParser()
coats = {
    # flanc, lumière, rayure, dos, ventre, pieds, oreille, bord, nez, pointe, iris
    'cendre': '858896 c6cccb 3e4153 575968 e0dfd7 fff7e7 ca8884 382f3e 995958 353345 bcd486',
    'creme': 'f8dfaf ffeccb aa6546 edb77c fff3d8 fffaf1 e49081 8b472c cd706a faf0df 70b3bc',
    'patine': 'bf8557 d6aa7c 915434 a36642 d9d0c3 f1ece5 c58a81 67463c 9c6a69 705143 92a680',
    'brun': '695e53 a9967c 38271d 4d4036 e7d6b3 f0e2c6 c37c71 3e2921 955552 2e2018 b2c466',
    'pie': '252534 393849 1a1924 20202c f8f4ea fffcf0 b47372 181522 b06561 191924 f2ac48',
    'fauve': 'e86123 f79239 992f1c c74818 fff1cc 302535 794038 2c1f2c 211c25 fffbf1 ffac31',
}
profiles = dict(adulte='miso', chaton='miso', jeune='miso', vieux='patine',
                mere='brun', matou='pie', renard='fauve')
parser.add_argument('--profile', choices=profiles, default='adulte')
parser.add_argument('--age', type=float, help='0 = 12 cm, 1 = 34 cm')
parser.add_argument('--coat', choices=['miso', 'ronce', *coats])
parser.add_argument('--out', type=Path)
opts = parser.parse_args(sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else [])
profile = opts.profile
opts.coat = opts.coat or profiles[profile]
age = opts.age if opts.age is not None else {'chaton': 0., 'jeune': 13/22}.get(profile, 1.)
if not 0 <= age <= 1 or (opts.age is not None and profile not in ('adulte', 'chaton', 'jeune')):
    parser.error("L’âge de croissance est compris entre 0 et 1 et réservé aux profils en croissance.")
fox, tom, mother, old = (profile == name for name in ('renard', 'matou', 'mere', 'vieux'))
kit = profile == 'chaton' or age < .35
# Preserve the original Miso and Ronce exports. Kittens stay below 3,000 triangles.
refine = profile != 'adulte' and not kit
baby = 1 - age
# Keep the IK in the adult drawing space, convert to metres once at each output.
unit = (40 if fox else 12+22*age)/3400
length = 1.28 if fox else 1+.08*tom+.055*baby
girth = .95 if fox else 1+.43*tom+.37*baby
tail_length = 1.46 if fox else 1+.26*mother-.31*baby
stem = opts.coat if profile == 'adulte' and opts.age is None else profile + '_' + opts.coat
out = (opts.out or Path(stem + '.glb')).resolve()
out.parent.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = 60
scene.frame_start = 0


def clamp(t):
    return min(1., max(0., t))


def ease(t):
    t = clamp(t)
    return t*t*(3-2*t)


def mix(a, b, t):
    return a+(b-a)*t


def rot(yaw=0, pitch=0, roll=0):
    return (Matrix.Rotation(radians(yaw), 3, 'Z') @ Matrix.Rotation(-radians(pitch), 3, 'Y')
            @ Matrix.Rotation(radians(roll), 3, 'X'))


# +Z in glTF, metres. Keep both rig and mesh at identity scale.
axes = rot(-90)
X, Z = V((1, 0, 0)), V((0, 0, 1))
pelvis = V((-13.5*length, 0, 27.5))
chest = V((10.5*length, 0, 27.5))
atlas = V((17.6*length-2.85*baby, 0, 34-1.6*baby))
dock = V((-20*length, 0, 29))
sides = (1, -1)
tag = {1: '.L', -1: '.R'}
spine = ['Spine01', 'Spine02', 'Spine03']
tails = ['Tail%02d' % i for i in range(1, 7)]
bones = {}


def skull(p):
    if not (fox or tom or baby):
        return V(p)
    x, y, z = p
    if fox:
        muzzle = ease((x-21)/5)
        return V((atlas.x+(x-17.6)*1.21+4.4*muzzle, y*(1.12-.32*muzzle),
                  34+(z-34)*(1.28-.47*muzzle)+max(0, z-38)*.36-.77*muzzle))
    # Lift the crown and widen the temples. Shorten the muzzle relative to the eyes.
    return V((atlas.x+(x-17.6)*(1+.97*baby+.26*tom)-max(0, x-24)*.71*baby,
              y*(1+1.31*baby+.65*tom),
              atlas.z+(z-34)*(1+1.14*baby+.21*tom)-max(0, z-38)*(.65*baby+.25*tom)))


def bone(name, a, b, parent=None):
    if name == 'Head':
        b = skull(b)
    if parent == 'Head':
        a, b = skull(a), skull(b)
    bones[name] = (V(a), V(b), parent)


bone('Root', (0, 0, 0), (0, 0, 4))
bone('Pelvis', pelvis, pelvis+Z*3, 'Root')
for i, name in enumerate(spine):
    bone(name, pelvis+X*(8*i*length), pelvis+X*((8*i+8)*length), spine[i-1] if i else 'Pelvis')
bone('Neck', chest, atlas, spine[-1])
bone('Head', atlas, (25, 0, 34), 'Neck')
bone('Jaw', (21.5, 0, 33.65), (25.35, 0, 32.65), 'Head')
bone('Lids', (24, 0, 35.9), (24, 0, 36.9), 'Head')
for i, name in enumerate(tails):
    bone(name, dock-X*4.7*tail_length*i, dock-X*4.7*tail_length*(i+1), tails[i-1] if i else 'Pelvis')


def limb(front, s):
    parts = ['Arm', 'Forearm', 'Carpus', 'Forepaw'] if front else ['Thigh', 'Shin', 'Hock', 'Hindpaw']
    return [p+tag[s] for p in parts]


for side in sides:
    bone('Ear'+tag[side], (19.15, 2.85*side, 38), (18.7, 4.05*side, 42.8), 'Head')
    for fore in (True, False):
        coords = ([(11, 4.3, 27.4), (7.95, 4.7, 17.3), (10.4, 4.6, 5.95),
                   (10.8, 4.6, 1.85), (14.2, 4.6, 1.85)] if fore else
                  [(-13.5, 4.25, 27.3), (-7.75, 4.6, 17.6), (-16.5, 4.7, 9.5),
                   (-13.35, 4.7, 1.85), (-10, 4.7, 1.85)])
        chain = limb(fore, side)
        points = [V((x*length, side*y*girth, z)) for x, y, z in coords]
        for j, part in enumerate(chain):
            bone(part, points[j], points[j+1], chain[j-1] if j else ('Spine03' if fore else 'Pelvis'))


# Corner colours allow crisp fur markings without texture seams or extra shells.
def rgb(code):
    return V(tuple(((int(code[i:i+2], 16)/255+.055)/1.055)**2.4 for i in (0, 2, 4)))


palette = {
    'base': ('e68638', '58647a'), 'light': ('f5ac59', '8992a2'),
    'dark': ('a54420', '343d52'), 'back': ('ca6026', '434e63'),
    'milk': ('ffdfab', 'b9c3cf'), 'sock': ('fff0cf', 'c5cbd1'),
    'inner': ('d87265', 'b4777f'), 'rim': ('713222', '242839'),
    'nose': ('b75049', '925964'), 'tip': ('843821', 'ffe4ad'),
    'iris': ('91bc81', 'eab84d')
}
(base, light, dark, back, milk, sock, inner, rim, nose, tip, iris) = (
    map(rgb, coats[opts.coat].split()) if opts.coat in coats else
    (rgb(pair[opts.coat == 'ronce']) for pair in palette.values()))
ink, white = rgb('231925'), rgb('fffbed')
vertices, weights, faces, colors = [], [], [], []


def blend(a, b, t):
    return {a: 1-clamp(t), b: clamp(t)}


def vert(p, w):
    if isinstance(w, str) and (w in ('Head', 'Lids', 'Jaw') or w.startswith('Ear.')):
        p = skull(p)
    elif isinstance(w, dict) and 'Jaw' in w:
        p = skull(p)
    vertices.append(axes @ V(p)*unit)
    weights.append({w: 1} if isinstance(w, str) else w)
    return len(vertices)-1


def face(ids, c):
    faces.append(ids)
    colors.extend(c if isinstance(c, list) else [c]*len(ids))


def loft(rows, n, section, color, split=0):
    """Subdivide the first 'split' panels on either side of the centre line once."""
    steps = []
    for j in range(n):
        steps.append(j)
        if j < split or j >= n-split:
            steps.append(j+.5)
    rings = [[vert(*section(r, tau*j/n, i)) for j in steps] for i, r in enumerate(rows)]
    for i, (a, b) in enumerate(zip(rings, rings[1:])):
        for j, start in enumerate(steps):
            k = (j+1) % len(steps)
            end = steps[k] if k else n
            # Pick the marking at the centre, sample a gradient only inside it.
            col = color(i, (start+end)*.5*tau/n)
            if callable(col):
                u, v = tau*start/n, tau*end/n
                col = [col(i, u), col(i+1, u), col(i+1, v), col(i, v)]
            face((a[j], b[j], b[k], a[k]), col)
    for index, edge in ((0, 0), (-1, len(rows)-2)):
        col = color(edge, 0)
        face(tuple(rings[index]), col(edge, 0) if callable(col) else col)


def oval(center, radius, col, w, n=12, rings=6, rotation=None):
    if kit:
        n, rings = min(n, 7), min(rings, 4)
    mat = rotation if rotation is not None else Matrix.Identity(3)
    def section(a, b, i):
        p = V((radius[0]*cos(a)*cos(b), radius[1]*cos(a)*sin(b), radius[2]*sin(a)))
        return V(center)+mat @ p, w
    loft([pi*(i/rings-.5)*.945 for i in range(rings+1)], n, section, lambda i, b: col)


def trunk_weights(x, z):
    # Interpolate along the rest spine with an overlap under the throat.
    keys = [(-13.5, 'Pelvis'), (-8, 'Spine01'), (-1, 'Spine02'), (8, 'Spine03'),
            (15.1, 'Neck'), (19.1, 'Head')]
    if x > 8:
        x += max(-.7, min(1.05, (z-27)*.14))
    for (a, u), (b, v) in zip(keys, keys[1:]):
        if x <= b:
            return blend(u, v, (x-a)/(b-a))
    return {'Head': 1}


def body():
    # longitudinal sections (station, half width, belly, dorsal ridge, cranial tilt)
    stations = [
        (-20.55, 1.6, 26.9, 29.4, 0), (-20, 3.2, 25.2, 31.7, 0),
        (-18.5, 4.55, 23.8, 33.3, 0), (-16.9, 5.35, 22.5, 34, 0),
        (-15.6, 5.78, 21.3, 34.35, 0), (-13.6, 6, 20.5, 34.5, 0),
        (-12.3, 6, 20.15, 34.5, 0), (-10.9, 5.8, 19.85, 34.25, 0),
        (-9.3, 5.58, 19.44, 33.96, 0), (-8.1, 5.45, 19.1, 33.75, 0),
        (-6.4, 5.46, 18.43, 33.45, 0), (-4.65, 5.6, 17.9, 33.26, 0),
        (-3.4, 5.76, 17.51, 33.15, 0), (-1.9, 5.96, 17.37, 33, 0),
        (0, 6.24, 17.54, 32.9, 0), (1.45, 6.47, 17.78, 32.92, 0),
        (3.3, 6.6, 18.04, 33.05, 0), (5, 6.5, 18.23, 33.4, 0),
        (6.15, 6.36, 18.36, 33.65, 0), (8, 6.16, 18.44, 33.93, 0),
        (9.6, 5.96, 18.68, 34, -.25), (11.4, 5.72, 19.65, 33.96, -.95),
        (12.8, 5.25, 21.8, 34.44, -1.3), (14, 4.88, 24.7, 35.36, -1.91),
        (15.1, 4.41, 27.15, 36.32, -2.14), (16.15, 4.06, 29.66, 37.2, -2.15),
        (17.35, 3.82, 30.83, 37.67, -1.96), (18.4, 3.26, 31, 37.62, -1.2)]
    stripes = {2: 4, 5: 5, 8: 6, 11: 4, 14: 7, 17: 5, 20: 4, 23: 4}
    def section(row, a, i):
        x, width, lo, hi, tilt = row
        h = cos(a)
        hi -= 1.65*old*ease(1-abs(x)/10)
        lo -= (5.7*baby+2.7*tom)*ease((18-abs(x))/8)
        z = mix(lo, hi, (h+1)/2)
        y = width*sin(a)*(1+.115*h)
        x += tilt*h
        # Taper the mackerel stripes and draw their ends back over the ribs.
        if 1 < i < 22:
            # Keep the pattern on the flanks. Moving the lower edge of a
            # stripe along with the belly can fold the chest when seated.
            side = ease((h+.96)/.92)
            x += ((h-1)*1.35+.59*sin(3*a)**2)*ease((i-2)/4)*side
            stripe = i if i in stripes else i-1
            if stripe in stripes:
                ratio = clamp(min(a, tau-a)*24/tau/stripes[stripe])
                taper = .51*ratio**2 - .28*mother*(1-ratio)
                x += (taper if i == stripe else -taper)*side
                x += .39*sin(1.7*stripe)*ratio*side
        if i < 7:
            x += (1-h)*1.16*(1-i/7)
        station = row[0]
        if 17 <= i <= 23:
            low = [6.8, 8.15, 9.38, 10.36, 11.39, 12.52, 13.77][i-17]
            station = mix(station, low, ease(-h))
        return (x*length, y*girth, z), trunk_weights(station, z)
    def agouti(i, a):
        return mix(back, base, ease((min(a, tau-a)-.2)/1.1))
    def pattern(i, a):
        j = int(min(a, tau-a)*24/tau)
        if fox:
            if j >= (7 if i > 20 else 9):
                return milk
            return back if j < 3 else (base if j < 6 else light)
        if tom and j >= (6 if i >= 19 else 9):
            return milk
        if i < 6 and j > 6:
            return light
        if j >= (7 if i >= 21 else 9+(i in (10, 11, 15, 16))):
            return milk
        if j >= 7:
            return light
        if j < stripes.get(i, 0):
            return dark if j < stripes[i]-1 else mix(dark, base, .24)
        if mother:
            return agouti
        return back if j == 0 else base
    loft(stations, 10 if kit else 24, section, pattern, split=max(stripes.values()) if refine else 0)


def tail():
    def section(i, a, index):
        if i < 0:
            r = 2.45 if i == -2 else 1.94
            return dock+V((-i*1.27, sin(a)*r, cos(a)*r)), blend('Pelvis', tails[0], .22*(i+2))
        r = (1.81-.48*i/24) if i < 23 else [1.28, .99, .53][i-23]
        if fox:
            r = 2.88+4.9*sin(pi*i/25)**.77-2.61*ease((i-18)/7)
        else:
            r *= 1+.62*mother+.41*tom+.39*baby
        k = min(4, max(0, int(i/4-.5)))
        w = blend(tails[k], tails[k+1], i/4-.5-k)
        if i < 2:
            w = blend('Pelvis', tails[0], .58+.25*i)
        x = i*4.7/4 if i < 24 else [27.77, 28.2][i-24]
        if mother and 0 < i < 23:
            # Bow the rings around the tail, fading back to a round tip.
            x += (.76*cos(a+.29*i)+.25*sin(3*a-.36*i))*ease((23-i)/3)
        # Break up the edge of the brush and the boundary of the white flash.
        if fox and 5 <= i <= 20:
            lock = sin(5*a+.6*i)
            r += .44*lock
            if i == 15:
                x += 1.05*lock
        return dock+V((-x*tail_length, sin(a)*r, cos(a)*r)), w
    def beige(index, a):
        # Carry the saddle colour into the first band, beige towards the tip.
        return mix(base, light, (.38+.62*ease(segments[index]/14))*(.8-.2*cos(a)))
    def pattern(i, a):
        i = segments[i]
        if fox:
            if i >= 15:
                return tip
            return back if cos(a) > .65 else (base if cos(a) > -.5 else light)
        if mother:
            if i < 1:
                return back
            if i >= 21:
                return tip
            if i < 3 or 7 <= i < 9 or 13 <= i < 16:
                return dark
            return beige
        if i < 0:
            return base
        if i >= 20:
            return tip
        if i % 4 in [1, 2]:
            return dark
        return light if cos(a) < -.5 else base
    segments = [*range(-2, 25, 2), 25] if kit else range(-2, 26)
    loft(segments, 7 if kit else 12, section, pattern)


def legs(front, s):
    # z, x, half depth, half width, distance from midline
    rows = ([(32.6, 8.65, 1.55, 1.16, 2.45), (31.7, 9.3, 3.6, 2, 3.45),
             (29, 10.1, 4.42, 2.67, 4), (26.45, 10.23, 4.5, 2.85, 4.1),
             (24.9, 10.07, 4.23, 2.82, 4.28), (22.5, 9, 3.96, 2.63, 4.44),
             (21.35, 8.3, 3.69, 2.42, 4.5), (19, 7.28, 3.19, 2.12, 4.6),
             (17.3, 6.59, 2.44, 1.88, 4.69), (15.2, 6.93, 2, 1.64, 4.7),
             (12, 8.28, 1.67, 1.48, 4.64), (8.5, 9.6, 1.4, 1.33, 4.6),
             (6.9, 10.1, 1.37, 1.3, 4.6), (5.9, 10.42, 1.38, 1.29, 4.6),
             (4.65, 10.5, 1.23, 1.18, 4.6), (2.65, 10.77, 1.36, 1.31, 4.6),
             (1.32, 10.94, 1.22, 1.29, 4.6)] if front else
            [(32.75, -14.6, 2.1, 1.22, 2.5), (31.95, -14.42, 4.28, 2.47, 3.4),
             (29.8, -14, 5.57, 3.2, 4.05), (27, -13.9, 6.15, 3.44, 4.1),
             (25.4, -13.5, 6.25, 3.43, 4.2), (23, -12.56, 6.06, 3.14, 4.33),
             (21.65, -11.8, 5.75, 2.97, 4.45), (19.7, -10.58, 5.34, 2.66, 4.5),
             (17.6, -9.83, 4.37, 2.28, 4.56), (16, -10.6, 3.8, 2.08, 4.58),
             (14.05, -12.4, 3.07, 1.76, 4.63), (11.4, -15.02, 2.15, 1.43, 4.68),
             (10, -16.1, 1.65, 1.36, 4.7), (9.25, -16.55, 1.48, 1.33, 4.7),
             (7.66, -15.89, 1.32, 1.26, 4.7), (5.05, -14.75, 1.21, 1.22, 4.7),
             (3.22, -13.9, 1.3, 1.27, 4.7), (1.25, -13.32, 1.28, 1.27, 4.7)])
    a, b, c, d = limb(front, s)
    def section(row, angle, i):
        z, x, dx, dy, y = row
        if front:
            x += 1.67*max(0, 1-abs(i-8)/5)
        x *= length
        y *= girth
        thickness = .91 if fox else 1+.41*tom+baby*(.48+.56*ease((18-z)/9))
        dx *= thickness
        dy *= thickness
        x += dx*cos(angle)*(1.08 if i > 9 else .97)
        y += dy*sin(angle)*(1.08 if i > 9 else 1)
        if i < 7:
            y -= .45*(1-i/7)
            z += (.68*cos(angle)+.25*cos(angle*2))*(1-i/9)
        if mother and 2 <= i <= 6:
            z += .68*cos(angle+.46*i)+.36*sin(2*angle)
        if i <= 5:
            w = blend('Spine03' if front else 'Pelvis', a, .05+.185*i+.05*sin(angle))
        elif i <= 10:
            w = blend(a, b, ease((i-6)/4))
        elif z > 3.3:
            w = blend(b, c, ease((bones[c][0].z+2-z)/4))
        else:
            w = blend(c, d, ease((3.45-z)/2.45))
        return (x, s*y, z), w
    def pattern(i, angle):
        i = indices[i]
        if fox:
            if rows[i][0] <= (14 if front else 11):
                return sock
            return milk if front and cos(angle) > .81 and 4 <= i < 9 else base
        if i >= (13 + (s == 1) if front else 15):
            return sock
        if i in (3, 5) and sin(angle) > (.38 if i == 3 else .57):
            return dark
        if i > 2 and (sin(angle) < -.48 or (cos(angle) > .75 and i < 9)):
            return light
        return base
    indices = ([0, 2, 4, 6, 8, 10, 12, 13, 15, len(rows)-1] if kit else range(len(rows)))
    loft(indices, 8 if kit else 14, lambda j, a, i: section(rows[j], a, j), pattern)
    p = bones[d][0]
    def paw(row, angle, i):
        z, x, rx, ry = row
        toes = .23*sin(4*angle)**2 if cos(angle) > .4 and i <= 3 else 0
        size = 1+.9*baby+.35*tom
        return p+V(((x+rx*cos(angle)-toes)*size, ry*sin(angle)*size, z*(1+.36*baby)-p.z)), d
    loft([(0, 1.18, 2.13, 1.43), (.44, 1.26, 2.51, 1.79), (1.33, 1.19, 2.55, 1.81),
          (2.29, .77, 2.1, 1.62), (3.19, .23, 1.39, 1.25), (3.59, .08, .93, .95)],
         7 if kit else 18, paw, lambda i, ang: milk if i == 0 and not fox else sock)


def head():
    # z, transverse radius, front and back of skull.
    levels = [(31.45, 1.15, 23.8, 20.25), (31.94, 2.45, 24.05, 18.4),
              (32.8, 3.48, 24.4, 17), (33.7, 4.14, 24.72, 16.15),
              (34.55, 4.57, 24.64, 15.72), (35.32, 4.55, 24.29, 15.45),
              (35.96, 4.41, 24.18, 15.33), (36.65, 4.27, 24.14, 15.47),
              (37.5, 3.99, 23.69, 15.86), (38.52, 3.42, 22.72, 16.42),
              (39.17, 2.47, 21.64, 17.15), (39.49, 1.18, 20.21, 18.05)]
    def section(row, a, i):
        z, width, front, rear = row
        if i >= 7 and abs(sin(a)) < .88 and cos(a) > 0:
            z += (.35*cos(14*a)-.13)*(11-i)/4
        x = mix(rear, front, .5+.5*cos(a))
        return (x, width*sin(a), z), 'Head'
    def pattern(i, a):
        j = int(min(a, tau-a)*28/tau)
        if fox:
            if i < 4 and j < 11:
                return milk
            if (i == 4 and 3 <= j < 7) or (i == 5 and j in (3, 4)):
                return rim
            return base if j >= 3 else light
        if tom and j < (3 if i < 5 else 1) and i <= 8:
            return milk
        if old and ((j <= 4 and i <= 3) or (i == 4 and j in (0, 3, 5))):
            return mix(milk, white, .26)
        if i >= 7 and (j in (1, 3, 10, 12) or i == 8 and j == 2):
            return dark
        if i in (3, 5) and (5 if i == 3 else 4) <= j < 9:
            return dark
        if (i < 3 or (i == 3 and j < 5)) and j < 8:
            return milk
        if j < 4 and i <= 7:
            return light
        return base
    loft(levels, 20 if kit else 28, section, pattern, split=14 if refine else 0)

    def skin(y, z, offset):
        for low, high in zip(levels, levels[1:]):
            if z <= high[0]:
                t = clamp((z-low[0])/(high[0]-low[0]))
                r, f, b = [mix(l, h, t) for l, h in zip(low[1:], high[1:])]
                return (mix(b, f, .5+.5*sqrt(max(0, 1-(y/r)**2)))+offset, y, z)
        raise ValueError(z)

    def patch(points, c, w='Head'):
        face([vert(p, w) for p in points], c)

    for s in sides:
        ear = 'Ear'+tag[s]
        # Folded rim, recessed concha and a warmer inner edge.
        outline = [(21.42, 1.52, 38.12), (21.5, 1.75, 39.17), (19.15, 3.78, 42.96),
                   (18.85, 4.21, 43.08), (18.67, 4.48, 42.45), (18.52, 4.85, 39.38),
                   (18.55, 4.55, 37.25), (19.79, 3.24, 37.16)]
        if tom and s == 1:
            outline[5:5] = [(18.58, 4.65, 41.72), (19.87, 3.26, 40.62), (18.53, 4.81, 40.21)]
        pts = [V((x, s*(y+(y-3.1)*.43*baby*ease((42-z)/3)), z)) for x, y, z in outline]
        center = V((19.92, s*3.48, 39.55))
        inside = [p.lerp(center, .22)+V((.09, .04*s, 0)) for p in pts]
        outer = [vert(p, ear) for p in pts]
        inset = [vert(p, ear) for p in inside]
        rear = vert((17.32, 3.11*s, 39.38), ear)
        hollow = vert((19.45, 3.32*s, 39.62), ear)
        for i in range(len(pts)):
            j = (i+1) % len(pts)
            face((outer[i], outer[j], inset[j], inset[i]), rim if 1 <= i <= 4 else light)
            face((inset[i], inset[j], hollow), inner)
            face((outer[i], rear, outer[j]), rim if fox else dark if i in (2, 3) else base)

        def eye(u, v, lift):
            y, z = (2.12+u*(1+.16*baby))*s, 35.9+(.20-.11*baby)*u+v*(1+.56*baby)
            return skin(y, z, lift)

        # A tapered palpebral fissure, elliptical iris and vertical pupil.
        def disk(width, height, lift, color, shape=0., offset=(0, 0), n=16):
            mid = vert(eye(*offset, lift+.012), 'Lids')
            ring = []
            for j in range(n):
                a = tau*j/n
                u = width*cos(a)+offset[0]
                v = height*sin(a)*(1-shape*(1-.64*baby)*abs(cos(a)))+offset[1]
                ring.append(vert(eye(u, v, lift), 'Lids'))
            for i, (j, k) in enumerate(zip(ring, ring[1:]+ring[:1])):
                if color is iris and i < n/2:
                    face((j, k, mid), [color*.48, color*.48, color])
                else:
                    face((j, k, mid), color)
        disk(1.12, .74, .076, milk, .41)
        disk(1.01, .657, .12, ink, .41)
        disk(.859, .534, .17, iris, .37)
        disk(.235+.31*baby, .516, .212, ink, .18, (-.095, 0))
        disk(.094+.063*baby, .10+.064*baby, .25, white, offset=(-.225-.10*baby, .245), n=8)
        # A fine lid line remains when the eye contracts into the skull.
        for i in range(-4, 4):
            lo, hi = i*.24, (i+1)*.24
            def lid(u):
                return .18*u*u-.20*u-.16
            patch([eye(lo, lid(lo), .09), eye(hi, lid(hi), .09),
                   eye(hi, lid(hi)+.082, .09), eye(lo, lid(lo)+.082, .09)], ink)
        patch([skin(y*s, z, .065) for y, z in [(2.86, 36.06), (3.57, 36.46),
                                                  (3.82, 36.67), (3.02, 36.38)]], rim)
        # Cheek ruffs and the two lobes of the whisker pad.
        oval((24.03, s*.87, 33.40), (1.68, 1.48, 1.01), milk if fox else sock, 'Head')
        for k in range(0 if fox else 3):
            start = V((25.17, s*1.52, 33.33+.25*k))
            bend = V((25.39, s*3.7, 33.25+.46*k))
            end = V((24.22-.3*k, s*(6.7+k*.32), 32.23+1.04*k))
            patch([start-Z*.046, start+Z*.046, bend+Z*.025, bend-Z*.025], milk)
            patch([bend-Z*.025, bend+Z*.025, end], milk)
            if not kit and not fox:
                oval(start, (.103, .096, .09), rim, 'Head', 5, 3)

    # Taper from the nose leather into the bridge between the eyes.
    if fox:
        # White cheek fans taper outwards, framing the dark tear marks.
        for s in sides:
            for j in (0, 1, 2):
                a, b, c, d = [vert((x, s*y, z-.61*j), 'Head') for x, y, z in
                              [(22.4, 2.38, 34.9), (19.8, 3.2, 33.65),
                               (19.6, 3.35, 35.1), (16.9+.38*j, 6.35-j*.44, 34.8-.45*j)]]
                face([a, b, c], milk)
                face([a, d, b], milk)
                face([a, c, d], milk if j else light)
                face([b, d, c], milk)

    def bridge(row, a, i):
        z, width, front = row
        return (mix(23.13, front, .5+.5*cos(a)), width*sin(a), z), 'Head'
    loft([(33.64, .78, 25.57), (34.22, 1.06, 25.88), (34.84, 1.14, 25.19),
          (35.50, 1.01, 24.62), (36.21, .92, 24.11)], 12, bridge, lambda i, a: light)
    nose_ring = [vert(p, 'Head') for p in [(25.85, -.82, 34.33), (26, -.44, 34.52),
                   (26, .44, 34.52), (25.85, .82, 34.33), (25.89, 0, 33.69)]]
    back_nose = vert((25, 0, 34), 'Head')
    face(nose_ring, nose)
    for i, j in zip(nose_ring, nose_ring[1:]+nose_ring[:1]):
        face([i, j, back_nose], rim)
    patch([(25.9, -.059, 33.77), (25.9, .059, 33.77), (25.48, .044, 32.85),
           (25.48, -.044, 32.85)], rim)
    oval((23.86, 0, 32.52), (1.51, 1.47, .17), ink, 'Head', 12, 4)

    def chin(row, a, i):
        x, width, lo, hi = row
        return (x, width*sin(a), mix(lo, hi, .5+.5*cos(a))), 'Jaw'
    loft([(20.56, 1.03, 32.13, 33.64), (21.68, 1.89, 31.7, 33.74),
          (22.86, 1.97, 31.49, 33.18), (24.12, 1.48, 31.53, 32.62),
          (25.05, 1., 31.86, 32.45), (25.36, .54, 32.07, 32.38)],
         7 if kit else 12, chin, lambda i, a: sock if not fox and i >= 2 else milk)
    # The sides of the gape connect the jaw to the palate even at full extension.
    def throat(t, a, i):
        return (22.94+1.33*cos(a), 1.46*sin(a), 32.41+t*.42), blend('Jaw', 'Head', t)
    loft([0, .5, 1], 7 if kit else 12, throat, lambda i, a: ink if cos(a) > .3 else rim)
    oval((23.83, 0, 32.53), (1.31, 1.17, .24), inner, 'Jaw', 12, 4)


def mouse():
    # A small prop held by the scruff. No extra bone or external scene.
    fur, pink = rgb('79685e'), rgb('ea9987')
    def shape(row, a, i):
        y, z, r = row
        return (26.1+r*cos(a), y, z+r*sin(a)), 'Head'
    loft([(-4.3, 29.8, .42), (-3.8, 29.9, 1.12), (-2.4, 30, 1.63),
          (-.6, 30.45, 1.45), (.9, 30.75, 1.23), (2, 30.56, 1.33),
          (2.9, 30.32, .94), (4.38, 29.88, .21)],
         10, shape, lambda i, a: fur if sin(a) > -.6 else rgb('cdb59e'))
    for s in sides:
        oval((26.1+s, 1.8, 31.7), (.75, .32, .86), pink, 'Head', 7, 4)
        oval((26.1+s*.87, 2.95, 30.63), (.23, .24, .24), ink, 'Head', 6, 3)
        for y in (-2.58, .92):
            oval((26.1+s*.78, y, 28.95 if y < 0 else 29.59),
                 (.27, .39, .87), pink, 'Head', 6, 3)
    oval((26.1, 4.36, 29.88), (.27, .21, .24), pink, 'Head', 6, 3)
    def thread(i, a, j):
        r = .186-.012*i
        return (26+r*cos(a), -4-2.4*sin(.32*i)+r*sin(a), 30-.91*i), 'Head'
    loft(range(10), 5, thread, lambda i, a: pink)


def hackles():
    for i in range(13):
        x = -14+2.12*i
        z = 32.95+1.24*(x/14)**2
        for s in sides:
            w = trunk_weights(x, z)
            points = [(x-1.6, .35*s, z-1.1), (x+1.4, .4*s, z-.78),
                      (x+.45, 4.4*s, z-2.2), (x-1.4, 2.6*s, z+1.9+.68*sin(i*7+s))]
            a, b, c, d = [vert((px*length, py, pz), w) for px, py, pz in points]
            face([a, b, c], dark)
            face([a, b, d], base)
            face([a, c, d], dark)
            face([b, c, d], light)


def build():
    body()
    tail()
    for s in sides:
        for f in (True, False):
            legs(f, s)
    head()
    first = len(vertices)
    if mother:
        mouse()
    if tom:
        hackles()
    mesh = bpy.data.meshes.new('cat_LOD0')
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    attribute = mesh.color_attributes.new(name='Coat', type='BYTE_COLOR', domain='CORNER')
    for loop, col in zip(attribute.data, colors, strict=True):
        loop.color = (*col, 1.)
    # Consistent normals on the disconnected, overlapping sculpted volumes.
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bmesh.ops.triangulate(bm, faces=list(bm.faces), quad_method='BEAUTY')
    bm.to_mesh(mesh)
    bm.free()
    if profile != 'adulte':
        mesh.shade_smooth()
        # Seven-sided kitten paws and tails turn by just over 51 degrees.
        mesh.set_sharp_from_angle(angle=radians(55 if kit else 50))
    mesh.update()
    mat = bpy.data.materials.new(opts.coat.capitalize()+' • Coat')
    if not mat.node_tree:
        mat.use_nodes = True
    tree = mat.node_tree
    bsdf = tree.nodes.get('Principled BSDF')
    bsdf.inputs['Roughness'].default_value = .92
    attr = tree.nodes.new('ShaderNodeVertexColor')
    attr.layer_name = 'Coat'
    tree.links.new(attr.outputs['Color'], bsdf.inputs['Base Color'])
    mesh.materials.append(mat)
    cat = bpy.data.objects.new('cat_LOD0', mesh)
    if mother or tom:
        basis = cat.shape_key_add(name='Basis')
        cat.shape_key_add(name='Souris' if mother else 'Echine')
        for i in range(first, len(vertices)):
            v = basis.data[i]
            if mother:
                v.co = (axes @ V((23, 0, 33.65))*unit).lerp(v.co, .04)
            else:
                v.co.z -= 3.8*unit
    rig = bpy.data.objects.new('cat', bpy.data.armatures.new('Cat'))
    for ob in (cat, rig):
        scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode='EDIT')
    for name, (a, b, parent) in bones.items():
        eb = rig.data.edit_bones.new(name)
        eb.head, eb.tail = axes @ a*unit, axes @ b*unit
        if parent:
            eb.parent = rig.data.edit_bones[parent]
        eb.use_connect = False
        cat.vertex_groups.new(name=name)
    bpy.ops.object.mode_set(mode='OBJECT')
    for i, group in enumerate(weights):
        assert abs(sum(group.values())-1) < 1e-5
        for name, w in group.items():
            if w > 0:
                cat.vertex_groups[name].add([i], w, 'REPLACE')
    cat.parent = rig
    cat.modifiers.new('Skin', 'ARMATURE').object = rig
    print('Mesh:', len(mesh.polygons), 'triangles,', len(bones), 'bones')
    return rig


# Duration in frames at 60 fps. All actions include both end samples.
frames = dict(idle=210, idle_alt=150, walk=16, run=18, jump=54, eat=84, sit=168,
              sleep=216, attack=36, call=66, hit=36, death=84, stalk=30,
              pounce_ready=54, lie=144, groom=108, climb=36)
speed = dict(walk=2., run=6., stalk=.8, climb=.65)
if kit:
    frames.update(crawl=76, knead=84, suckle=90, play_pounce=53)
if old:
    frames.update(walk=36, knead=132)
    speed['walk'] = .57
if mother:
    frames.update(paw_raised=120, carry_mouse=34, lie_nursing=198)
    speed['carry_mouse'] = .99
if tom:
    frames.update(threat=132)
if fox:
    frames = dict(idle=178, walk=31, trot=22, sniff=108, pounce=52, flee=18)
    speed = dict(walk=1.42, trot=2.74, flee=6.9)


def pulse(t, center, width):
    return ease(1-abs(t-center)/width)


def bind_part(pose, name):
    """Position of a bone pivot carried along by its parent."""
    a, _, parent = bones[name]
    origin, matrix = pose[parent]
    return origin + matrix @ (a-bones[parent][0])


def solve_leg(pose, front, s, end, rake, angle, yaw=0, slide=0, lift=0):
    """Analytic IK. Place the metacarpus/metatarsus, solve the two-bone triangle
    in the sagittal plane, then bake each orientation relative to its parent."""
    a, b, c, d = chain = limb(front, s)
    length1, length2, ankle = [(bones[k][1]-bones[k][0]).length for k in chain[:3]]
    direction = rot(yaw)
    origin = bind_part(pose, a)+direction @ V((slide, 0, lift))
    wrist = end+rot(yaw, rake) @ (Z*ankle)
    ray = wrist-origin
    # The scapula glides against the barrel when the limb reaches forward.
    limit = length1+length2-.06
    if ray.length > limit:
        origin += ray.normalized()*(ray.length-limit)
        ray = wrist-origin
    dist = max(.01, ray.length)
    along = (length1**2-length2**2+dist**2)/(2*dist)
    plane_y = direction @ V((0, 1, 0))
    pole = ray.cross(plane_y).normalized() * (-1 if front else 1)
    joint = origin+ray.normalized()*along+pole*sqrt(max(0, length1**2-along**2))
    for k, p, q in zip(chain, (origin, joint, wrist), (joint, wrist, end)):
        original = direction @ (bones[k][1]-bones[k][0])
        pose[k] = (p, original.rotation_difference(q-p).to_matrix() @ direction)
    pose[d] = (end, rot(yaw, angle))


def gait(clip, t, front, s):
    if clip == 'trot':
        start = .5 if front == (s == 1) else 0
        duty = .39
    elif clip in ('run', 'flee'):
        # Left hind, right hind, right fore, left fore. Two aerial intervals.
        start = (.49 if s == 1 else .395) if front else (0 if s == 1 else .095)
        duty = .195
    else:
        start = (.5 if s == -1 else 0)+(.19 if front else 0)
        duty = {'walk': .553, 'carry_mouse': .63, 'stalk': .635, 'climb': .60}[clip]
    u = (t-start) % 1
    travel = speed[clip]*100*frames[clip]/scene.render.fps
    if u <= duty:
        return travel*(duty/2-u), 0., 0.
    v = (u-duty)/(1-duty)
    # Match the stance velocity at toe-off and touch-down.
    recoil = 8.5 if clip in ('run', 'flee') else 6
    def follow(x):
        return x*(1-x)**recoil
    dx = travel*(-duty/2*cos(pi*v)+(1-duty)*(follow(1-v)-follow(v)))
    height = {'walk': 2.85 if old else 5.7, 'carry_mouse': 4.1, 'trot': 7.6,
              'run': 8.8, 'flee': 8.8, 'stalk': 4.65, 'climb': 7.3}[clip]
    dz = height*sin(v*pi)**1.55
    return dx, dz, v


def animate(action, t):
    # Reuse the phase of a gait, not its stride, posture or timing.
    clip = {'play_pounce': 'attack', 'pounce': 'jump', 'flee': 'run', 'trot': 'walk',
            'carry_mouse': 'walk', 'sniff': 'eat', 'lie_nursing': 'lie',
            'crawl': 'lie', 'knead': 'lie', 'suckle': 'lie'}.get(action, action)
    w = tau*t
    breath = sin(w)
    yaw, pitch = [0]*3, [0]*3
    hip = pelvis.copy()
    pelvic_yaw, pelvic_pitch = 0, 0
    neck_yaw, neck_pitch, turn = 0, .8*breath, 0
    nod, roll, jaw = -2+.88*breath, 0, 0
    blink = pulse(t, .675, .036)
    ears = [3*sin(w), 3*cos(w)]
    tail_yaw = [9+sin(w-.41*i)*(6+8*i) for i in range(6)]
    tail_el = [a+(5+3*i)*sin(w-i*.45) for i, a in enumerate([20, 36, 54, 72, 96, 123])]
    settle, tuck, drive, air, impact, strike = 0, 0, 0, 0, 0, 0
    lying = clip in ('lie', 'sleep')
    seated = clip in ('sit', 'groom')
    if clip in ('idle', 'idle_alt'):
        pitch = [1.03*breath, 1.45*breath, -1.88*breath]
        ears = [23*pulse(t, .18, .07)+7*pulse(t, .26, .03), -18*pulse(t, .58, .08)]
        turn = (36 if clip == 'idle_alt' else 11)*pulse(t, .46, .32)-4*breath
        neck_yaw = turn*.24
        if clip == 'idle_alt':
            nod += 17*pulse(t, .52, .31)
            tail_el = [-16, -32, -40, -36, -22, 8]
    elif clip in ('walk', 'stalk', 'climb'):
        low = clip == 'stalk'
        cycle = cos(2*w)
        amp = .6 if low else 1.
        hip += V((0, .82*sin(w), (-10.5 if low else -1.7)+amp*cycle))
        pelvic_yaw = -6*cos(w+.28)
        yaw = [pelvic_yaw*.7, 0, -pelvic_yaw*.72]
        pitch = [4+1.6*cycle, -1.5, (-14 if low else -3)-6*cycle]
        neck_pitch = (-49 if low else -12)+2*cos(2*w+.8)
        nod = (-9 if low else -5)+1.8*sin(2*w)
        tail_el = ([-12, -20, -24, -23, -10, 4] if low else [-4, 6, 12, 21, 33, 54])
        tail_yaw = [(10+i*2)*sin(w-i*.37) for i in range(6)]
        blink = 0
        if clip == 'climb':
            hip.z -= 5.5+1.6*cycle
            pitch = [7+4*cycle, -6, -8-4*cycle]
            neck_pitch, nod = -21, -28
            tail_el = [-8, -15, -16, -17, -11, 0]
    elif clip == 'run':
        extension = cos(w-tau*.323)
        hip.z = 23.8-3.42*cos(w-tau*.137)
        tilt = 12*cos(w-tau*.11)
        arch = 9-16*extension
        pitch = [arch+tilt, tilt-1, -arch+tilt-3]
        pelvic_pitch = arch*.75
        nod, neck_pitch = -8+4*cos(w), -31+5*sin(w)
        ears, blink = [35, -35], 0
        tail_el = [5+15*sin(w-i*.49) for i in range(6)]
        tail_yaw = [3*sin(w-i*.37) for i in range(6)]
    elif clip in ('jump', 'attack'):
        short = clip == 'attack'
        tuck = pulse(t, .17, .17)
        drive = pulse(t, .355, .144)
        air = pulse(t, .535, .237)
        impact = pulse(t, .81, .19)
        strike = pulse(t, .56, .26) if short else 0
        hip.z += -10*tuck-9.6*impact-1.6*drive
        pitch = [7*tuck+17*air, 22*drive-12*air, -22*tuck+25*drive-26*air-18*impact]
        neck_pitch = -38*tuck-8*drive-48*air-30*impact
        nod = 19*drive-21*air-12*impact
        ears = [30*(air+tuck), -30*(air+tuck)]
        tail_el = [a*(1-ease(t/.245)+ease((t-.815)/.185))-16*air+12*sin(w-i*.39)
                   for i, a in enumerate(tail_el)]
    elif clip == 'pounce_ready':
        wiggle = sin(2*w)
        hip += V((-2, 1.65*wiggle, -7.5+.66*cos(4*w)))
        pelvic_yaw = wiggle*9
        yaw = [pelvic_yaw*.5, -4*wiggle, -9*wiggle]
        pitch = [4, -10, -20]
        neck_pitch, nod = -49, -10
        ears = [8, -9]
        tail_el = [-16, -24, -16, -8, 7+8*sin(5*w), 24+15*sin(5*w)]
        tail_yaw = [12*wiggle-i*4*sin(5*w-i*.6) for i in range(6)]
    elif seated:
        hip = V((-10.8, 0, 9.35))
        pitch = [34, 55, 60+1.8*breath]
        neck_pitch, nod = 12, 3+2*breath
        turn = 12*sin(w)
        ears = [20*pulse(t, .24, .12), 5*sin(w)]
        tail_el = [-55, -47, -17, 0, 1, 6]
        tail_yaw = [17, 63, 107, 141, 168, 174+7*breath]
        if clip == 'groom':
            lick = (.5-.5*cos(w*3))
            turn, roll, nod = 16, -12, -40-11*lick
            neck_pitch, jaw = -28-4*lick, -18*lick
            blink = .42+.5*lick
    elif lying or clip == 'death':
        settle = ease((t-.05)/.65) if clip == 'death' else 1
        hip.z = mix(27.5, 10.25+.23*breath, settle)
        pitch = [3*settle, 0, -6*settle]
        neck_pitch, nod = -5*settle, -5+breath
        turn = -14*breath
        tail_el = [-49, -42, -27, -10, 4, 4]
        tail_yaw = [13, 61, 110, 142, 160, 177+7*breath]
        if clip == 'sleep':
            yaw = [12, 72, 138]
            neck_yaw, turn, neck_pitch, nod, roll = 181, 232, -58, -16+1.6*breath, 11
            blink = 1
            ears = [7*breath, -19*pulse(t, .67, .065)]
            tail_el = [-37, -49, -44, -1, 18, 33+5*breath]
            tail_yaw = [-119, -55, 24, 76, 98, 94+6*sin(2*w)]
        elif clip == 'death':
            blink = settle
            neck_pitch, nod, roll = -59*settle, -18*settle, 32*settle
            turn = -27*settle
            tail_yaw = [mix(8, a, settle) for a in tail_yaw]
            tail_el = [mix(30, a, settle) for a in tail_el]
    elif clip == 'call':
        cry = pulse(t, .45, .34)
        jaw = -33*cry
        nod, neck_pitch, turn = 23*cry, 11*cry, 6*breath
        blink = .74*cry
        ears = [20*cry, -20*cry]
        tail_el = [a-32*(1-pulse(t, .58, .5)) for a in tail_el]
    elif clip == 'eat':
        chew = cos(3*w)
        hip.z -= 3
        pitch = [-7, -16, -27]
        neck_pitch, nod, jaw = -106+5*chew, -56+7*chew, -9-9*chew
        turn = 6*breath
        tail_el = [-10, -22, -32, -30, -20, 6]
    elif clip == 'hit':
        recoil = pulse(t, .29, .3)
        hip += V((-3, -2, -3))*recoil
        pitch = [6*recoil, 0, -7*recoil]
        turn, roll, nod = -32*recoil, 20*recoil, 19*recoil
        blink = recoil
        ears = [49*recoil, -49*recoil]
        tail_el = [v-42*recoil for v in tail_el]

    # Allow for the heavier belly, wider skull and longer tail in ground poses.
    if lying or clip == 'death':
        hip.z += settle*(5.6*baby+2.55*tom)
        if clip == 'death':
            neck_pitch += settle*(18*baby+8*tom)
        if mother:
            tail_el = [a*.64 for a in tail_el]
    if seated:
        hip.z += 2.15*baby+.18*tom
        if mother:
            tail_el = [a*.65 for a in tail_el]
    if clip == 'eat' and not fox:
        hip.z += 3.6*baby+2.2*tom
        neck_pitch += 12*baby
    if age < 1 and clip in ('idle', 'idle_alt', 'walk', 'call'):
        # A kitten carries its short tail like a flag.
        tail_el = [mix(v, a+4*sin(w-i*.5), baby)
                   for i, (v, a) in enumerate(zip(tail_el, [48, 69, 82, 88, 98, 125]))]
        nod += 6*baby
    if old and clip == 'walk':
        hip.z = 26+.35*cos(2*w)
        hip.y *= .4
        yaw = [v*.4 for v in yaw]
        pitch = [v*.44 for v in pitch]
        pelvic_yaw *= .45
        nod = -10+sin(2*w)
        neck_pitch = -24+cos(2*w)
        tail_el = [-15, -28, -35, -39, -34, -18]
    if mother and clip in ('idle', 'walk', 'stalk', 'pounce_ready'):
        tail_el = [a+4*sin(w-.4*i) for i, a in enumerate([36, 59, 71, 79, 87, 107])]
        tail_yaw = [12+12*sin(w-.42*i) for i in range(6)]
    if action == 'paw_raised':
        # Poids sur la patte droite. Un frémissement de l'oreille interrompt l'arrêt.
        hip += V((-.8, -1.12, -3))
        pitch = [1, -3, -9]
        neck_pitch, nod, turn = -24, -4, 6
        ears = [13*pulse(t, .7, .07), -7]
        tail_el = [31, 51, 65, 76, 80, 90+4*breath]
        tail_yaw = [7, 9, 11, 12, 14, 14+6*breath]
        blink = 0
    elif action == 'carry_mouse':
        jaw, nod, neck_pitch = -24, 6+1.4*breath, 4
        turn = 3*sin(w)
    elif action == 'lie_nursing':
        hip.z = 13+.32*breath
        pitch = [1, -1, 2]
        turn, neck_yaw = 9, 1
        neck_pitch, nod, roll = -27, -29, -70
        blink = .85+.15*breath
        tail_el = [-3, -7, -13, -19, -25, -36]
        tail_yaw = [-5, -7, -10, -8, -8, -4]
    elif action in ('crawl', 'knead', 'suckle'):
        # Les coudes entourent le ventre et les postérieurs restent repliés.
        hip.z = (15.8 if kit else 10.6)+.28*sin(2*w)
        neck_pitch = (-49 if kit else -27)+2*breath
        nod, turn = -9+3*sin(2*w), 4*sin(w)
        tail_el = [-31, -45, -49, -42, -25, -5] if kit else [-19, -30, -35, -26, -15, -3]
        tail_yaw = [6+4*i+7*sin(w-i*.45) for i in range(6)]
        blink = 1
        if action == 'crawl':
            hip.y = 1.42*breath
            yaw = [-6*breath, -4*breath, 7*breath]
            turn, neck_pitch = 11*breath, -60+4*cos(2*w)
        elif action == 'suckle':
            jaw = -7-6*cos(4*w)
            nod, neck_pitch, turn = 5+3*cos(4*w), -66+1.2*sin(4*w), 1.5*breath
    elif action == 'play_pounce':
        roll = -19*air+12*impact
        turn = 9*air-8*impact
        hip.y += 3*impact
        pitch[2] += 9*impact+8*air
        neck_pitch += 22*air
        blink = impact
    elif action == 'threat':
        hip.z = 28+.22*breath
        pitch = [23, .6*breath, -24]
        pelvic_pitch = 17
        neck_pitch, nod, jaw = -46, -8, -6-20*pulse(t, .38, .28)
        ears = [63, -63]
        tail_el = [6, -28, -45, -54, -46, -23]
        tail_yaw = [3*i+9*sin(w-i*.28) for i in range(6)]
        blink = 0
    if fox:
        tail_el = [-17, -23, -29, -33, -29, -15]
        tail_yaw = [(4+2*i)*sin(w-i*.4) for i in range(6)]
        if action == 'idle':
            neck_pitch, nod = -9+breath, -4+breath
            turn *= 1.6
        elif action == 'trot':
            hip.z = 26+2.2*cos(2*w-2.46)
            neck_pitch, nod = -18+2*breath, -6+breath
            tail_el = [-9-3*i+4*sin(2*w-.4*i) for i in range(6)]
        elif action == 'sniff':
            # Long chanfrein au ras de la piste, balancement à gauche puis à droite.
            pitch = [-5, -12, -20]
            neck_pitch, nod, turn = -71+1.5*cos(4*w), -37+2*cos(4*w), 19*breath
            jaw, neck_yaw = 0, 9*breath
        elif action in ('flee', 'pounce'):
            tail_el = [-6+9*sin(w-.48*i) for i in range(6)]
            if action == 'pounce':
                pitch[1] += 11*drive
                neck_pitch += 8*air
                nod -= 4*air
    pose = {'Root': (V((0, 0, 0)), rot()), 'Pelvis': (hip, rot(pelvic_yaw, pelvic_pitch))}
    for i, k in enumerate(spine):
        pose[k] = bind_part(pose, k), rot(yaw[i], pitch[i])
    pose['Neck'] = bind_part(pose, 'Neck'), rot(neck_yaw, neck_pitch)
    head_rot = rot(turn, nod, roll)
    pose['Head'] = bind_part(pose, 'Head'), head_rot
    pose['Jaw'] = bind_part(pose, 'Jaw'), head_rot @ rot(0, jaw)
    lid = bind_part(pose, 'Lids') - head_rot @ X*(.36+.44*baby)*ease((blink-.74)/.26)
    pose['Lids'] = lid, head_rot @ Matrix.Diagonal((1, 1, 1-.93*blink))
    for i, s in enumerate(sides):
        name = 'Ear'+tag[s]
        pose[name] = bind_part(pose, name), head_rot @ rot(ears[i], abs(ears[i])*.64, -s*4)
    for i, k in enumerate(tails):
        pose[k] = bind_part(pose, k), rot(-tail_yaw[i], -tail_el[i])

    for front in (False, True):
        for s in sides:
            p = bones[limb(front, s)[-1]][0].copy()
            rake, angle, heading = (6 if front else 22), 0, 0
            slide, lift = 0, 0
            if action in speed:
                dx, dz, swing = gait(action, t, front, s)
                p.x += dx
                p.z += dz
                p.y += s*dz*(.46 if front else .075)
                slide = dx*(.235 if front else .07)
                lift = min(1.7, dz*.34) if front else 0
                rake += dx*(1.95 if front else 1.78)
                if clip == 'stalk':
                    rake += 26 if front else 29
                    lift += 3.45 if front else 0
                angle = -33*sin(swing*tau)*sin(swing*pi)
                if clip == 'run':
                    p.y = s*(3.74 if front else 7.4)*girth+s*dz*.088
                    angle = -46*sin(swing*tau)*sin(swing*pi)
                    rake += (14 if front else -11)*sin(pi*swing)
                    slide = dx*(.205 if front else .082)
                if clip == 'climb':
                    rake += 26
                    if front:
                        p.x += 3.25
                        slide += 1.15
                        lift += sin(w*2+.55)*1.5
            elif seated:
                if front:
                    p.x = 6.9-s*1.3
                    rake = 13
                    slide = 1.8
                    if clip == 'groom' and s == 1:
                        p = V((14.55, 2.95, 19.4+1.5*lick+.7*sin(3*w)))
                        rake, angle = 116, 55
                else:
                    p.x, p.y, rake = -3.2, s*6, 80
            elif lying or clip == 'death':
                if front:
                    p.x = mix(p.x, 17.6+s*1.12, settle)
                    rake = mix(6, 76, settle)
                else:
                    p.x = mix(p.x, -5.7, settle)
                    rake = mix(22, 78, settle)
                if clip == 'sleep':
                    if front:
                        p = V((-14.3 if s > 0 else -13.1, 12.5-s*2, 1.85))
                        heading = 141 if s < 0 else 180
                    else:
                        p = V((-6.8, 4.65+s*4.55, 1.85))
                        heading = 16 if s < 0 else 38
            elif clip == 'pounce_ready':
                rake += 38
                if front:
                    p.x += 1
                else:
                    p.x += 3
                    p.z += max(0, .84*s*sin(2*w))
            elif clip in ('jump', 'attack'):
                rake += 28*(tuck+impact)
                if front:
                    p.x += 16*drive+22*air+4*strike
                    p.z += 21*drive+11*air
                    p.y += s*(3.6*strike)
                    angle = -24*drive-18*air
                    rake += 64*drive+39*air
                else:
                    p.x += 5*tuck-18*drive-20*air
                    p.z += (3.35+4.6*baby+1.7*tom)*drive+8*air
                    angle = -52*drive-44*air
                    rake -= 46*drive+47*air
            elif clip == 'eat':
                if front:
                    rake = 32
                    p.x += 1.4
            else:
                # Contrapposto at rest. Both sides read in a profile silhouette.
                p.x += s*(-1.86 if front else 2.17)
                if front:
                    slide = -.25*s
                    rake = 10-6*s
            if action == 'paw_raised' and front and s == 1:
                p = V((18.8, 4.4, 11.6))
                rake, angle, slide = 59, -46, 1.75
            elif action == 'lie_nursing':
                p.x = 18.6-4*s if front else -11.2+s*2
                p.y = s*5.45
                p.z = 3+s
                rake = 71 if front else 50
                heading = s*7
            elif action in ('crawl', 'knead', 'suckle'):
                phase = (1+s*sin(w))/2
                if front:
                    reach = 6.8 if action == 'crawl' else 3.5
                    p.x = (18.4 if kit else 16.4)+reach*phase
                    p.y = s*(5.6*girth+phase)
                    lift_paw = (5.8 if kit else 3.55) if action == 'knead' else 2.4
                    # Keep one forepaw planted throughout the weight transfer.
                    release = ease(1-2*phase)
                    p.z += lift_paw*release
                    rake = 63+12*phase
                    angle = -13*release
                    slide = 2*phase
                elif action == 'crawl':
                    p.x = -12.7-5*phase
                    p.z += 1.4*ease(2*phase-1)
                    p.y *= 1.56
                    rake, heading = 61, s*39
            elif action == 'play_pounce' and front:
                p.z -= air*(4+s*2)
                p.y += s*air*5
                p.y += s*impact*5
                angle -= (15+s*12)*air
            elif action == 'threat':
                p.x *= .86
                p.y *= 1.25
            elif old and action == 'walk':
                angle *= .38
            solve_leg(pose, front, s, p, rake, angle, heading, slide, lift)
    if action == 'lie_nursing':
        side = rot(roll=91)
        for k, (p, matrix) in pose.items():
            if k != 'Root':
                pose[k] = side @ (p-hip)+V((hip.x, 0, 7.71+.14*breath)), side @ matrix
    if clip == 'climb':
        slope = rot(0, 54)
        for k, (p, matrix) in pose.items():
            if k != 'Root':
                pose[k] = slope @ p, slope @ matrix
    return pose


def bake(rig):
    rest = {b.name: b.matrix_local.copy() for b in rig.data.bones}
    reset = {k: m.inverted() @ rest.get(bones[k][2], Matrix.Identity(4)) for k, m in rest.items()}
    for clip, count in frames.items():
        prev, channels = {}, {}
        for f in range(count+1):
            t = (f % count if clip != 'death' else f)/count
            pose = animate(clip, t)
            inv = {None: Matrix.Identity(4)}
            for name, (_, _, parent) in bones.items():
                pos, delta = pose[name]
                m = (axes @ delta @ axes.transposed() @ rest[name].to_3x3()).to_4x4()
                m.translation = axes @ pos*unit
                inv[name] = m.inverted()
                loc, q, scale = (reset[name] @ inv[parent] @ m).decompose()
                if name in prev and prev[name].dot(q) < 0:
                    q.negate()
                prev[name] = q
                for path, values in [('location', loc), ('rotation_quaternion', q), ('scale', scale)]:
                    if path == 'scale' and name != 'Lids':
                        continue
                    for j, value in enumerate(values):
                        channels.setdefault((name, path, j), []).extend([f, value])
        action = bpy.data.actions.new(clip)
        action.use_fake_user = True
        slot = action.slots.new('OBJECT', rig.name)
        layer = action.layers.new('Baked IK')
        bag = layer.strips.new(type='KEYFRAME').channelbag(slot, ensure=True)
        for (name, path, j), values in channels.items():
            fc = bag.fcurves.new(rig.pose.bones[name].path_from_id(path), index=j)
            fc.keyframe_points.add(count+1)
            fc.keyframe_points.foreach_set('co', values)
            for key in fc.keyframe_points:
                key.interpolation = 'LINEAR'
            fc.update()
        if mother or tom:
            key = rig.children[0].data.shape_keys
            prop = action.slots.new('KEY', key.name)
            bag = layer.strips[0].channelbag(prop, ensure=True)
            fc = bag.fcurves.new(key.key_blocks[1].path_from_id('value'))
            amount = float(clip in ('carry_mouse', 'threat'))
            for f in (0, count):
                fc.keyframe_points.insert(f, amount)
            # The glTF exporter only discovers shape slots bound in the NLA.
            track = key.animation_data_create().nla_tracks.new()
            strip = track.strips.new(clip, 0, action)
            strip.action_slot = prop
            track.mute = True
    if mother or tom:
        key.animation_data.action = bpy.data.actions['idle']
    rig.animation_data_create().action = bpy.data.actions['idle']
    scene.frame_set(0)


def export():
    rig = build()
    bake(rig)
    result = bpy.ops.export_scene.gltf(
        filepath=str(out), export_format='GLB', export_animation_mode='ACTIONS',
        export_anim_single_armature=True, export_force_sampling=True,
        export_frame_range=False, export_optimize_animation_size=True,
        export_vertex_color='MATERIAL', export_copyright='Velours 3D / CC0 1.0')
    assert result == {'FINISHED'}
    raw = out.read_bytes()
    doc = json.loads(raw[20:20+struct.unpack_from('<I', raw, 12)[0]])
    if mother or tom:
        assert all(any(c['target']['path'] == 'weights' for c in a['channels'])
                   for a in doc['animations']), 'Missing morph track'
    assert sorted(a['name'] for a in doc['animations']) == sorted(frames)
    prim = doc['meshes'][0]['primitives'][0]
    assert 'COLOR_0' in prim['attributes']
    print(out, doc['accessors'][prim['indices']]['count']//3, 'tris,',
          len(doc['skins'][0]['joints']), 'bones,', len(doc['animations']), 'clips')


if __name__ == '__main__':
    export()
