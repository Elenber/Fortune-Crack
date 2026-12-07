"""Prepare downloaded Tripo mesh in a separate background Blender process."""
import bpy
import bmesh
import json
import math
import tempfile
from pathlib import Path
from mathutils import Vector

ROOT = Path(__file__).resolve().parent
OUT = ROOT.parent.parent / 'assets' / 'cookies'
OUT.mkdir(parents=True, exist_ok=True)
TEMP = ROOT.parent.parent / '.studioigor' / 'checks' / 'cookie-blender-temp'
TEMP.mkdir(parents=True, exist_ok=True)
tempfile.tempdir = str(TEMP)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=str(ROOT / 'fortune_cookie_cozy_source.glb'))
meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
bpy.ops.object.select_all(action='DESELECT')
for obj in meshes:
    obj.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
bpy.ops.object.join()
source = bpy.context.object
source.name = 'CookieSource'
bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
# Tripo stands the folded cookie upright. Lay it down, then set physical dimensions.
source.rotation_euler.x = math.pi / 2
bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
source.dimensions = (0.08, 0.06, 0.025)
bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
points = [source.matrix_world @ Vector(c) for c in source.bound_box]
center = Vector(((min(p.x for p in points)+max(p.x for p in points))/2,
                 (min(p.y for p in points)+max(p.y for p in points))/2,
                 min(p.z for p in points)))
for v in source.data.vertices:
    v.co -= center
source.location = (0, 0, 0)
for image in bpy.data.images:
    if image.size[0] > 1024 or image.size[1] > 1024:
        image.scale(1024, 1024)
# Keep the baked colour, use a controlled matte material instead of a dense
# generator normal map that exaggerates facets after strong simplification.
colour = next(i for i in bpy.data.images if 'basecolor' in i.name.lower())
material = bpy.data.materials.new('CookieCozyMatte')
material.use_nodes = True
shader = material.node_tree.nodes.get('Principled BSDF')
shader.inputs['Roughness'].default_value = 0.88
shader.inputs['Metallic'].default_value = 0.0
shader.inputs['Specular IOR Level'].default_value = 0.2
texture = material.node_tree.nodes.new('ShaderNodeTexImage')
texture.image = colour
material.node_tree.links.new(texture.outputs['Color'], shader.inputs['Base Color'])
source.data.materials.clear()
source.data.materials.append(material)
bm = bmesh.new()
bm.from_mesh(source.data)
bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=0.000001)
seen = set()
islands = []
for vertex in bm.verts:
    if vertex in seen:
        continue
    group, pending = [], [vertex]
    seen.add(vertex)
    while pending:
        current = pending.pop()
        group.append(current)
        for edge in current.link_edges:
            other = edge.other_vert(current)
            if other not in seen:
                seen.add(other)
                pending.append(other)
    islands.append(group)
largest = max(len(group) for group in islands)
debris = [vertex for group in islands if len(group) < largest * 0.04 for vertex in group]
if debris:
    bmesh.ops.delete(bm, geom=debris, context='VERTS')
boundary = [edge for edge in bm.edges if edge.is_boundary]
if boundary:
    bmesh.ops.holes_fill(bm, edges=boundary, sides=16)
bmesh.ops.triangulate(bm, faces=list(bm.faces))
bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
print('SOURCE_ISLANDS', sorted([len(group) for group in islands], reverse=True)[:12])
bm.to_mesh(source.data)
bm.free()
report = {'source_task': '6c4eeb09-1de4-4293-b030-126a55da1167', 'assets': []}

def duplicate(name):
    obj = source.copy()
    obj.data = source.data.copy()
    obj.name = name
    bpy.context.collection.objects.link(obj)
    return obj

def simplify(obj, target):
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    tri = obj.modifiers.new('Triangles', 'TRIANGULATE')
    bpy.ops.object.modifier_apply(modifier=tri.name)
    count = len(obj.data.polygons)
    if count > target:
        dec = obj.modifiers.new('RuntimeBudget', 'DECIMATE')
        dec.ratio = target / count
        dec.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=dec.name)
    for face in obj.data.polygons:
        face.use_smooth = True

def export(obj, filename):
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(filepath=str(OUT / filename), export_format='GLB',
                              use_selection=True, export_yup=True)
    tris = sum(len(p.vertices)-2 for p in obj.data.polygons)
    report['assets'].append({'file': filename, 'triangles': tris,
                             'bytes': (OUT / filename).stat().st_size,
                             'blender_dimensions_m': list(obj.dimensions)})

hero = duplicate('FortuneCookie_Cozy')
simplify(hero, 1500)
export(hero, 'fortune_cookie_cozy.glb')
for side in (-1, 1):
    shell = hero.copy()
    shell.data = hero.data.copy()
    bpy.context.collection.objects.link(shell)
    shell.name = 'CookieHalfLeft' if side < 0 else 'CookieHalfRight'
    bm = bmesh.new()
    bm.from_mesh(shell.data)
    result = bmesh.ops.bisect_plane(bm, geom=list(bm.verts)+list(bm.edges)+list(bm.faces),
        dist=0.000001, plane_co=(0,0,0), plane_no=(side,0,0), clear_outer=True)
    cut = [edge for edge in result['geom_cut'] if isinstance(edge,bmesh.types.BMEdge) and edge.is_boundary]
    if cut:
        bmesh.ops.holes_fill(bm, edges=cut, sides=0)
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(shell.data)
    bm.free()
    export(shell, 'cookie_half_left.glb' if side < 0 else 'cookie_half_right.glb')
    shell.hide_render = True
# A pair of convex low-poly lobes retains the silhouette/central fold without
# carrying the generator's microgeometry into 275000 instances.
parts = []
for side in (-1,1):
    part = duplicate('PileLobe')
    bm = bmesh.new()
    bm.from_mesh(part.data)
    bmesh.ops.bisect_plane(bm, geom=list(bm.verts)+list(bm.edges)+list(bm.faces),
        dist=0.000001, plane_co=(0,0,0), plane_no=(side,0,0), clear_outer=True)
    vertices = [v.co.copy() for v in bm.verts]
    bm.free()
    bm = bmesh.new()
    for co in vertices:
        bm.verts.new(co)
    hull = bmesh.ops.convex_hull(bm, input=list(bm.verts), use_existing_faces=False)
    unused = [v for v in bm.verts if not v.link_faces]
    if unused:
        bmesh.ops.delete(bm,geom=unused,context='VERTS')
    bmesh.ops.triangulate(bm,faces=list(bm.faces))
    bm.to_mesh(part.data)
    bm.free()
    simplify(part,20)
    parts.append(part)
bpy.ops.object.select_all(action='DESELECT')
for part in parts:
    part.select_set(True)
bpy.context.view_layer.objects.active=parts[0]
bpy.ops.object.join()
pile=bpy.context.object
pile.name='FortuneCookie_PileLOD'
pile_mat=bpy.data.materials.new('CookiePileMatte')
pile_mat.use_nodes=True
pile_shader=pile_mat.node_tree.nodes.get('Principled BSDF')
pile_shader.inputs['Base Color'].default_value=(0.68,0.36,0.10,1)
pile_shader.inputs['Roughness'].default_value=0.92
pile_shader.inputs['Specular IOR Level'].default_value=0.15
pile.data.materials.clear()
pile.data.materials.append(pile_mat)
export(pile, 'fortune_cookie_pile_lod.glb')
pile.hide_render = True
source.hide_render = True

# A neutral review render of the actual exported silhouette/material.
bpy.ops.object.select_all(action='DESELECT')
hero.select_set(True)
bpy.context.view_layer.objects.active = hero
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.samples = 32
scene.render.resolution_x = 1000
scene.render.resolution_y = 800
scene.render.resolution_percentage = 100
scene.world.color = (0.5,0.5,0.5)
def aim(obj, point):
    obj.rotation_euler = (Vector(point)-obj.location).to_track_quat('-Z','Y').to_euler()
bpy.ops.object.camera_add(location=(0.09,-0.12,0.10))
camera = bpy.context.object
camera.data.type = 'ORTHO'
camera.data.ortho_scale = 0.112
aim(camera,(0,0,0.012))
scene.camera = camera
for at, power, size in [((0,-0.08,0.14),0.3,0.15), ((-0.1,0.08,0.08),0.12,0.12)]:
    bpy.ops.object.light_add(type='AREA', location=at)
    lamp=bpy.context.object
    lamp.data.energy=power
    lamp.data.shape='DISK'
    lamp.data.size=size
    aim(lamp,(0,0,0))
scene.view_settings.view_transform = 'AgX'
scene.render.film_transparent = True
scene.render.image_settings.file_format = 'PNG'
scene.render.filepath = str(ROOT/'cookie_review.png')
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'fortune_cookie_cozy.blend'))
bpy.ops.render.render(write_still=True)
(ROOT/'asset_report.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
print('COOKIE_ASSETS',json.dumps(report))
