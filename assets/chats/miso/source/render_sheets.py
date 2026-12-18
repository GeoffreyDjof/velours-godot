"""Re-import exported GLBs and render 6 paired samples per clip with Workbench."""
import argparse
import sys
from math import cos, sin, tau, radians
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Vector, Matrix

p = argparse.ArgumentParser()
p.add_argument('--assets', type=Path, default=Path(__file__).resolve().parents[1])
p.add_argument('--out', type=Path, default=Path('renders'))
p.add_argument('--vuena', type=Path, default=Path(__file__).resolve().parents[2] / 'vuena' / 'vuena.glb')
p.add_argument('--only', nargs='*')
args = p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
args.out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
render = scene.render
render.engine = 'BLENDER_WORKBENCH'
render.fps = 60
render.resolution_percentage = 100
render.image_settings.file_format = 'PNG'
render.image_settings.color_mode = 'RGB'
render.dither_intensity = 0
scene.view_settings.view_transform = 'Standard'
scene.display.render_aa = '16'
sh = scene.display.shading
sh.light = 'STUDIO'
sh.studio_light = 'paint.sl'
sh.show_specular_highlight = False
sh.show_object_outline = False
sh.show_shadows = False
sh.show_cavity = True
sh.cavity_type = 'WORLD'
sh.cavity_ridge_factor = .3
sh.cavity_valley_factor = 1.15
scene.display.matcap_ssao_distance = .016
sh.color_type = 'VERTEX'
scene.world = bpy.data.worlds.new('Paper')
scene.world.color = (.79, .79, .775)
cam = bpy.data.objects.new('Orthographic', bpy.data.cameras.new('Contact sheet'))
scene.collection.objects.link(cam)
cam.data.type = 'ORTHO'
cam.location, cam.rotation_euler = (0, -6, 0), (radians(90), 0, 0)
scene.camera = cam
stage = bpy.data.collections.new('Stage')
scene.collection.children.link(stage)
slate = (.065, .097, .127)
rust = (.51, .106, .028)


def load(path):
    previous = set(scene.objects)
    existing = set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=str(path.resolve()))
    objects = set(scene.objects)-previous
    rig = next(o for o in objects if o.type == 'ARMATURE')
    obj = next(o for o in objects if o.name.startswith('cat_LOD0'))
    for o in objects:
        o.hide_render = True
    anim = {a.name.split('.')[0]: a for a in set(bpy.data.actions)-existing}
    return rig, obj, anim


def color_reference(mesh):
    # Workbench exposes one colour mode per scene. Sample the reference's UV
    # albedo on a denser copy, retaining the exact original facet positions.
    image = mesh.materials[0].node_tree.nodes['Image Texture'].image
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.subdivide_edges(bm, edges=list(bm.edges), cuts=5, use_grid_fill=True)
    bm.to_mesh(mesh)
    bm.free()
    width, height = image.size
    pixels = np.empty(width*height*4, np.float32)
    image.pixels.foreach_get(pixels)
    uv = np.empty(len(mesh.loops)*2, np.float32)
    mesh.uv_layers.active.data.foreach_get('uv', uv)
    ix, iy = (uv.reshape(-1, 2)*[width, height]).astype(int).T
    values = pixels.reshape(height, width, 4)[iy % height, ix % width]
    mesh.color_attributes.new(name='Color', type='FLOAT_COLOR', domain='CORNER').data.foreach_set('color', values.ravel())


def snapshot(asset, clip, phase):
    rig, obj, anim = asset
    act = anim[clip]
    rig.animation_data.action = act
    rig.animation_data.action_slot = act.slots[0]
    f = act.frame_range[1]*phase
    scene.frame_set(int(f), subframe=f-int(f))
    graph = bpy.context.evaluated_depsgraph_get()
    deps = obj.evaluated_get(graph)
    mesh = bpy.data.meshes.new_from_object(deps, depsgraph=graph)
    mesh.transform(deps.matrix_world)
    if not mesh.color_attributes:
        color_reference(mesh)
    return mesh


def put(mesh, x, z, depth=0):
    ob = bpy.data.objects.new('Print', mesh)
    stage.objects.link(ob)
    ob.location = (x, depth, z)
    return ob


def flat(mesh, color):
    attr = mesh.color_attributes.new(name='Ink', type='FLOAT_COLOR', domain='POINT')
    attr.data.foreach_set('color', np.tile((*color, 1.), len(attr.data)).astype(np.float32))


def label(text, x, z, size, color=slate, align='LEFT'):
    font = bpy.data.curves.new('Title', 'FONT')
    font.body = text
    font.align_x = align
    font.size = size
    font.space_character = 1.04
    obj = bpy.data.objects.new('Type', font)
    stage.objects.link(obj)
    bpy.context.view_layer.update()
    mesh = bpy.data.meshes.new_from_object(obj)
    bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.curves.remove(font)
    flat(mesh, color)
    put(mesh, x, z, -.8).rotation_euler.x = radians(90)


def rule(x, z, width, height, color, depth=-.76):
    mesh = bpy.data.meshes.new('Rule')
    mesh.from_pydata([(0, 0, 0), (width, 0, 0), (width, 0, height), (0, 0, height)], [], [(0, 1, 2, 3)])
    flat(mesh, color)
    return put(mesh, x, z, depth)


def clear():
    for obj in list(stage.objects):
        data = obj.data
        bpy.data.objects.remove(obj, do_unlink=True)
        if not data.users:
            bpy.data.meshes.remove(data)


def print_sheet(name, models, headings, angles, elevation, comparison=False):
    clear()
    n = len(models)
    projections, bounds = [], []
    for row, angle in enumerate(angles):
        rotation = Matrix.Rotation(radians(elevation[row]), 4, 'X') @ Matrix.Rotation(radians(angle), 4, 'Z')
        boxes = []
        for mesh in models:
            ob = put(mesh, 0, 0)
            ob.rotation_euler = rotation.to_euler()
            co = np.empty(len(mesh.vertices)*3, np.float32)
            mesh.vertices.foreach_get('co', co)
            projected = co.reshape(-1, 3) @ np.array(rotation.to_3x3()).T
            boxes.extend((projected.min(axis=0), projected.max(axis=0)))
            projections.append(ob)
        bounds.append([(min(p[i] for p in boxes), max(p[i] for p in boxes)) for i in [0, 2]])
    col = max(x[1]-x[0] for x, z in bounds)+.052
    row_h = max(z[1]-z[0] for x, z in bounds)+.065
    col = max(col, row_h*.99)
    width = n*col+.066
    height = 2*row_h+.228
    right, top = width/2-.055, height/2-.085
    cam.data.ortho_scale = width
    render.resolution_x = 2400 if comparison else 3000
    render.resolution_y = round(render.resolution_x*height/width)
    for i, ob in enumerate(projections):
        row, c = divmod(i, n)
        x, z = bounds[row]
        cx = (c-(n-1)*.5)*col
        cz = top-.136-row_h*(.5+row)
        ob.location = (cx-sum(x)/2, 0, cz-sum(z)/2)
        if row == 0:
            label(headings[c], cx, top-.106, .041 if comparison else .032, slate, 'CENTER')
            grey = (.50, .51, .51)
            if name == 'climb':
                slope = radians(54)
                rail = rule(ob.location.x-.295*cos(slope), ob.location.z+.295*sin(slope),
                            .59, .0028, grey, depth=.8)
                rail.rotation_euler.y = slope
            else:
                rule(cx-col*.45, ob.location.z-.003, col*.9, .0018, grey, depth=.8)
    label('VELOURS   /   3D', -right, top, .054, rust)
    label(name if not comparison else 'Comparaison', -.015, top, .057, slate, 'CENTER')
    if comparison:
        label('10 cm', right-.135, top, .035, slate, 'RIGHT')
        rule(right-.10, top+.01, .10, .003, slate)
        for endpoint in (right-.10, right):
            rule(endpoint, top+.002, .003, .019, slate)
    else:
        label('MISO     /     06 POSES', right, top, .035, slate, 'RIGHT')
    rule(-right, top-.037, right*2, .0028, slate)
    rule(-right, top-.136-row_h, right*2, .0014, (.55, .55, .54))
    render.filepath = str((args.out/(name+'.png')).resolve())
    bpy.ops.render.render(write_still=True)


cat = load(args.assets/'miso.glb')
for name in sorted(cat[2]):
    if args.only and name not in args.only:
        continue
    phases = [i/(5 if name == 'death' else 6) for i in range(6)]
    models = [snapshot(cat, name, t) for t in phases]
    overhead = 47 if name == 'sleep' else 19
    views = (90, 135) if name == 'sleep' else (-90, -37)
    print_sheet(name, models, [f'{t*100:02.0f} %' for t in phases], views, (0, overhead))
if not args.only or 'comparison' in args.only:
    other = load(args.assets/'ronce.glb')
    vuena = load(args.vuena)
    models = [snapshot(asset, 'idle', 0) for asset in (cat, other, vuena)]
    print_sheet('comparison', models, ['Miso', 'Ronce', 'Vuena   /   cat_LOD0'], (-90, -32), (0, 12), True)
