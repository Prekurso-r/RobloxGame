"""Source dimensions are studs, with the nose facing +X, and +Y up."""

import json
import math
from dataclasses import dataclass
from hashlib import blake2s
from pathlib import Path

TAU = math.tau
P, SHADE, LIGHT, S, FIN_DARK, FIN_LIGHT, BELLY, INK, EYE, GLINT, GLOW, MOUTH, IVORY, TRIM = range(14)
ORANGE, MINT, EMBER = range(14, 17)
BOX, WEDGE = range(2)
ROOT = 'Swim'


@dataclass
class Joint:
    name: str
    parent: int
    pivot: tuple
    tip: tuple
    channel: str
    order: int = 0
    side: int = 0


@dataclass
class Piece:
    name: str
    joint: int
    center: tuple
    size: tuple
    color: int
    rotation: tuple
    kind: int
    relief: bool


class Art:
    def __init__(self, entry, direction):
        self.entry = entry
        self.form, self.motif, self.motion, frames, amount, self.action = direction
        self.frames = int(frames)
        self.amount = float(amount)
        self.seed = int.from_bytes(blake2s(entry['id'].encode(), digest_size=4).digest(), 'little')
        self.joints = []
        self.pieces = []
        self.root = self.joint(ROOT, -1, (0, 0, 0), (-0.65, 0, 0), 'body')

    def factor(self, n, span):
        return 1 + (((self.seed >> n) & 31) / 15.5 - 1) * span

    def joint(self, name, parent, pivot, tip, channel, order=0, side=0):
        self.joints.append(Joint(name, parent, pivot, tip, channel, order, side))
        return len(self.joints) - 1

    def block(self, name, joint, center, size, color, angles=(0, 0, 0), kind=BOX, relief=False):
        self.pieces.append(Piece(name, joint, center, size, color,
                                 tuple(math.radians(v) for v in angles), kind, relief))

    def wedge(self, name, joint, center, length, height, width, color, front=True, down=False, relief=False):
        self.block(name, joint, center, (width, height, length), color,
                   (180 if down else 0, 90 if front else -90, 0), WEDGE, relief)

    def beam(self, name, joint, start, end, height, width, color, relief=False):
        dx, dy, dz = (end[i] - start[i] for i in range(3))
        length = math.sqrt(dx * dx + dy * dy + dz * dz)
        self.block(name, joint, tuple((u + v) / 2 for u, v in zip(start, end)),
                   (length + min(height, width) * 0.24, height, width), color,
                   (0, math.degrees(math.atan2(-dz, dx)), math.degrees(math.asin(dy / length))), relief=relief)

    def studs(self, joint, pos, size, nx, ny, color=LIGHT, plane='side', side=1):
        x, y, z = pos
        u, v = size
        width = min(0.135, u / max(nx, 1) * 0.55, v / max(ny, 1) * 0.55)
        for row in range(ny):
            for col in range(nx):
                a = (col + 0.5) * u / nx - u / 2
                b = (row + 0.5) * v / ny - v / 2
                if plane == 'side':
                    location = (x + a, y + b, z + side * 0.013)
                    dims = (width, width, 0.055)
                else:
                    location = (x + a, y + side * 0.013, z + b)
                    dims = (width, 0.055, width)
                shade = color if (col + row * 2) % 4 else (FIN_LIGHT if color == S else color)
                self.block('Square Stud', joint, location, dims, shade, relief=True)


# Midsection, proportions and fin plans. Individual proportions vary inside each body plan.
FISH_FORMS = {
    'minnow': (0.93, 1.02, 0.79, 0.91, 'fork', 'low'),
    'guppy': (0.79, 1.06, 0.79, 1.20, 'fan', 'low'),
    'tetra': (0.82, 1.27, 0.70, 0.98, 'fork', 'peak'),
    'darter': (1.06, 0.88, 0.68, 0.89, 'fork', 'low'),
    'goby': (0.92, 0.95, 1.09, 0.97, 'fan', 'double'),
    'cod': (0.97, 1.28, 1.24, 1.05, 'paddle', 'double'),
    'pike': (1.27, 0.99, 0.87, 1.03, 'fork', 'aft'),
    'salmon': (1.12, 1.22, 0.93, 1.12, 'fork', 'double'),
    'tuna': (1.15, 1.36, 1.04, 1.23, 'sickle', 'peak'),
    'carp': (0.97, 1.43, 1.08, 1.08, 'fan', 'double'),
    'koi': (1.07, 1.43, 1.08, 1.18, 'veil', 'ribbon'),
    'arowana': (1.23, 0.97, 0.88, 0.95, 'paddle', 'aft'),
    'coelacanth': (1.13, 1.37, 1.24, 1.16, 'triple', 'double'),
    'piranha': (0.88, 1.52, 1.05, 0.98, 'fork', 'peak'),
    'catfish': (1.00, 1.22, 1.34, 1.09, 'fork', 'double'),
    'angler': (0.82, 1.56, 1.29, 0.90, 'paddle', 'aft'),
    'angel': (0.78, 1.71, 0.74, 1.07, 'veil', 'angel'),
    'sunfish': (0.76, 1.82, 0.96, 0.83, 'rudder', 'angel'),
    'puffer': (0.77, 1.63, 1.45, 0.78, 'paddle', 'none'),
    'blob': (0.82, 1.34, 1.50, 0.71, 'rudder', 'none'),
    'shark': (1.20, 1.36, 1.17, 1.22, 'shark', 'shark'),
    'megalodon': (1.31, 1.55, 1.42, 1.37, 'shark', 'shark'),
    'whale': (1.26, 1.43, 1.47, 1.34, 'fluke', 'low'),
    'orca': (1.23, 1.36, 1.39, 1.28, 'fluke', 'orca'),
    'narwhal': (1.11, 1.26, 1.35, 1.15, 'fluke', 'none'),
    'krill': (0.79, 0.87, 0.82, 0.89, 'fan', 'none'),
}

EEL_FORMS = {
    'ribbon': (0.77, 1.00, 0.66, 0.39),
    'viper': (1.04, 0.97, 0.85, 0.27),
    'gar': (0.81, 1.28, 1.11, 0.20),
    'dragon_eel': (1.07, 1.03, 0.92, 0.54),
    'leviathan': (1.25, 1.10, 1.03, 0.43),
    'worm': (1.06, 1.12, 1.14, 0.00),
}

RAY_FORMS = {
    'skate': (2.12, 1.30, 0.43, 0.36),
    'manta': (2.56, 1.46, 0.58, 0.42),
    'eagle_ray': (2.50, 1.24, 0.76, 0.30),
    'butterfly': (2.41, 1.30, 0.68, 0.32),
    'flounder': (1.33, 1.57, 0.20, 0.49),
}


def appendage(art, joint, name, points, widths, height, shades):
    for i, (from_pt, to_pt) in enumerate(zip(points, points[1:])):
        art.beam(name, joint, from_pt, to_pt, height * (0.92 ** i), widths[i], shades[i % len(shades)])


def contour(art, joint, name, x, length, bottom, top, half_width, color, shoulders=True):
    height = top - bottom
    center = (top + bottom) / 2
    art.block(name, joint, (x, center, 0), (length, height * 0.72, half_width * 2), color)
    if shoulders:
        art.block('Back Plate', joint, (x - length * 0.023, top - height * 0.10, 0),
                  (length * 0.94, height * 0.24, half_width * 1.53), SHADE)
        art.block('Belly Plate', joint, (x + length * 0.025, bottom + height * 0.10, 0),
                  (length * 0.89, height * 0.23, half_width * 1.62), BELLY)


def flank(art, joint, x, length, height, half_width, color=P, cols=5, rows=2):
    for side in (-1, 1):
        face = half_width * side
        art.block('Lateral Plate', joint, (x, -height * 0.06, face * 0.98),
                  (length * 0.94, height * 0.42, half_width * 0.22), color)
        art.block('Belly Seam', joint, (x + length * 0.06, -height * 0.23, face * 1.015),
                  (length * 0.79, height * 0.12, half_width * 0.14), BELLY)
        art.studs(joint, (x, -height * 0.046, face * 1.09),
                  (length * 0.80, height * 0.33), cols, rows, color, side=side)


def eyes(art, joint, x, y, z, size, side=1, top=False, dark_rim=False):
    rim = INK if dark_rim else SHADE
    if top:
        art.block('Eye Socket', joint, (x, y, z * side), (size * 1.26, size * 0.47, size * 1.21), rim)
        art.block('Eye White', joint, (x + size * 0.024, y + size * 0.235, z * side), (size, size * 0.19, size), EYE)
        art.block('Iris', joint, (x + size * 0.15, y + size * 0.33, z * side), (size * 0.59, size * 0.12, size * 0.61), S)
        art.block('Pupil', joint, (x + size * 0.18, y + size * 0.40, z * side), (size * 0.41, size * 0.09, size * 0.41), INK)
        art.block('Eye Glint', joint, (x + size * 0.24, y + size * 0.45, z * side), (size * 0.16, 0.035, size * 0.16), GLINT)
    else:
        # The small forward turn keeps the square eyes visible from both side and three-quarter views.
        angle = (0, side * 12, 0)
        art.block('Eye Socket', joint, (x, y, z * side), (size * 1.32, size * 1.22, size * 0.34), rim, angle)
        art.block('Eye White', joint, (x + size * 0.024, y, (z + size * 0.20) * side),
                  (size, size, size * 0.19), EYE, angle)
        art.block('Iris', joint, (x + size * 0.13, y - size * 0.03, (z + size * 0.30) * side),
                  (size * 0.59, size * 0.62, size * 0.13), S, angle)
        art.block('Pupil', joint, (x + size * 0.16, y - size * 0.035, (z + size * 0.375) * side),
                  (size * 0.39, size * 0.49, size * 0.10), INK, angle)
        art.block('Eye Glint', joint, (x + size * 0.22, y + size * 0.10, (z + size * 0.437) * side),
                  (size * 0.16, size * 0.17, 0.035), GLINT, angle, relief=True)
        art.block('Brow', joint, (x - size * 0.06, y + size * 0.59, (z + size * 0.10) * side),
                  (size * 1.33, size * 0.20, size * 0.26), SHADE, (0, side * 12, -5), relief=True)


def jaw(art, head, x, y, half_width, length, predatory=False):
    pivot = (x - length * 0.49, y, 0)
    hinge = art.joint('Jaw', head, pivot, (x + length * 0.48, y, 0), 'jaw')
    art.block('Mouth Recess', head, (x, y + 0.012, 0), (length * 1.05, 0.09, half_width * 1.99), MOUTH)
    art.block('Lower Jaw', hinge, (x - length * 0.033, y - 0.115, 0), (length * 0.97, 0.16, half_width * 1.97), BELLY)
    art.block('Jaw Lip', hinge, (x + length * 0.43, y - 0.067, 0), (0.105, 0.10, half_width * 1.71), FIN_DARK)
    if predatory:
        for side in (-1, 1):
            for tooth in range(3):
                tx = x + length * (0.29 - tooth * 0.23)
                art.wedge('Square Tooth', head, (tx, y - 0.023, side * half_width * 0.86),
                          0.095, 0.11 if tooth == 0 else 0.075, 0.105, IVORY, tooth != 0, True)
    return hinge


def gills(art, joint, x, h, w):
    for side in (-1, 1):
        for n in range(2):
            art.block('Gill Slit', joint, (x + 0.125 * n, -h * 0.052, side * w),
                      (0.041, h * (0.28 - n * 0.055), 0.053), SHADE, (0, 0, -12 + n * 5), relief=True)


def fins(art, root, x, h, w, span, broad=False):
    for side, label in ((-1, 'Left'), (1, 'Right')):
        base = (x, -h * 0.16, side * w * 0.82)
        mid = (x - span * 0.33, -h * 0.30, side * (w + span * 0.42))
        tip = (x - span * 0.83, -h * 0.39, side * (w + span * 0.70))
        fin = art.joint(label + ' Pectoral', root, base, mid, 'pectoral', side=side)
        art.beam('Pectoral Root', fin, base, mid, 0.17, 0.38 if broad else 0.29, SHADE)
        art.beam('Pectoral Panel', fin, (base[0] - 0.10, base[1], base[2]),
                 (mid[0] - 0.18, mid[1] + 0.014, mid[2]), 0.13, 0.30 if broad else 0.20, S)
        outer = art.joint(label + ' Pectoral Tip', fin, mid, tip, 'pectoral_tip', side=side)
        art.beam('Pectoral Tip', outer, (mid[0] + 0.043, mid[1], mid[2] - side * 0.04), tip,
                 0.105, 0.29 if broad else 0.21, S)
        art.beam('Fin Trim', outer, (mid[0] - 0.09, mid[1] + 0.058, mid[2]),
                 (tip[0] + 0.01, tip[1] + 0.058, tip[2]), 0.045, 0.095, FIN_LIGHT, relief=True)


def fish_tail(art, parent, length, height, width, tail, scale):
    peduncle = (-1.15 * length, 0, 0)
    fork = (-1.72 * length, 0, 0)
    start = art.joint('Tail Base', parent, peduncle, fork, 'tail', 2)
    art.block('Peduncle', start, (-1.43 * length, 0, 0), (0.75 * length, height * 0.40, width * 1.19), P)
    art.wedge('Tail Shoulder', start, (-1.43 * length, height * 0.22, 0),
              0.65 * length, height * 0.13, width * 0.95, SHADE)
    hub = art.joint('Tail Hinge', start, fork, (-2.14 * length, 0, 0), 'tail', 3)
    art.block('Caudal Keel', hub, (-1.91 * length, 0, 0), (length * 0.56, height * 0.39, width * 0.82), FIN_DARK)
    if tail == 'fluke':
        for side, label in ((-1, 'Left'), (1, 'Right')):
            p0 = (-1.84 * length, 0, side * width * 0.22)
            p1 = (-2.08 * length, -0.018, side * 0.63 * scale)
            p2 = (-2.39 * length, 0.019, side * 1.19 * scale)
            b = art.joint(label + ' Fluke', hub, p0, p2, 'fluke_tip', side=side)
            appendage(art, b, 'Fluke Paddle', (p0, p1, p2), (0.62 * scale, 0.44 * scale), 0.19, (S, P))
            art.beam('Fluke Edge', b, (p1[0] - 0.18, 0.09, p1[2]), (p2[0] - 0.06, 0.09, p2[2]), 0.075, 0.16, FIN_LIGHT)
            art.studs(b, (p1[0], 0.083, p1[2]), (0.16, 0.30), 1, 2, S, plane='top')
        return

    lift = {'fork': 0.81, 'sickle': 1.02, 'fan': 0.87, 'paddle': 0.54,
            'veil': 1.04, 'rudder': 0.45, 'shark': 1.19, 'triple': 0.66}[tail] * scale
    for side, label in ((1, 'Upper'), (-1, 'Lower')):
        span = lift * (0.64 if tail == 'shark' and side < 0 else 1)
        base = (-1.94 * length, side * height * 0.09, 0)
        knee = (-2.19 * length, span * side * 0.62, 0)
        end = (-(2.53 if tail in ('fork', 'sickle', 'veil', 'shark') else 2.40) * length, span * side, 0)
        fin = art.joint(label + ' Caudal', hub, base, end, 'caudal', 1, side)
        depth = (0.41 if tail in ('fan', 'paddle', 'triple') else 0.32) * scale
        art.beam('Caudal Main Ray', fin, base, knee, depth, 0.23, S)
        art.beam('Caudal Outer Ray', fin, knee, end, depth * 0.76, 0.16, FIN_LIGHT)
        art.wedge('Caudal Membrane', fin, (knee[0] + 0.11 * length, side * span * 0.43, 0),
                  0.46 * length, span * 0.63, 0.17, S, False, side < 0)
        art.beam('Fin Rib', fin, (base[0] - 0.08, base[1], 0.096),
                 (end[0] + 0.04, end[1] - side * 0.07, 0.096), 0.072, 0.06, FIN_DARK, relief=True)
    if tail in ('triple', 'fan', 'paddle', 'rudder'):
        art.block('Caudal Fan', hub, (-2.19 * length, 0, 0), (0.49 * length, lift * 0.60, 0.20), S)
    if tail == 'veil':
        art.beam('Veil Streamer', hub, (-2.01 * length, -0.01, 0), (-2.66 * length, -lift * 0.4, 0),
                 0.16, 0.13, FIN_LIGHT)


def dorsal(art, body, spine, length, height, design):
    if design == 'none':
        return
    plan = {
        'low': (-0.11, 0.40, 0.73), 'double': (-0.19, 0.50, 0.75), 'peak': (0.12, 0.68, 0.91),
        'aft': (-0.82, 0.55, 0.74), 'ribbon': (0.20, 0.72, 1.17),
        'angel': (0.28, 1.07, 0.93), 'shark': (0.09, 1.02, 0.97), 'orca': (0.04, 1.28, 0.98),
    }
    x, rise, span = plan[design]
    x *= length
    y = height * (0.49 if design != 'aft' else 0.39)
    fin = art.joint('Dorsal', spine if design == 'aft' else body,
                    (x, y - 0.11, 0), (x - span * 0.36, y + rise, 0), 'dorsal')
    art.wedge('Dorsal Sail', fin, (x - span * 0.21, y + rise * 0.43, 0), span * 1.06, rise, 0.23, S, False)
    art.beam('Dorsal Leading Ray', fin, (x + span * 0.35, y + 0.01, 0),
             (x - span * 0.34, y + rise * 0.96, 0), 0.17, 0.25, SHADE)
    art.beam('Dorsal Edge', fin, (x - span * 0.22, y + rise * 0.71, 0),
             (x - span * 0.58, y + rise * 0.96, 0), 0.12, 0.19, FIN_LIGHT)
    if design in ('double', 'ribbon', 'shark', 'orca'):
        art.wedge('Second Dorsal', spine, (-1.00 * length, height * 0.43 + 0.12, 0),
                  0.56 * length, rise * 0.47, 0.21, S, False)
    if design in ('angel', 'ribbon'):
        anal = art.joint('Anal Sail', body, (x - 0.04, -y + 0.12, 0), (x - 0.70, -y - 0.74, 0), 'anal')
        art.wedge('Anal Veil', anal, (x - 0.35, -y - 0.27, 0), 0.95, rise * 0.71, 0.19, S, False, True)
        art.beam('Ventral Streamer', anal, (x - 0.23, -y - 0.19, 0), (x - 0.92, -y - 0.73, 0),
                 0.13, 0.17, FIN_LIGHT)


def fish(art):
    length, h, width, spread, tail, sail = FISH_FORMS[art.form]
    length *= art.factor(0, 0.11)
    h *= art.factor(5, 0.12)
    w = width * 0.52 * art.factor(11, 0.12)
    spread *= art.factor(17, 0.13)
    special = art.form
    broad = special in ('whale', 'orca', 'narwhal', 'puffer', 'blob', 'megalodon')
    root = art.root
    spine = art.joint('Spine', root, (-0.43 * length, 0, 0), (-1.15 * length, 0, 0), 'spine', 1)
    head = art.joint('Head', root, (0.55 * length, 0, 0), (1.49 * length, 0, 0), 'head')

    contour(art, root, 'Thorax', 0.05 * length, 1.41 * length, -0.53 * h, 0.52 * h, w, P)
    contour(art, spine, 'Rear Hull', -0.79 * length, 0.99 * length, -0.42 * h, 0.42 * h, w * 0.85, P)
    flank(art, root, 0.003, 1.32 * length, h, w, cols=5, rows=2)
    flank(art, spine, -0.82 * length, 0.82 * length, h * 0.77, w * 0.85, cols=3, rows=1)
    art.studs(root, (0.03, h * 0.54, 0), (1.26 * length, w * 1.31), 5, 2, SHADE, plane='top')
    art.studs(spine, (-0.83 * length, h * 0.435, 0), (0.68 * length, w * 1.02), 3, 2, SHADE, plane='top')
    # Stepped forehead and muzzle make the head readable independently of its side decals.
    snout = (1.62 if special in ('shark', 'megalodon', 'pike', 'arowana') else 1.45) * length
    head_width = w * (0.98 if broad or special in ('angler', 'catfish', 'goby') else 0.87)
    contour(art, head, 'Head Block', 0.91 * length, 0.86 * length, -0.42 * h, 0.49 * h, head_width, P)
    muzzle_width = head_width * (0.79 if special not in ('pike', 'shark', 'megalodon') else 0.63)
    art.block('Muzzle', head, (snout - 0.16 * length, -0.10 * h, 0), (0.49 * length, 0.36 * h, muzzle_width * 2), P)
    art.wedge('Forehead Bevel', head, (1.36 * length, 0.19 * h, 0),
              0.55 * length, 0.39 * h, muzzle_width * 1.88, SHADE, False)
    art.block('Nose Rim', head, (snout + 0.07 * length, -0.10 * h, 0), (0.11 * length, 0.22 * h, muzzle_width * 1.55), FIN_DARK)
    toothed = special in ('piranha', 'megalodon', 'shark', 'angler') or art.motif in ('rex', 'saber', 'jack')
    jaw_id = jaw(art, head, snout - length * 0.115, -0.28 * h,
                 muzzle_width * 0.99, 0.55 * length if toothed else 0.42 * length, toothed)
    gills(art, head, 0.62 * length, h, head_width * 1.057)
    for side in (-1, 1):
        if art.motif not in ('headless',):
            x = (1.17 if special != 'angler' else 1.08) * length
            eye_size = max(0.22, min(0.43, h * (0.33 if special in ('puffer','blob','guppy','goby','angler','krill') else 0.25)))
            eyes(art, head, x, 0.13 * h, head_width, eye_size, side,
                 dark_rim=art.motif in ('panda','penguin','blackhole','alien','jack'))
        art.studs(head, (0.92 * length, h * 0.505, side * head_width * 0.39),
                  (0.52 * length, head_width * 0.37), 2, 1, SHADE, plane='top')

    fish_tail(art, spine, length, h, w, tail, spread)
    fins(art, root, 0.49 * length, h, w, spread * (1.10 if broad else 0.83), broad)
    dorsal(art, root, spine, length, h, sail)
    return {'head': head, 'jaw': jaw_id, 'body': root, 'spine': spine, 'length': length,
            'height': h, 'width': w, 'snout': snout, 'type': 'fish'}


def eel(art):
    tall, length, broad, sail = EEL_FORMS[art.form]
    length *= art.factor(2, 0.08)
    h = tall * art.factor(8, 0.14)
    w = 0.50 * broad * art.factor(15, 0.10)
    head_x = 1.16 * length
    snout = (2.02 if art.form == 'gar' else 1.63) * length
    root = art.root
    head = art.joint('Head', root, (0.68 * length, 0, 0), (snout, 0, 0), 'head')
    contour(art, head, 'Head Block', head_x, 1.08 * length, -0.47 * h, 0.51 * h, w * 1.03, P)
    art.block('Muzzle', head, (snout - 0.24 * length, -0.13 * h, 0), (0.65 * length, h * 0.48, w * 1.45), P)
    art.wedge('Forehead Bevel', head, (snout - 0.26 * length, 0.22 * h, 0),
              0.62 * length, 0.31 * h, w * 1.34, SHADE, False)
    hinge = jaw(art, head, snout - 0.08, -0.29 * h, w * 0.66, 0.68 * length, True)
    for side in (-1, 1):
        eyes(art, head, 1.30 * length, 0.18 * h, w * 1.04, 0.225 + h * 0.085, side,
             dark_rim=art.form in ('viper', 'worm'))
        art.studs(head, (head_x - 0.09, h * 0.525, side * w * 0.35), (0.62, w * 0.62),
                  3, 1, SHADE, plane='top')
    gills(art, head, 0.83 * length, h, w * 1.07)

    chain = []
    prev = root
    for n in range(6):
        front = (0.73 - n * 0.64) * length
        rear = front - 0.70 * length
        cy = math.sin(n * 1.02) * 0.065 * (1 + n * 0.14)
        cz = math.sin(n * 0.73) * 0.11
        girth = 1 - n * (0.104 if art.form == 'leviathan' else 0.125)
        x = (front + rear) / 2
        b = art.joint('Spine %02d' % (n + 1), prev, (front, cy, cz), (rear, cy, cz), 'eel', n + 1)
        chain.append(b)
        length_piece = (0.83 if n < 5 else 0.70) * length
        # An internal core overlaps each joint, hiding gaps during the full idle swing.
        art.block('Spine Core', b, (x, cy, cz), (length_piece + 0.15, h * 0.57 * girth, 1.73 * w * girth), SHADE)
        art.block('Spine Plate', b, (x + 0.015, cy, cz), (length_piece, h * 0.75 * girth, 2 * w * girth), P)
        art.block('Back Plate', b, (x, cy + h * 0.36 * girth, cz),
                  (length_piece * 0.88, h * 0.25 * girth, 1.57 * w * girth), SHADE)
        art.block('Belly Plate', b, (x, cy - h * 0.36 * girth, cz),
                  (length_piece * 0.87, h * 0.22 * girth, 1.65 * w * girth), BELLY)
        for side in (-1, 1):
            z = cz + side * w * girth
            art.block('Lateral Plate', b, (x + 0.065, cy + h * 0.10 * girth, z),
                      (length_piece * 0.51, h * girth * 0.23, 0.065), S if n % 2 == 0 else FIN_DARK)
            art.studs(b, (x - 0.025, cy - h * 0.08 * girth, z),
                      (length_piece * 0.66, h * 0.15 * girth), 3 if n < 3 else 2, 1, P, side=side)
        art.studs(b, (x, cy + h * 0.485 * girth, cz), (length_piece * 0.72, w * girth * 1.19),
                  3 if n < 3 else 2, 1, SHADE, plane='top')
        if sail:
            fin_h = sail * (1 - n * 0.115) * (1 + 0.28 * (n % 2))
            if art.form == 'ribbon':
                art.block('Ribbon Fin', b, (x - 0.015, cy + h * 0.48 * girth + fin_h * 0.20, cz),
                          (length_piece * 0.93, fin_h * 0.53, 0.13), S)
            art.wedge('Spine Crest', b, (x, cy + h * 0.49 * girth + fin_h * 0.33, cz),
                      length_piece * 0.94, fin_h, 0.19, FIN_LIGHT if n % 2 else S, art.form == 'ribbon')
            if art.form == 'ribbon' and n > 1:
                art.wedge('Belly Frill', b, (x, cy - h * 0.46 * girth - sail * 0.15, cz),
                          length_piece * 0.86, sail * 0.36, 0.10, FIN_DARK, True, True)
        prev = b

    p = (rear + 0.13, cy, cz)
    tip = (rear - 0.56 * length, cy + 0.05, cz)
    tail = art.joint('Tail Tip', prev, p, tip, 'tail', 4)
    if art.form != 'worm':
        art.beam('Tail Tip Plate', tail, p, tip, 0.22 if art.form == 'ribbon' else 0.16, 0.27, S)
        art.wedge('Tail Edge', tail, (rear - 0.24, cy + 0.16, cz), 0.61, 0.32, 0.17, FIN_LIGHT, True)
        fins(art, root, 0.53 * length, h, w, 0.54, False)
    else:
        art.block('Tail Ring', tail, (rear - 0.18, cy, cz), (0.52, 0.42, 0.39), S)
    return {'head': head, 'jaw': hinge, 'body': root, 'spine': chain[0], 'chain': chain, 'tail': tail,
            'length': length, 'height': h, 'width': w, 'snout': snout, 'type': 'eel'}


def ray(art):
    span, chord, sweep, depth = RAY_FORMS[art.form]
    span *= art.factor(1, 0.095)
    chord *= art.factor(7, 0.11)
    wave = art.factor(15, 0.14)
    root = art.root
    front = 1.29 if art.form != 'flounder' else 1.23
    w = 0.60 if art.form == 'manta' else 0.52
    head = art.joint('Head', root, (0.43, 0, 0), (front, 0, 0), 'head')
    art.block('Disc Center', root, (-0.17, 0, 0), (chord * 1.53, depth * 1.22, w * 2.05), P)
    art.block('Dorsal Plate', root, (-0.24, depth * 0.45, 0), (chord * 1.25, depth * 0.56, w * 1.63), SHADE)
    art.block('Ventral Shield', root, (-0.07, -depth * 0.49, 0), (chord * 1.19, depth * 0.44, w * 1.74), BELLY)
    art.studs(root, (-0.19, depth * 0.73, 0), (chord * 1.02, w * 1.52), 7, 2, SHADE, plane='top')
    art.block('Brow Plate', head, (0.84, 0.02, 0), (0.89, depth * 1.27, w * 1.82), P)
    art.wedge('Rostrum', head, (front - 0.05, 0.02, 0), 0.57, depth * 0.99, w * 1.71, P, False)
    jaw_id = jaw(art, head, front - 0.08, -depth * 0.37, w * 0.65, 0.34)
    for side in (-1, 1):
        ez = w * (0.66 if art.form != 'flounder' else (0.63 if side > 0 else 0.19))
        eye_side = side if art.form != 'flounder' else 1
        eyes(art, head, 0.91 - (0.22 if art.form == 'flounder' and side < 0 else 0),
             depth * 0.66, ez, 0.27, eye_side, top=True)
        for n in range(2):
            art.block('Ventral Gill', head, (0.35 + n * 0.16, -depth * 0.67, side * 0.30),
                      (0.045, 0.039, 0.18), SHADE, (0, side * 12, 0), relief=True)

    wings = []
    for side, label in ((-1, 'Left'), (1, 'Right')):
        w0 = (0.01, 0, w * 0.74 * side)
        w1 = (-sweep * 0.25, 0.045 * wave, span * 0.49 * side)
        w2 = (-sweep * 0.65, 0.12 * wave, span * 0.76 * side)
        w3 = (-sweep * 1.14, 0.16 * wave, span * side)
        pa = root
        rig_side = []
        for n, (a, b) in enumerate(zip((w0, w1, w2), (w1, w2, w3))):
            name = ('Wing', 'Wing Mid', 'Wing Tip')[n]
            bone = art.joint(label + ' ' + name, pa, a, b, 'wing', n, side)
            rig_side.append(bone)
            x, y, z = tuple((u + v) / 2 for u, v in zip(a, b))
            panel_span = abs(b[2] - a[2])
            panel_chord = chord * (1.23, 0.90, 0.62)[n]
            panel_depth = depth * (0.86, 0.65, 0.51)[n]
            art.block(name + ' Plate', bone, (x - 0.05 * n, y, z),
                      (panel_chord, panel_depth, panel_span + 0.25), P if n != 2 else S, (side * -5.0, side * 8, 0))
            art.block('Leading Panel', bone, (x + panel_chord * 0.44, y + panel_depth * 0.10, z - side * 0.055),
                      (panel_chord * 0.32, panel_depth * 0.79, panel_span + 0.06), FIN_DARK, (side * -5, side * 14, 0))
            art.block('Trailing Panel', bone, (x - panel_chord * 0.56, y - panel_depth * 0.05, z - side * 0.025),
                      (panel_chord * 0.43, panel_depth * 0.70, panel_span + 0.08), S, (side * -5, side * 7, 0))
            art.block('Wing Trim', bone, (x - panel_chord * 0.67, y + panel_depth * 0.24, z),
                      (panel_chord * 0.16, 0.08, panel_span), FIN_LIGHT, (0, side * 7, 0), relief=True)
            art.studs(bone, (x, y + panel_depth * 0.55, z), (panel_chord * 0.73, panel_span * 0.82),
                      (5, 4, 3)[n], 2 if panel_span > 0.67 else 1, P if n != 2 else S, plane='top')
            if n == 2:
                art.beam('Wing Tip Spur', bone, (x + 0.12, y + 0.02, z),
                         (b[0] - 0.02, b[1], b[2] + side * 0.16), 0.12, panel_chord * 0.58, FIN_LIGHT)
            pa = bone
        wings.append((side, rig_side, w1, w2, w3))
        if art.form in ('manta', 'eagle_ray'):
            p = (1.02, -0.04, side * w * 0.74)
            t = (1.68 if art.form == 'manta' else 1.58, 0.075, side * (w + 0.13))
            horn = art.joint(label + ' Cephalic Lobe', head, p, t, 'pectoral_tip', 0, side)
            art.beam('Cephalic Lobe', horn, p, t, 0.17, 0.28, S)
            art.block('Cephalic Tip', horn, t, (0.25, 0.15, 0.22), LIGHT, (0, side * -18, 0))

    prev = root
    tail_len = 0.43 if art.form == 'flounder' else 0.75 * art.factor(19, 0.16)
    count = 2 if art.form == 'flounder' else 3
    for i in range(count):
        base = (-0.96 - i * tail_len, 0.005 + i * 0.032, 0)
        end = (base[0] - tail_len, base[1] + 0.032, 0.065 * (i + 1))
        part = art.joint('Stinger %02d' % (i + 1), prev, base, end, 'ray_tail', i)
        girth = (0.24 if art.form == 'flounder' else 0.30) * (1 - i * 0.22)
        art.beam('Stinger Segment', part, (base[0] + 0.12, base[1], base[2]), end, girth,
                 girth * (2.1 if art.form == 'flounder' else 1), P if i == 0 else FIN_DARK)
        if i == count - 1:
            art.wedge('Stinger Barb', part, (end[0], end[1] + 0.05, end[2]), 0.40, 0.19,
                      0.48 if art.form == 'flounder' else 0.17, S, True)
        prev = part
    return {'head': head, 'jaw': jaw_id, 'body': root, 'spine': root, 'tail': prev, 'wings': wings,
            'length': chord, 'height': depth, 'width': w, 'snout': front, 'type': 'ray'}


def tusk(art, anatomy, paired=False):
    h, w, x = (anatomy[key] for key in ('height', 'width', 'snout'))
    bone = anatomy['head']
    color = FIN_LIGHT if art.motif in ('icehorn', 'novahorn') else IVORY
    length = 1.20 if not paired else (0.73 if art.motif == 'walrus' else 0.51)
    for side in ((-1, 1) if paired else (0,)):
        origin = (x - (0.17 if paired else 0.19), h * (-0.22 if paired else 0.21), side * w * 0.66)
        for i in range(4):
            step = i * length / 4
            taper = 0.28 - 0.052 * i
            if paired:
                mid = (origin[0] + step * 0.40, origin[1] - step * 0.95, origin[2] + side * step * 0.13)
                dims = (taper, length * 0.31, taper)
                angle = (0, 0, 14 + 9 * i)
            else:
                mid = (origin[0] + step, origin[1] + step * 0.27, 0)
                dims = (length * 0.31, taper, taper)
                angle = (i * 17, 0, 13)
            art.block('Tusk Segment', bone, mid, dims, (IVORY, color, IVORY, color)[i], angle)
        if not paired:
            art.block('Tusk Collar', bone, (origin[0] + 0.10, origin[1] + 0.027, 0),
                      (0.16, 0.32, 0.32), FIN_DARK, (18, 0, 13))


def whiskers(art, anatomy):
    h, w, x, head = (anatomy[key] for key in ('height', 'width', 'snout', 'head'))
    for side, label in ((-1, 'Left'), (1, 'Right')):
        base = (x - 0.19, -h * 0.23, side * w * 0.62)
        mid = (x - 0.02, -h * 0.25, side * (w + 0.28))
        tip = (x - 0.46, -h * 0.53, side * (w + 0.48))
        b = art.joint(label + ' Barbel', head, base, mid, 'barbel', side=side)
        art.beam('Barbel Base', b, base, mid, 0.105, 0.105, FIN_LIGHT)
        bend = art.joint(label + ' Barbel Tip', b, mid, tip, 'barbel', 1, side)
        art.beam('Barbel Tip', bend, mid, tip, 0.077, 0.085, S)
        if art.form == 'catfish':
            art.beam('Small Barbel', b, (base[0] + 0.10, base[1], base[2]),
                     (mid[0] + 0.13, mid[1] - 0.15, mid[2] * 0.90), 0.072, 0.076, S)


def lure(art, anatomy):
    h, head = anatomy['height'], anatomy['head']
    x = anatomy['snout'] - 0.41
    base = (x - 0.08, h * 0.45, 0)
    mid = (x + 0.025, h * 0.75 + 0.27, 0)
    end = (x + 0.62, h * 0.70 + 0.30, 0)
    b = art.joint('Lure Stem', head, base, mid, 'lure')
    art.beam('Lure Stem', b, base, mid, 0.17, 0.175, SHADE)
    c = art.joint('Lure Tip', b, mid, end, 'lure', 1)
    art.beam('Lure Arm', c, mid, end, 0.135, 0.135, S)
    art.block('Lure Cap', c, end, (0.31, 0.18, 0.31), FIN_DARK)
    art.block('Lure Light', c, (end[0], end[1] - 0.16, 0), (0.235, 0.245, 0.235), GLOW)
    art.block('Lure Face', c, (end[0] + 0.10, end[1] - 0.16, 0), (0.075, 0.137, 0.137), FIN_LIGHT)


def badge(art, bone, center, size, pattern, side=1, top=False, color=S):
    if pattern == 'goldstar':
        points = ((0, 0, 1, 1), (0, 1, 0.47, 0.63), (0, -1, 0.47, 0.63),
                  (-0.92, 0.02, 0.62, 0.47), (0.92, 0.02, 0.62, 0.47))
    elif pattern == 'ring':
        points = ((0, -1, 1.52, 0.37), (0, 1, 1.52, 0.37),
                  (-0.98, 0, 0.38, 1.45), (0.98, 0, 0.38, 1.45))
    elif pattern == 'diamond':
        points = ((0, 0, 1.56, 0.70), (0, 0.61, 0.79, 0.57), (0, -0.61, 0.79, 0.57))
    else:
        points = ((0, 0, 1, 1),)
    for u, v, w, h in points:
        x, y, z = center
        dims = (w * size, 0.085, h * size) if top else (w * size, h * size, 0.09)
        location = (x + u * size, y, z + v * size * side) if top else (x + u * size, y + v * size, z)
        art.block('Inlay Badge', bone, location, dims, color, relief=True)


def crown(art, bone, x, y, width, color=S, lean=0):
    art.block('Crest Band', bone, (x, y, 0), (0.58, 0.15, width * 1.75), FIN_DARK, (0, 0, lean))
    for side in (-1, 0, 1):
        height = 0.30 if side == 0 else 0.22
        p = (x - 0.02, y + height * 0.48, side * width * 0.56)
        art.block('Crest Tower', bone, p, (0.21, height, 0.20), color, (-side * 17, 0, lean - 12))
        art.block('Crest Tip', bone, (p[0] - 0.032, p[1] + height * 0.50, p[2] + side * 0.04),
                  (0.12, 0.13, 0.12), FIN_LIGHT, (-side * 17, 0, lean - 12))


def lantern(art, anatomy):
    h, bone = anatomy['height'], anatomy['head']
    root = (1.02 * anatomy['length'], h * 0.43, 0)
    cap = (root[0] - 0.10, root[1] + 0.28, 0)
    b = art.joint('Lantern Stem', bone, root, cap, 'lure')
    art.block('Lantern Crown', b, (cap[0], cap[1] - 0.13, 0), (0.48, 0.19, 0.46), FIN_DARK)
    art.block('Lantern Core', b, cap, (0.32, 0.22, 0.32), GLOW)
    art.block('Lantern Lid', b, (cap[0], cap[1] + 0.14, 0), (0.40, 0.09, 0.38), FIN_LIGHT)
    art.block('Lantern Loop', b, (cap[0], cap[1] + 0.225, 0), (0.14, 0.15, 0.13), SHADE)


def ray_markings(art, anatomy):
    m = art.motif
    h, w = anatomy['height'], anatomy['width']
    for side, segments, start, mid, tip in anatomy['wings']:
        p = (start[0] + 0.075, start[1] + h * 0.48 + 0.021, start[2] - side * 0.14)
        color = FIN_LIGHT
        if m in ('galaxy', 'cosmic', 'pulsar', 'wisp', 'moonstone', 'spectral'):
            badge(art, segments[0], p, 0.13, 'goldstar', side, True, GLOW)
            badge(art, segments[1], (mid[0] - 0.10, mid[1] + h * 0.50 + 0.01, mid[2] - side * 0.15),
                  0.095, 'diamond', side, True, color)
            for i in range(3):
                art.block('Star Fleck', segments[0], (p[0] + (i - 1) * 0.28, p[1], p[2] - side * (i * 0.09 + 0.21)),
                          (0.08, 0.08, 0.08), GLINT, relief=True)
        elif m in ('spots', 'butterfly', 'bat', 'amberwing', 'raptor', 'pumpkin'):
            for i in range(3):
                badge(art, segments[0], (p[0] + (i - 1) * 0.36, p[1], p[2] - side * (0.16 + (i % 2) * 0.28)),
                      (0.12, 0.16, 0.11)[i], 'ring' if m in ('spots', 'butterfly') else 'diamond', side, True, FIN_DARK)
            badge(art, segments[1], (mid[0] - 0.14, mid[1] + h * 0.43 + 0.026, mid[2] - side * 0.16),
                  0.16, 'diamond', side, True, S if m != 'bat' else INK)
            if m in ('bat', 'raptor'):
                for n, b in enumerate(segments):
                    z = (start, mid, tip)[n][2] - side * 0.21
                    x = (start, mid, tip)[n][0] - (0.67 - n * 0.13)
                    art.wedge('Scalloped Wing Spur', b, (x, (0.05, 0.10, 0.14)[n], z),
                              0.41, 0.13, 0.29, SHADE, True)
        else:
            for n, b in enumerate(segments):
                point = (start, mid, tip)[n]
                for k in range(2):
                    x = point[0] + 0.20 - 0.30 * k
                    art.block('Wing Inlay', b, (x, point[1] + h * (0.40 - 0.10 * n) + 0.04,
                              point[2] - side * (0.20 + k * 0.08)),
                              (0.15, 0.09, (0.40 - n * 0.06)), S if k == 0 else FIN_LIGHT, (0, -side * 18, 0), relief=True)
    if m in ('pharaoh', 'queen', 'solar'):
        crown(art, anatomy['head'], 0.64, h * 0.75, w * 0.61)
    if m == 'pendulum':
        anchor = (0.27, -h * 0.66, 0)
        tip = (0.19, -h * 0.66 - 0.49, 0)
        b = art.joint('Pendulum', art.root, anchor, tip, 'pendulum')
        art.beam('Pendulum Stem', b, anchor, tip, 0.10, 0.11, FIN_DARK)
        art.block('Pendulum Weight', b, tip, (0.30, 0.22, 0.32), FIN_LIGHT)


FROST = {'frost','snowflake','sleet','icicle','icecrown','avalanche','snow','icewing','queen'}
FLOWERS = {'petal','rose','morning','sunflower','bunny'}
GEARS = {'gear','chrono','clock','grandfather','bolt','warp'}
CRYSTALS = {'amber','gem','topaz','infinity','emerald','jade','obsidian','amethyst','nugget','platinum','glitter'}
SPINES = {'prickly','cactus','fossil','gator','rex','bone','dune','thorns','mossback','cinder','magma','raptor'}
RIBBONS = {'aurora','phoenix','blaze','spirit','spectral','mirage','flamingo','sunrise','fire','rattle'}


def fish_markings(art, anatomy):
    m = art.motif
    h, w, lm, head = (anatomy[key] for key in ('height', 'width', 'length', 'head'))
    root, spine, x = anatomy['body'], anatomy['spine'], anatomy['snout']
    if art.form == 'narwhal' or m in ('saber', 'walrus'):
        tusk(art, anatomy, art.form != 'narwhal')
    if art.form == 'catfish' or m in ('whisker','jade_dragon','blaze','crown','idol','vine','monk','spirit'):
        whiskers(art, anatomy)
    if m in ('alien','monk'):
        lure(art, anatomy)
    if m in ('lantern','wisp'):
        lantern(art, anatomy)
    if m in ('crown','icecrown','pharaoh','anubis','infinity','idol','jade_dragon','monk'):
        crown(art, head, 0.98 * lm, h * 0.53, w * 0.68, FIN_LIGHT if m in ('icecrown','infinity') else S)
    if m in ('snowman','pumpkin','jack','apple','bamboo','corn'):
        xstem = 0.80 * lm if m == 'snowman' else 0.10 * lm
        joint = head if m == 'snowman' else root
        art.block('Crown Cap', joint, (xstem, h * 0.58, 0), (0.39, 0.14, w * 1.20), FIN_DARK)
        art.block('Crown Stem', joint, (xstem - 0.04, h * 0.73, 0), (0.21, 0.25, w * 0.54),
                  INK if m == 'snowman' else MINT, (0, 0, -14))
        if m == 'snowman':
            art.beam('Carrot Nose', head, (x - 0.015, -h * 0.03, 0), (x + 0.38, -h * 0.12, 0), 0.16, 0.22, ORANGE)
    if m == 'beak':
        art.beam('Toucan Upper Bill', head, (x - 0.30, h * 0.07, 0), (x + 0.40, -h * 0.01, 0), 0.32, w * 1.03, ORANGE)
        art.wedge('Toucan Bill Cap', head, (x + 0.29, -0.12, 0), 0.31, 0.26, w * 0.82, S, False)
        art.block('Bill Stripe', head, (x + 0.14, -0.14, 0), (0.12, 0.21, w * 1.06), FIN_DARK, (0, 0, 9))
    if art.form == 'krill':
        whiskers(art, anatomy)
        for side in (-1, 1):
            for i in range(3):
                bx = 0.28 - i * 0.24
                b = art.joint(('Left' if side < 0 else 'Right') + ' Swimmeret %d' % (i + 1),
                              root, (bx, -0.22, side * w * 0.54), (bx - 0.18, -0.56, side * w), 'barbel', i, side)
                art.beam('Swimmeret', b, (bx, -0.22, side * w * 0.54),
                         (bx - 0.18, -0.56, side * w), 0.08, 0.085, S)
    if m == 'camel':
        art.block('Camel Dorsal Hump', root, (0.05, 0.65 * h, 0), (0.76, 0.38, w * 1.59), LIGHT)
        art.block('Camel Rear Hump', spine, (-0.72, 0.57 * h, 0), (0.49, 0.29, w * 1.32), S)
    if m == 'headless':
        art.block('Pumpkin Neck Cavity', head, (x + 0.131, -0.02, 0), (0.06, 0.32, w * 0.74), INK)
        art.block('Cavity Ember', head, (x + 0.169, -0.065, 0), (0.05, 0.13, w * 0.41), EMBER)
        for side in (-1, 1):
            art.block('Phantom Mask', head, (x - 0.19, 0.15, side * w * 0.87), (0.40, 0.20, 0.10), SHADE)

    for side in (-1, 1):
        z = side * w * 1.16
        if m == 'polar':
            art.block('Orca Saddle', head, (0.78 * lm, 0.30 * h, w * 0.91 * side), (0.50, 0.23, 0.128), EYE, (0, 0, -12))
            art.block('Orca White Flank', root, (0.04, -0.29 * h, side * w * 0.99), (1.00, 0.18, 0.14), EYE)
        elif m in ('panda','penguin','walrus'):
            art.block('Cheek Patch', head, (0.83 * lm, -0.15 * h, side * w * 0.92), (0.51, 0.20, 0.18),
                      INK if m == 'panda' else EYE)
        elif m in GEARS | {'sheriff','sunflower','blackhole','bigbang','cobweb','ghosttown'}:
            pattern = 'goldstar' if m in ('sheriff','sunflower','bigbang') else 'ring'
            color = IVORY if m == 'ghosttown' else (GLOW if m in ('blackhole','bigbang') else S)
            bsize = 0.155 if m not in ('grandfather','sunflower') else 0.208
            badge(art, root, (0.05, -0.015, z), bsize, pattern, side, color=color)
            badge(art, root, (0.05, -0.015, z * 1.01), bsize * 0.78, 'square', side,
                  color=INK if m in ('blackhole','sunflower') else SHADE)
            if m in ('clock','grandfather','chrono','gear','cobweb'):
                art.block('Clock Hand' if m != 'cobweb' else 'Web Spoke', root, (0.04, 0.035, z * 1.07),
                          (0.068, bsize * 1.25, 0.064), FIN_LIGHT, (0, 0, -29 + side * 12), relief=True)
                art.block('Clock Hand' if m != 'cobweb' else 'Web Spoke', root, (-0.03, 0.005, z * 1.065),
                          (bsize * 1.02, 0.061, 0.064), GLINT, (0, 0, 16 + side * 8), relief=True)
        elif m in CRYSTALS | FLOWERS | {'star','dew','moon','nugget','wheat','ghost','temple'}:
            pattern = 'goldstar' if m in ('star','rose','petal','morning') else 'diamond'
            color = FIN_LIGHT if m not in ('temple','ghost','moon') else (MINT if m == 'temple' else IVORY)
            for i in range(2):
                loc = (-0.33 + 0.51 * i, -0.07 + 0.20 * i, z)
                badge(art, root, loc, (0.118, 0.15)[i], pattern, side, color=color if i == 0 else S)
        elif m in ('spots','bubble','moss','mud','tar','zombie','corn','snowman','jack','apple','pumpkin','lantern','cactus'):
            for i in range(3):
                loc = (-0.35 + 0.25 * i, h * (0.17 if i % 2 else -0.15), z)
                art.block('Raised Spot', root, loc, (0.16 + i * 0.025, 0.16 - i * 0.015, 0.088),
                          (LIGHT, S, FIN_DARK)[i], (0, 0, 15 if i == 1 else 0), relief=True)
        else:
            for i in range(2):
                art.block('Flank Stripe', root, (-0.33 + 0.48 * i, h * 0.10, z),
                          (0.10 if m in ('sand','hay','tumble') else 0.15, h * (0.32 if i == 0 else 0.47), 0.078),
                          FIN_LIGHT if m in RIBBONS | FROST else S, (0, 0, -13 - i * 6), relief=True)

    if m in SPINES | FROST | CRYSTALS | RIBBONS | {'leaf','moss','wheat','solar','tumble','bunny','snowball'}:
        chain = anatomy.get('chain')
        for i in range(4):
            b = (chain[min(i + 1, len(chain) - 1)] if chain else (root if i < 2 else spine))
            if chain:
                p = art.joints[b].pivot
                cx, cy, cz = (p[0] - 0.32 * lm, p[1] + h * (0.41 - 0.04 * i), p[2])
            else:
                cx, cy, cz = (0.42 - i * 0.35, h * (0.55 if i < 2 else 0.44), 0)
            c = (S, FIN_LIGHT, S, FIN_DARK)[i]
            if m in CRYSTALS | FROST | {'magma','cinder','solar','blaze'}:
                side_x = 0.21 if i % 2 == 0 else -0.19
                art.block('Crest Crystal', b, (cx, cy + 0.13, cz + side_x),
                          (0.24, 0.29 - (i % 2) * 0.06, w * 0.43), c, (side_x * 50, 0, -18 + i * 6))
                art.wedge('Faceted Crystal Cap', b, (cx - 0.018, cy + 0.275 - (i % 2) * 0.025, cz + side_x),
                          0.20, 0.14, w * 0.39, GLOW if m in ('infinity','magma') else FIN_LIGHT, i % 2 == 0)
            else:
                art.wedge('Back Spur', b, (cx, cy + 0.14, cz), 0.33, 0.30 - (i % 2) * 0.07,
                          max(0.18, w * 0.62), c, False)
                if m in ('prickly','cactus','fossil','bone','leaf','mossback'):
                    for side in (-1, 1):
                        art.block('Shoulder Spur', b, (cx + 0.01, cy - 0.20, cz + w * side * 0.77),
                                  (0.23, 0.22, 0.21), S, (side * 31, 0, -12))
    if anatomy.get('chain') and m in ('candy','reaper','steam','rattle','warp','anubis','bone'):
        chain = anatomy['chain']
        for n, b in enumerate(chain):
            p = art.joints[b].pivot
            base_color = (IVORY, ORANGE, S)[n % 3] if m == 'candy' else (S, FIN_LIGHT, FIN_DARK)[n % 3]
            g = 1 - n * 0.095
            art.block('Segment Collar', b, (p[0] - 0.30 * lm, p[1] + 0.03, p[2]),
                      (0.22 * lm, h * 0.92 * g, w * 1.86 * g), base_color)
    if m == 'rattle' and anatomy.get('tail'):
        b = anatomy['tail']
        p = art.joints[b].pivot
        for i in range(3):
            art.block('Tail Rattle', b, (p[0] - 0.34 - i * 0.14, p[1] + 0.06, p[2]),
                      (0.16, 0.27 - 0.038 * i, 0.29 - 0.044 * i), IVORY if i % 2 else S)


PALETTE_NAMES = ('Body', 'Back', 'Body Highlight', 'Fin', 'Fin Shadow', 'Fin Highlight', 'Belly',
                 'Ink', 'Eye White', 'Eye Glint', 'Glow', 'Mouth', 'Ivory', 'Panel Trim', 'Orange', 'Stem', 'Ember')


def mix(a, b, amount):
    return tuple(u + (v - u) * amount for u, v in zip(a, b))


def colors(primary, secondary):
    shade = (18, 23, 36)
    cream = (246, 244, 220)
    return [tuple(primary), mix(primary, shade, 0.26), mix(primary, (255, 255, 255), 0.17),
            tuple(secondary), mix(secondary, shade, 0.36), mix(secondary, cream, 0.34),
            mix(mix(primary, secondary, 0.54), cream, 0.52), (17, 22, 34), (245, 247, 241),
            (255, 255, 255), mix(secondary, (245, 250, 255), 0.34), (45, 23, 38), (250, 235, 204),
            mix(primary, secondary, 0.36), (255, 137, 46), (65, 153, 97), (255, 128, 39)]


def rotate(point, angles):
    x, y, z = point
    rx, ry, rz = angles
    x, y = x * math.cos(rz) - y * math.sin(rz), x * math.sin(rz) + y * math.cos(rz)
    x, z = x * math.cos(ry) + z * math.sin(ry), -x * math.sin(ry) + z * math.cos(ry)
    y, z = y * math.cos(rx) - z * math.sin(rx), y * math.sin(rx) + z * math.cos(rx)
    return x, y, z


def piece_bounds(p):
    corners = [rotate(tuple(d * v / 2 for d, v in zip(p.size, (i, j, k))), p.rotation)
               for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)]
    lo = tuple(min(v[q] for v in corners) + p.center[q] for q in range(3))
    hi = tuple(max(v[q] for v in corners) + p.center[q] for q in range(3))
    return lo, hi


def fit_to_tanks(art):
    bounds = tuple(zip(*(piece_bounds(p) for p in art.pieces)))
    lo = tuple(min(v[q] for v in bounds[0]) for q in range(3))
    hi = tuple(max(v[q] for v in bounds[1]) for q in range(3))
    extent = tuple(v - u for u, v in zip(lo, hi))
    center = tuple((u + v) * 0.5 for u, v in zip(lo, hi))
    scale = min(1, *(lim / current for lim, current in zip((4.95, 3.72, 4.82), extent)))

    def point(p):
        return tuple((v - offset) * scale for v, offset in zip(p, center))

    for p in art.pieces:
        p.center = point(p.center)
        p.size = tuple(value * scale for value in p.size)
    for j in art.joints:
        j.pivot, j.tip = point(j.pivot), point(j.tip)
    art.extent = tuple(v * scale for v in extent)
    art.motion_scale = scale


def read_art(root):
    directions = {}
    for ln in (root / 'fish_directions.txt').read_text(encoding='utf-8-sig').splitlines():
        if ln and not ln.startswith('#'):
            name, *direction = ln.split('|')
            if name in directions or len(direction) != 6:
                raise ValueError(ln)
            directions[name] = direction
    for ln in (root / 'fish_roster.jsonl').read_text(encoding='utf-8-sig').splitlines():
        entry = json.loads(ln)
        name = entry['name']
        art = Art(entry, directions.pop(name))
        if art.form in EEL_FORMS:
            anatomy = eel(art)
        elif art.form in RAY_FORMS:
            anatomy = ray(art)
        else:
            anatomy = fish(art)
        art.kind = anatomy['type']
        if art.kind == 'ray':
            ray_markings(art, anatomy)
        else:
            fish_markings(art, anatomy)
        fit_to_tanks(art)
        yield art
    if directions:
        raise ValueError(f'Unmatched names: {directions.keys()}')


# Coefficients for cadence, body rise, body turn, bank and gesture strength.
# Each idle also gets choreography specific to its named phrase and anatomical joint chain.
MOTION = {
    'double': (0.76, 0.37, 0.15, 0.079, 0.115, 0.51),
    'paddle': (0.44, 0.29, 0.45, 0.102, 0.134, 0.54),
    'ripple': (0.74, 0.12, 0.43, 0.112, 0.137, 0.62),
    'cruise': (0.89, 0.08, 0.14, 0.066, 0.108, 0.21),
    'fluke': (0.82, 0.17, 0.23, 0.120, 0.080, 0.56),
    'breathe': (0.37, 0.10, 0.52, 0.138, 0.080, 0.32),
    'shiver': (0.57, 0.21, 0.69, 0.057, 0.141, 0.54),
    'scull': (0.66, 0.28, 0.46, 0.096, 0.158, 0.68),
    'sweep': (0.90, 0.10, 0.27, 0.127, 0.146, 0.57),
    'coil': (0.92, 0.18, 0.39, 0.082, 0.203, 0.68),
    'flutter': (0.56, 0.43, 0.57, 0.079, 0.135, 0.85),
    'peek': (0.48, 0.23, 0.22, 0.072, 0.158, 0.62),
    'bank': (0.67, 0.10, 0.33, 0.092, 0.237, 0.62),
    'pendulum': (0.53, 0.33, 0.41, 0.093, 0.184, 0.55),
    'hover': (0.36, 0.16, 0.36, 0.139, 0.106, 0.47),
    'glide': (0.53, 0.07, 0.32, 0.108, 0.122, 0.29),
    'climb': (0.65, 0.19, 0.33, 0.161, 0.156, 0.63),
    'dart': (0.70, 0.32, 0.56, 0.066, 0.138, 0.72),
    'nibble': (0.45, 0.26, 0.18, 0.071, 0.117, 0.68),
    'snap': (0.76, 0.24, 0.30, 0.071, 0.151, 0.86),
    'sway': (0.63, 0.08, 0.54, 0.102, 0.177, 0.57),
    'spiral': (0.72, 0.21, 0.25, 0.139, 0.249, 0.67),
    'wobble': (0.62, 0.29, 0.33, 0.129, 0.169, 0.72),
    'pulse': (0.55, 0.29, 0.57, 0.130, 0.138, 0.77),
    'twitch': (0.27, 0.46, 0.68, 0.086, 0.126, 0.78),
    'flick': (0.76, 0.13, 0.63, 0.074, 0.142, 0.79),
    'sparkle': (0.58, 0.21, 0.42, 0.111, 0.195, 0.51),
}
SAMPLE_COUNT = 20
CHANNEL_UNITS = (420, 420, 420, 200, 200, 200)


def pose(art, joint, t):
    style = art.motion
    wag, swing, flutter, rise, bank, emphasis = MOTION[style]
    phase = ((art.seed >> 12) & 63) / 63 * 0.78
    sign = 1 if art.seed & 1 else -1
    lag = joint.order * (0.56 + art.factor(3, 0.19) * 0.14)
    p = t + phase
    side = joint.side
    q = p - lag
    beat = math.sin(q) * wag + math.sin(2 * q + 0.61 + phase * 0.75) * swing
    if style in ('twitch','shiver','flutter','dart','flick'):
        beat += math.sin(3 * q + 0.35) * flutter * 0.40
    dip = -(0.5 + 0.5 * math.cos(p - 0.92)) ** (6 if style == 'snap' else 4)
    if style in ('nibble','double'):
        dip = (dip - (0.5 + 0.5 * math.cos(p - 2.38)) ** 9) * 0.72
    x = y = z = rx = ry = rz = 0.0
    if joint.channel == 'body':
        y = rise * (0.77 * math.sin(p + 0.22) + 0.17 * math.sin(2 * p + 0.74))
        x = swing * (0.11 * math.sin(p - 0.80) + 0.06 * math.sin(2 * p))
        z = 0.105 * math.sin(p - 0.45) * emphasis * sign
        rx = bank * (0.89 * math.sin(p - 0.23) + 0.19 * math.sin(2 * p + 0.40)) * sign
        ry = (0.134 if style in ('bank','peek','pendulum','sparkle') else 0.087) * math.sin(p - 0.46) * sign
        rz = (0.063 + rise * 0.40) * math.sin(p + 0.72) + 0.035 * emphasis * dip
    elif joint.channel == 'head':
        rx = -0.096 * math.sin(p - 0.16) * sign * emphasis
        ry = -0.115 * beat * (1.65 if style == 'peek' else 0.76) * sign
        rz = 0.078 * math.sin(p + 1.16) * (1.50 if style in ('nibble','climb','snap') else 0.80)
    elif joint.channel in ('spine','tail','eel','ray_tail'):
        if art.form in ('whale','narwhal','orca'):
            rz = (0.105 + joint.order * 0.080) * beat
            ry = 0.049 * math.sin(q - 0.34) * sign
        elif joint.channel == 'eel':
            ry = (0.13 + joint.order * 0.031) * beat * sign
            rz = 0.091 * math.sin(q - 0.80) * emphasis * (1.48 if style in ('coil','spiral','climb') else 0.83)
            rx = 0.037 * math.sin(q + 0.39) * sign
        elif joint.channel == 'ray_tail':
            ry = 0.17 * beat * sign
            rz = 0.12 * math.sin(p - 0.67 - joint.order * 0.52) * emphasis
        else:
            ry = (0.082 + joint.order * 0.081) * beat * sign
            rz = (0.064 if joint.order == 1 else 0.080) * math.sin(q - 1.03) * emphasis
    elif joint.channel == 'wing':
        pp = p - joint.order * 0.50 + side * 0.15 * sign
        wing = math.sin(pp) * (0.82 if style != 'flutter' else 0.39)
        wing += math.sin(2 * pp + 0.36) * (0.17 if style != 'flutter' else 0.53)
        rx = side * (0.26 + joint.order * 0.06) * wing + side * emphasis * 0.064
        ry = -side * math.sin(pp - 0.95) * (0.07 + joint.order * 0.019) * emphasis
        rz = 0.052 * math.cos(pp + side * 0.41) * emphasis
    elif joint.channel in ('pectoral','pectoral_tip','fluke_tip'):
        q = p - (0.77 if joint.channel == 'pectoral_tip' else 0.22) + side * 0.30 * sign
        f = math.sin(q + 0.39) * (1 - flutter * 0.44) + math.sin(2 * q + 0.54) * flutter
        amp = 0.10 + 0.16 * emphasis
        rx = -side * amp * f
        ry = side * amp * 0.38 * math.sin(q - 0.14)
        rz = (0.12 if joint.channel == 'fluke_tip' else 0.075) * math.sin(q - 0.63) * emphasis
    elif joint.channel in ('caudal','dorsal','anal'):
        ry = (0.099 if joint.channel == 'dorsal' else 0.152) * beat * sign
        rx = (0.075 if joint.channel == 'caudal' else 0.13) * math.sin(q - 0.72 + side * 0.27)
        rz = side * 0.067 * math.sin(q - 0.50) * emphasis
    elif joint.channel == 'jaw':
        amp = 0.40 if style == 'snap' else (0.24 if style in ('nibble','breathe','pulse') else 0.095)
        rz = amp * dip * (1 if art.form in ('angler','piranha','megalodon') else 0.80)
    elif joint.channel == 'barbel':
        ry = side * (0.15 * beat - 0.055)
        rz = 0.157 * emphasis * math.sin(q + side * 0.49)
    elif joint.channel == 'lure':
        ry = (0.132 + 0.075 * joint.order) * math.sin(q + 0.20) * sign
        rz = (0.14 + 0.068 * joint.order) * emphasis * (math.cos(q + 0.34) - 0.10 * dip)
    elif joint.channel == 'pendulum':
        rz = 0.41 * math.sin(q - 0.51)
        rx = 0.075 * math.sin(2 * q + 0.17)
    amount = art.amount * art.factor(20, 0.13)
    return tuple(v * amount for v in (x * art.motion_scale, y * art.motion_scale, z * art.motion_scale, rx, ry, rz))


def make_clip(art):
    clip = []
    for b in art.joints:
        values = [pose(art, b, t * TAU / SAMPLE_COUNT) for t in range(SAMPLE_COUNT)]
        channels = tuple(tuple(round(v[axis] * unit) for v in values) for axis, unit in enumerate(CHANNEL_UNITS))
        if any(not -127 <= v <= 127 for channel in channels for v in channel):
            raise ValueError(f'Idle channel over range: {art.entry["name"]}, {b.name}, {channels}')
        clip.append(channels)
    return clip


def sample_clip(clip, cycles):
    time = (cycles % 1) * SAMPLE_COUNT
    index = int(time)
    f = time - index
    f2, f3 = f * f, f * f * f
    weights = (-0.5 * f + f2 - 0.5 * f3, 1 - 2.5 * f2 + 1.5 * f3,
               0.5 * f + 2 * f2 - 1.5 * f3, -0.5 * f2 + 0.5 * f3)
    keys = tuple((index + offset) % SAMPLE_COUNT for offset in (-1, 0, 1, 2))
    return tuple(tuple(sum(coef * channel[k] for coef, k in zip(weights, keys)) / unit
                       for channel, unit in zip(row, CHANNEL_UNITS)) for row in clip)


if __name__ == '__main__':
    for art in read_art(Path(__file__).parent):
        make_clip(art)
        print(art.entry['name'], len(art.joints), len(art.pieces), art.extent)
