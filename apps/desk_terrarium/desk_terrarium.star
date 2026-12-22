"""Desk Terrarium: a plant that grows a little every day of the month.

Nothing is stored. The plant's size comes from the day of the month, the sky
from the hour, the falling snow or leaves from the season, and the visitor
from the hour, so every render agrees with the last one.
"""

load("math.star", "math")
load("random.star", "random")
load("render.star", "render")
load("schema.star", "schema")
load("time.star", "time")

DEFAULT_TZ = "UTC"
ZONES = [
    "UTC",
    "Europe/London",
    "Europe/Paris",
    "Europe/Berlin",
    "Europe/Athens",
    "America/New_York",
    "America/Chicago",
    "America/Denver",
    "America/Los_Angeles",
    "America/Sao_Paulo",
    "Africa/Johannesburg",
    "Asia/Dubai",
    "Asia/Kolkata",
    "Asia/Singapore",
    "Asia/Tokyo",
    "Australia/Sydney",
    "Pacific/Auckland",
]

def local_now(config):
    # "now" isn't in the settings: it's for trying out other dates, e.g.
    # pixlet render app.star now=2026-10-31T21:00:00Z
    fixed = config.get("now")
    t = time.parse_time(fixed) if fixed else time.now()
    return t.in_location(config.get("timezone") or DEFAULT_TZ)

def timezone_field():
    return schema.Dropdown(
        id = "timezone",
        name = "Time zone",
        desc = "Where the board is.",
        icon = "globe",
        default = DEFAULT_TZ,
        options = [schema.Option(display = z.replace("_", " "), value = z) for z in ZONES],
    )

FRAMES = 96
DELAY = 120
GROUND = 27  # first row of soil
CX = 32  # where the plant stands

PLANTS = ["cactus", "mushrooms", "sunflower", "tree", "fern", "sunflower", "cactus", "sunflower", "mushrooms", "tree", "fern", "fir"]
VISITORS = ["snail", "cat", "worm", "ladybird", "flyer"]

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

def hex2(n):
    return "0123456789abcdef"[n // 16] + "0123456789abcdef"[n % 16]

def mix(a, b, t):
    return [a[i] + (b[i] - a[i]) * t for i in range(3)]

def rgb(c):
    return "#" + "".join([hex2(max(0, min(255, int(v)))) for v in c])

# --- sky

def sky(out, hour, sunrise, sunset):
    night = ([2, 3, 16], [8, 10, 34])
    dawn = ([38, 30, 78], [190, 84, 56])
    day = ([16, 62, 130], [66, 130, 170])
    stops = [
        (0, night),
        (sunrise - 1.2, night),
        (sunrise, dawn),
        (sunrise + 1.5, day),
        (sunset - 1.5, day),
        (sunset, dawn),
        (sunset + 1.2, night),
        (24.01, night),
    ]
    top, low = night
    for i in range(len(stops) - 1):
        h0, a = stops[i]
        h1, b = stops[i + 1]
        if hour >= h0 and hour < h1:
            t = (hour - h0) / (h1 - h0)
            top, low = mix(a[0], b[0], t), mix(a[1], b[1], t)
    for y in range(GROUND):
        rect(out, 0, y, 64, 1, rgb(mix(top, low, y / (GROUND - 1.0))))

def sun(out, hour, sunrise, sunset):
    t = (hour - sunrise) / (sunset - sunrise)
    if t < 0 or t > 1:
        return
    x = 6 + t * 47
    y = 20 - 18 * math.sin(t * math.pi)
    sprite(out, x, y, [".yyy.", "yyyyy", "yyyyy", "yyyyy", ".yyy."], {"y": "#fff2b8"})

def moon(out, now, hour, sunrise, sunset):
    since = (hour - sunset) % 24
    length = (sunrise - sunset) % 24
    if since > length:
        return
    t = since / length
    x = 6 + t * 47
    y = 19 - 15 * math.sin(t * math.pi)
    phase = ((now.unix - 947182440) / 86400.0 % 29.5306) / 29.5306
    edge = math.cos(phase * 2 * math.pi)
    for j in range(5):
        half = [1.6, 2.5, 2.5, 2.5, 1.6][j]
        for i in range(5):
            u = i - 2
            if abs(u) > half:
                continue
            lit = u > edge * half if phase < 0.5 else u < -edge * half
            rect(out, x + i, y + j, 1, 1, "#f4f0d2" if lit else "#1c2140")

# --- plants. g is how grown it is, from 0 to 1; s is the breeze, -1, 0 or 1.

def disc(out, cx, cy, r, color):
    for dy in range(-int(r), int(r) + 1):
        half = int(math.sqrt(r * r - dy * dy) + 0.3)
        rect(out, cx - half, cy + dy, half * 2 + 1, 1, color)

def sunflower(out, g, s, month):
    h = 2 + int(17 * g)
    for i in range(h):
        bend = s if i > h * 0.6 else 0
        rect(out, CX + bend, GROUND - 1 - i, 1, 1, "#2f9e3a")
    for k in range(1, h // 4 + 1):
        y = GROUND - k * 4
        if h - k * 4 > 2:
            side = 1 if k % 2 else -1
            rect(out, CX + side if side > 0 else CX - 3, y, 3, 1, "#3fbf4a")
            rect(out, CX + 2 * side, y - 1, 1, 1, "#3fbf4a")
    x, y = CX + (s if h > 3 else 0), GROUND - 1 - h
    if g < 0.35:
        rect(out, x - 1, y, 3, 1, "#5fd35a")
    elif g < 0.65:
        sprite(out, x - 1, y - 1, [".y.", "yyy", "ggg"], {"y": "#f0b400", "g": "#2f9e3a"})
    else:
        sprite(out, x - 3, y - 4, [
            "..y.y..",
            ".yyyyy.",
            "yybbbyy",
            ".ybdby.",
            "yybbbyy",
            ".yyyyy.",
            "..y.y..",
        ], {"y": "#ffc400", "b": "#7a3b10", "d": "#4a2006"})

def tree(out, g, s, month):
    leaf = {4: ("#f58fb8", "#ffc4dc"), 10: ("#d8601c", "#f5a02c")}.get(month, ("#2c8a35", "#55b84a"))
    h = 3 + int(11 * g)
    wide = 3 if g > 0.6 else (2 if g > 0.3 else 1)
    rect(out, CX - wide // 2, GROUND - h, wide, h, "#7a4a22")
    if g > 0.6:
        rect(out, CX - 2, GROUND - 1, 5, 1, "#7a4a22")
    r = 1.2 + 4.2 * g
    top = GROUND - h - int(r * 0.5)
    blobs = [(0, -r * 0.4, r)]
    if g > 0.25:
        blobs += [(-r, r * 0.3, r * 0.65), (r, r * 0.15, r * 0.7), (r * 0.2, r * 0.5, r * 0.6)]
    for dx, dy, br in blobs:
        disc(out, CX + dx + s, top + dy, br, leaf[0])
    for dx, dy, br in blobs:
        for a in range(4):
            rect(out, CX + dx + s + br * 0.6 * math.cos(a * 1.7 + dx), top + dy + br * 0.6 * math.sin(a * 1.7 + dx), 1, 1, leaf[1])

def cactus(out, g, s, month):
    h = 3 + int(15 * g)
    green, light = "#1f8a4c", "#58c77a"
    y = GROUND - h
    rect(out, CX - 1, y, 3, 1, green)
    rect(out, CX - 2, y + 1, 5, h - 1, green)
    for i in range(2, h, 3):
        rect(out, CX, GROUND - i, 1, 1, light)
    if g > 0.35:
        n = 1 + int((g - 0.35) * 8)
        rect(out, CX - 5, GROUND - 7, 3, 2, green)
        rect(out, CX - 6, GROUND - 6 - n, 2, n + 1, green)
    if g > 0.55:
        n = 1 + int((g - 0.55) * 10)
        rect(out, CX + 3, GROUND - 9, 3, 2, green)
        rect(out, CX + 5, GROUND - 8 - n, 2, n + 1, green)
    if g > 0.8:
        sprite(out, CX - 1, y - 2, ["p.p", "pyp"], {"p": "#ff5fa2", "y": "#ffe066"})

def mushrooms(out, g, s, month):
    for dx, start, tall, wide, cap in [
        (0, 0.0, 13, 11, "#d8322c"),
        (-11, 0.25, 7, 7, "#c9853a"),
        (10, 0.45, 9, 7, "#d8322c"),
        (17, 0.7, 4, 5, "#c9853a"),
        (-18, 0.8, 4, 5, "#8f5fd0"),
    ]:
        if g < start:
            continue
        t = min(1.0, (g - start) / 0.45 + 0.15)
        h = max(1, int(tall * t))
        half = max(1, int(wide * t) // 2)
        x = CX + dx
        stem = 1 if half > 1 else 0
        rect(out, x - stem, GROUND - h, stem * 2 + 1, h, "#efe3c8")
        rows = max(1, half - 1)
        for j in range(rows):
            w = half - (rows - 1 - j)
            rect(out, x - w, GROUND - h - rows + j, w * 2 + 1, 1, cap)
        if half > 2:
            rect(out, x - half + 2, GROUND - h - 1, 1, 1, "#fff4e0")
            rect(out, x + 1, GROUND - h - 2, 1, 1, "#fff4e0")

def fern(out, g, s, month):
    n = 2 + int(5 * g)
    size = 5 + 16 * g
    for k in range(n):
        spread = -1 + 2.0 * k / (n - 1)
        steps = int(size)
        color = "#2fa84f" if k % 2 else "#4fcf5f"
        for i in range(steps):
            t = i / size
            x = CX + spread * size * t * (0.45 + 0.75 * t) + s * t
            y = GROUND - 1 - size * (1.45 * t - (0.35 + 0.6 * abs(spread)) * t * t)
            rect(out, x, y, 1, 1, color)
            if i > 2 and i % 2:
                rect(out, x, y + 1, 1, 1, "#1c7a3a")
                rect(out, x + (1 if spread > 0 else -1), y, 1, 1, "#1c7a3a")

def fir(out, g, s, month, f = 0):
    h = 4 + int(17 * g)
    rect(out, CX - 1, GROUND - 2, 3, 2, "#6b4020")
    top = GROUND - 1 - h
    lights = ["#ff4040", "#ffd040", "#40a0ff", "#ff70d0"]
    for i in range(h):
        half = int(i * 0.42) - (1 if i % 5 == 0 and i > 0 else 0)
        rect(out, CX - half, top + i, half * 2 + 1, 1, "#17703a" if i % 5 else "#0f5229")
        if month == 12 and i % 3 == 2 and half > 0:
            x = CX - half + (i * 5) % (half * 2 + 1)
            if (f // 6 + i) % 3:
                rect(out, x, top + i, 1, 1, lights[(i // 3) % 4])
    if month == 12 and g > 0.5:
        sprite(out, CX - 1, top - 2, [".y.", "yyy", ".y."], {"y": "#ffe45c"})

def draw_plant(out, name, g, s, month, f):
    if name == "fir":
        fir(out, g, 0, month, f)
    else:
        {"cactus": cactus, "mushrooms": mushrooms, "sunflower": sunflower, "tree": tree, "fern": fern}[name](out, g, s, month)

# --- the season, falling behind the plant

def falling(month):
    if month in (12, 1, 2):
        return ["#dfe8f5", "#aebcd2"], 16
    if month in (4, 5):
        return ["#f7a8c8", "#ffd0e2"], 7
    if month in (9, 10, 11):
        return ["#d8701c", "#b8481c", "#e0a030"], 7
    return [], 0

def make_flakes(month):
    colors, n = falling(month)
    return [(random.number(2, 61), random.number(0, GROUND - 1), random.number(1, 2), random.number(0, 95), colors[i % len(colors)]) for i in range(n)]

def draw_flakes(out, flakes, f):
    for x, y, k, off, color in flakes:
        yy = (y + f * k * GROUND / FRAMES) % GROUND
        xx = x + 1.6 * math.sin(2 * math.pi * (f + off) / FRAMES * 2)
        rect(out, xx, yy, 1, 1, color)

# --- visitors

CAT = [
    ".k.....k.",
    "kkk...kkk",
    "kpkkkkkpk",
    "kkkkkkkkk",
    "kekkkkkek",
    "kekkkkkek",
    "kkkkpkkkk",
    ".kkkkkkk.",
]

def visit(out, who, now, f, dark):
    phase = f / float(FRAMES)
    if who == "snail":
        # It crosses the tank once an hour.
        x = -8 + (now.minute + now.second / 60.0) * 76 / 60 + f * 0.02
        rows = [
            ".....h.h",
            ".sss..b.",
            "sdsds.b.",
            "ssdss.b.",
            "bbbbbbb." if f // 12 % 2 else ".bbbbbbb",
        ]
        sprite(out, x, GROUND - 5, rows, {"s": "#c9782c", "d": "#7a3f14", "b": "#d9c08a", "h": "#d9c08a"})
    elif who == "cat":
        # Looks in from outside, blinks, and goes.
        up = min(1.0, max(0.0, min(phase * 6, (1 - phase) * 6)))
        shut = f % 30 in (0, 1)
        pal = {"k": "#d9822b", "p": "#ff9fb0", "e": "#d9822b" if shut else "#b8ff5a"}
        sprite(out, 50, 32 - int(9 * up), CAT, pal)
        if up == 1.0:
            rect(out, 51, 30, 2, 2, "#ffe0b8")
            rect(out, 56, 30, 2, 2, "#ffe0b8")
    elif who == "worm":
        h = int(5 * max(0.0, math.sin(phase * 2 * math.pi * 2)))
        lean = 1 if f // 10 % 2 else 0
        rect(out, 12, GROUND - h, 2, h + 1, "#f08a90")
        if h > 2:
            rect(out, 12 + lean, GROUND - h - 1, 2, 1, "#f08a90")
            rect(out, 12 + lean, GROUND - h - 1, 1, 1, "#201018")
    elif who == "ladybird":
        x = 6 + 14 * (1 - abs(phase * 2 - 1))
        rows = [".rkr.", "rrkrk", ".l.l."] if f // 4 % 2 else [".rkr.", "rrkrk", "l.l.."]
        sprite(out, x, GROUND - 3, rows, {"r": "#f03028", "k": "#200808", "l": "#604040"}, flip = phase > 0.5)
    elif who == "flyer" and dark:
        for k in range(5):
            a = 2 * math.pi * phase
            x = 32 + 24 * math.sin(a + k * 1.3) * math.cos(k)
            y = 14 + 8 * math.sin(a * 2 + k * 2.1)
            if (f + k * 13) % 32 < 20:
                rect(out, x, y, 1, 1, "#d8ff50")
    elif who == "flyer":
        a = 2 * math.pi * phase
        x, y = 30 + 22 * math.sin(a), 12 + 6 * math.sin(a * 3)
        rows = ["w.w", "wkw", "w.w"] if f // 2 % 2 else [".w.", ".k.", ".w."]
        sprite(out, x, y, rows, {"w": "#5ab8ff", "k": "#101030"})

def main(config):
    now = local_now(config)
    hour = now.hour + now.minute / 60.0
    day_of_year = (now.month - 1) * 30.4 + now.day
    tilt = math.cos(2 * math.pi * (day_of_year + 10) / 365)
    sunrise, sunset = 6 + 1.8 * tilt, 18.5 - 2.5 * tilt
    dark = hour < sunrise or hour > sunset

    next_month = time.time(year = now.year + now.month // 12, month = now.month % 12 + 1, day = 1)
    this_month = time.time(year = now.year, month = now.month, day = 1)
    days = int((next_month - this_month).hours / 24 + 0.5)
    g = min(1.0, (now.day - 1 + hour / 24) / (days - 1))

    # What's outside the plant: the same for the whole hour.
    random.seed(now.year * 1000000 + now.month * 10000 + now.day * 100 + now.hour)
    who = config.get("visitor") or "auto"
    if who == "auto":
        who = VISITORS[random.number(0, len(VISITORS) - 1)] if random.number(0, 99) < 60 else ""
    plant = config.get("plant") or "auto"
    if plant == "auto":
        plant = PLANTS[now.month - 1]

    back = []
    sky(back, hour, sunrise, sunset)
    stars = [(random.number(2, 61), random.number(2, 18), random.number(0, 23)) for _ in range(16)] if dark else []
    sun(back, hour, sunrise, sunset)
    if dark:
        moon(back, now, hour, sunrise, sunset)
    flakes = make_flakes(now.month)

    # Soil, with pebbles that stay put all month.
    random.seed(now.year * 100 + now.month)
    rect(back, 0, GROUND, 64, 5, "#4a2c14")
    rect(back, 0, GROUND, 64, 1, "#dfe8f5" if now.month in (12, 1, 2) else "#3f7a2c")
    for _ in range(26):
        rect(back, random.number(1, 62), random.number(GROUND + 1, 31), random.number(1, 2), 1, ["#6b4220", "#33200e", "#7d6a58"][random.number(0, 2)])

    # The glass, in front of everything but the cat.
    glass = []
    rect(glass, 0, 0, 1, 32, "#6f949c")
    rect(glass, 63, 0, 1, 32, "#6f949c")
    rect(glass, 0, 0, 64, 1, "#a8ccd2")
    for i in range(4):
        rect(glass, 6 - i, 3 + i, 1, 1, "#c8e4e8")
        rect(glass, 9 - i, 3 + i, 1, 1, "#88a8b0")

    frames = []
    for f in range(FRAMES):
        out = []
        for x, y, off in stars:
            rect(out, x, y, 1, 1, "#39406a" if (f + off) % 24 < 5 else "#a8b0e0")
        draw_flakes(out, flakes, f)
        breeze = int(math.floor(1.4 * math.sin(2 * math.pi * f / FRAMES * 3) + 0.5))
        draw_plant(out, plant, g, breeze, now.month, f)
        visit(out, who, now, f, dark)
        frames.append(frame(out))

    return render.Root(
        delay = DELAY,
        child = render.Stack(children = [frame(back), render.Animation(children = frames), frame(glass)]),
    )

def get_schema():
    def options(pairs):
        return [schema.Option(display = d, value = v) for d, v in pairs]

    return schema.Schema(version = "1", fields = [
        timezone_field(),
        schema.Dropdown(
            id = "plant",
            name = "Plant",
            desc = "What grows this month.",
            icon = "seedling",
            default = "auto",
            options = options([("A new one each month", "auto"), ("Sunflower", "sunflower"), ("Tree", "tree"), ("Cactus", "cactus"), ("Mushrooms", "mushrooms"), ("Fern", "fern"), ("Fir", "fir")]),
        ),
        schema.Dropdown(
            id = "visitor",
            name = "Visitor",
            desc = "Who drops by.",
            icon = "cat",
            default = "auto",
            options = options([("Whoever turns up", "auto"), ("Snail", "snail"), ("Cat", "cat"), ("Worm", "worm"), ("Ladybird", "ladybird"), ("Butterfly or fireflies", "flyer"), ("Nobody", "none")]),
        ),
    ])
