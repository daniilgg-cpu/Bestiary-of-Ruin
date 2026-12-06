import bpy, math
from mathutils import Vector, Euler

SRC = "volf.glb"
OUT = "volf_rigged.glb"

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)

meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
print("MESHES:", [(o.name, len(o.data.vertices)) for o in meshes])
mesh = max(meshes, key=lambda o: len(o.data.vertices))
bpy.ops.object.select_all(action='DESELECT')
mesh.select_set(True)
bpy.context.view_layer.objects.active = mesh
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

minv = Vector((1e9, 1e9, 1e9)); maxv = Vector((-1e9, -1e9, -1e9))
for v in mesh.data.vertices:
    w = v.co
    minv = Vector((min(minv.x, w.x), min(minv.y, w.y), min(minv.z, w.z)))
    maxv = Vector((max(maxv.x, w.x), max(maxv.y, w.y), max(maxv.z, w.z)))

l = maxv.x - minv.x
w = maxv.y - minv.y
h = maxv.z - minv.z
print("BBOX SIZE l,w,h:", l, w, h)

zx0, zx1 = minv.x, maxv.x
zy0, zy1 = minv.y, maxv.y
zz0, zz1 = minv.z, maxv.z

body_y = (zy0 + zy1) / 2.0
spine_z = zz0 + 0.60 * h
chest_z = zz0 + 0.66 * h
leg_top_z = zz0 + 0.50 * h
knee_z = zz0 + 0.24 * h
foot_z = zz0 + 0.02 * h
front_x = zx0 + 0.74 * l
back_x = zx0 + 0.22 * l
off_y = 0.20 * w
tilt = 0.03 * l

BONES = []
def bone(name, head, tail, parent=None):
    BONES.append((name, Vector(head), Vector(tail), parent))

bone("Spine", (zx0 + 0.30 * l, body_y, spine_z), (zx0 + 0.62 * l, body_y, spine_z))
bone("Chest", (zx0 + 0.62 * l, body_y, chest_z), (zx0 + 0.86 * l, body_y, chest_z), "Spine")
bone("Neck", (zx0 + 0.86 * l, body_y, chest_z + 0.02 * h), (zx0 + 0.94 * l, body_y, chest_z + 0.08 * h), "Chest")
bone("Head", (zx0 + 0.94 * l, body_y, chest_z + 0.08 * h), (zx1 + 0.03 * l, body_y, chest_z + 0.10 * h), "Neck")
bone("Tail1", (zx0 + 0.10 * l, body_y, spine_z), (zx0 + 0.02 * l, body_y, spine_z + 0.04 * h), "Spine")
bone("Tail2", (zx0 + 0.02 * l, body_y, spine_z + 0.04 * h), (zx0 - 0.06 * l, body_y, spine_z + 0.02 * h), "Tail1")
for tag, x, parent in (("F", front_x, "Chest"), ("B", back_x, "Spine")):
    for side, y in (("L", zy0 + 0.24 * w), ("R", zy1 - 0.24 * w)):
        bone("Leg" + side + tag + "Upper", (x - tilt, y, leg_top_z), (x + tilt, y, knee_z), parent)
        bone("Leg" + side + tag + "Lower", (x + tilt, y, knee_z), (x - tilt, y, foot_z), "Leg" + side + tag + "Upper")

arm_data = bpy.data.armatures.new("WolfRig")
arm = bpy.data.objects.new("WolfArmature", arm_data)
bpy.context.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm
arm.select_set(True)
bpy.ops.object.mode_set(mode='EDIT')
for name, head, tail, parent in BONES:
    eb = arm_data.edit_bones.new(name)
    eb.head = head
    eb.tail = tail
    eb.roll = 0.0
    if parent:
        eb.parent = arm_data.edit_bones[parent]
bpy.ops.object.mode_set(mode='OBJECT')

def seg_dist(p, a, b):
    ab = b - a
    denom = ab.length_squared
    if denom < 1e-12:
        return (p - a).length
    t = ((p - a).dot(ab)) / denom
    t = max(0.0, min(1.0, t))
    return (p - (a + ab * t)).length

verts = mesh.data.vertices
groups = {name: mesh.vertex_groups.new(name=name) for name, _, _, _ in BONES}

bone_data = [(name, head, tail) for name, head, tail, _ in BONES]
EPS = 0.02
for vi, v in enumerate(verts):
    p = v.co
    scores = []
    for name, head, tail in bone_data:
        d = seg_dist(p, head, tail)
        scores.append((1.0 / ((d + EPS) ** 3), name))
    scores.sort(reverse=True)
    top = scores[:4]
    total = sum(s for s, _ in top)
    if total <= 0:
        continue
    for s, name in top:
        groups[name].add([vi], s / total, 'REPLACE')

weighted = sum(1 for v in verts if any(g.weight > 0.0001 for g in v.groups))
print("PROC WEIGHTS DONE, weighted verts:", weighted, "/", len(verts))

mod = mesh.modifiers.new("Armature", 'ARMATURE')
mod.object = arm
mesh.parent = arm

bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode='POSE')
bpy.context.scene.render.fps = 24

FRAMES = 40
legs = {
    "LegLF": 0.0, "LegRB": 0.0,
    "LegRF": math.pi, "LegLB": math.pi,
}
for f in range(1, FRAMES + 1):
    t = 2.0 * math.pi * (f - 1) / FRAMES
    bpy.context.scene.frame_set(f)
    for name, phase in legs.items():
        swing = 0.55 * math.sin(t + phase)
        knee = 0.40 * math.sin(t + phase - math.pi / 2.0)
        up = arm.pose.bones[name + "Upper"]
        lo = arm.pose.bones[name + "Lower"]
        up.rotation_mode = 'XYZ'
        lo.rotation_mode = 'XYZ'
        up.rotation_euler = Euler((swing, 0.0, 0.0))
        lo.rotation_euler = Euler((knee, 0.0, 0.0))
        up.keyframe_insert("rotation_euler", frame=f)
        lo.keyframe_insert("rotation_euler", frame=f)
    spine = arm.pose.bones["Spine"]
    spine.rotation_mode = 'XYZ'
    spine.location = (0.0, 0.0, 0.025 * h * math.sin(2.0 * t))
    spine.keyframe_insert("location", frame=f)
    tail = arm.pose.bones["Tail1"]
    tail.rotation_mode = 'XYZ'
    tail.rotation_euler = Euler((0.25 * math.sin(t), 0.0, 0.0))
    tail.keyframe_insert("rotation_euler", frame=f)
    head = arm.pose.bones["Head"]
    head.rotation_mode = 'XYZ'
    head.rotation_euler = Euler((0.08 * math.sin(2.0 * t + 1.0), 0.0, 0.0))
    head.keyframe_insert("rotation_euler", frame=f)

if arm.animation_data and arm.animation_data.action:
    arm.animation_data.action.name = "Walk"
    arm.animation_data.action.use_fake_user = True
print("ANIMATION DONE, bones:", len(arm_data.bones))

bpy.ops.object.mode_set(mode='OBJECT')
bpy.ops.object.select_all(action='DESELECT')
mesh.select_set(True)
arm.select_set(True)
bpy.ops.export_scene.gltf(
    filepath=OUT,
    export_format='GLB',
    use_selection=True,
    export_animations=True,
    export_skins=True,
    export_yup=True,
)
print("EXPORTED", OUT)
