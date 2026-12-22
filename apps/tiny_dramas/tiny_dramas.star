"""Tiny Dramas: very short stories, told in 64 by 32 dots.

A different one is picked each time, unless one is chosen in the settings.
To add one, write a function that returns the parts of frame f and list it in
SCENES with its length.
"""

load("math.star", "math")
load("random.star", "random")
load("render.star", "render")
load("schema.star", "schema")

DELAY = 100

def rect(out, x, y, w, h, color):
    """Adds a rectangle to a frame, cut off at the edges of the screen."""
    x, y, w, h = int(x), int(y), int(w), int(h)
    x2, y2 = min(x + w, 64), min(y + h, 32)
    x, y = max(x, 0), max(y, 0)
    if x2 > x and y2 > y:
        out.append(render.Padding(
            pad = (x, y, 0, 0),
            child = render.Box(width = x2 - x, height = y2 - y, color = color),
        ))

def sprite(out, x, y, rows, colors, flip = False):
    """Adds a picture made of text rows; "." is see-through."""
    x, y = int(x), int(y)
    for j, row in enumerate(rows):
        n = len(row)
        start = 0
        for i in range(1, n + 1):
            if i == n or row[i] != row[start]:
                if row[start] != ".":
                    left = x + (n - i if flip else start)
                    rect(out, left, y + j, i - start, 1, colors[row[start]])
                start = i

def frame(parts):
    return render.Stack(children = [render.Box(width = 64, height = 32)] + parts)

def say(out, x, y, text, color = "#ffffff"):
    if text and x >= 0 and y >= 0:
        out.append(render.Padding(pad = (int(x), int(y), 0, 0), child = render.Text(content = text, font = "tom-thumb", color = color)))

def go(f, start, end, a, b):
    """Moves from a to b between two frames, easing in and out."""
    if f <= start:
        return a
    if f >= end:
        return b
    t = (f - start) / float(end - start)
    return a + (b - a) * t * t * (3 - 2 * t)

def shut(f):
    return f % 37 < 2

def night(out, stars = 14):
    rect(out, 0, 0, 64, 32, "#050818")
    for i in range(stars):
        rect(out, (i * 23 + 5) % 63, (i * i * 5 + 2) % 17, 1, 1, "#7078a8")

HEART = ["r.r", "rrr", ".r."]

# --- the cow

COW = [
    ".........h.h",
    ".........www",
    "wwkkwwwwkwew",
    "wwkkwwkkwwpp",
    "wwwwwwkkw...",
    "w.w...w.w...",
    "w.w...w.w...",
]
COW_COLORS = {"w": "#f4f0e8", "k": "#302830", "h": "#c0a070", "e": "#101010", "p": "#ff9fb0"}
UFO = [
    "......ccc......",
    ".....ccccc.....",
    "....ccccccc....",
    "..sssssssssss..",
    "ssssssssssssssss",
    "..ddddddddddd..",
]
ALIEN = [".ggg.", "gkgkg", "ggggg", ".ggg.", "..g..", ".ggg.", ".g.g."]

def ufo_cow(f):
    out = []
    night(out)
    rect(out, 0, 28, 64, 4, "#17501f")
    for x in range(1, 64, 5):
        rect(out, x, 27, 1, 1, "#2a7a32")

    # In it comes, up goes the cow, off they go; a swap has been made.
    if f < 72:
        ux = go(f, 8, 26, -18, 25) + go(f, 58, 72, 0, 50)
    else:
        ux = go(f, 74, 84, 68, 25) + go(f, 100, 112, 0, -50)
    uy = 2 + math.sin(f * 0.4) * 0.9
    beam = (f >= 28 and f < 56) or (f >= 86 and f < 98)
    if beam:
        for y in range(8, 28):
            half = 3 + (y - 8) * 6 // 20
            rect(out, 32 - half, y, half * 2 + 1, 1, "#3c6a30" if (y - f) % 4 < 2 else "#2a4f28")
    if f < 56:
        cy = go(f, 34, 55, 21, 4)
        sprite(out, 26, cy, COW, COW_COLORS)
        if f >= 30 and f < 44:
            say(out, 41, 14, "MOO?")
    elif f >= 86:
        ay = go(f, 86, 97, 4, 21)
        sprite(out, 30, ay, ALIEN, {"g": "#70e860", "k": "#101010"})
        if f >= 104:
            say(out, 38, 15, "...MOO" if f >= 110 else "...")
    glow = ["#ff5050", "#ffd040", "#50c0ff"]
    if f >= 8:
        sprite(out, ux, uy, UFO, {"c": "#70d8e8", "s": "#a8b0c0", "d": "#687088"})
        for i in range(4):
            rect(out, ux + 2 + i * 4, uy + 4, 1, 1, glow[(i + f // 3) % 3])
        if f >= 56 and f < 74:
            rect(out, ux + 6, uy + 1, 3, 2, "#f4f0e8")
            rect(out, ux + 8, uy + 1, 1, 1, "#101010")
    return out

# --- the end of the dinosaurs

DINO = [
    "......ggggg.",
    "......gegggg",
    "......gggggg",
    "......ggg...",
    "g....ggggg..",
    "gg..ggggl.g.",
    "ggggggggll..",
    ".gggggggl...",
    "..gggggg....",
    "...gg.gg....",
    "...g...g....",
    "...gg..gg...",
]

def meteor(f):
    out = []
    rect(out, 0, 0, 64, 32, "#1c1030")
    for y in range(12):
        rect(out, 0, 14 + y, 64, 1, ["#241436", "#30183c", "#401c40", "#542240", "#6c2c40", "#84383c"][y // 2])
    for i in range(11):
        w = 2 + i * 2
        rect(out, 52 - w // 2, 15 + i, w, 1, "#201828")
    rect(out, 51, 14, 3, 1, "#ff6020" if f // 4 % 2 else "#ffa030")
    rect(out, 0, 26, 64, 6, "#4a3420")
    rect(out, 0, 26, 64, 1, "#7a5a30")

    hit = 58
    dx = 14
    duck = 1 if f >= hit and f < hit + 5 else 0
    kick = f >= 92 and f < 98
    dizzy = f >= hit and f < 78
    sprite(out, dx, 14 + duck, DINO, {"g": "#4cb84c", "l": "#a8e070", "e": "#4cb84c" if shut(f) or dizzy else "#ffffff"})
    if kick:
        rect(out, dx + 9, 24, 4, 1, "#4cb84c")

    if f < hit:
        # It fills the sky with light on the way down.
        if f >= 14:
            t = (f - 14) / float(hit - 14)
            t = t * t
            x, y = 62 - 39 * t, -3 + 15 * t
            for i in range(1, 9):
                rect(out, x + i * 1.6, y - i * 0.65, 2, 2, ["#ffe890", "#ffb030", "#f06020", "#a03020"][(i - 1) // 2])
            rect(out, x, y, 2, 2, "#ffffff")
        if f >= 24 and f < 46:
            say(out, 5, 6, "OH NO", "#ff7060")
    else:
        # It is the size of a pea.
        if f < 78:
            t = (f - hit) / 20.0
            x = 23 + 14 * min(1.0, t * 1.4)
            y = 24 - abs(math.sin(min(1.0, t * 1.4) * math.pi * 2)) * (9 - 7 * min(1.0, t * 1.4))
            rect(out, x, y, 2, 2, "#c08060")
            if f < hit + 8:
                say(out, 28, 6, "BONK", "#ffe060")
            for i in range(3):
                a = f * 0.6 + i * 2.1
                rect(out, dx + 8 + 5 * math.cos(a), 11 + 1.5 * math.sin(a), 1, 1, "#ffe060")
        elif f < 95:
            x = go(f, 78, 88, 37, 27)
            rect(out, x, 24, 2, 2, "#c08060")
        else:
            t = (f - 95) / 14.0
            if t < 1:
                rect(out, 27 + 36 * t, 24 - 30 * t, 2, 2, "#c08060")
        if f >= 101:
            say(out, 28, 14, "GOAL!", "#ffe060")
    return out

# --- gone fishing

BOAT = ["hhhhhhhhhhhh", ".hhhhhhhhhh.", "..hhhhhhhh.."]
MAN = [".rrr.", ".sss.", ".sss.", "bbbb.", ".bbss"]
BIG = [
    "........bbbbbbbbbbbb.........",
    ".....bbbbbbbbbbbbbbbbbb......",
    "...bbbbbbbbbbbbbbbbbbbbbb..bb",
    "..bbbebbbbbbbbbbbbbbbbbbbbbb.",
    ".bbbbbbbbbbbbbbbbbbbbbbbbbbb.",
    ".wwwwwwwwwwwwbbbbbbbbbbb..bbb",
    "..wwwwwwwwwwwwwwbbbbb.......b",
]

def fishing(f):
    out = []
    for y in range(16):
        rect(out, 0, y, 64, 1, ["#2c4a80", "#3a5a90", "#5078a0", "#7898a8"][y // 4])
    rect(out, 6, 3, 5, 5, "#ffe8a0")
    rect(out, 5, 4, 7, 3, "#ffe8a0")
    for y in range(16, 32):
        rect(out, 0, y, 64, 1, "#%s" % ["10406a", "0d3660", "0a2c54", "082448"][(y - 16) // 4])

    # Something large passes below, and then it comes up.
    lift = go(f, 72, 82, 0, 7)
    bob = math.sin(f * 0.25) * 0.8 if f < 72 else math.sin(f * 0.25) * 0.5
    by = 15 + bob - lift
    if f >= 34 and f < 64:
        wx = go(f, 34, 64, 66, -32)
        sprite(out, wx, 24, BIG, {"b": "#0f3c66", "w": "#0f3c66", "e": "#e0f0ff"})
    if f >= 66:
        wy = go(f, 66, 82, 33, 11) + (math.sin(f * 0.25) * 0.5 if f >= 82 else 0)
        sprite(out, 14, wy, BIG, {"b": "#4a78c8", "w": "#c8d8f0", "e": "#4a78c8" if shut(f) else "#ffffff"})
    sprite(out, 21, by, BOAT, {"h": "#a05a28"})
    sprite(out, 24, by - 5, MAN, {"r": "#e84030", "s": "#f0c090", "b": "#f0c020"})
    for i in range(9):
        rect(out, 28 + i, by - 3 - i * 0.5, 1, 1, "#c8a070")
    if f < 72:
        pull = 1 if f >= 22 and f < 32 and f % 4 < 2 else 0
        end = 23 + pull * 2
        for y in range(int(by) - 7, end):
            rect(out, 37, y, 1, 1, "#90a0b0")
        rect(out, 36, end, 2, 1, "#ff5040")
        # One very small fish, then no fish.
        if f < 34:
            x = go(f, 0, 20, 62, 40)
            if f >= 28:
                x = go(f, 28, 34, 40, 66)
            sprite(out, x, 24, [".oo.o", "oeooo", ".oo.o"], {"o": "#ffa030", "e": "#101010"}, flip = f >= 28)
        if f >= 22 and f < 32:
            say(out, 41, 3, "!", "#ffffff")
        if f >= 44 and f < 64:
            say(out, 41, 3, "?", "#ffffff")
    else:
        if f >= 84 and f < 96:
            say(out, 41, 2, "...", "#ffffff")
        if f >= 96:
            say(out, 41, 2, "HI :)", "#ffffff")
    # Waves in front.
    for x in range(-4, 64, 8):
        rect(out, x + f // 3 % 8, 16, 4, 1, "#5890b8")
        rect(out, x + 4 - f // 4 % 8 + 4, 20, 3, 1, "#1c5080")
    return out

# --- the haunting

SPOOK = [
    "...wwww...",
    "..wwwwww..",
    ".wwkwwkww.",
    ".wwkwwkww.",
    ".wwwwwwww.",
    "wwwwkkwwww",
    "wwwwkkwwww",
    ".wwwwwwww.",
    ".wwwwwwww.",
    ".wwwwwwww.",
    ".ww.ww.ww.",
]
MOUSE = ["..gg...", ".gpg...", ".ggggg.", "gggkggp", "ggggg..", ".g..g.."]

def haunting(f):
    out = []
    rect(out, 0, 0, 64, 32, "#140c20")
    rect(out, 0, 27, 64, 5, "#3a2418")
    rect(out, 0, 27, 64, 1, "#5a3a24")
    # A window with a moon, and a crooked picture.
    rect(out, 46, 3, 11, 12, "#5a3a24")
    rect(out, 47, 4, 9, 10, "#1c2c58")
    rect(out, 52, 5, 3, 3, "#f4f0c8")
    rect(out, 51, 4, 1, 10, "#5a3a24")
    rect(out, 47, 9, 9, 1, "#5a3a24")

    mx = go(f, 40, 58, -9, 6)
    if f < 66:
        x = go(f, 4, 24, 66, 28)
        y = 9 + 2 * math.sin(f * 0.22)
        sprite(out, x, y, SPOOK, {"w": "#dfe8ff", "k": "#201838"})
        if f >= 26 and f < 42:
            say(out, 6, 8, "BOOOO", "#c8b0ff")
    else:
        # It has seen the mouse.
        jump = 6 * math.sin(math.pi * min(1.0, (f - 66) / 6.0)) if f < 72 else 0
        x = go(f, 74, 84, 28, 70)
        shake = f % 2 if f < 76 else 0
        sprite(out, x + shake, 10 - jump, SPOOK, {"w": "#ffffff", "k": "#201838"})
        if f < 82:
            say(out, 3, 8, "EEEK!", "#ffffff")
    if f >= 40:
        hop = 2 if f >= 98 and f % 8 < 3 else 0
        sprite(out, mx, 21 - hop, MOUSE, {"g": "#a09898", "p": "#ff9fb0", "k": "#101010" if not shut(f) else "#a09898"})
        if f >= 58 and f < 66:
            say(out, 14, 15, "HI", "#ffb0c0")
        if f >= 96:
            say(out, 15, 14, "BOO?", "#ffb0c0")
    return out

# --- the dragon

DRAGON = [
    "....h.h.........",
    "....rrrr........",
    "..rrrerr........",
    "rrrrrrrr....d...",
    "rrrrrrrr...dd...",
    ".....rrr..ddd...",
    ".....yrrrdddd...",
    ".....yyrrrrrrr..",
    ".....yyrrrrrrrr.",
    ".....yyrrrrrrrrr",
    "......yrrrrrrr.r",
    "......rr...rr..r",
    ".....rrr..rrr.rr",
]
KNIGHT = ["..p...", ".sss..", ".skk..", ".sss..", "sssss.", "sssss.", ".sss..", ".s.s..", ".s.s.."]

def dragon(f):
    out = []
    night(out, 9)
    for i in range(12):
        rect(out, 4 + i, 25 - i, 24 - i * 2, 1, "#141c34")
    rect(out, 0, 26, 64, 6, "#24402a")
    rect(out, 0, 26, 64, 1, "#3c6840")

    kx = go(f, 2, 24, -10, 10)
    breathe = f >= 42 and f < 60
    lean = go(f, 32, 41, 0, 2) - (3 if breathe else 0)
    burnt = f >= 48
    pal = {"p": "#e83040", "s": "#b8c0cc", "k": "#182030"}
    if burnt:
        pal = {"p": "#403030", "s": "#4a4448", "k": "#ffffff"}
    step = 1 if f < 24 and f % 4 < 2 else 0
    sprite(out, kx, 17 - step, KNIGHT, pal)
    # The sword; later, it turns out to be a toasting fork.
    for i in range(6):
        rect(out, kx + 5 + i, 22 - step - i // 2, 1, 1, "#e8f0ff")
    rect(out, kx + 5, 21 - step, 1, 3, "#d0a030")
    sprite(out, 42 + lean, 13, DRAGON, {"r": "#d83828", "d": "#8c1c20", "y": "#f0b850", "h": "#f0e0b0", "e": "#d83828" if shut(f) else "#fff060"})

    if f >= 24 and f < 34:
        say(out, 3, 8, "HALT!")
    if breathe:
        reach = int(go(f, 42, 47, 2, 28))
        for i in range(reach):
            spread = 1 + i // 6
            for k in range(-spread, spread + 1):
                if (i * 7 + k * 5 + f * 3) % 5 != 0:
                    rect(out, 41 + lean - i, 17 + k + i // 12, 1, 1, "#fff0a0" if abs(k) < spread * 0.4 else ("#ffa020" if abs(k) < spread * 0.8 else "#e04818"))
    if f >= 60 and f < 84:
        for i in range(3):
            y = 14 - (f + i * 4) % 12
            rect(out, kx + 1 + i + math.sin(f * 0.4 + i), y, 1, 1, "#706870")
    if f >= 66 and f < 80:
        say(out, 20, 4, "...")
    if f >= 80:
        # A marshmallow, nicely done.
        rect(out, kx + 10, 18, 3, 3, "#fff4e4" if f < 88 else "#e8b878")
        if f >= 84 and f < 88:
            rect(out, 26, 18, 14, 1, "#ffa020")
    if f >= 94:
        sprite(out, 30, 11 - (f - 94) * 0.3, HEART, {"r": "#ff4060"})
        say(out, 19, 2, "YUM", "#ffd0a0")
    return out

SCENES = [
    ("cow", "The cow", ufo_cow, 122),
    ("meteor", "The meteor", meteor, 118),
    ("fishing", "Gone fishing", fishing, 116),
    ("haunting", "The haunting", haunting, 114),
    ("dragon", "The dragon", dragon, 116),
]

def main(config):
    _, _, scene, length = SCENES[random.number(0, len(SCENES) - 1)]
    for value, _, fn, n in SCENES:
        if value == config.get("scene"):
            scene, length = fn, n
    return render.Root(
        delay = DELAY,
        show_full_animation = True,
        child = render.Animation(children = [frame(scene(f)) for f in range(length)]),
    )

def get_schema():
    return schema.Schema(version = "1", fields = [
        schema.Dropdown(
            id = "scene",
            name = "Story",
            desc = "Which one to show.",
            icon = "film",
            default = "auto",
            options = [schema.Option(display = "Surprise me", value = "auto")] + [schema.Option(display = name, value = value) for value, name, _, _ in SCENES],
        ),
    ])
