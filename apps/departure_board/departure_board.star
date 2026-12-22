"""Departure Board: trains to places you can't get to, and why they're late.

The timetable is worked out from the clock, so a train stays on the board,
moves up as its time comes, and is gone once it has left.
"""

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

FRAMES = 280
DELAY = 50
EVERY = 7 * 60  # seconds between trains
FLAPS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"

AMBER, DIM, RED, GREEN = "#ffa818", "#7a4c08", "#ff4030", "#50d850"

# Names are at most 8 letters, statuses at most 8.
PLACES = ["NARNIA", "ATLANTIS", "CAMELOT", "ELDORADO", "MOON", "OZ", "LILLIPUT", "AVALON", "VALHALLA", "LEMURIA", "THE PAST", "NOWHERE", "MARS", "UTOPIA", "OLYMPUS", "XANADU"]

# (status, what the announcement says; %s is the place)
TROUBLE = [
    ("DRAGON", "The %s service is delayed due to a dragon on the line."),
    ("LOST", "The driver of the %s train has stopped to ask for directions."),
    ("TROLL", "The %s service is held at a bridge while the troll finds change."),
    ("WIZARD", "The %s service is delayed. A wizard is never late, but we are."),
    ("LEAVES", "The %s service is delayed by leaves on the line. They are enchanted."),
    ("KRAKEN", "The %s service is delayed. Passengers for the kraken, change here."),
    ("FROG", "The %s service is cancelled. The driver has been turned into a frog."),
    ("NAPPING", "The %s service is delayed. The giant is asleep on it."),
    ("EARLY", "The %s service left yesterday. We apologise to time travellers."),
    ("UNICORN", "The %s service has been replaced by a unicorn. Please hold on."),
    ("SHRUNK", "The %s service is running, but is much smaller than usual."),
    ("CURSED", "Please do not touch the %s train. It is cursed. So is the buffet."),
]

NOTICES = [
    "Mind the gap. The gap minds you.",
    "Unattended broomsticks will be removed.",
    "Please keep your hydra on a lead. All of the leads.",
    "The lift to platform 9 now goes sideways.",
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

def two(n):
    return ("0" if n < 10 else "") + str(n)

def train(slot, zone):
    random.seed(slot * 31 + 7)
    t = time.from_timestamp(slot * EVERY + random.number(0, 4) * 60).in_location(zone)
    # Walk through the places, so the same one never shows twice at once.
    place = PLACES[(slot * 5) % len(PLACES)]
    late = random.number(0, 99) < 65
    status, why = TROUBLE[(slot * 7) % len(TROUBLE)] if late else ("ON TIME", "")
    return struct(
        unix = t.unix,
        at = two(t.hour) + ":" + two(t.minute),
        place = place,
        platform = ["1", "2", "3", "7", "9", "13", "?"][random.number(0, 6)],
        status = status,
        why = why % place if late else "",
        color = RED if late else GREEN,
    )

def text(out, x, y, content, color):
    if content:
        out.append(render.Padding(pad = (x, y, 0, 0), child = render.Text(content = content, font = "tom-thumb", color = color)))

def flap(old, new, t, seed):
    """Text part of the way through turning over, a letter at a time."""
    n = max(len(old), len(new))
    out = ""
    for i in range(n):
        a = old[i] if i < len(old) else " "
        b = new[i] if i < len(new) else " "
        if t < i:
            out += a
        elif t >= i + 4 or a == b:
            out += b
        else:
            out += FLAPS[(seed + i * 11 + t * 7) % len(FLAPS)]
    return out

def main(config):
    now = local_now(config)
    zone = config.get("timezone") or DEFAULT_TZ
    first = int(now.unix // EVERY)
    trains = [train(first + i, zone) for i in range(4)]
    trains = [t for t in trains if t.unix > now.unix][:3]

    # Each row shows where it goes, turns over to say how that's going, and
    # turns back.
    turn, turn_back = 90, 220
    frames = []
    for f in range(0, FRAMES, 2):
        out = []
        for i, t in enumerate(trains):
            y = 1 + i * 8
            text(out, 1, y, t.at, AMBER)
            k = f - i * 10
            if k < turn:
                shown, color = t.place, AMBER
            elif k < turn + 24:
                shown, color = flap(t.place, t.status, (k - turn) // 2, i * 5), AMBER
            elif k < turn_back:
                shown, color = t.status, t.color
            else:
                shown, color = flap(t.status, t.place, (k - turn_back) // 2, i * 5), AMBER
            text(out, 23, y, shown, color)
            text(out, 64 - 4 * len(t.platform), y, t.platform, DIM)
        frames += [frame(out)] * 2

    news = [t.why for t in trains if t.why]
    message = news[0] if news else NOTICES[first % len(NOTICES)]
    back = []
    rect(back, 0, 24, 64, 8, "#1c1202")
    return render.Root(
        delay = DELAY,
        show_full_animation = True,
        child = render.Stack(children = [
            frame(back),
            render.Animation(children = frames),
            render.Padding(pad = (0, 25, 0, 0), child = render.Marquee(width = 64, offset_start = 64, offset_end = 64, child = render.Text(content = message, font = "tom-thumb", color = AMBER))),
        ]),
    )

def get_schema():
    return schema.Schema(version = "1", fields = [timezone_field()])
