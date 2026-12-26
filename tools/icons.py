#!/usr/bin/env python3
"""Genera los PNG de los trazos editables para Qt Quick, sin descargar nada."""
from pathlib import Path
import concurrent.futures
import json, subprocess
from glyphs import G, cube
from frame import render
root=Path(__file__).resolve().parents[1]
art=root/'art'
dest=root/'assets/icons'
dest.mkdir(parents=True,exist_ok=True)
(art/'linux').mkdir(exist_ok=True)
G['cube']=['w'+cube,'A'+'M24 9L34 14 24 19 14 14Z']
for name,strokes in G.items():
    (art/'linux'/f'{name}.svg').write_text(render(name,strokes))
assets={f.stem:f for f in (art/'android').glob('*.svg')}
assets.update({f.stem:f for f in (art/'linux').glob('*.svg')})
aliases={}
for line in (art/'apps.tsv').read_text().splitlines():
    if not line or line.startswith('#'):continue
    ident,key,tab,*more=line.split(maxsplit=4)
    assert ident not in aliases and key in assets and int(tab) in range(1,5),line
    name=more[0].replace('_',' ') if more and more[0]!='-' else ''
    aliases[ident]=[key,int(tab),name,more[1] if len(more)>1 else '']
mobile=json.loads((art/'waydroid.json').read_text())
for package,key in mobile.items():
    assert key in assets
    aliases['waydroid.'+package]=[key,5,'',{'messages':'mensajes','gfiles':'archivos','calendar':'calendario agenda','contacts':'contactos','playstore':'tienda', 'sheets':'hojas de cálculo','docs':'documentos','maps':'mapas','disaylix':'música', 'jarvis':'asistente'}.get(key,'')]
def scale(key):
    out=dest/(key+'.png')
    data=assets[key]
    if out.exists() and out.stat().st_mtime>=data.stat().st_mtime:return
    subprocess.run(['rsvg-convert','-w','224','-h','224','-o',str(out),str(data)],check=True)
with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
    list(pool.map(scale,sorted({v[0] for v in aliases.values()}|{'frame'})))
(root/'assets/apps.json').write_text(json.dumps(aliases,indent=1,ensure_ascii=False,sort_keys=True)+'\n')
print(len(aliases),'entradas de aplicaciones;',len(list(dest.glob('*.png'))),'dibujos DVG')
