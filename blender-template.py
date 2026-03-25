"""
Blender scene template for blender-to-app pipeline.

This script runs headlessly via: blender --background --python scene.py

Environment variables set by the pipeline:
  OUTPUT_BLEND - path to save .blend file
  OUTPUT_GLB   - path to export .glb file

Customize the "BUILD YOUR SCENE" section below.
"""
import bpy
import bmesh
import math
import random
import os

# --- SETUP ---
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
for mat in bpy.data.materials:
    bpy.data.materials.remove(mat)

random.seed(42)

OUTPUT_BLEND = os.environ.get('OUTPUT_BLEND', '/tmp/scene.blend')
OUTPUT_GLB = os.environ.get('OUTPUT_GLB', '/tmp/scene.glb')


# ============================================
# BUILD YOUR SCENE BELOW
# ============================================

# Example: a simple terrain with some objects

# Ground plane
bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, 0))
ground = bpy.context.active_object
ground.name = "Ground"

# Subdivide for terrain
bpy.ops.object.mode_set(mode='EDIT')
bm = bmesh.from_edit_mesh(ground.data)
bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=20)
bmesh.update_edit_mesh(ground.data)
bpy.ops.object.mode_set(mode='OBJECT')

# Add some height variation
for v in ground.data.vertices:
    v.co.z = math.sin(v.co.x * 0.3) * 0.5 + math.cos(v.co.y * 0.2) * 0.4

bpy.ops.object.shade_smooth()

# Ground material
mat = bpy.data.materials.new(name="Ground")
mat.use_nodes = True
bsdf = mat.node_tree.nodes["Principled BSDF"]
bsdf.inputs["Base Color"].default_value = (0.2, 0.5, 0.15, 1)
bsdf.inputs["Roughness"].default_value = 0.9
ground.data.materials.append(mat)

# A cube
bpy.ops.mesh.primitive_cube_add(size=2, location=(0, 0, 1.5))
cube = bpy.context.active_object
cube.name = "Cube"
cube_mat = bpy.data.materials.new(name="CubeMat")
cube_mat.use_nodes = True
bsdf = cube_mat.node_tree.nodes["Principled BSDF"]
bsdf.inputs["Base Color"].default_value = (0.8, 0.2, 0.2, 1)
cube.data.materials.append(cube_mat)

# ============================================
# END OF SCENE
# ============================================


# --- LIGHTING ---
bpy.ops.object.light_add(type='SUN', location=(0, 0, 20))
sun = bpy.context.active_object
sun.data.energy = 3
sun.data.color = (1, 0.95, 0.85)
sun.rotation_euler = (math.radians(45), math.radians(15), math.radians(30))

# --- CAMERA ---
bpy.ops.object.camera_add(location=(15, -15, 10))
cam = bpy.context.active_object
cam.rotation_euler = (math.radians(60), 0, math.radians(45))
bpy.context.scene.camera = cam

# --- WORLD ---
world = bpy.data.worlds.new("Sky")
bpy.context.scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes["Background"]
bg.inputs["Color"].default_value = (0.4, 0.6, 0.9, 1)

# --- RENDER SETTINGS ---
bpy.context.scene.render.engine = 'BLENDER_EEVEE'
bpy.context.scene.render.resolution_x = 1920
bpy.context.scene.render.resolution_y = 1080

# --- SAVE & EXPORT ---
bpy.ops.wm.save_as_mainfile(filepath=OUTPUT_BLEND)
print(f"Saved to {OUTPUT_BLEND}")

bpy.ops.export_scene.gltf(
    filepath=OUTPUT_GLB,
    export_format='GLB',
    use_selection=False,
    export_apply=False,
    export_materials='EXPORT',
    export_colors=True,
    export_lights=False,
)
print(f"Exported to {OUTPUT_GLB}")
