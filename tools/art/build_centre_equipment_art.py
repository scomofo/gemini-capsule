"""Rebuild the native centre-equipment lettering atlas (requires matplotlib).

SC-4 Fig.3-5 sheet3 supplies labels/topology; NASM cube face supplies finish.
Coordinates are provisional millimetres, not a transcription of dimensions.
Text becomes outlines because Godot's SVG importer does not render SVG text.
No photographic pixels, fabricated telemetry, or simulated checklist steps.
"""
from pathlib import Path
from xml.sax.saxutils import escape
from matplotlib.textpath import TextPath
from matplotlib.font_manager import FontProperties

OUT = Path(__file__).resolve().parents[2] / 'assets/textures/cockpit/centre_equipment.svg'
INK, WHITE = '#252722', '#e6e3d7'
parts = []
font = FontProperties(family='DejaVu Sans', weight='normal')


def line(x1, y1, x2, y2, color=INK, width=.35):
    parts.append(f'<path d="M{x1+180:g},{550-y1:g} L{x2+180:g},{550-y2:g}" fill="none" stroke="{color}" stroke-width="{width:g}"/>')


def rect(x, y, w, h, color=INK, width=.35):
    parts.append(f'<rect x="{x-w/2+180:g}" y="{550-y-h/2:g}" width="{w:g}" height="{h:g}" fill="none" stroke="{color}" stroke-width="{width:g}"/>')


def text(x, y, words, size=3.4, color=INK):
    # Baseline coordinates, centred horizontally; all glyphs are editable paths.
    if not words:
        return
    path = TextPath((0, 0), words, size=size, prop=font)
    bounds = path.get_extents()
    if not len(path.vertices):
        return
    commands = []
    for vertices, code in path.iter_segments(curves=False):
        if code == path.CLOSEPOLY:
            commands.append('Z')
        else:
            px, py = vertices[-2:]
            commands.append(('M' if code == path.MOVETO else 'L') + f'{px-bounds.x0-bounds.width/2+x+180:.3f},{550-y-py:.3f}')
    parts.append(f'<path aria-label="{escape(words)}" d="{" ".join(commands)}" fill="{color}"/>')


def vertical_meter(x, y, w, h, title, numbered=False):
    text(x, y+h/2-8, title, 3.3, WHITE)
    for i in range(21):
        yy = y-h/2+12 + i*(h-28)/20
        tick = 10 if i % 5 == 0 else 5 if i % 2 == 0 else 3
        line(x-w/2+7, yy, x-w/2+7+tick, yy, WHITE, .28)
        line(x+w/2-7-tick, yy, x+w/2-7, yy, WHITE, .28)
    # These are fixed face markings, not an operational indication.
    if numbered:
        for i in range(5):
            text(x, y-h/2+11+i*(h-28)/4, str(i*10), 3.2, WHITE)


# Upper environmental switch bank and grouped engraved outlines.
for left, right, title in [(-125,-55,'PRIMARY'),(53,126,'SECONDARY')]:
    rect((left+right)/2, 474, right-left, 72)
    text((left+right)/2, 505, title, 3.6)
for x, words in [(-149,'SUIT FAN'),(-111,'PUMP A'),(-72,'PUMP B'),(-34,'RAD'),(1,'EVAP'),(36,'EVAP'),(73,'PUMP A'),(111,'PUMP B'),(148,'CABIN FAN')]:
    text(x, 469, words, 2.8)
    text(x, 440, {-149:'NO 2',-34:'BY PASS',36:'NORM'}.get(x,'OFF'), 2.7)
text(-34,464,'FLOW',2.8); text(1,464,'HEAT',2.8); text(36,464,'MAX FLOW',2.8)
for x in [-111,-91,-72,73,92,111]:
    text(x, 481, 'RES' if x in [-91,92] else 'PUMP', 2.2)
text(0,504,'EVAP PRESS',3)

for x, title in [(-88,''),(-15,''),(58,'')]:
    vertical_meter(x,348,58,118,title)
for y, words in [(388,'FUEL CELL'),(351,'H2O PRESS'),(314,'RCS HTR')]:
    text(136,y-1.5,words,3.3)
vertical_meter(-77,200,64,170,'ECS O2')
text(-77,125,'QUANT   PRESS',2.8,WHITE)
# Checklist is deliberately blank: source layout supports the scroll housing,
# but this asset is not an operational procedure transcription.
text(25,276,'CHECK LIST',3.5)
for x in [-20,70]:
    for y in range(132,269,4):
        line(x-2,y,x+2,y,INK,.4)

# Heater and source-selection row above the Voice Control Center.
for x, words in [(-89,'ECS O2'),(-49,'FC O2'),(-9,'FC H2')]:
    text(x,113,words,3.2)
    text(x,87,'OFF',2.7)
text(-49,78,'HEATERS',3.4)
text(40,113,'PULSE',3.2); text(40,80,'SQUIB',3.2)
text(128,108,'OAMS / RCS',3.1)

# Voice centre: two audio strips, a narrow keying strip, and telemetry bank.
for cx, title in [(-73,'NO. 1 AUDIO'),(53,'NO. 2 AUDIO')]:
    rect(cx,-65,70,249)
    text(cx,-185,title,3.2)
    text(cx,47,'MODE',3.4)
    text(cx,37,'INT   UHF   HF',2.6)
    for y, words in [(-39,'UHF'),(-85,'INT'),(-131,'HF')]:
        text(cx,y+13,words,3.3)
        # Blank thumbwheel windows; no false received/audio setting digits.
rect(-10,-65,46,249)
for y, words in [(46,'UHF'),(-3,'HF'),(-53,'SQUELCH'),(-115,'KEYING')]:
    text(-10,y,words,2.9)
text(-10,-156,'PTT  VOX',2.6)
for y, title, labels in [(55,'BEACON CONTROL',['RESC','C-ADPT','C-RNTY']),(-22,'TM CONTROL',['CALIB','STBY T/M','T/M']),(-100,'',['TAPE','ANT SEL','HF ANT'])]:
    rect(134,y-28,71,70)
    text(134,y-4,title,3)
    for x, words in zip([111,134,157],labels):
        text(x,y-16,words,2.3)
text(134,-179,'TAPE / ANT SEL',2.9)

OUT.parent.mkdir(parents=True, exist_ok=True)
OUT.write_text('<svg xmlns="http://www.w3.org/2000/svg" width="1080" height="2340" viewBox="0 0 360 780">\n' + '\n'.join(parts) + '\n</svg>\n')
print(OUT)
