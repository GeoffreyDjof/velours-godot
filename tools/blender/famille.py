"""Recrée les huit GLB à partir du générateur de Miso et amorce leur import."""
import argparse
import json
from pathlib import Path
import struct
import subprocess

ROOT = Path(__file__).resolve().parents[2]
GENERATOR = ROOT / 'assets/chats/miso/source/generate_cat.py'
MODELS = {
    'chaton': ['--profile=chaton'],
    'frere': ['--profile=chaton', '--coat=cendre'],
    'soeur': ['--profile=chaton', '--coat=creme'],
    'jeune': ['--profile=jeune'],
    'vieux': ['--profile=vieux'],
    'mere': ['--profile=mere'],
    'matou': ['--profile=matou'],
    'renard': ['--profile=renard'],
}
ONCE = {'jump', 'attack', 'hit', 'call', 'death', 'play_pounce', 'pounce'}
LICENSE = """Velours 3D — {name}
Création originale de l’équipe Velours 3D, générée dans Blender à partir
du générateur de Miso (CC0). Aucun élément tiers.

SPDX-License-Identifier: CC0-1.0
Les auteurs placent le modèle, la robe, le squelette, les animations
et les réglages d’import dans le domaine public sous CC0 1.0 Universel,
dans toute la mesure permise par la loi.
https://creativecommons.org/publicdomain/zero/1.0/
"""


def generate(name):
    category = 'faune' if name == 'renard' else 'chats'
    folder = ROOT / 'assets' / category / name
    glb = folder / (name + '.glb')
    subprocess.run(['blender', '-b', '--factory-startup', '--python-exit-code', '1',
                    '-P', GENERATOR, '--', *MODELS[name], '--out', glb], check=True)
    (folder / 'LICENSE.txt').write_text(LICENSE.format(name=name.capitalize()))
    scene = folder / (name.capitalize() + '.tscn')
    scene.write_text(f'''[gd_scene format=3]

[ext_resource type="PackedScene" path="res://{glb.relative_to(ROOT)}" id="1"]

[node name="{name.capitalize()}" instance=ExtResource("1")]
''')
    # Godot complète le préréglage au premier import. Garder son UID ensuite.
    preset = glb.with_suffix('.glb.import')
    if not preset.exists():
        data = glb.read_bytes()
        doc = json.loads(data[20:20+struct.unpack_from('<I', data, 12)[0]])
        loops = {a['name']: {'settings/loop_mode': 1} for a in doc['animations']
                 if a['name'] not in ONCE}
        settings = {'animations': loops, 'nodes': {'PATH:AnimationPlayer': {'optimizer/enabled': False}}}
        preset.write_text('''[remap]

importer="scene"
type="PackedScene"

[params]

meshes/ensure_tangents=false
animation/fps=60
_subresources=''' + json.dumps(settings) + '\n')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('models', nargs='*', help='Par défaut, tous les modèles')
    for model in parser.parse_args().models or MODELS:
        if model not in MODELS:
            parser.error('Modèle inconnu : ' + model)
        generate(model)
