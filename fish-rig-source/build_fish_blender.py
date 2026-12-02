"""Build and verify the Catch a Critter fish rigs with Blender 4.4."""

import base64
import hashlib
import json
import math
import struct
import sys
from collections import Counter, defaultdict
from pathlib import Path

import bpy
import bmesh
from mathutils import Matrix, Vector

WORK = Path(__file__).resolve().parent
sys.path.insert(0, str(WORK))
from fish_art import (  # noqa: E402
    Art, BOX, CHANNEL_UNITS, EMBER, GLOW, PALETTE_NAMES, SAMPLE_COUNT, colors,
    make_clip, read_art, rotate, sample_clip,
)

OUT = WORK.parent / 'outputs'
UNIT = 0.28
AXES = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))
INK = (0.010, 0.020, 0.035)
SAND = (0.60, 0.80, 0.87)
TEAL = (0.19, 0.81, 0.76)
FONT_ROOT = Path('C:/Windows/Fonts')
GALLERY = (
    ('Leafy Guppy', 'FAN TAIL', -5.45, 1.72, 0, 1.07),
    ('Frostbite Narwhal', 'STEPPED TUSK', 0, 1.72, 0, 1.15),
    ('Alien Angler', 'HINGED LURE', 5.45, 1.72, 0, 1.07),
    ('Inferno Megalodon', 'HINGED JAW', -5.45, -2.12, 0, 1.13),
    ('Icicle Eel', 'SIX SPINE JOINTS', 0, -2.12, 0, 1.12),
    ('Galaxy Manta', 'THREE JOINTS PER WING', 5.45, -2.06, 33, 1.12),
)


def axis(point):
    return AXES @ Vector(point)


def srgb(value):
    v = value / 255
    return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4


def color_material(name, rgb, emission=0, linear=False):
    color = tuple(rgb) if linear else tuple(srgb(x) for x in rgb)
    key = (tuple(round(v, 5) for v in color), emission)
    if key not in MATERIAL_CACHE:
        mat = bpy.data.materials.new(name)
        mat.diffuse_color = (*color, 1.0)
        mat.use_nodes = True
        shader = mat.node_tree.nodes.get('Principled BSDF')
        shader.inputs['Base Color'].default_value = (*color, 1.0)
        shader.inputs['Roughness'].default_value = 0.37
        if emission:
            shader.inputs['Emission Color'].default_value = (*color, 1.0)
            shader.inputs['Emission Strength'].default_value = emission
        MATERIAL_CACHE[key] = mat
    return MATERIAL_CACHE[key]


MATERIAL_CACHE = {}


def template(piece):
    x, y, z = (v * 0.5 for v in piece.size)
    if piece.kind == BOX:
        verts = [(-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z),
                 (-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)]
        faces = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (3, 7, 6, 2), (0, 4, 7, 3), (1, 2, 6, 5)]
    else:
        verts = [(-x, -y, -z), (x, -y, -z), (x, -y, z), (-x, -y, z), (-x, y, z), (x, y, z)]
        faces = [(0, 1, 2, 3), (3, 2, 5, 4), (0, 4, 5, 1), (0, 3, 4), (1, 5, 2)]

    # One chamfer catches a strip of light without smoothing out the brick silhouette.
    bm = bmesh.new()
    points = [bm.verts.new(v) for v in verts]
    for face in faces:
        bm.faces.new([points[i] for i in face])
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    amount = min(0.019 if piece.relief else 0.028, min(piece.size) * (0.12 if piece.relief else 0.095))
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=amount, segments=1, affect='EDGES', clamp_overlap=True)
    bm.verts.index_update()
    verts = [tuple(v.co) for v in bm.verts]
    faces = [tuple(v.index for v in f.verts) for f in bm.faces]
    bm.free()
    return verts, faces


def mesh_for(art, target):
    verts, faces, mat_indices = [], [], []
    weights = defaultdict(list)
    for piece in art.pieces:
        pv, pf = template(piece)
        start = len(verts)
        for v in pv:
            u = rotate(v, piece.rotation)
            point = tuple(a + b for a, b in zip(u, piece.center))
            verts.append(tuple(axis(point) * UNIT))
        faces.extend(tuple(start + i for i in f) for f in pf)
        mat_indices.extend([piece.color] * len(pf))
        weights[piece.joint].extend(range(start, len(verts)))

    name = art.entry['name']
    mesh = bpy.data.meshes.new(name + ' | Studded skin')
    mesh.from_pydata(verts, [], faces)
    if mesh.validate():
        raise ValueError('Invalid topology in ' + name)
    mesh.update()
    for i, rgb in enumerate(colors(art.entry['primary'], art.entry['secondary'])):
        role = PALETTE_NAMES[i]
        emission = 0.76 if i in (GLOW, EMBER) else 0.0
        mesh.materials.append(color_material(name + ' / ' + role, rgb, emission))
    mesh.polygons.foreach_set('material_index', mat_indices)
    skin = bpy.data.objects.new(name + ' | Skin', mesh)
    target.objects.link(skin)
    for index, joint in enumerate(art.joints):
        assert weights[index], (name, joint.name)
        group = skin.vertex_groups.new(name=joint.name)
        group.add(weights[index], 1.0, 'REPLACE')
    mesh.calc_loop_triangles()
    assert len(mesh.loop_triangles) < 20000, (name, len(mesh.loop_triangles))
    return skin, len(mesh.loop_triangles)


def bone_family(joint):
    if joint.channel == 'body':
        return 'Swim control', 'THEME04'
    if joint.channel in ('head', 'jaw', 'barbel', 'lure'):
        return 'Face and feelers', 'THEME03'
    if joint.channel in ('spine', 'eel', 'tail', 'ray_tail', 'fluke_tip', 'caudal'):
        return 'Spine and tail', 'THEME09'
    return 'Fins and wings', 'THEME05'


def skeleton(art, target):
    name = art.entry['name']
    armature = bpy.data.armatures.new(name + ' | Skeleton')
    armature.display_type = 'STICK'
    rig = bpy.data.objects.new(name + ' | Rig', armature)
    rig.show_in_front = True
    target.objects.link(rig)
    rig['Critter ID'] = art.entry['id']
    rig['Swim style'] = art.action
    rig['Loop length (seconds)'] = art.frames / 30
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    bones = []
    for joint in art.joints:
        b = armature.edit_bones.new(joint.name)
        b.head = axis(joint.pivot) * UNIT
        b.tail = axis(joint.tip) * UNIT
        if joint.parent >= 0:
            b.parent = bones[joint.parent]
        b.use_connect = False
        b.use_deform = True
        bones.append(b)
    bpy.ops.object.mode_set(mode='OBJECT')
    for joint in art.joints:
        group, tint = bone_family(joint)
        b = armature.bones[joint.name]
        collection = armature.collections.get(group) or armature.collections.new(group)
        collection.assign(b)
        b.color.palette = tint
        armature.bones[joint.name].inherit_scale = 'NONE'
        pose_bone = rig.pose.bones[joint.name]
        pose_bone.lock_scale = (True, True, True)
        if joint.parent >= 0:
            pose_bone.lock_location = (True, True, True)
    rig.select_set(False)
    return rig


def rotation_matrix(roll, yaw, pitch):
    return (Matrix.Rotation(roll, 3, 'X') @ Matrix.Rotation(yaw, 3, 'Y') @ Matrix.Rotation(pitch, 3, 'Z'))


def idle_action(art, rig, clip):
    period = art.frames
    for i, joint in enumerate(art.joints):
        p = rig.pose.bones[joint.name]
        p.rotation_mode = 'QUATERNION'
        rest = p.bone.matrix_local.to_3x3()
        align = rest.transposed() @ AXES
        reverse = align.transposed()
        for sample in range(SAMPLE_COUNT + 1):
            frame = 1 + period * sample / SAMPLE_COUNT
            values = tuple(channel[sample % SAMPLE_COUNT] / unit for channel, unit in zip(clip[i], CHANNEL_UNITS))
            p.rotation_quaternion = (align @ rotation_matrix(*values[3:]) @ reverse).to_quaternion()
            p.keyframe_insert('rotation_quaternion', frame=frame, group=joint.name)
            if joint.parent < 0:
                p.location = (align @ Vector(values[:3])) * UNIT
                p.keyframe_insert('location', frame=frame, group=joint.name)

    animation = rig.animation_data
    action = animation.action
    action.name = 'Idle | ' + art.entry['name']
    action.use_fake_user = True
    action.use_frame_range = True
    action.frame_start = 1
    action.frame_end = 1 + period
    action.use_cyclic = True
    action['Swim style'] = art.action
    action.layers[0].name = art.action

    bag = action.layers[0].strips[0].channelbag(animation.action_slot)
    step = period / SAMPLE_COUNT
    for fc in bag.fcurves:
        kfs = fc.keyframe_points
        for i, key in enumerate(kfs):
            y = key.co.y
            f = key.co.x
            sample = i % SAMPLE_COUNT
            slope = (kfs[(sample + 1) % SAMPLE_COUNT].co.y - kfs[(sample - 1) % SAMPLE_COUNT].co.y) / 6
            key.interpolation = 'BEZIER'
            key.handle_left_type = 'FREE'
            key.handle_right_type = 'FREE'
            key.handle_left = (f - step / 3, y - slope)
            key.handle_right = (f + step / 3, y + slope)
        fc.modifiers.new('CYCLES')
        fc.update()
        for phase in (0, 0.327, 0.99):
            f = 1 + phase * period
            assert abs(fc.evaluate(f) - fc.evaluate(f + period)) < 2e-5
    return action.name


def select_scene(scene):
    bpy.context.window.scene = scene


def stage_scene(name):
    scene = bpy.data.scenes.new(name)
    scene.unit_settings.system = 'METRIC'
    scene.render.fps = 30
    scene.frame_start = 1
    scene.frame_end = 7200
    return scene


def object_on(scene, name, data):
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    return obj


def camera(scene, scale, look=(0, 0, 0), direction=(0.23, -0.94, 0.32)):
    cam = object_on(scene, 'Camera | catalogue', bpy.data.cameras.new(scene.name + ' camera'))
    cam.data.type = 'ORTHO'
    cam.data.ortho_scale = scale * UNIT
    cam.location = Vector(look) + Vector(direction).normalized() * (34 * UNIT)
    cam.rotation_euler = (Vector(look) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    scene.camera = cam
    return cam


def area(scene, label, x, y, z, power, color, size):
    data = bpy.data.lights.new(label, 'AREA')
    data.energy = power
    data.color = color
    data.shape = 'DISK'
    data.size = size * UNIT
    lamp = object_on(scene, label, data)
    lamp.location = Vector((x, y, z)) * UNIT
    lamp.rotation_euler = (-lamp.location).to_track_quat('-Z', 'Y').to_euler()


def light(scene):
    world = bpy.data.worlds.new(scene.name + ' light')
    world.use_nodes = True
    world.node_tree.nodes.get('Background').inputs[0].default_value = (0.22, 0.27, 0.37, 1)
    world.node_tree.nodes.get('Background').inputs[1].default_value = 0.46
    scene.world = world
    area(scene, 'Key | broad warm', 1, -8, 12, 540, (1.0, 0.86, 0.71), 12)
    area(scene, 'Fill | blue', -9, -2, 4, 230, (0.56, 0.77, 1.0), 9)
    area(scene, 'Edge | clean white', 4, 5, 8, 750, (0.81, 0.91, 1.0), 9)


def shift(cam, x, y, z=0):
    return cam.rotation_euler.to_matrix() @ (Vector((x, y, z)) * UNIT)


def card(scene, cam, name, cx, cy, w, h, rgb, depth=-3.5):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(-w / 2, -h / 2, 0), (w / 2, -h / 2, 0), (w / 2, h / 2, 0), (-w / 2, h / 2, 0)], [], [(0, 1, 2, 3)])
    o = object_on(scene, name, mesh)
    o.location = shift(cam, cx, cy, depth)
    o.rotation_euler = cam.rotation_euler
    o.scale = (UNIT, UNIT, UNIT)
    o.data.materials.append(color_material(name, rgb, 0.6, linear=True))
    return o


def label(scene, cam, title, x, y, size, rgb, align='LEFT', font=None):
    text = bpy.data.curves.new(title, 'FONT')
    text.body = title
    text.align_x = align
    text.align_y = 'CENTER'
    text.size = size * UNIT
    if font:
        text.font = font
    o = object_on(scene, title, text)
    o.location = shift(cam, x, y, -3.23)
    o.rotation_euler = cam.rotation_euler
    o.data.materials.append(color_material('Printed type', rgb, 1.0, linear=True))


def copy_rig(rig, skin, target):
    link = rig.copy()
    target.objects.link(link)
    model = skin.copy()
    target.objects.link(model)
    model.parent = link
    model.matrix_parent_inverse = Matrix.Identity(4)
    model.location = (0, 0, 0)
    model.modifiers[0].object = link
    return link


def render_settings(scene, width, height):
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 20
    scene.cycles.use_denoising = True
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = 'AgX'
    scene.render.image_settings.file_format = 'PNG'
    scene.render.image_settings.color_mode = 'RGB'


def gallery(gal, originals, count):
    select_scene(gal)
    cam = camera(gal, 18.2)
    light(gal)
    render_settings(gal, 1800, 1185)
    face = bpy.data.fonts.load(str(FONT_ROOT / 'segoeuib.ttf')) if (FONT_ROOT / 'segoeuib.ttf').exists() else None
    regular = bpy.data.fonts.load(str(FONT_ROOT / 'segoeui.ttf')) if (FONT_ROOT / 'segoeui.ttf').exists() else None
    for font in (face, regular):
        if font:
            font.pack()
    card(gal, cam, 'Deep water backdrop', 0, 0, 26, 20, INK, -3.67)
    label(gal, cam, 'CATCH A CRITTER', -8.13, 5.15, 0.34, TEAL, font=face)
    label(gal, cam, 'The fish collection', -8.15, 4.50, 0.67, (0.90, 0.96, 0.99), font=face)
    label(gal, cam, str(count) + ' animated rigs', 8.10, 4.75, 0.34, SAND, align='RIGHT', font=regular)
    for name, subtitle, x, y, turn, scale in GALLERY:
        target = bpy.data.collections.new(name)
        gal.collection.children.link(target)
        rig, skin = originals[name]
        clone = copy_rig(rig, skin, target)
        clone.location = shift(cam, x, y)
        clone.scale = (scale,) * 3
        clone.rotation_euler = (math.radians(turn), 0, math.radians(-8 if turn else 0))
        card(gal, cam, name + ' panel', x, y - 0.04, 5.20, 3.54, (0.024, 0.050, 0.079))
        label(gal, cam, name, x - 2.38, y - 1.26, 0.327, (0.91, 0.97, 0.99), font=face)
        label(gal, cam, subtitle, x - 2.38, y - 1.59, 0.205, SAND, font=regular)
    gal.frame_set(27)
    for screen in bpy.data.screens:
        for a in screen.areas:
            if a.type == 'VIEW_3D':
                space = a.spaces.active
                space.overlay.show_overlays = False
                space.region_3d.view_perspective = 'CAMERA'
                space.region_3d.view_camera_zoom = 13
                space.shading.color_type = 'MATERIAL'


def to_lua(value):
    if isinstance(value, (tuple, list)):
        return '{' + ','.join(map(to_lua, value)) + '}'
    if isinstance(value, str):
        return json.dumps(value, ensure_ascii=True)
    if isinstance(value, float):
        return ('%.5f' % value).rstrip('0').rstrip('.') or '0'
    return str(value)


def packed_geometry(art, labels):
    records = bytearray()
    for p in art.pieces:
        flags = p.kind | (2 if p.relief else 0)
        records.extend(struct.pack('<BBBBhhhHHHhhh', labels[p.name], p.joint + 1, p.color + 1, flags,
                                   *(round(v * 1000) for v in p.center), *(round(v * 1000) for v in p.size),
                                   *(round(v * 10000) for v in p.rotation)))
    return base64.b64encode(records).decode()


def packed_curves(clip):
    records = bytearray()
    for joint in clip:
        mask = sum(1 << axis for axis, ch in enumerate(joint) if any(ch))
        records.append(mask)
        for axis, ch in enumerate(joint):
            if mask & (1 << axis):
                records.extend(struct.pack('<' + 'b' * SAMPLE_COUNT, *ch))
    return base64.b64encode(records).decode(), hashlib.sha256(records).hexdigest()


def write_runtime_data(arts, clips, triangles):
    labels = sorted(set(p.name for art in arts for p in art.pieces))
    assert len(labels) < 255
    labels_by_index = {name: i + 1 for i, name in enumerate(labels)}
    target = WORK / 'studio_data'
    target.mkdir(exist_ok=True)
    (target / 'Labels.lua').write_text('return ' + to_lua(labels) + '\n', encoding='utf-8')
    entries = defaultdict(list)
    report = []
    for art, clip in zip(arts, clips):
        e = art.entry
        curves, fingerprint = packed_curves(clip)
        geom = packed_geometry(art, labels_by_index)
        joints = [(b.name, b.parent + 1, *b.pivot) for b in art.joints]
        line = '[' + to_lua(e['id']) + ']=' + to_lua((art.action, art.frames, art.extent, geom, curves, joints)) + ','
        entries[e['biome']].append(line)
        report.append(dict(id=e['id'], name=e['name'], body=art.form, idle=art.action, frames=art.frames,
                           joints=len(art.joints), pieces=len(art.pieces), extent=art.extent,
                           triangles=triangles[e['id']], clip_hash=fingerprint))

    assert len({e['clip_hash'] for e in report}) == len(arts)
    for biome, rows in entries.items():
        (target / (biome + '.lua')).write_text('return {\n' + '\n'.join(rows) + '\n}\n', encoding='utf-8')
    (WORK / 'fish_checks.json').write_text(json.dumps(report, indent=2), encoding='utf-8')
    print('Fish rigs:', len(arts), 'Biomes:', len(entries), 'Joints range:', min(len(a.joints) for a in arts),
          'to', max(len(a.joints) for a in arts), 'Parts max:', max(len(a.pieces) for a in arts), flush=True)


def main():
    print('Blender', bpy.app.version_string, flush=True)
    assert bpy.app.version[:2] == (4, 4)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    gal = bpy.context.scene
    gal.name = '00 | Fish Gallery'
    gal.unit_settings.system = 'METRIC'
    gal.render.fps = 30
    gal.frame_start, gal.frame_end = 1, 7200
    bpy.data.texts.new('Start here').write(
        'CATCH A CRITTER\n\nChoose a biome scene from the scene selector to work on its individual fish.\n'
        'Each fish has a named rig, one rigid-weighted mesh, and an Idle action. Select the rig and enter Pose Mode '
        'to inspect the joint groups. Studs and panel edges are part of the skin geometry.\n\n'
        'Play the timeline to see the idle. The action range is one cycle, with repeating curves for playback past it. '
        'The Gallery uses linked copies of six of the original rigs. All lengths use 0.28 metres per stud.\n'
    )

    arts = list(read_art(WORK))
    clips = [make_clip(a) for a in arts]
    if '--' in sys.argv and 'data' in sys.argv[sys.argv.index('--') + 1:]:
        write_runtime_data(arts, clips, {a.entry['id']: 0 for a in arts})
        return
    counts = Counter(a.entry['biome'] for a in arts)
    scenes = {biome: stage_scene('%02d | %s' % (i, biome)) for i, biome in enumerate(counts, 1)}
    position = Counter()
    originals, triangles = {}, {}
    for art, clip in zip(arts, clips):
        biome = art.entry['biome']
        scene = scenes[biome]
        select_scene(scene)
        if position[biome] == 0:
            cam = camera(scene, 31.5)
            render_settings(scene, 1500, 780)
            light(scene)
        cam = scene.camera
        name = art.entry['name']
        folder = bpy.data.collections.new(name)
        scene.collection.children.link(folder)
        rig = skeleton(art, folder)
        skin, count = mesh_for(art, folder)
        skin.parent = rig
        mod = skin.modifiers.new('Rigid skin weights', 'ARMATURE')
        mod.object = rig
        idle_action(art, rig, clip)
        i = position[biome]
        row = i // 5
        col = i % 5
        row_total = min(counts[biome] - row * 5, 5)
        rig.location = shift(cam, (col - (row_total - 1) / 2) * 5.75, 2.30 - row * 4.55)
        if art.kind == 'ray':
            rig.rotation_euler.x = math.radians(26)
        position[biome] += 1
        originals[name] = (rig, skin)
        triangles[art.entry['id']] = count
        if position[biome] == counts[biome]:
            scene.frame_set(22)
            print(f'Finished {biome}: {position[biome]} rigs', flush=True)

    write_runtime_data(arts, clips, triangles)
    gallery(gal, originals, len(arts))
    for name, (rig, skin) in originals.items():
        assert len(rig.data.bones) == len(skin.vertex_groups)
        assert skin.modifiers[0].object == rig
    bpy.context.preferences.filepaths.save_version = 0
    OUT.mkdir(exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / 'Catch a Critter - Fish Rigs.blend'), compress=True)
    gal.render.filepath = str(OUT / 'Catch a Critter - Fish Gallery.png')
    bpy.ops.render.render(write_still=True)


if __name__ == '__main__':
    main()
