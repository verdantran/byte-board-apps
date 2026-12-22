"""Life Clock: the time falls apart by the rules of Conway's Game of Life,
then runs backwards until it's the time again.
"""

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
HOLD = 22  # frames the time stands still
GENERATIONS = 56
DELAY = 100

DIGITS = [
    ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
    ["01110", "10001", "00001", "00110", "01000", "10000", "11111"],
    ["11110", "00001", "00001", "01110", "00001", "00001", "11110"],
    ["10010", "10010", "10010", "11111", "00010", "00010", "00010"],
    ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
    ["01110", "10000", "10000", "11110", "10001", "10001", "01110"],
    ["11111", "00001", "00010", "00100", "00100", "01000", "01000"],
    ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
    ["01110", "10001", "10001", "01111", "00001", "00001", "01110"],
]

# From just born to old.
THEMES = {
    "ocean": ["#ffffff", "#a0f4ff", "#40d0ff", "#2090f0", "#2058c8", "#203890"],
    "ember": ["#ffffff", "#ffe890", "#ffb030", "#f86818", "#c83018", "#801820"],
    "moss": ["#ffffff", "#d8ff90", "#90e850", "#40b848", "#208048", "#185038"],
    "neon": ["#ffffff", "#ffa8f0", "#ff50d0", "#b040f8", "#6038e0", "#3028a0"],
}

def time_cells(h, m):
    """The cells of the time, drawn in digits two dots thick."""
    cells = {}

    def block(x, y):
        for dy in range(2):
            for dx in range(2):
                cells[(y + dy) * W + x + dx] = 0

    for x0, d in [(6, h // 10), (18, h % 10), (36, m // 10), (48, m % 10)]:
        if d == 0 and x0 == 6:
            continue
        for j, row in enumerate(DIGITS[d]):
            for i in range(5):
                if row[i] == "1":
                    block(x0 + i * 2, 9 + j * 2)
    block(31, 13)
    block(31, 19)
    return cells

def step(cells):
    """One generation; the edges wrap round. Values are ages."""
    counts = {}
    for p in cells:
        x, y = p % W, p // W
        left, right = (x - 1) % W, (x + 1) % W
        up, mid, down = (y - 1) % H * W, y * W, (y + 1) % H * W
        for q in (up + left, up + x, up + right, mid + left, mid + right, down + left, down + x, down + right):
            counts[q] = counts.get(q, 0) + 1
    new = {}
    for q, n in counts.items():
        if n == 3 or (n == 2 and q in cells):
            new[q] = cells[q] + 1 if q in cells else 0
    return new

def picture(cells, colors, still = False):
    parts = [render.Box(width = W, height = H)]
    last = len(colors) - 1

    def color_at(p):
        if p not in cells:
            return ""
        return colors[1] if still else colors[min(cells[p] // 2 if cells[p] > 1 else cells[p], last)]

    for y in sorted({p // W: True for p in cells}.keys()):
        start, current = 0, ""
        for x in range(W + 1):
            c = color_at(y * W + x) if x < W else ""
            if c != current:
                if current:
                    parts.append(render.Padding(pad = (start, y, 0, 0), child = render.Box(width = x - start, height = 1, color = current)))
                start, current = x, c
    return render.Stack(children = parts)

def main(config):
    now = local_now(config)
    colors = THEMES.get(config.get("theme") or "ocean", THEMES["ocean"])
    hour = now.hour if config.bool("use_24h", True) else (now.hour - 1) % 12 + 1

    cells = time_cells(hour, now.minute)
    clock = picture(cells, colors, still = True)
    grown = []
    for _ in range(GENERATIONS):
        cells = step(cells)
        grown.append(picture(cells, colors))

    # Forwards, then back at three times the speed.
    back = [grown[i] for i in range(GENERATIONS - 1, -1, -3)]
    return render.Root(
        delay = DELAY,
        show_full_animation = True,
        child = render.Animation(children = [clock] * HOLD + grown + back + [clock] * (HOLD // 2)),
    )

def get_schema():
    return schema.Schema(version = "1", fields = [
        timezone_field(),
        schema.Toggle(id = "use_24h", name = "24-hour clock", desc = "Show 18:30 rather than 6:30.", icon = "clock", default = True),
        schema.Dropdown(
            id = "theme",
            name = "Colours",
            desc = "Young cells are bright, old ones deep.",
            icon = "palette",
            default = "ocean",
            options = [schema.Option(display = t.title(), value = t) for t in THEMES],
        ),
    ])
