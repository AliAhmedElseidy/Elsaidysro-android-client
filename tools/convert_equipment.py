#!/usr/bin/env python3
"""Convert first-tier equipment for the four playable body types."""
import json,re
from pathlib import Path
from convert_jangan import convert_character,read_json

root=Path('/opt/opensro/repo/.generated/client-public/assets')
out=Path('generated/jangan/equipment')
out.mkdir(parents=True,exist_ok=True)
rows=read_json(root/'char/roster.json')['dress']['equipment']
catalog={}
done=set()
for ident,row in rows.items():
    if not re.search('_01(?:_|$)',row.get('code','')): continue
    bodies={}
    for key,body in (row.get('bodies') or {}).items():
        if key not in ('CH_M','CH_W','EU_M','EU_W') or not body or not body.get('glb'): continue
        source=root/body['glb'].removeprefix('/assets/')
        name=source.name
        if name not in done:
            convert_character(source,out/name)
            done.add(name)
        covers=sorted({int(n) for group in (body.get('covers') or {}).values() for n in group})
        bodies[key]={'file':name,'covers':covers}
    if bodies: catalog[ident]=bodies
(out/'catalog.json').write_text(json.dumps(catalog,separators=(',',':')))
print('Converted',len(done),'equipment models;',len(catalog),'item IDs')
