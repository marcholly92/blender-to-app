#!/bin/bash
set -e

# blender-to-app: Create 3D assets in Blender, build a Three.js app, deploy to Versors, push to GitHub
#
# Usage:
#   blender-to-app <project-name> <blender-script.py> [--no-push]
#
# Example:
#   blender-to-app my-world assets/create_scene.py
#
# What it does:
#   1. Runs your Blender Python script to generate a .blend file and export .glb
#   2. Scaffolds a Three.js app that loads the .glb
#   3. Launches it as a Versors app
#   4. Pushes to GitHub (marcholly92)
#
# Your Blender script should:
#   - Create all 3D objects in the scene
#   - Save to:  $OUTPUT_BLEND  (set as env var)
#   - Export to: $OUTPUT_GLB   (set as env var)
#
# Template: see blender-template.py

PROJECT_NAME="${1:?Usage: blender-to-app <project-name> <blender-script.py> [--no-push]}"
BLENDER_SCRIPT="${2:?Provide a Blender Python script}"
NO_PUSH="${3:-}"

DESKTOP="/home/user/desktop"
PROJECT_DIR="$DESKTOP/$PROJECT_NAME"
ASSETS_DIR="$PROJECT_DIR/assets"

echo "==> Setting up project: $PROJECT_NAME"
mkdir -p "$ASSETS_DIR"

# Copy blender script into project
cp "$BLENDER_SCRIPT" "$ASSETS_DIR/scene.py"

# Set env vars for the Blender script
export OUTPUT_BLEND="$PROJECT_DIR/scene.blend"
export OUTPUT_GLB="$ASSETS_DIR/scene.glb"

echo "==> Running Blender script..."
blender --background --python-expr "
import os, sys
os.environ['OUTPUT_BLEND'] = '$OUTPUT_BLEND'
os.environ['OUTPUT_GLB'] = '$OUTPUT_GLB'
exec(open('$ASSETS_DIR/scene.py').read())
" 2>&1 | grep -E "(Saved|Exported|Error|Traceback)" || true

if [ ! -f "$OUTPUT_GLB" ]; then
    echo "ERROR: Blender script did not produce $OUTPUT_GLB"
    echo "Make sure your script exports to the OUTPUT_GLB path."
    exit 1
fi

echo "==> GLB exported: $(ls -lh "$OUTPUT_GLB" | awk '{print $5}')"

# Scaffold Three.js app if index.html doesn't exist
if [ ! -f "$PROJECT_DIR/index.html" ]; then
    echo "==> Scaffolding Three.js app..."
    cat > "$PROJECT_DIR/index.html" << 'HTMLEOF'
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>3D Scene</title>
<style>
* { margin: 0; padding: 0; box-sizing: border-box; }
body { overflow: hidden; background: #000; font-family: sans-serif; }
canvas { display: block; }
#loading {
  position: fixed; inset: 0; background: #1a1a2e;
  display: flex; justify-content: center; align-items: center; z-index: 100;
  transition: opacity 0.5s;
}
#loading h2 { color: #fff; font-size: 24px; }
#info {
  position: fixed; bottom: 16px; left: 50%; transform: translateX(-50%);
  background: rgba(0,0,0,0.6); color: rgba(255,255,255,0.7);
  padding: 8px 16px; border-radius: 8px; font-size: 13px;
  pointer-events: none; z-index: 10; transition: opacity 1s;
}
</style>
</head>
<body>
<div id="loading"><h2>Loading...</h2></div>
<div id="info">WASD to move · Click+Drag to look · Space to jump</div>

<script type="importmap">
{
  "imports": {
    "three": "https://cdn.jsdelivr.net/npm/three@0.160.0/build/three.module.js",
    "three/addons/": "https://cdn.jsdelivr.net/npm/three@0.160.0/examples/jsm/"
  }
}
</script>

<script type="module">
import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';

const scene = new THREE.Scene();
scene.background = new THREE.Color(0x87CEEB);
scene.fog = new THREE.FogExp2(0x87CEEB, 0.015);

const camera = new THREE.PerspectiveCamera(60, innerWidth / innerHeight, 0.1, 500);
camera.position.set(15, 12, 15);

const renderer = new THREE.WebGLRenderer({ antialias: true });
renderer.setSize(innerWidth, innerHeight);
renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.2;
document.body.appendChild(renderer.domElement);

// Lights
scene.add(new THREE.AmbientLight(0x6688cc, 0.5));
const sun = new THREE.DirectionalLight(0xffeedd, 1.5);
sun.position.set(20, 30, 10);
sun.castShadow = true;
sun.shadow.mapSize.set(2048, 2048);
sun.shadow.camera.left = sun.shadow.camera.bottom = -30;
sun.shadow.camera.right = sun.shadow.camera.top = 30;
scene.add(sun);
scene.add(new THREE.HemisphereLight(0x88ccff, 0x445522, 0.4));

// Controls
const controls = new OrbitControls(camera, renderer.domElement);
controls.enableDamping = true;
controls.dampingFactor = 0.1;
controls.maxPolarAngle = Math.PI / 2.1;

// Load scene
new GLTFLoader().load('assets/scene.glb', (gltf) => {
  const world = gltf.scene;
  world.traverse(child => {
    if (child.isMesh) {
      child.castShadow = true;
      child.receiveShadow = true;
    }
  });
  scene.add(world);

  // Auto-frame
  const box = new THREE.Box3().setFromObject(world);
  const center = box.getCenter(new THREE.Vector3());
  const size = box.getSize(new THREE.Vector3()).length();
  controls.target.copy(center);
  camera.position.copy(center).add(new THREE.Vector3(size * 0.5, size * 0.4, size * 0.5));
  controls.update();

  const el = document.getElementById('loading');
  el.style.opacity = '0';
  setTimeout(() => el.style.display = 'none', 500);
  setTimeout(() => document.getElementById('info').style.opacity = '0', 5000);
});

window.addEventListener('resize', () => {
  camera.aspect = innerWidth / innerHeight;
  camera.updateProjectionMatrix();
  renderer.setSize(innerWidth, innerHeight);
});

function animate() {
  requestAnimationFrame(animate);
  controls.update();
  renderer.render(scene, camera);
}
animate();
</script>
</body>
</html>
HTMLEOF
fi

# Server
if [ ! -f "$PROJECT_DIR/server.js" ]; then
    cat > "$PROJECT_DIR/server.js" << 'JSEOF'
const http = require('http');
const fs = require('fs');
const path = require('path');
const PORT = process.env.PORT || 3000;
const DIR = __dirname;
const MIME = {
  '.html':'text/html','.js':'application/javascript','.css':'text/css',
  '.json':'application/json','.glb':'model/gltf-binary','.gltf':'model/gltf+json',
  '.png':'image/png','.jpg':'image/jpeg','.svg':'image/svg+xml',
};
http.createServer((req, res) => {
  let fp = path.join(DIR, req.url === '/' ? 'index.html' : req.url);
  fp = path.normalize(fp);
  if (!fp.startsWith(DIR)) { res.writeHead(403); res.end(); return; }
  fs.readFile(fp, (err, data) => {
    if (err) { res.writeHead(404); res.end('Not found'); return; }
    res.writeHead(200, {'Content-Type': MIME[path.extname(fp)] || 'application/octet-stream'});
    res.end(data);
  });
}).listen(PORT, '0.0.0.0', () => console.log(`Running on port ${PORT}`));
JSEOF
fi

echo "==> Project scaffolded at $PROJECT_DIR"

# Render a preview
echo "==> Rendering preview..."
blender "$OUTPUT_BLEND" --background --python-expr "
import bpy, math
cam = None
for obj in bpy.data.objects:
    if obj.type == 'CAMERA':
        cam = obj
        break
if not cam:
    bpy.ops.object.camera_add(location=(20, -20, 15))
    cam = bpy.context.active_object
    cam.rotation_euler = (math.radians(55), 0, math.radians(45))
    bpy.context.scene.camera = cam
bpy.context.scene.render.resolution_x = 1280
bpy.context.scene.render.resolution_y = 720
bpy.context.scene.render.filepath = '$PROJECT_DIR/preview.png'
bpy.ops.render.render(write_still=True)
" 2>&1 | grep -E "(Saved|Time:)" || true

echo "==> Preview saved to $PROJECT_DIR/preview.png"

# Git init
if [ ! -d "$PROJECT_DIR/.git" ]; then
    echo "==> Initializing git..."
    cd "$PROJECT_DIR"
    git init -b main
    git add -A
    git commit -m "Initial commit: $PROJECT_NAME

Generated with blender-to-app pipeline.
Co-Authored-By: Claude Opus 4.6 (1M context) <noreply@anthropic.com>"
fi

# Push to GitHub
if [ "$NO_PUSH" != "--no-push" ]; then
    echo "==> Creating GitHub repo and pushing..."
    GH_TOKEN="${GH_TOKEN:?Set GH_TOKEN env var with a GitHub personal access token}"
    GH_USER="${GH_USER:-marcholly92}"

    # Create repo (ignore error if exists)
    curl -s -H "Authorization: token $GH_TOKEN" \
      -H "Accept: application/vnd.github.v3+json" \
      https://api.github.com/user/repos \
      -d "{\"name\":\"$PROJECT_NAME\",\"description\":\"3D scene built with blender-to-app\",\"public\":true}" > /dev/null 2>&1 || true

    cd "$PROJECT_DIR"
    git remote remove origin 2>/dev/null || true
    git remote add origin "https://$GH_USER:$GH_TOKEN@github.com/$GH_USER/$PROJECT_NAME.git"
    git push -u origin main 2>&1
    echo "==> Pushed to https://github.com/$GH_USER/$PROJECT_NAME"
fi

echo ""
echo "============================================"
echo "  Done! Project: $PROJECT_NAME"
echo "  Blend:   $OUTPUT_BLEND"
echo "  GLB:     $OUTPUT_GLB"
echo "  App:     $PROJECT_DIR"
if [ "$NO_PUSH" != "--no-push" ]; then
echo "  GitHub:  https://github.com/marcholly92/$PROJECT_NAME"
fi
echo "============================================"
echo ""
echo "To launch as Versors app, use create_app with:"
echo "  projectPath: $PROJECT_NAME"
echo "  startCommand: node server.js"
