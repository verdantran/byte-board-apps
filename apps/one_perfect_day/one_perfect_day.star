"""One Perfect Day: a flight up a river valley, from dawn to dawn.

The land is new on every render, and so are its weather and its colours. The
last frame leads into the first, so it can go round for ever.

How it works:

- The land is a height map that joins up with itself at the edges, with a
  valley cut along the way the camera will fly. Each column of the screen
  walks out over the map, nearest row first, and draws whatever shows above
  what it has already drawn.
- Dots don't store a colour but what is there: which ground, facing which
  way, how far off in the haze. Each frame's palette then works out how that
  looks at that time of day. The whole day's light is in the palettes.
- Sky and land are two hand-written GIFs, one over the other, with 128
  colours each in every frame.
"""

load("math.star", "math")
load("random.star", "random")
load("render.star", "render")
load("schema.star", "schema")

W, H = 64, 32
TAU = 2 * math.pi
DELAY = 40  # 25 frames a second
FRAMES = 450
LAPS = 2  # times round the map in one day

SIZE = 256  # the map, each way
LENS = 44.0
WATER = 2.0
HAZE = 6  # steps of haze
FACES = 6  # steps of slope, from facing left to facing right
CLEAR = 127  # the see-through colour of the land layer

# Ground colours: low, middle, high.
WORLDS = {
    "alpine": [(44, 104, 40), (112, 100, 92), (236, 242, 255)],
    "autumn": [(196, 92, 20), (120, 84, 66), (240, 232, 226)],
    "canyon": [(176, 88, 40), (206, 96, 48), (246, 176, 112)],
    "alien": [(20, 132, 128), (116, 60, 156), (255, 160, 220)],
}

# Through the day: time, top of the sky, horizon, sunlight, how strong the
# sun is, light from the sky, and the colour of glowing things: the air round
# the sun and lit clouds by day, the aurora by night.
DAY = [
    (0.00, (6, 8, 36), (44, 40, 92), (120, 120, 190), 0.26, 0.32, (60, 90, 130)),
    (0.07, (26, 26, 88), (214, 98, 84), (255, 140, 90), 0.45, 0.32, (255, 150, 96)),
    (0.14, (40, 72, 150), (255, 176, 110), (255, 196, 120), 0.95, 0.42, (255, 226, 160)),
    (0.26, (14, 74, 184), (126, 186, 226), (255, 244, 220), 1.00, 0.50, (250, 252, 255)),
    (0.40, (16, 70, 176), (140, 184, 214), (255, 238, 204), 1.00, 0.48, (255, 250, 240)),
    (0.50, (44, 48, 132), (255, 150, 70), (255, 170, 80), 0.95, 0.38, (255, 206, 110)),
    (0.57, (46, 16, 88), (250, 70, 50), (255, 90, 50), 0.55, 0.28, (255, 110, 70)),
    (0.64, (18, 10, 60), (104, 34, 96), (130, 100, 180), 0.24, 0.30, (190, 60, 120)),
    (0.72, (4, 6, 34), (14, 40, 70), (110, 170, 200), 0.30, 0.34, (60, 255, 150)),
    (0.90, (4, 7, 38), (18, 42, 78), (110, 170, 200), 0.30, 0.34, (60, 255, 160)),
    (1.00, (6, 8, 36), (44, 40, 92), (120, 120, 190), 0.26, 0.32, (60, 90, 130)),
]

# --- small things

def smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)

def blend(a, b, t):
    return [a[i] + (b[i] - a[i]) * t for i in range(3)]

def put(out, c):
    for v in c:
        out.append(max(0, min(252, int(v / 4 + 0.5) * 4)))

def at_time(t):
    for i in range(len(DAY) - 1):
        a, b = DAY[i], DAY[i + 1]
        if t < b[0] or i == len(DAY) - 2:
            k = (t - a[0]) / (b[0] - a[0])
            return [
                blend(a[1], b[1], k),
                blend(a[2], b[2], k),
                blend(a[3], b[3], k),
                a[4] + (b[4] - a[4]) * k,
                a[5] + (b[5] - a[5]) * k,
                blend(a[6], b[6], k),
            ]
    return None

# --- GIF, by hand: see add_frame

def start_gif():
    return [71, 73, 70, 56, 57, 97, W, 0, H, 0, 0, 0, 0]

def add_frame(gif, palette, rows, clear = False):
    """One frame. With 128 colours, GIF codes start out 8 bits wide, and stay
    so if the compressor is told to forget (code 128) at the start of every
    row: so the "compressed" data is simply the dots, a byte each."""
    gif += [0x21, 0xF9, 4, 9 if clear else 4, 4, 0, CLEAR if clear else 0, 0]
    gif += [0x2C, 0, 0, 0, 0, W, 0, H, 0, 0x86]
    gif += palette
    gif.append(7)
    for y in range(0, 30, 3):
        gif.append(195)
        for r in rows[y:y + 3]:
            gif.append(128)
            gif += r
    gif.append(131)
    for r in rows[30:]:
        gif.append(128)
        gif += r
    gif += [129, 0]

# --- the land

def noise(cells):
    """Smooth random hills that join up at the edges, 0 to 1."""
    grid = [[random.number(0, 1000) / 1000.0 for _ in range(cells)] for _ in range(cells)]
    step = SIZE // cells
    ease = [smooth(i / float(step)) for i in range(step)]
    lines = []
    for row in grid:
        line = []
        for i in range(cells):
            a, b = row[i], row[(i + 1) % cells]
            line += [a + (b - a) * e for e in ease]
        lines.append(line)
    out = []
    for j in range(cells):
        a, b = lines[j], lines[(j + 1) % cells]
        for e in ease:
            out.append([a[x] + (b[x] - a[x]) * e for x in range(SIZE)])
    return out

def make_land(world):
    p1, p2 = random.number(0, 628) / 100.0, random.number(0, 628) / 100.0
    river = [128 + 20 * math.sin(TAU * z / SIZE + p1) + 8 * math.sin(2 * TAU * z / SIZE + p2) for z in range(SIZE)]
    big, mid, small = noise(8), noise(16), noise(32)
    tall = 1.25 if world == "canyon" else 1.0
    heights = []
    for z in range(SIZE):
        b, m, s, mid_x = big[z], mid[z], small[z], river[z]
        row = []
        for x in range(SIZE):
            away = abs(x - mid_x)
            away = min(away, SIZE - away)
            u = 2 * m[x] - 1
            ridge = 1.12 - math.sqrt(u * u + 0.05)  # rounded: sharp crests shimmer
            h = 5 + 9 * b[x] + 17 * ridge * ridge + 2.5 * s[x]
            if world == "canyon":
                # Flat steps with steep sides between them.
                k = h / 7.0
                f = k - int(k)
                h = 7 * (int(k) + smooth((f - 0.3) / 0.4)) * tall
            if away < 62:
                h *= smooth((away - 3.0) / 59.0) * 0.92 + 0.08 if away > 3.0 else 0.0
            row.append(max(WATER, h))
        heights.append(row)

    # What each place looks like, before haze: ground, then which way it faces.
    looks = []
    for z in range(SIZE):
        row, after = heights[z], heights[(z + 1) % SIZE]
        line = []
        for x in range(SIZE):
            h = row[x]
            if h <= WATER:
                line.append(-1)
                continue
            slope = row[(x + 1) % SIZE] - row[x - 1]
            top = h + 2.5 * (small[z][x] - 0.5)
            ground = 0 if top < 11 else (1 if top < 17 else 2)
            face = int(max(0.0, min(FACES - 0.01, FACES / 2.0 - slope * 1.35)))
            line.append((ground * FACES + face) * HAZE)
        looks.append(line)
    return heights, looks, river

def land_palette(light, world, sun_side, glow_up):
    top, low, sun, power, sky_light, glow = light
    air = blend(low, top, 0.18)
    out = []
    for ground in WORLDS[world]:
        for face in range(FACES):
            # From facing left (0) to facing right.
            lean = (face - (FACES - 1) / 2.0) / ((FACES - 1) / 2.0)
            hit = power * max(0.0, 0.5 + 0.62 * lean * sun_side)
            c = [ground[i] * (sun[i] / 255.0 * hit + sky_light * (0.45 + 0.55 * (top[i] + low[i]) / 300.0)) for i in range(3)]
            for haze in range(HAZE):
                put(out, blend(c, air, math.pow(haze / (HAZE - 0.6), 1.15)))
    # Water: the sky in it, brighter where the light catches.
    mirror = blend(low, top, 0.45)
    for shine in range(3):
        for haze in range(HAZE):
            c = blend([v * 0.72 for v in mirror], blend(glow, sun, 0.4), [0, 0.42, 0.95][shine] * glow_up)
            put(out, blend(c, air, 0.8 * haze / (HAZE - 1.0)))
    out += [0] * (384 - len(out))
    return out

# --- the sky. Colours 0 to 95 are 12 heights by 8 strengths of glow; from 96
# to 125 stars; then dark (birds) and dazzling (the sun).

LEVELS, GLOWS = 12, 8

def sky_palette(light, night, moon):
    top, low, sun, _, _, glow = light
    out = []
    for i in range(LEVELS):
        # 0 is the horizon.
        k = i / (LEVELS - 1.0)
        base = blend(low, top, math.pow(k, 0.62))
        # The aurora turns from green to violet as it goes up.
        lit = blend(glow, (150, 60, 235), night * smooth(k * 1.3 - 0.25))
        for g in range(GLOWS):
            a = g / (GLOWS - 1.0)
            put(out, blend(base, lit, a * (1 - 0.12 * night)))
    for i in range(30):
        put(out, blend(blend(low, top, 0.7), (255, 255, 255), i / 29.0))
    put(out, [v * 0.22 for v in low])
    put(out, blend(blend(sun, (255, 255, 255), 0.72), (236, 240, 255), moon))
    return out

def dot(rows, x, y, light, limit):
    """A star, shared between the dots it falls on."""
    xi, yi = int(math.floor(x)), int(math.floor(y))
    fx, fy = x - xi, y - yi
    for dx, dy, part in ((0, 0, (1 - fx) * (1 - fy)), (1, 0, fx * (1 - fy)), (0, 1, (1 - fx) * fy), (1, 1, fx * fy)):
        px, py = xi + dx, yi + dy
        if px >= 0 and px < W and py >= 0 and py < H:
            v = int(6 * light * math.sqrt(part) + 0.4) * 29 // 6
            if v > 3 and (rows[py][px] >= 96 or rows[py][px] % GLOWS < limit):
                rows[py][px] = max(96 + v, rows[py][px] if rows[py][px] >= 96 else 0)

def main(config):
    seed = config.get("seed")
    if seed:
        random.seed(int(seed))
    names = sorted(WORLDS.keys())
    world = names[random.number(0, len(names) - 1)]
    if config.get("world") in WORLDS:
        world = config.get("world")

    heights, looks, river = make_land(world)
    wide = [river[(z - 8) % SIZE] + river[(z - 4) % SIZE] + river[z] + river[(z + 4) % SIZE] + river[(z + 8) % SIZE] for z in range(SIZE)]
    path = [v / 5.0 for v in wide]

    side = [-1, 1][random.number(0, 1)]
    p = [random.number(0, 628) / 100.0 for _ in range(8)]
    cloudy = random.number(0, 60) / 100.0
    stars = [(random.number(0, 900) / 10.0 - 13, random.number(0, 260) / 10.0 - 2, math.pow(random.number(25, 100) / 100.0, 1.6), random.number(0, 628) / 100.0) for _ in range(60)]
    meteors = [(0.70 + 0.045 * i + random.number(0, 25) / 1000.0, random.number(8, 56), random.number(0, 7), [-1, 1][random.number(0, 1)]) for i in range(5)]

    sky_gif, land_gif = start_gif(), start_gif()
    columns = [(x - 31.5) / LENS for x in range(W)]

    sky_rows, sky_colors, land_colors = [], [], []
    for f in range(FRAMES):
        t = f / float(FRAMES)
        light = at_time(t)
        night = smooth((t - 0.60) / 0.08) * (1 - smooth((t - 0.92) / 0.08))

        # --- the camera: up the valley, leaning into the bends
        travel = LAPS * SIZE * t
        row0 = int(travel)
        part = travel - row0

        def follow(ahead):
            i = (row0 + ahead) % SIZE
            return path[i] + (path[(i + 1) % SIZE] - path[i]) * part

        cam_x = follow(0)
        yaw = (follow(46) - cam_x) / 46.0
        turn = (follow(60) - 2 * follow(30) + cam_x) / 30.0
        roll = -0.42 * turn
        cam_y = 15.5 + 3.0 * math.sin(TAU * 2 * t + p[0]) + 2 * math.sin(TAU * t + p[1])
        horizon = 15.5 + 5.5 * night + 1.0 * math.sin(TAU * 3 * t + p[2])

        # --- sun and moon
        up = (t - 0.075) / 0.51
        sun_x = 31.5 + side * (-11 + 22 * up) - yaw * 20
        sun_y = horizon + 1.5 - 25 * math.sin(math.pi * max(-0.1, min(1.1, up)))
        moon_up = (t - 0.64) / 0.34
        moon_x = 31.5 + side * (24 - 10 * moon_up) - yaw * 20
        moon_y = horizon + 3 - 18 * math.sin(math.pi * max(-0.1, min(1.1, moon_up)))
        sunny = up > -0.12 and up < 1.12
        warm = 1 - smooth((math.sin(math.pi * max(0.0, min(1.0, up))) - 0.3) / 0.5)

        # --- land, front to back
        mist = 1.9 * math.exp(-math.pow((t - 0.12) / 0.07, 2)) + 0.8 * math.exp(-math.pow((t - 0.6) / 0.08, 2)) + 0.5 * night
        lines = []
        mists = [math.exp(-(h * 8 + 3) / 7.0) for h in range(8)]
        for d in range(13, 172):
            z = row0 + d
            # Every other row is enough. Which ones is fixed to the ground, so
            # ridges don't flicker.
            if z % 2:
                continue
            dist = d - part
            far = 0.35 + 5.0 * (1 - math.exp(-dist * dist / 11500.0))
            hazes = [min(HAZE - 1, int(far + mist * mists[h] * min(1.0, dist / 45.0))) for h in range(8)]
            lines.append((heights[z % SIZE], looks[z % SIZE], cam_x + yaw * dist + 512, dist, LENS / dist, hazes, z))

        cols = []
        tops = []
        for x in range(W):
            slant = columns[x]
            level = horizon + (x - 31.5) * roll
            floor = H
            col = []
            sun_near = abs(x - (sun_x if sunny else moon_x))
            for hs, ls, base, dist, scale, hazes, z in lines:
                mx = base + slant * dist
                xi = int(mx)
                fx = mx - xi
                xi = xi % SIZE
                a = hs[xi]
                h = a + (hs[(xi + 1) % SIZE] - a) * fx
                y = int(level + (cam_y - h) * scale + 0.5)
                if y < floor:
                    look = ls[xi]
                    if look < 0:
                        # Ripples, moving with the water.
                        w = math.sin(z * 1.3 + f * 0.12) + math.sin(mx * 0.5 + z * 0.4)
                        look = 108 + HAZE * (2 if sun_near < 3.0 + 2.2 * w else (1 if sun_near < 9 + 5 * w or w > 1.45 else 0))
                    if y < 0:
                        y = 0
                    col += [look + hazes[int(h) // 8]] * (floor - y)
                    floor = y
                    if y == 0:
                        break
            tops.append(floor)
            col += [CLEAR] * floor
            cols.append(col)
        rows = [[c[y] for c in cols] for y in range(H - 1, -1, -1)]
        sun_side = side * (1.0 - 2.0 * max(0.0, min(1.0, up))) * -1 if sunny else side
        if f % 2 == 0:
            land_colors = land_palette(light, world, sun_side, 0.35 + 0.65 * max(warm, night))
            sky_colors = sky_palette(light, night, 1.0 if not sunny else 0.0)
        add_frame(land_gif, land_colors, rows, clear = True)

        # --- sky, only as far down as it shows
        # The sky moves slowly, so each drawing of it serves two frames.
        if f % 2:
            add_frame(sky_gif, sky_colors, sky_rows)
            continue
        tops = [min(H, v + 2) for v in tops]
        tops = [max(tops[max(0, x - 1)], tops[x], tops[min(W - 1, x + 1)]) for x in range(W)]
        deepest = max(tops)
        curtain = []
        if night > 0.02:
            for x in range(W):
                u = x + yaw * 22
                foot = horizon - 6.0 + 3.4 * math.sin(u * 0.085 + TAU * 2 * t + p[3]) + 1.6 * math.sin(u * 0.19 - TAU * 3 * t + p[4])
                ray = 0.62 + 0.24 * math.sin(u * 0.62 + 2.2 * math.sin(TAU * 3 * t + u * 0.05) + p[5]) + 0.2 * math.sin(u * 0.27 - TAU * 5 * t)
                curtain.append((foot, night * 10.5 * ray * (0.8 + 0.32 * math.sin(u * 0.06 + TAU * 4 * t + p[6]))))
        day = 1 - night
        drift = TAU * t
        rows = []
        for y in range(H):
            if y >= deepest:
                rows.append([0] * W)
                continue
            row = []
            bank_a = math.sin(y * 0.9 + p[4] + 2 * drift)
            bank_b = y * 0.55 + p[5]
            dy2 = (y - sun_y) * (y - sun_y)
            for x in range(W):
                if y >= tops[x]:
                    row.append(0)
                    continue
                high = (horizon + (x - 31.5) * roll - y) * 0.62
                v = 0 if high < 0 else (int(high) if high < LEVELS else LEVELS - 1)
                g = 0.0
                if sunny:
                    r = math.sqrt((x - sun_x) * (x - sun_x) + dy2)
                    if r < 2.9:
                        row.append(127)
                        continue
                    g = 7.6 * math.exp(-(r - 2.9) / (5.0 + 5.0 * warm))
                if day > 0.05:
                    c = bank_a + math.sin(x * 0.085 + bank_b + 3 * drift) + 0.6 * math.sin(x * 0.21 - y * 0.7 + p[6] + 5 * drift) - 1.15 + cloudy
                    if c > 0:
                        g += day * c * (3.2 + 2.0 * warm)
                if curtain:
                    foot, ray = curtain[x]
                    rise = foot - y
                    g += ray * math.exp(-rise / 8.5) if rise > 0 else ray * math.exp(rise * 1.1)
                row.append(v * GLOWS + (int(g) if g < GLOWS else GLOWS - 1))
            rows.append(row)

        dark = max(night, 1 - smooth(t / 0.06), smooth((t - 0.94) / 0.06))
        if dark > 0.05:
            for sx, sy, bright, phase in stars:
                x = sx - yaw * 20
                dot(rows, x, sy + (horizon - 18), bright * dark * (0.8 + 0.2 * math.sin(phase + TAU * 4 * t)), 4)
            for start, mx, my, way in meteors:
                k = (t - start) * 45
                if k > 0 and k < 1.4:
                    for i in range(9):
                        s = k - i * 0.045
                        if s > 0 and s < 1:
                            dot(rows, mx + way * s * 24, my + s * 9, (1 - i / 9.0) * math.sin(math.pi * s), 8)
        if moon_up > -0.05 and moon_up < 1.05:
            for dy in range(-3, 4):
                for dx in range(-3, 4):
                    x, y = int(moon_x) + dx, int(moon_y) + dy
                    if dx * dx + dy * dy <= 5 and x >= 0 and x < W and y >= 0 and y < H:
                        rows[y][x] = 127
        flight = (t - 0.44) / 0.15
        if flight > 0 and flight < 1:
            # Birds, heading home.
            for i, (dx, dy) in enumerate([(0, 0), (-3, 1), (-6, 2), (3, 2), (-9, 4), (6, 4)]):
                x = int(31.5 + side * (-44 + 88 * flight) + dx * side)
                y = int(horizon - 8.5 + dy * 0.8 + math.sin(flight * 14 + i))
                lift = 1 if (f // 4 + i) % 3 == 0 else 0
                for ox, oy in ((-1, -lift), (0, 0), (1, -lift)):
                    if x + ox >= 0 and x + ox < W and y + oy >= 0 and y + oy < H:
                        rows[y + oy][x + ox] = 126
        sky_rows = rows
        add_frame(sky_gif, sky_colors, rows)

    sky_gif.append(0x3B)
    land_gif.append(0x3B)
    return render.Root(
        delay = DELAY,
        show_full_animation = True,
        child = render.Stack(children = [render.Image(src = bytes(sky_gif)), render.Image(src = bytes(land_gif))]),
    )

def get_schema():
    return schema.Schema(version = "1", fields = [
        schema.Dropdown(
            id = "world",
            name = "Land",
            desc = "Where to fly. The valley is a new one every time.",
            icon = "mountainSun",
            default = "auto",
            options = [schema.Option(display = "Different every time", value = "auto")] + [schema.Option(display = w.title(), value = w) for w in WORLDS],
        ),
    ])
