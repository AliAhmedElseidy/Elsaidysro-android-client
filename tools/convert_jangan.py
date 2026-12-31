#!/usr/bin/env python3
"""Convert selected OpenSRO native-derived resources to Godot assets.
Inputs are read-only. Output is local to the project and excluded from source control.
Requires Pillow with BCN support. No network access.
"""
import argparse, gzip, io, json, math, shutil, struct
from pathlib import Path
from PIL import Image

def read_json(path):
    if path.exists():
        return json.loads(path.read_text())
    with gzip.open(str(path) + '.gz', 'rt') as f:
        return json.load(f)

def texture(path):
    return texture_bytes(path.read_bytes())

def texture_bytes(data):
    magic, w, h, code, levels = struct.unpack_from('<4sIIII', data)
    if magic != b'NTX1' or not 0 < w <= 8192 or not 0 < h <= 8192:
        raise ValueError('Invalid NTX texture')
    mode = {b'DXT1': 1, b'DXT3': 2, b'DXT5': 3}.get(struct.pack('<I', code))
    if mode:
        return Image.frombytes('RGBA', (w,h), data[20:], 'bcn', mode)
    if code == 21:
        return Image.frombytes('RGBA', (w,h), data[20:20+w*h*4], 'raw', 'BGRA')
    raise ValueError('Unsupported NTX format: ' + str(code))

class Glb:
    def __init__(self):
        self.buf = bytearray()
        self.doc = dict(asset={'version':'2.0','generator':'OpenSRO static mesh converter'},
                        scene=0, scenes=[{'nodes':[]}], nodes=[], meshes=[],
                        buffers=[], bufferViews=[], accessors=[], materials=[],
                        images=[], textures=[], samplers=[{'magFilter':9729,'minFilter':9987}])
        self.materials = {}
    def view(self, data, target=None):
        self.buf.extend(b'\0' * (-len(self.buf) % 4))
        v = dict(buffer=0, byteOffset=len(self.buf), byteLength=len(data))
        if target: v['target'] = target
        self.buf.extend(data)
        self.doc['bufferViews'].append(v)
        return len(self.doc['bufferViews'])-1
    def accessor(self, values, fmt, typ, component, count, target, bounds=False):
        values = [0 if x is None else x for x in values]
        data = struct.pack('<' + fmt * len(values), *values)
        a = dict(bufferView=self.view(data,target), componentType=component, count=count, type=typ)
        if bounds:
            a['min'] = [min(values[i::3]) for i in range(3)]
            a['max'] = [max(values[i::3]) for i in range(3)]
        self.doc['accessors'].append(a)
        return len(self.doc['accessors'])-1
    def material(self, mat, root):
        name = mat.get('name','')
        if name in self.materials: return self.materials[name]
        diffuse = mat.get('colors',{}).get('diffuse',[1,1,1,1])
        pbr = dict(baseColorFactor=diffuse, metallicFactor=0, roughnessFactor=0.9)
        path = mat.get('texturePublicPath','')
        if path:
            im = texture(root / path.removeprefix('/assets/'))
            tmp = io.BytesIO(); im.save(tmp,format='PNG')
            view = self.view(tmp.getvalue())
            self.doc['images'].append(dict(bufferView=view,mimeType='image/png'))
            self.doc['textures'].append(dict(source=len(self.doc['images'])-1,sampler=0))
            pbr['baseColorTexture'] = dict(index=len(self.doc['textures'])-1)
        entry = dict(name=name, pbrMetallicRoughness=pbr, doubleSided=True)
        if mat.get('alphaRef',0) or 'alpha' in name.lower() or '_al' in name.lower():
            entry.update(alphaMode='MASK',alphaCutoff=0.5)
        self.doc['materials'].append(entry)
        idx = len(self.doc['materials'])-1
        self.materials[name] = idx
        return idx
    def add_mesh(self, mesh, mat, root):
        n = mesh['vertexCount']
        if not n or not mesh['indices']: return
        # Keep native coordinates; the placement transform uses the same axes.
        pos = [float(x)*0.1 for x in mesh['positions']]
        normals = mesh['normals']
        uv = mesh['uvs']
        if len(normals) != n * 3: normals = [0.0, 1.0, 0.0] * n
        if len(uv) != n * 2: uv = [0.0, 0.0] * n
        attrs = {'POSITION':self.accessor(pos,'f','VEC3',5126,n,34962,True),
                 'NORMAL':self.accessor(normals,'f','VEC3',5126,n,34962),
                 'TEXCOORD_0':self.accessor(uv,'f','VEC2',5126,n,34962)}
        indices = mesh['indices']
        ix = self.accessor(indices,'I','SCALAR',5125,len(indices),34963)
        prim = dict(attributes=attrs,indices=ix,material=self.material(mat,root))
        self.doc['meshes'].append(dict(primitives=[prim]))
        self.doc['nodes'].append(dict(mesh=len(self.doc['meshes'])-1))
        self.doc['scenes'][0]['nodes'].append(len(self.doc['nodes'])-1)
    def save(self, path):
        self.doc['buffers'] = [dict(byteLength=len(self.buf))]
        js = json.dumps(self.doc,separators=(',',':')).encode()
        js += b' ' * (-len(js)%4)
        self.buf.extend(b'\0' * (-len(self.buf)%4))
        size = 12+8+len(js)+8+len(self.buf)
        path.write_bytes(struct.pack('<4sII',b'glTF',2,size)+struct.pack('<I4s',len(js),b'JSON')+
                         js+struct.pack('<I4s',len(self.buf),b'BIN\0')+self.buf)

def convert_character(source, destination):
    raw=source.read_bytes()
    if raw[:4]!=b'glTF': raise ValueError('Not a GLB')
    json_size=struct.unpack_from('<I',raw,12)[0]
    doc=json.loads(raw[20:20+json_size])
    start=20+json_size
    bin_size=struct.unpack_from('<I',raw,start)[0]
    buf=bytearray(raw[start+8:start+8+bin_size])
    for image in doc.get('images',[]):
        if image.get('mimeType')!='application/x-sro-texture': continue
        view=doc['bufferViews'][image['bufferView']]
        off=view.get('byteOffset',0)
        im=texture_bytes(buf[off:off+view['byteLength']])
        stream=io.BytesIO(); im.save(stream,format='PNG')
        buf.extend(b'\0'*(-len(buf)%4))
        view['byteOffset']=len(buf);view['byteLength']=len(stream.getvalue())
        buf.extend(stream.getvalue());image['mimeType']='image/png'
    doc['buffers'][0]['byteLength']=len(buf)
    js=json.dumps(doc,separators=(',',':')).encode()
    js+=b' '*(-len(js)%4);buf.extend(b'\0'*(-len(buf)%4))
    destination.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(js)+len(buf))+
        struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(buf),b'BIN\0')+buf)

def bake_terrain(region, root, out):
    # Native associations select a texture at each vertex. Bilinear interpolation
    # blends the four authored corners within each cell.
    tiles = {int(t['textureId']):t['imagePublicPath'] for t in
             region['terrainTextures']['tileCatalog']['referencedTiles']}
    cell = 16
    atlas = Image.new('RGB',(96*cell,96*cell))
    images, patches = {}, {}
    def patch(word, gx, gz):
        tid, scale = word & 1023, (word >> 13) & 7
        scale = {0:1,1:0.5,2:0.25,3:2,4:4}.get(scale,1)
        period = int(4*cell/scale)
        key = (tid, period, gx*cell%period, gz*cell%period)
        if key not in patches:
            if (tid,period) not in images:
                if tid not in tiles: raise ValueError('Missing terrain tile '+str(tid))
                images[tid,period] = texture(root / tiles[tid].removeprefix('/assets/')).convert('RGB').resize((period,period),Image.Resampling.BILINEAR)
            im = images[tid,period]
            x,z=key[2:]
            patches[key] = im.crop((x,z,x+cell,z+cell))
        return patches[key]
    masks = [Image.new('L',(cell,cell)) for _ in range(2)]
    masks[0].putdata([int(255*x/(cell-1)) for z in range(cell) for x in range(cell)])
    masks[1].putdata([int(255*z/(cell-1)) for z in range(cell) for x in range(cell)])
    for block in region['terrain']['blocks']:
        bx,bz=block['blockX'],block['blockZ']
        words=block['textureData']
        for z in range(16):
            for x in range(16):
                gx,gz=bx*16+x,bz*16+z
                i=z*17+x
                a,b,c,d=[patch(words[j],gx,gz) for j in (i,i+1,i+17,i+18)]
                top=Image.composite(b,a,masks[0]); bottom=Image.composite(d,c,masks[0])
                atlas.paste(Image.composite(bottom,top,masks[1]),(gx*cell,gz*cell))
    atlas.save(out/'terrain.png',optimize=True)

def main():
    ap=argparse.ArgumentParser()
    ap.add_argument('--assets',type=Path,default=Path('/opt/opensro/repo/.generated/client-public/assets'))
    ap.add_argument('--output',type=Path,default=Path('generated/jangan'))
    ap.add_argument('--region',default='61a8')
    args=ap.parse_args()
    root,out=args.assets,args.output
    out.mkdir(parents=True,exist_ok=True)
    region=read_json(root/('world/outdoor/regions/region-'+args.region+'.json'))
    resources=read_json(root/'world/outdoor/object-resources.json')
    bsr={x['objectId']:x for x in resources['bsr'] if 'objectId' in x}
    meshes={x['sourcePath'].lower():x for x in resources['meshFiles']}
    mats={x['sourcePath'].lower():x['materials'] for x in resources['materialSets']}
    placements=[p for s in region['objects']['sectors'] for p in s['placements']
                if p['regionId'].lower()=='0x'+args.region.lower()]
    for oid in sorted({p['objectId'] for p in placements}):
        ref=bsr[oid]
        material={m['name'].lower():m for p in ref['materialPaths'] for m in mats.get(p.lower(),[])}
        glb=Glb()
        for path in ref['meshPaths']:
            row=meshes.get(path.lower())
            if not row: continue
            mesh=read_json(root / row['publicPath'].removeprefix('/assets/'))['mesh']
            mat=material.get(mesh['metadata']['materialName'].lower())
            if mat: glb.add_mesh(mesh,mat,root)
        if glb.doc['meshes']: glb.save(out/('object-'+str(oid)+'.glb'))
    bake_terrain(region,root,out)
    blocks=[dict(x=b['blockX'],z=b['blockZ'],h=b['heights']) for b in region['terrain']['blocks']]
    (out/'region.json').write_text(json.dumps(dict(regionId=int(args.region,16),blocks=blocks,
        placements=[dict(id=p['objectId'],position=p['position'],yaw=p['yaw']) for p in placements]),separators=(',',':')))
    if args.output != Path('generated/jangan'):
        print('Converted', args.region, len(placements), 'placements')
        return
    roster=read_json(root/'char/roster.json')
    selected=[r['codename'] for r in roster['models'] if not r['isMount'] and
              r['codename'].startswith(('CHAR_CH_MAN_','CHAR_CH_WOMAN_','CHAR_EU_MAN_','CHAR_EU_WOMAN_'))]
    models={}
    for row in roster['models']:
        if row['codename'] not in selected: continue
        source=root / row['glb'].removeprefix('/assets/')
        if source.exists():
            name=row['codename'].lower()+'.glb'
            convert_character(source,out/name)
            models[row['codename']]=name
    (out/'characters.json').write_text(json.dumps(models,separators=(',',':')))
    print('Converted',len(placements),'placements,',len({p['objectId'] for p in placements}),'objects,',len(models),'character models')

if __name__=='__main__': main()
