"""Daily Art: a moving picture that is different every day.

The date is the seed: it picks the style, the colours and every detail, so
the picture stays the same all day and never comes back.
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

W, H = 64, 32
TAU = 2 * math.pi
SHADES = 24

PALETTES = [
    ["#10002b", "#7b2cbf", "#ff5d8f", "#ffd166"],
    ["#001219", "#0a9396", "#94d2bd", "#ee9b00"],
    ["#03071e", "#9d0208", "#f48c06", "#ffe066"],
    ["#011627", "#2ec4b6", "#e8fff8", "#ff3366"],
    ["#0b132b", "#3a50e0", "#6fffe9", "#c050ff"],
    ["#081c15", "#2d9a4f", "#b7f070", "#ffd23f"],
    ["#1a0033", "#ff006e", "#3a86ff", "#00f5d4"],
]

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

def from_hex(c):
    return [int(c[i:i + 2], 16) for i in (1, 3, 5)]

def to_hex(c):
    digits = "0123456789abcdef"
    return "#" + "".join([digits[int(v) // 16] + digits[int(v) % 16] for v in c])

def wheel(stops, n):
    """n colours that run through the stops and back to the first."""
    out = []
    for i in range(n):
        t = i * len(stops) / float(n)
        a, b = from_hex(stops[int(t)]), from_hex(stops[(int(t) + 1) % len(stops)])
        out.append(to_hex([a[k] + (b[k] - a[k]) * (t - int(t)) for k in range(3)]))
    return out

def dim(color, t):
    return to_hex([v * t for v in from_hex(color)])

def dot_row(values, colors):
    """One row of the screen from a list of colour numbers; None is black."""
    runs = []
    start = 0
    for x in range(1, len(values) + 1):
        if x == len(values) or values[x] != values[start]:
            v = values[start]
            if v == None:
                runs.append(render.Box(width = x - start, height = 1))
            else:
                runs.append(render.Box(width = x - start, height = 1, color = colors[v]))
            start = x
    return render.Row(children = runs)

# --- styles: each returns (frames, delay)

def plasma(stops):
    colors = wheel(stops, SHADES)
    n = 72
    a, b, c = random.number(1, 2), random.number(1, 2), random.number(1, 2)
    fx, fy, fd = random.number(6, 12) / 100.0, random.number(10, 20) / 100.0, random.number(5, 10) / 100.0
    frames = []
    for f in range(n):
        t = TAU * f / n
        xs = [5 * math.sin(x * fx + a * t) for x in range(W)]
        ys = [5 * math.sin(y * fy - b * t) + SHADES * f / n for y in range(H)]
        ds = [5 * math.sin(d * fd + c * t) + 2 * SHADES for d in range(W + H)]
        frames.append(render.Column(children = [
            dot_row([int(xs[x] + ys[y] + ds[x + y]) % SHADES for x in range(W)], colors)
            for y in range(H)
        ]))
    return frames, 100

def kaleidoscope(stops):
    colors = wheel(stops, SHADES)
    n = 72
    petals = random.number(3, 8)
    ring, twist = random.number(25, 55) / 100.0, (random.number(0, 20) - 10) / 60.0
    spin = [-1, 1][random.number(0, 1)]
    cells = []
    for y in range(H):
        for x in range(W):
            dx, dy = x - 31.5, y - 15.5
            r = math.sqrt(dx * dx + dy * dy)
            cells.append((r, petals * math.atan2(dy, dx) + r * twist))
    frames = []
    for f in range(n):
        t = TAU * f / n
        rows = []
        for y in range(H):
            row = []
            for x in range(W):
                r, a = cells[y * W + x]
                v = 5 * math.sin(a + spin * t) * math.sin(r * 0.18 - t) + r * ring - SHADES * f / n
                row.append(int(v + 4 * SHADES) % SHADES)
            rows.append(dot_row(row, colors))
        frames.append(render.Column(children = rows))
    return frames, 100

def flow(stops):
    # Walkers follow the contour lines of a smooth landscape, so they stream
    # past each other instead of piling up in one groove.
    colors = wheel(stops[1:], SHADES)
    n, trail = 110, 14
    waves = []
    for _ in range(4):
        # Whole waves across the screen, so the edges join up.
        kx, ky = random.number(0, 4) - 2, random.number(0, 2) - 1
        if kx == 0 and ky == 0:
            kx = 1
        waves.append((TAU * kx / W, TAU * ky / H, random.number(0, 628) / 100.0))
    fade = [math.pow(1 - i / float(trail), 1.5) for i in range(trail)]
    faded = [[dim(c, t) for c in colors] for t in fade]
    walkers = []
    for i in range(70):
        x, y = random.number(0, W * 10 - 1) / 10.0, random.number(0, H * 10 - 1) / 10.0
        shade = int(x * SHADES / W + y * 0.3) % SHADES
        path = []
        for _ in range(n + trail):
            vx, vy = 0.0, 0.0
            for kx, ky, p in waves:
                slope = math.cos(kx * x + ky * y + p)
                vx += ky * slope
                vy -= kx * slope
            speed = math.sqrt(vx * vx + vy * vy) + 0.02
            x, y = (x + 0.7 * vx / speed) % W, (y + 0.7 * vy / speed) % H
            path.append((int(x), int(y)))
        walkers.append((path, shade))
    frames = []
    for f in range(n):
        dots = {}
        for i in range(trail - 1, -1, -1):
            for path, c in walkers:
                dots[path[f + trail - 1 - i]] = faded[i][c]
        out = []
        for (x, y), c in dots.items():
            rect(out, x, y, 1, 1, c)
        frames.append(frame(out))
    return frames, 100

def maze(stops):
    cols, rows = 31, 15
    colors = wheel(stops[1:], SHADES)

    # Dig it out, one step at a time.
    open_cells = {(1, 1): True}
    stack = [(0, 0)]
    seen = {(0, 0): True}
    for _ in range(cols * rows * 2):
        if not stack:
            break
        x, y = stack[-1]
        ways = [(dx, dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)) if x + dx >= 0 and x + dx < cols and y + dy >= 0 and y + dy < rows and (x + dx, y + dy) not in seen]
        if not ways:
            stack.pop()
            continue
        dx, dy = ways[random.number(0, len(ways) - 1)]
        seen[(x + dx, y + dy)] = True
        open_cells[(x * 2 + 1 + dx, y * 2 + 1 + dy)] = True
        open_cells[(x * 2 + 1 + dx * 2, y * 2 + 1 + dy * 2)] = True
        stack.append((x + dx, y + dy))

    # Flood it from the start to find the way out.
    came = {(1, 1): None}
    waves = [[(1, 1)]]
    for _ in range(len(open_cells)):
        wave = []
        for x, y in waves[-1]:
            for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if q in open_cells and q not in came:
                    came[q] = (x, y)
                    wave.append(q)
        if not wave:
            break
        waves.append(wave)
    path = []
    at = (cols * 2 - 1, rows * 2 - 1)
    for _ in range(len(open_cells)):
        path.append(at)
        at = came[at]
        if at == None:
            break
    path = path[::-1]

    flood_frames, path_frames, rest = 64, 36, 20
    walls = dim(stops[1], 0.35)
    grid = [[None if (x, y) in open_cells else SHADES for x in range(W - 1)] for y in range(H - 1)]
    shades = [dim(c, 0.55) for c in colors] + [walls, "#ffffff"]
    built = [dot_row(row, shades) for row in grid]
    frames = []
    done = 0
    for f in range(flood_frames + path_frames):
        touched = {}
        if f < flood_frames:
            upto = (f + 1) * len(waves) // flood_frames
            for i in range(done, upto):
                for x, y in waves[i]:
                    grid[y][x] = i * SHADES // len(waves)
                    touched[y] = True
            done = upto
        else:
            i = f - flood_frames
            for x, y in path[i * len(path) // path_frames:(i + 1) * len(path) // path_frames]:
                grid[y][x] = SHADES + 1
                touched[y] = True
        for y in touched:
            built[y] = dot_row(grid[y], shades)
        frames.append(render.Column(children = list(built)))
    return frames + [frames[-1]] * rest, 100

def fireworks(stops):
    n = 120
    skyline = []
    x = 0
    for _ in range(20):
        w, h = random.number(3, 7), random.number(2, 7)
        rect(skyline, x, H - h, w, h, "#0c1024")
        for wy in range(H - h + 1, H, 2):
            for wx in range(x + 1, x + w - 1, 2):
                if random.number(0, 2) == 0:
                    rect(skyline, wx, wy, 1, 1, "#806828")
        x += w
    colors = stops[1:] + ["#ffffff"]
    shells = []
    for i in range(15):
        sparks = []
        count = random.number(22, 36)
        speed = random.number(65, 110) / 100.0
        for j in range(count):
            a, v = TAU * j / count, speed * random.number(35, 100) / 100.0
            sparks.append((v * math.cos(a), v * math.sin(a)))
        shells.append((i * 6 + random.number(0, 4), random.number(8, 55), random.number(6, 14), colors[random.number(0, len(colors) - 1)], sparks))
    frames = []
    for f in range(n):
        out = []
        for start, x, y, color, sparks in shells:
            t = f - start
            if t >= 0 and t < 8:
                rect(out, x, H - 4 - (H - 4 - y) * t / 8.0, 1, 2, "#ffe8b0")
            elif t >= 8 and t < 32:
                age = t - 8
                if age < 2:
                    rect(out, x - 1, y - 1, 3, 3, "#ffffff")
                for i, (vx, vy) in enumerate(sparks):
                    for back in range(3):
                        s = age - back * 1.2
                        if s < 0:
                            continue
                        reach = 13 * (1 - math.exp(-s * 0.13))
                        light = (1 - age * age / 576.0) * [1, 0.5, 0.22][back]
                        if back == 0 and age > 14 and (f + i) % 3 == 0:
                            light = 0.9
                        rect(out, x + vx * reach + 0.5, y + vy * reach + 0.012 * s * s + 0.5, 1, 1, dim(color, light))
        frames.append(frame(out + skyline))
    return frames, 90

def automaton(stops):
    colors = wheel(stops[1:], SHADES)
    n = 100
    rule = [30, 45, 90, 105, 110, 150][random.number(0, 5)]
    row = [random.number(0, 3) == 0 for _ in range(W)]
    rows = []
    for i in range(n + H):
        rows.append(dot_row([((i + abs(x - 32)) // 5 % SHADES) if row[x] else None for x in range(W)], colors))
        row = [(rule >> ((4 if row[x - 1] else 0) + (2 if row[x] else 0) + (1 if row[(x + 1) % W] else 0))) & 1 == 1 for x in range(W)]
    return [render.Column(children = rows[f:f + H]) for f in range(n)], 110

STYLES = [
    ("plasma", "Plasma", plasma),
    ("fireworks", "Fireworks", fireworks),
    ("maze", "Maze", maze),
    ("kaleidoscope", "Kaleidoscope", kaleidoscope),
    ("flow", "Flow field", flow),
    ("automaton", "Automaton", automaton),
]

def main(config):
    now = local_now(config)
    day = int(time.time(year = now.year, month = now.month, day = now.day, hour = 12).unix // 86400)
    random.seed(day * 7919)
    draw = STYLES[day % len(STYLES)][2]
    for value, _, style in STYLES:
        if value == config.get("style"):
            draw = style
    stops = PALETTES[random.number(0, len(PALETTES) - 1)]
    frames, delay = draw(stops)
    return render.Root(delay = delay, child = render.Animation(children = frames))

def get_schema():
    return schema.Schema(version = "1", fields = [
        timezone_field(),
        schema.Dropdown(
            id = "style",
            name = "Style",
            desc = "The details still change every day.",
            icon = "palette",
            default = "auto",
            options = [schema.Option(display = "A new one each day", value = "auto")] + [schema.Option(display = name, value = value) for value, name, _ in STYLES],
        ),
    ])
