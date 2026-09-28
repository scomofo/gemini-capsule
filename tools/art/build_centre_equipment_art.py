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


# Helpers for positions in mm on the sourced face (the direct sheet-3
# conversion, 0.3263 mm per 300 dpi px from the panel border); src() maps
# them back to this authoring plane (the inverse of
# CabinPanelStructure.centre_face()).
FACE_SX, FACE_SY, FACE_TOP = 0.295/0.36, (0.295*1450/904)/0.726, 496.0


def src(x, y):
    return x/FACE_SX, FACE_TOP-(FACE_TOP-y)/FACE_SY


def face_text(x, y, words, size):
    # Centred on (x, y) in face mm; the baseline sits ~0.36 em below centre.
    ax, ay = src(x, y)
    text(ax, ay-0.36*size, words, size)


def face_rect(x0, y0, x1, y1):
    ax0, ay0 = src(x0, y0)
    ax1, ay1 = src(x1, y1)
    rect((ax0+ax1)/2, (ay0+ay1)/2, ax1-ax0, ay1-ay0)


def face_line(x0, y0, x1, y1):
    line(*src(x0, y0), *src(x1, y1))


def face_slot(x, y, w=25.5, h=4.6):
    # Rounded thumbwheel access slot outline, as drawn above and below each window.
    ax, ay = src(x, y)
    aw, ah = w/FACE_SX, h/FACE_SY
    parts.append(f'<rect x="{ax-aw/2+180:g}" y="{550-ay-ah/2:g}" width="{aw:g}" height="{ah:g}" rx="{ah/2:g}" fill="none" stroke="{INK}" stroke-width=".35"/>')


UPPER_SHIFT = 20.0  # CabinCentreEquipment.UPPER_BANK_OFFSET.y, undone here.


def upper(x, y):
    return x, y+UPPER_SHIFT


# Upper environmental switch bank, re-registered to sheet 3 (2026-09-27), x
# re-spaced from the flown panorama and Static Article #5 (2026-09-28): the
# same face-mm numbers as UPPER_*_MM in cabin_centre_equipment.gd. The group
# outlines keep sheet 3's ~13-14 mm margin round their toggles (both photos
# agree); SECONDARY is the flown panorama's measured outline.
UPPER_TOGGLES = [(-118.8, 437.3, 'SUIT FAN', 'NO 2'), (-88.4, 437.6, 'PUMP A', 'OFF'),
    (-55.5, 438.6, 'PUMP B', 'OFF'), (-28.2, 439.0, 'RAD', 'BY PASS'), (-4.1, 439.8, 'EVAP', 'OFF'),
    (22.0, 440.2, 'EVAP', 'NORM'), (50.1, 441.0, 'PUMP A', 'OFF'), (87.4, 441.8, 'PUMP B', 'OFF'),
    (113.6, 442.4, 'CABIN FAN', 'OFF')]
for x0, x1, y0, y1, title, title_x, title_y, res_x in [
        (-102.8, -42.6, 423.5, 470.3, 'PRIMARY', -75.6, 482.7, -71.9),
        (36.8, 100.5, 423.5, 473.1, 'SECONDARY', 69.1, 485.5, 69.1)]:
    face_rect(*upper(x0, y0), *upper(x1, y1))
    face_text(*upper(title_x, title_y), title, 3.6)
    # RES LO is printed under the middle (reservoir) lamp.
    face_text(*upper(res_x, 463.2), 'RES', 2.2)
    face_text(*upper(res_x, 457.8), 'LO', 2.2)
for x, y, words, down in UPPER_TOGGLES:
    # Names on the drawn name row; the lower legend clears the modelled nut.
    face_text(*upper(x, 463.2), words, 2.8)
    face_text(*upper(x, y-10.0), down, 2.7)
for x, words in [(-28.2, 'FLOW'), (-4.1, 'HEAT'), (22.0, 'MAX FLOW')]:
    face_text(*upper(x, 457.8), words, 2.8)
face_text(*upper(-3.4, 484.4), 'EVAP PRESS', 3)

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

# Voice control plate, re-registered to sheet 3 (2026-09-27). Positions are
# the direct sheet-3 conversion in mm on the sourced face (0.3263 mm per
# 300 dpi px from the panel border), the same numbers as the AUDIO_*
# constants in src/cabin/cabin_centre_equipment.gd; src() maps them back to
# this authoring plane (the inverse of CabinPanelStructure.centre_face()).
AUDIO_TOP, AUDIO_BOTTOM = 196.3, 36.6
for x0, x1 in [(-93.4,-36.5),(-36.5,6.7),(6.7,61.9)]:
    face_rect(x0, AUDIO_BOTTOM, x1, AUDIO_TOP)
face_line(-36.5, 137.1, 6.7, 137.1)
face_line(-36.5, 73.7, 6.7, 73.7)
for knob_x, knob_y, mode_x, mode_y, row_x, rows, bottom_x, title in [
        (-63.8, 169.9, -50.7, 149.6, -44.0, [132.6, 110.0, 87.7], -61.8, 'NO. 1 AUDIO'),
        (30.5, 171.3, 19.6, 151.0, 10.3, [134.6, 112.4, 89.9], 32.0, 'NO. 2 AUDIO')]:
    # Mode legends around the 7.9 mm knob, as drawn on sheet 3 (offsets
    # from the knob centre, mm), in the flown S/C 4 wording (NASM panorama):
    # RCD / UHF / INT / HF / HF DF; sheet 3 omits RCD and prints HF DT.
    for dx, dy, words in [(-14.6, -0.7, 'RCD'), (-14.4, 6.1, 'UHF'), (-9.5, 11.6, 'INT'),
                          (7.3, 11.6, 'HF'), (12.2, 6.8, 'HF'), (12.2, 3.8, 'DF')]:
        face_text(knob_x+dx, knob_y+dy, words, 2.3)
    face_text(mode_x, mode_y, 'MODE', 3.4)
    face_text(bottom_x, 41.5, title, 3.2)
    for y, words in zip(rows, ['UHF', 'INT', 'HF']):
        # Blank thumbwheel windows; no false received/audio setting digits.
        face_text(row_x, y, words, 3.3)
for x, y in [(-64.0,143.2),(-63.5,120.9),(-63.1,98.7),(-62.7,76.2),
             (31.0,145.4),(31.2,123.2),(31.8,100.7),(32.2,78.3),
             (-16.1,186.4),(-15.4,164.2),(-15.0,128.5),(-14.6,106.9)]:
    face_slot(x, y)
face_text(-15.3, 191.9, 'UHF', 2.9)
face_text(-15.3, 133.4, 'HF', 2.9)
# Toggle position legends where sheet 3 prints them (mm from each toggle):
# UHF OFF / NO.1 / NO 2 (thrown sideways), HF OFF / ADPT / RNTY, KEYING
# PTT / VOX / CONT INT over PTT.
for (x, y), up, left, right in [((-15.4, 145.5), 'OFF', 'NO.1', 'NO 2'),
                                ((-14.2, 91.0), 'OFF', 'ADPT', 'RNTY'),
                                ((-13.1, 57.0), 'PTT', 'VOX', '')]:
    face_text(x, y+9.5, up, 2.2)
    face_text(x-15.5, y, left, 2.2)
    if right:
        face_text(x+14.3, y, right, 2.2)
for dy, words in [(5.2, 'CONT'), (1.1, 'INT'), (-3.0, 'PTT')]:
    face_text(-13.1+11.8, 57.0+dy, words, 2.0)
face_line(-13.1+8.4, 57.0-1.0, -13.1+15.2, 57.0-1.0)
face_text(-14.5, 41.8, 'KEYING', 2.9)
# BEACON / TM / TAPE bank, re-registered to sheet 3 (2026-09-27) with the
# same face-mm numbers as TELEMETRY_* in cabin_centre_equipment.gd and the
# toggles' positions in controls.csv. Legends are the flown S/C 4 ones
# (NASM fisheye SI2006-6407 and panorama): the owner closed the beacon
# discrepancy in favour of SEDR's S/C 4 text over sheet 3's S-BAND / C-BAND.
BANK_X0, BANK_X1, BANK_DIVIDERS = 63.0, 141.0, (91.7, 115.5)


def face_vtext(x, y, word, size):
    # Letters stacked top to bottom, centred on (x, y), as the panel prints
    # a centre-position legend beside its toggle.
    step = size*1.15*FACE_SY
    for k, letter in enumerate(word):
        face_text(x, y+(len(word)-1)/2*step-k*step, letter, size)


for (y0, y1), divider_top, title, title_y, heading_y, headings in [
        ((151.3, 198.7), 192.4, 'BEACON CONTROL', 195.8, 189.0, [['RESC'],['C-ADPT'],['C RNTY']]),
        ((102.8, 150.0), 143.4, 'TM CONTROL', 146.7, 139.3, [['CALIB'],['STBY TM'],['T/M']]),
        ((54.5, 102.8), 102.8, '', None, 97.3, [['TAPE','PLYBK'],['ANT','SEL'],['HF','ANT']])]:
    face_rect(BANK_X0, y0, BANK_X1, y1)
    for x in BANK_DIVIDERS:
        face_line(x, y0, x, divider_top)
    if title:
        face_text((BANK_X0+BANK_X1)/2, title_y, title, 3)
    for x, lines in zip([77.3, 103.6, 128.2], headings):
        for k, words in enumerate(lines):
            face_text(x, heading_y-k*4.0, words, 2.3)
# Position legends ~11 mm from each toggle centre, where the sheet and the
# flown panel print them: (toggle, up, centre, down, side of the centre legend).
for (x, y), up, centre, down, side in [
        ((76.7, 166.3), 'ON', 'OFF', 'W/O LT', -1), ((102.8, 166.6), 'CONT', '', 'CMD', 0),
        ((126.4, 167.3), 'CONT', '', 'CMD', 0),
        ((78.1, 119.4), 'NO 1', '', 'NO 2', 0), ((102.4, 119.9), 'R/T', 'OFF', 'D/T', -1),
        ((127.7, 120.2), 'R/T & AC', 'CMD', 'R/T & D/T', 1),
        ((79.1, 72.1), 'CONT', 'CMD', 'RESET', -1), ((103.6, 72.6), 'RNTY', '', 'ADPT', 0),
        ((128.8, 73.2), 'EXT', 'OFF', 'RET', -1)]:
    face_text(x, y+11.0, up, 2.0)
    face_text(x, y-11.0, down, 2.0)
    if centre:
        face_vtext(x+side*10.5, y, centre, 1.9)

OUT.parent.mkdir(parents=True, exist_ok=True)
OUT.write_text('<svg xmlns="http://www.w3.org/2000/svg" width="1080" height="2340" viewBox="0 0 360 780">\n' + '\n'.join(parts) + '\n</svg>\n')
print(OUT)
