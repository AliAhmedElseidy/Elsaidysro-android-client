#!/usr/bin/env python3
"""Convert NPC models referenced by native Jangan spawn positions."""
import json
from pathlib import Path
from convert_jangan import convert_character, read_json

root=Path('/opt/opensro/repo/.generated/client-public/assets')
out=Path('generated/jangan/npcs')
out.mkdir(parents=True,exist_ok=True)
manifest=read_json(root/'npc/manifest.json')
positions=read_json(root/'data/npcpos.json')['rows']
regions={0x61a8,0x62a8,0x62a9,0x61a9,0x63a8}
ids={int(row.split()[0]) for row in positions
     if len(row.split()) >= 2 and int(row.split()[1]) in regions}
catalog={}
converted=set()
for model in manifest['models'].values():
    ident=model.get('refObjId')
    resource=manifest['resources'].get(model.get('bsr'),{})
    if ident not in ids or model.get('kind')!='npc' or not resource.get('glb'): continue
    source=root/resource['glb'].removeprefix('/assets/')
    name=source.name
    if name not in converted:
        convert_character(source,out/name)
        converted.add(name)
    catalog[str(ident)]={'file':name,'code':model['codename']}
(out/'catalog.json').write_text(json.dumps(catalog,separators=(',',':')))
print('Converted',len(converted),'NPC models;',len(catalog),'references')
