"""Aquarium Clock: the time, with fish swimming round it.

Every day brings a slightly different shoal, and a few dates bring something
rare: see rare_guest.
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

FRAMES = 120
DELAY = 100
LAP = 96  # dots in one lap: the screen plus room to turn up and leave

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

TANG = (["...bbb...", "y.bbbbbb.", "yybbkkbeb", "yybbbbbbb", "y.bbbbbb.", "...bbb..."], ["...bbb...", "..bbbbbb.", "yybbkkbeb", "yybbbbbbb", "..bbbbbb.", "...bbb..."])
CLOWN = (["..oooo..", "ooowoowo", "ooowooeo", "ooowoowo", "..oooo.."], ["..oooo..", ".oowoowo", "ooowooeo", ".oowoowo", "..oooo.."])
TETRA = (["r.ccc", "rrrre", "r.rr."], ["..ccc", "rrrre", "..rr."])
ANGEL = (["...m...", "..mm...", ".mkmkm.", "mmkmkem", ".mkmkm.", "..mm...", "...m..."], ["...m...", "..mm...", ".mkmkm.", ".mkmkem", ".mkmkm.", "..mm...", "...m..."])
COLORS = {"b": "#2878ff", "y": "#ffd820", "k": "#101828", "e": "#ffffff", "o": "#ff7818", "w": "#fff4dc", "m": "#d880ff", "r": "#ff3850", "c": "#40e8ff"}

SHARK = [
    "........g...........",
    "g......ggg..........",
    "gg...gggggggggg.....",
    ".gggggggggggggggegg.",
    ".ggggggggggggggggggg",
    "gg...wwwwwwwwwwkkkk.",
    "g......gg...wwwww...",
    "........g...........",
]
WHALE = [
    "b.b.................",
    ".bb......bbbbbbbb...",
    "..b....bbbbbbbbbbbb.",
    "..bb.bbbbbbbbbbbebbb",
    "...bbbbbbbbbbbbbbbbb",
    "....bbbbwwwwwwwwwww.",
    "......bbbwwwwwwwww..",
]
SUB = [
    ".......rr......",
    ".......r.......",
    ".....yyyyy.....",
    "g..yyyyyyyyyy..",
    "gyyyccyyccyycc.",
    "gyyyccyyccyyccy",
    "g..yyyyyyyyyyy.",
]
GHOST = ["..wwww.", "w.wwkwk", "wwwwwww", "w.wwwww", "..w.w.."]
SANTA = ["......rr", ".....rrw", "..wwwww.", "y.oooooo", "yyoooeoo", "yyoooooo", "y.oooo.."]
GOLD = ["....y....", "y.yyyyyy.", "yyyoyoyey", ".yyyoyoyy", "yyyoyoyyy", "y.yyyyyy.", "....y...."]

def rare_guest(now):
    """The rare visitor for a date: (rows, colors) or None."""
    if now.month == 12 and now.day >= 18 and now.day <= 26:
        return SANTA, {"r": "#ff2830", "w": "#ffffff", "o": "#ff8a20", "y": "#ffc030", "e": "#101828"}
    if now.month == 10 and now.day >= 29:
        return GHOST, {"w": "#d8f0ff", "k": "#182040"}
    if now.day == 13:
        return SHARK, {"g": "#8898a8", "w": "#dde4ea", "k": "#301018", "e": "#000000"}
    if now.month == 4 and now.day == 1:
        return SUB, {"y": "#ffd020", "g": "#a08018", "r": "#ff4040", "c": "#70e0ff"}
    if now.day == 1:
        return WHALE, {"b": "#4868c0", "w": "#c0d0f0", "e": "#ffffff"}
    if now.day % 10 == 7:
        return GOLD, {"y": "#ffd028", "o": "#ff9810", "e": "#201000"}
    return None

def clock_text(now, use_24h):
    m = ("0" if now.minute < 10 else "") + str(now.minute)
    h = now.hour if use_24h else (now.hour - 1) % 12 + 1
    return ("0" if use_24h and h < 10 else "") + str(h) + ":" + m

def swim(out, fish, f):
    kinds, colors, y, x0, laps, left, wave = fish
    n = len(kinds[0][0])
    x = (x0 + f * laps * LAP / FRAMES) % LAP - 24
    x = 64 - x - n if left else x
    yy = y + 1.3 * math.sin(2 * math.pi * (f * wave / FRAMES + x0 / 20.0))
    sprite(out, x, yy, kinds[f // 3 % len(kinds)], colors, flip = left)

def main(config):
    now = local_now(config)
    night = now.hour < 7 or now.hour >= 21
    random.seed(now.year * 10000 + now.month * 100 + now.day)

    # Water, lighter near the surface, and sand.
    back = []
    for y in range(32):
        d = y / 31.0
        r, g, b = 0, 50 - 38 * d, 104 - 62 * d
        if night:
            r, g, b = 2, g * 0.35, b * 0.45
        rect(back, 0, y, 64, 1, "#" + "".join([("0" if int(v) < 16 else "") + "%x" % int(v) for v in (r, g, b)]))
    sand, dark_sand = ("#6a5a34", "#4a3e24") if night else ("#c8a860", "#a08040")
    rect(back, 0, 30, 64, 2, sand)
    for x in range(0, 64, 1):
        if random.number(0, 3) == 0:
            rect(back, x, 30 + random.number(0, 1), 1, 1, dark_sand)
    rect(back, 0, 29, 12, 1, sand)
    rect(back, 44, 29, 15, 1, sand)

    weeds = [(4, 11, "#1fa050"), (7, 7, "#2fc060"), (56, 13, "#1fa050"), (59, 8, "#2fc060"), (52, 5, "#c04080")]
    bubbles = [(random.number(3, 60), random.number(0, 31), random.number(1, 2)) for _ in range(6)]

    # Lanes above and below the time, so it stays readable.
    behind, front = [], []
    lanes = [(TANG, 9), (ANGEL, 12)]
    for kinds, y in lanes:
        behind.append((kinds, COLORS, y + random.number(0, 4) - 2, random.number(0, LAP - 1), 1, random.number(0, 1) == 1, 2))
    front.append((CLOWN, COLORS, 23, random.number(0, LAP - 1), 1, random.number(0, 1) == 1, 3))
    x0, left = random.number(0, LAP - 1), random.number(0, 1) == 1
    for i in range(5):
        front.append((TETRA, COLORS, 1 + [0, 3, 1, 4, 2][i], (x0 + i * 6) % LAP, 2, left, 3))
    guest = rare_guest(now)
    if guest:
        front.append(((guest[0],), guest[1], 22 if len(guest[0]) > 6 else 23, 30, 1, False, 1))
        front.pop(0)

    back_frames, front_frames = [], []
    for f in range(FRAMES):
        out = []
        for x, h, color in weeds:
            for i in range(h):
                rect(out, x + math.floor(0.5 + 1.2 * i / h * math.sin(2 * math.pi * f / FRAMES * 3 - i * 0.6 + x)), 29 - i, 1, 1, color)
        for fish in behind:
            swim(out, fish, f)
        back_frames.append(frame(out))

        out = []
        for x, y, k in bubbles:
            yy = 29 - (y + f * k * 32 / FRAMES) % 32
            rect(out, x + (f // 6 + x) % 2, yy, 1, 1, "#90d8f8")
        for fish in front:
            swim(out, fish, f)
        front_frames.append(frame(out))

    text = clock_text(now, config.bool("use_24h", True))

    def label(color, dx, dy):
        return render.Padding(pad = (dx, dy, 0, 0), child = render.Box(width = 64, height = 32, child = render.Text(content = text, font = "10x20", color = color)))

    return render.Root(
        delay = DELAY,
        child = render.Stack(children = [
            frame(back),
            render.Animation(children = back_frames),
            label("#001428", 1, 1),
            label("#8098b0" if night else "#ffffff", 0, 0),
            render.Animation(children = front_frames),
        ]),
    )

def get_schema():
    return schema.Schema(version = "1", fields = [
        timezone_field(),
        schema.Toggle(id = "use_24h", name = "24-hour clock", desc = "Show 18:30 rather than 6:30.", icon = "clock", default = True),
    ])
