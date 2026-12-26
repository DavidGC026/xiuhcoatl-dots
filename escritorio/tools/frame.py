"""Contorno de la familia de iconos DVG de DISAYLIX, a escala de launcher."""
from html import escape
def render(name,items):
    glyph=[]
    for part in items:
        k=part[0]
        ink={'w':'#FFF7E6','a':'url(#gold)','b':'#A61B24','d':'#1A0C0D'}[k.lower()]
        att=f'fill="none" stroke="{ink}" stroke-width="3.35"' if k in "wa" else f'fill="{ink}" fill-rule="evenodd"'
        glyph.append(f'<path {att} d="{part[1:]}"/>')
    return f"""<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 96 96">
<title>{escape(name)} · DVG</title>
<defs>
<linearGradient id="gold" x1=".18" y1="0" x2=".5" y2="1"><stop stop-color="#FFEAAC"/><stop offset=".62" stop-color="#E7C66A"/><stop offset="1" stop-color="#ECAF4E"/></linearGradient>
<linearGradient id="brass" x1=".16" y1="0" x2=".84" y2="1"><stop stop-color="#F8DE95"/><stop offset=".32" stop-color="#B4823B"/><stop offset=".5" stop-color="#62331E"/><stop offset=".7" stop-color="#B4823B"/><stop offset="1" stop-color="#F8DE95"/></linearGradient>
<linearGradient id="carbon" x1=".08" y1="0" x2=".49" y2="1"><stop stop-color="#321617"/><stop offset=".43" stop-color="#160E0D"/><stop offset="1" stop-color="#0C0B0A"/></linearGradient>
<radialGradient id="wine" cx=".65" cy="1" r=".79"><stop stop-color="#A61B24" stop-opacity=".66"/><stop offset=".47" stop-color="#70121B" stop-opacity=".34"/><stop offset="1" stop-color="#490C0F" stop-opacity="0"/></radialGradient>
</defs>
<path d="M23 3H73L93 23V73L73 93H23L3 73V23Z" fill="url(#carbon)" stroke="#120B0A" stroke-width="3" stroke-linejoin="round"/>
<path d="M24 5H72L91 24V72L72 91H24L5 72V24Z" fill="url(#wine)" stroke="url(#brass)" stroke-width="2.2" stroke-linejoin="round"/>
<path d="M9 33V23L23 9H34M87 63V73L73 87H62" stroke="#A61B24" stroke-width="5" stroke-linecap="round" fill="none"/>
<path d="M10 24L24 10M72 86L86 72" fill="none" stroke="#F04446" stroke-width="1.35"/>
<path d="M68 10H70L86 26V29M28 86H26L10 70V67" stroke="#E7C66A" stroke-width="1" fill="none" opacity=".54"/>
<path d="M48 81L52 85L48 89L44 85Z" fill="url(#gold)"/><circle cx="48" cy="85" r="1.35" fill="#A61B24"/>
<g transform="translate(17.52 16.52) scale(1.27)" stroke-linecap="round" stroke-linejoin="round">{''.join(glyph)}</g>
</svg>"""
