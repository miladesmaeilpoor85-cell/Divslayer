"""Original 3D study of the existing Zabol jar silhouette; run in Blender."""
import math
import random
from pathlib import Path
import bpy

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
TAU = math.tau


def mat(name, rgb, rough=0.76):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*rgb, 1)
    m.use_nodes = True
    p = m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value = (*rgb, 1)
    p.inputs["Roughness"].default_value = rough
    return m


clay = mat("Terracotta", (0.38, 0.115, 0.040))
lip = mat("Warm rim", (0.55, 0.189, 0.065))
dark = mat("Dark slip", (0.158, 0.072, 0.043))
ochre = mat("Ochre slip", (0.79, 0.49, 0.18))
inner = mat("Fired interior", (0.18, 0.063, 0.029))


def ceramic_texture(material):
    # Deterministic wrapped slip and firing variation, not copied from the sprite.
    size = 128
    randomizer = random.Random(137)
    pixels = []
    for y in range(size):
        v = y / (size - 1)
        for x in range(size):
            u = x / size
            a = u * TAU
            mottle = (0.057 * math.sin(13*a + 12*v)
                      + 0.024 * math.sin(29*a - 28*v)
                      + 0.066 * math.sin(5*a + 10*v) * math.cos(40*v + a)
                      + randomizer.uniform(-.041, .041))
            throwing_rings = .04 * math.sin(TAU*(12*v + .16*math.cos(3*a)))
            amt = 1.0 + mottle*2 + throwing_rings
            # Warm middle from irregular firing, darker foot and mouth.
            amt *= .78 + .29 * math.sin(math.pi * (.12 + v*.81))
            rgb = (.54*amt, .17*amt, .069*amt)
            for low, high in ((.108, .221), (.673, .765)):
                if low < v < high:
                    k = (v-low)/(high-low)
                    tooth = abs((u * 20) % 1.0 - .5) * 2
                    border = k < .11 or k > .89
                    etched = abs(k - (.24 + tooth*.49)) < .105
                    dot = abs(k - .23) < .05 and abs(tooth - .53) < .11
                    pigment = (.61, .38, .185) if border or etched or dot else (.18, .083, .062)
                    rgb = tuple(component * amt for component in pigment)
            pixels.extend((*rgb, 1.0))
    image = bpy.data.images.new("Zabol fired clay - wrap", width=size, height=size, alpha=False)
    image.pixels[:] = pixels
    image.pack()
    tree = material.node_tree
    tex = tree.nodes.new("ShaderNodeTexImage")
    tex.image = image
    tex.extension = "REPEAT"
    tree.links.new(tex.outputs["Color"], tree.nodes.get("Principled BSDF").inputs["Base Color"])


ceramic_texture(clay)


def mesh(name, verts, faces, material):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    ob.data.materials.append(material)
    for p in me.polygons:
        p.use_smooth = True
    return ob


def lathe(name, profile, material, segments=32):
    v = [(r*math.cos(TAU*i/segments), r*math.sin(TAU*i/segments), z)
         for z, r in profile for i in range(segments)]
    f = [(row*segments+i, row*segments+(i+1)%segments, (row+1)*segments+(i+1)%segments, (row+1)*segments+i)
         for row in range(len(profile)-1) for i in range(segments)]
    return mesh(name, v, f, material)


def tube(name, points, radius, material, sides=6):
    from mathutils import Vector
    verts, faces = [], []
    for i, point in enumerate(points):
        tangent = (Vector(points[min(i+1, len(points)-1)]) - Vector(points[max(0, i-1)])).normalized()
        seed = Vector((0, 0, 1)) if abs(tangent.z) < .96 else Vector((0, 1, 0))
        left = tangent.cross(seed).normalized()
        up = tangent.cross(left).normalized()
        for j in range(sides):
            a = TAU*j/sides
            verts.append(tuple(Vector(point) + radius*(math.cos(a)*left + math.sin(a)*up)))
    for i in range(len(points)-1):
        for j in range(sides):
            faces.append((i*sides+j, i*sides+(j+1)%sides, (i+1)*sides+(j+1)%sides, (i+1)*sides+j))
    return mesh(name, verts, faces, material)


outer = [(0,.02),(.018,.28),(.06,.32),(.14,.37),(.25,.45),(.41,.52),(.57,.53),
         (.69,.49),(.77,.42),(.83,.33),(.89,.27),(.96,.27),(1.0,.307),
         (1.04,.31),(1.055,.282),(1.053,.247),(1.02,.240),(.95,.241),(.85,.25),
         (.76,.28),(.70,.286),(.69,.005)]
body = lathe("Hollow clay body", outer, clay)
uv = body.data.uv_layers.new(name="ClayWrap")
shaft = 32
for poly in body.data.polygons:
    row, i = divmod(poly.index, shaft)
    a, b = i / shaft, (i + 1) / shaft
    lo, hi = outer[row][0] / 1.055, outer[row + 1][0] / 1.055
    for loop, co in zip(poly.loop_indices, ((a, lo), (b, lo), (b, hi), (a, hi))):
        uv.data[loop].uv = co
for m in [inner, lip]:
    body.data.materials.append(m)
for poly in body.data.polygons:
    row = poly.index // 32
    poly.material_index = 1 if row >= 16 else (2 if 11 <= row <= 15 else 0)

for side in [-1,1]:
    pts=[(side*(.376+.188*math.sin(i*math.pi/12)),.015,.901-.292*i/12) for i in range(13)]
    tube("Loop handle",pts,.045,lip)
# Export all mesh parts as one editable asset with four-ish draw groups.
bpy.ops.object.select_all(action="SELECT")
bpy.context.view_layer.objects.active = body
bpy.ops.object.join()
bpy.ops.export_scene.gltf(filepath=str(Path(__file__).with_name("zabol_jar.glb")), export_format="GLB")
