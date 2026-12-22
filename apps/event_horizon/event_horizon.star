"""Event Horizon: one unbroken shot into a black hole and out the other side.

Computed from scratch on every render, and different every time.

How it fits in a small server and a 64x32 panel:

- The light really bends. Paths of light round a black hole are worked out
  once, by integrating Schwarzschild's equation, into a table of distance by
  impact parameter and angle. A black hole looks the same from every side, so
  that one table serves any camera, and each dot only has to look up where its
  ray crosses the disc: in front, then behind and over the top, then again.
- The disc's approaching side is brighter (relativistic beaming), and the
  stars behind are moved to where the lens would put them, both images.
- Frames are written straight into an animated GIF by hand, each with its own
  128 colours. Boxes for every dot would take hundreds of megabytes. Fades,
  flashes and colour shifts are changes of palette, which cost nothing.
"""

load("math.star", "math")
load("random.star", "random")
load("render.star", "render")
load("schema.star", "schema")

W, H = 64, 32
TAU = 2 * math.pi
DELAY = 33  # 30 frames a second, as fast as the panel's firmware draws its own effects

ORBIT, DIVE, TUNNEL, ARRIVE = 270, 45, 100, 135

# Each disc: colours from faint to blinding.
DISCS = {
    "gold": ["#000000", "#2a0500", "#7a1800", "#d84a00", "#ff9a1c", "#ffd878", "#fffbea"],
    "sapphire": ["#000000", "#020830", "#0a2a90", "#1c6cf0", "#58b8ff", "#b8e8ff", "#ffffff"],
    "rose": ["#000000", "#20021c", "#70084c", "#d81c70", "#ff6480", "#ffc09c", "#fff8ec"],
    "emerald": ["#000000", "#00180c", "#005038", "#00a868", "#4cf0a0", "#c8ffc0", "#fffff0"],
    "violet": ["#000000", "#100428", "#3c1090", "#8434f0", "#d070ff", "#ffc0f0", "#ffffff"],
}

# --- colour

def from_hex(c):
    return [int(c[i:i + 2], 16) for i in (1, 3, 5)]

def ramp(stops, n):
    """n colours, as [r, g, b], running evenly through the stops."""
    stops = [from_hex(c) for c in stops]
    out = []
    for i in range(n):
        t = i * (len(stops) - 1) / float(n - 1)
        k = min(int(t), len(stops) - 2)
        a, b = stops[k], stops[k + 1]
        out.append([a[j] + (b[j] - a[j]) * (t - k) for j in range(3)])
    return out

def flat(colors, light = 1.0, white = 0.0):
    """A palette as plain numbers, dimmed and then washed towards white."""
    out = []
    for c in colors:
        for v in c:
            v = v * light
            out.append(max(0, min(255, int(v + (255 - v) * white))))
    return out

# --- GIF, by hand

def le(n):
    return [n % 256, n // 256]

def add_frame(gif, palette, rows):
    """One frame. With 128 colours, GIF codes start out 8 bits wide, and stay
    so if the compressor is told to forget (code 128) at the start of every
    row: so the "compressed" data is simply the dots, a byte each."""
    gif += [0x21, 0xF9, 4, 4, 3, 0, 0, 0]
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

# --- movement

def smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)

def along(keys, t):
    """Follows keyframes (time, values...) on a smooth curve through them all."""
    n = len(keys)
    k = 0
    for i in range(n - 1):
        if t >= keys[i][0]:
            k = i
    p0, p1, p2, p3 = keys[max(k - 1, 0)], keys[k], keys[k + 1], keys[min(k + 2, n - 1)]
    span = p2[0] - p1[0]
    u = (t - p1[0]) / span
    u2, u3 = u * u, u * u * u
    out = []
    for j in range(1, len(p1)):
        m1 = (p2[j] - p0[j]) / (p2[0] - p0[0]) * span
        m2 = (p3[j] - p1[j]) / (p3[0] - p1[0]) * span
        out.append((2 * u3 - 3 * u2 + 1) * p1[j] + (u3 - 2 * u2 + u) * m1 + (3 * u2 - 2 * u3) * p2[j] + (u3 - u2) * m2)
    return out

def splat(rows, x, y, light, base, top, under):
    """A point of light, shared between the four dots it falls on."""
    xi, yi = int(math.floor(x)), int(math.floor(y))
    fx, fy = x - xi, y - yi
    for dx, dy, part in ((0, 0, (1 - fx) * (1 - fy)), (1, 0, fx * (1 - fy)), (0, 1, (1 - fx) * fy), (1, 1, fx * fy)):
        px, py = xi + dx, yi + dy
        if px >= 0 and px < W and py >= 0 and py < H and rows[py][px] <= under:
            v = int(light * math.sqrt(part) * top)
            if v > 1:
                rows[py][px] = base + min(v, top)

# --- the black hole. Distances are in units of its mass: the horizon is at 2.

R_IN, R_OUT = 5.6, 17.0
B_STEPS = 10  # rays per unit of impact parameter
B_MAX = 21
A_STEPS = 20  # samples per radian along a ray

def light_paths():
    """For each ray, how close it is (as 1/r) at each angle round the hole."""
    table = []
    turns = int(2 * math.pi * A_STEPS) + 4
    d = 1.0 / A_STEPS
    for i in range(B_MAX * B_STEPS + 2):
        b = max(0.05, i / float(B_STEPS))
        u, v = 0.0, 1.0 / b
        row = []
        gone = False
        for _ in range(turns):
            row.append(0.0 if gone else u)
            if not gone:
                v += (3 * u * u - u) * d / 2
                u += v * d
                v += (3 * u * u - u) * d / 2
                if u > 0.5 or u < 0:
                    gone = True
        table.append(row)
    return table

U_CELLS = 48  # rings in the disc's texture
SPOKES = 64

def disc_texture():
    """Streaks of hot gas: brightness by ring and by angle round it."""
    waves = [(random.number(1, 2), random.number(1, 4) / 10.0, random.number(0, 628) / 100.0) for _ in range(3)]
    waves += [(random.number(3, 5), random.number(1, 5) / 10.0, random.number(0, 628) / 100.0) for _ in range(3)]
    tex = []
    for i in range(U_CELLS):
        lane = 0.86 + 0.14 * math.sin(i * 0.42 + waves[0][2])
        row = []
        for j in range(SPOKES):
            a = TAU * j / SPOKES
            v = 0.0
            for n, k, p in waves:
                v += math.sin(n * a + k * i * 0.4 + p)
            v = 0.5 + v / 7.0
            row.append(lane * (0.22 + 1.35 * max(0.0, v) * max(0.0, v)))
        tex.append(row)
    return tex

def black_hole(gif, colors):
    paths = light_paths()
    tex = disc_texture()
    u_in, u_out = 1 / R_IN, 1 / R_OUT
    cells = U_CELLS / (u_in - u_out)

    # By ring: how bright, how fast, and how far round it goes in the shot.
    shine, speed, spin = [], [], []
    for i in range(U_CELLS):
        r = 1 / (u_out + (i + 0.5) / cells)
        edge_in, edge_out = smooth((r - R_IN) / 0.9), smooth((R_OUT - r) / 6.0)
        shine.append(2.9 * edge_in * edge_out * math.pow(R_IN / r, 1.5))
        speed.append(1.15 / math.sqrt(r))
        spin.append(math.pow(R_IN / r, 0.55))

    # 56 steps are as smooth to the eye as 96 here, and the image is smaller:
    # the firmware refuses anything over 512 KB.
    tone = [int(55.99 * (1 - math.exp(-i / 32.0))) * 95 // 55 for i in range(260)]
    stars = [(random.number(0, 1200) / 10.0 - 60, random.number(0, 700) / 10.0 - 35, math.pow(random.number(10, 100) / 100.0, 2)) for _ in range(85)]
    star_colors = ramp(["#10142a", "#8890c0", "#ffffff"], 32)
    palette = colors + star_colors

    # The camera: dots' size, height above the disc, roll, and where the hole
    # is on screen. The path is one of these, and either way round.
    side = [-1, 1][random.number(0, 1)]
    way = [
        [(0, 1.05, 14, -30, 14, -5), (0.3, 0.35, 5, 8, -6, 2), (0.58, -0.38, 30, -16, 3, 0), (0.82, -0.72, 5, 9, -5, 1), (1, -0.8, 8, 0, 0, 0)],
        [(0, 1.05, 40, 24, -16, 5), (0.3, 0.2, 24, -14, 6, -1), (0.6, -0.45, 6, 12, -4, 1), (0.82, -0.7, 14, -14, 4, 0), (1, -0.8, 7, 0, 0, 0)],
        [(0, 1.05, 10, 0, 0, -7), (0.28, 0.2, 9, -22, 9, 2), (0.55, -0.4, 38, 10, -3, -1), (0.8, -0.74, 11, 20, 3, 1), (1, -0.8, 6, 0, 0, 0)],
    ][random.number(0, 2)]
    drift = side * random.number(8, 14) / 100.0

    for f in range(ORBIT + DIVE):
        t = f / float(ORBIT)
        zoom, height, roll, cx, cy = along(way, min(t, 1.0))
        fall = max(0.0, (f - ORBIT) / float(DIVE))
        zoom -= 3.2 * fall * fall * fall + 0.25 * fall
        size = math.exp(zoom)
        roll = (roll * side + 50 * fall * fall * side) * math.pi / 180
        height = height * math.pi / 180
        cx, cy = 31.5 + cx * side, 15.5 + cy
        sin_h, cos_h = math.sin(height), math.cos(height)
        cr, sr = math.cos(roll) * size, math.sin(roll) * size
        flow = 2 * TAU * 1.5 * f / ORBIT
        shift = [int((flow - 11.0) * s * SPOKES / TAU) + SPOKES * 8 for s in spin]
        beam = [1.0 * v * cos_h * side for v in speed]

        # Light that isn't the disc itself: the ring of photons that nearly
        # stayed, and the glow round everything.
        soft = max(0.22, 0.55 * size)
        ring = 0.9 * min(1.0, 0.5 / size + 0.25)
        halo = []
        for i in range(B_MAX * B_STEPS + 2):
            b = i / float(B_STEPS)
            k = (b - 5.25) / soft
            halo.append((ring * math.exp(-k * k) if k * k < 20 else 0.0) + (0.16 * math.exp(-(b - 5.2) * 0.3) * smooth((B_MAX - b) / 6) if b > 5.2 else 0.0))

        rows = []
        limit = (B_MAX - 0.1) * (B_MAX - 0.1)
        for y in range(H):
            dy = cy - y
            row = []
            for x in range(W):
                dx = x - cx
                px = dx * cr + dy * sr
                py = dy * cr - dx * sr
                b = px * px + py * py
                if b > limit:
                    row.append(0)
                    continue
                b = math.sqrt(b) + 0.0001
                across, up = px / b, py / b * cos_h
                bi = int(b * B_STEPS)
                path = paths[bi]
                light = halo[bi]
                h = math.sqrt(sin_h * sin_h + up * up)
                a = math.atan2(sin_h, -up) * A_STEPS
                part = a - int(a)
                a = int(a)
                u = path[a] + (path[a + 1] - path[a]) * part if path[a + 1] else 0.0
                hit = u > u_out and u < u_in
                u2 = path[a + 63] if path[a + 64] else 0.0
                hit2 = u2 > u_out and u2 < u_in
                if hit or hit2:
                    # Where on the disc: the far crossing is half a turn on.
                    ex = sin_h * across / h
                    ey = -(up * cos_h + sin_h * py / b * sin_h) / h
                    spoke = int((math.atan2(ey, ex) + 4 * math.pi) * SPOKES / TAU)
                    if hit:
                        i = int((u - u_out) * cells)
                        g = 1 + beam[i] * ex
                        light += shine[i] * tex[i][(spoke * side + shift[i]) % SPOKES] * g * g * g
                    if hit2:
                        i = int((u2 - u_out) * cells)
                        g = 1 - beam[i] * ex
                        light += 0.8 * shine[i] * tex[i][((spoke + 32) * side + shift[i]) % SPOKES] * g * g * g
                row.append(tone[min(259, int(light * 32))])
            rows.append(row)

        # Stars, each seen twice: pushed outwards, and faintly inside.
        bend = 5.6 / size
        pan = drift * f
        for sx, sy, light in stars:
            sx = (sx + pan + 60) % 120 - 60 + 31.5 - cx
            r = math.sqrt(sx * sx + sy * sy) + 0.01
            root = math.sqrt(r * r + 4 * bend * bend)
            near = (r + root) / 2
            boost = min(1.0, light * (0.75 + bend * bend / (r * r + bend)))
            splat(rows, cx + sx / r * near, cy + sy / r * near, boost, 96, 31, 6)

        light = smooth(f / 28.0) * (1 - smooth((fall - 0.8) / 0.2))
        add_frame(gif, flat(palette, light), rows)

# --- the wormhole

TW, TH = 104, 56  # the tunnel is drawn larger, and the screen wanders over it

def tunnel(gif):
    deep, around = 96, 192  # the wall's texture: along, and round
    p = [random.number(0, 628) / 100.0 for _ in range(6)]
    arms = random.number(2, 4)
    turn = [-1, 1][random.number(0, 1)]
    streaks = {}
    for _ in range(46):
        # Things going past, stretched by the speed.
        a, d, n, light = random.number(0, around - 1), random.number(0, deep - 1), random.number(10, 34), random.number(45, 120) / 100.0
        for i in range(n):
            for side, part in ((0, 1.0), (1, 0.5), (-1, 0.5)):
                k = (d + i) % deep * around + (a + side) % around
                streaks[k] = max(streaks.get(k, 0), light * part * (1 - i / float(n)))
    tex = []
    for d in range(deep):
        x = TAU * d / deep
        for a in range(around):
            y = TAU * a / around
            v = 0.24 + 0.17 * math.sin(arms * y + 2 * x + p[0]) + 0.09 * math.sin((arms + 1) * y - x + p[1])
            v += 0.42 * math.pow(0.5 + 0.5 * math.sin(arms * y + 3 * x + 0.9 * math.sin(2 * y + p[3])), 7)
            v += 0.20 * math.pow(0.5 + 0.5 * math.sin(4 * x + p[2]), 9)
            tex.append(max(0.03, v) + streaks.get(d * around + a, 0))
    places = []
    for y in range(TH):
        line = []
        for x in range(TW):
            dx, dy = x - TW / 2 + 0.5, (y - TH / 2 + 0.5) * 1.12
            r = math.sqrt(dx * dx + dy * dy)
            line.append((int(330 / (r + 2.5)) % deep, int((math.atan2(dy, dx) / TAU + 1) * around) % around, min(63, int(r * 1.35))))
        places.append(line)

    hue = random.number(0, 628) / 100.0
    for f in range(TUNNEL):
        t = f / float(TUNNEL)
        # Faster and faster, towards the light.
        ahead = int(40 * t + 230 * t * t)
        twist = [int(turn * (around * 0.6 * t + 20 * math.sin(TAU * d / deep + 4 * t))) for d in range(deep)]
        steady = 1 - smooth((t - 0.55) / 0.4)
        ox = int(20.5 + 14 * math.sin(5.2 * t + p[5]) * steady)
        oy = int(12.5 + 8 * math.sin(7.1 * t + p[1]) * steady)
        glare = 2.6 * t * t * t
        reach = 2 + 24 * t * t
        depth = []
        for i in range(64):
            r = i / 1.35
            depth.append((min(1.05, 0.12 + r / 13.0), glare * math.exp(-r / reach) + 0.75 * math.exp(-r * r / 7.0)))
        rows = []
        for y in range(oy, oy + H):
            row = []
            for d, a, r in places[y][ox:ox + W]:
                fog, core = depth[r]
                v = tex[(d + ahead) % deep * around + (a + twist[d]) % around] * fog + core
                row.append(int(v * 50) * 2 if v < 1.27 else 127)
            rows.append(row)

        # The colours drift round the wheel as it goes, and the bright parts
        # lead the dark ones.
        h = hue + 4.2 * t
        colors = []
        for i in range(128):
            v = i / 127.0
            w = smooth((v - 0.62) / 0.38)
            c = []
            for k in range(3):
                tint = 0.5 + 0.5 * math.sin(h + 2.2 * v + k * TAU / 3)
                c.append(255 * (min(1.0, math.pow(v, 1.15) * 1.7) * tint * (1 - w) + w * (0.3 * tint + 0.7)))
            colors.append(c)
        add_frame(gif, flat(colors, smooth(f / 12.0), smooth((t - 0.84) / 0.16)), rows)

# --- places to come out

def opening(f):
    """Brightness and whiteness for an arrival: out of the flash, then away."""
    t = f / float(ARRIVE)
    return 1 - smooth((t - 0.86) / 0.14), math.pow(max(0.0, 1 - f / 22.0), 2)

def ocean(gif):
    """An alien sea at dusk, with a ringed world over it."""
    sky_colors = [
        ["#05020f", "#1c0b3c", "#5c1460", "#c02c60", "#ff6c40", "#ffc050", "#fffbe0"],
        ["#010812", "#04203c", "#0a5068", "#1c9c8c", "#88dc90", "#f4f0a0", "#ffffff"],
        ["#04030f", "#101450", "#3830a0", "#8c50d0", "#f080b8", "#ffd0a0", "#ffffff"],
    ][random.number(0, 2)]
    colors = ramp(sky_colors, 96) + ramp(["#1a1838", "#8088b8", "#ffffff"], 32)
    horizon = 18
    side = [-1, 1][random.number(0, 1)]
    sun_x = 31.5 - side * 13
    moon_x = 31.5 + side * 15
    phase = [random.number(0, 628) / 100.0 for _ in range(4)]
    stars = [(random.number(0, 630) / 10.0, random.number(0, 90) / 10.0, random.number(20, 90) / 100.0) for _ in range(22)]
    for f in range(ARRIVE):
        t = f / float(ARRIVE)
        sun_y = 9 + 7.5 * smooth(t * 0.95)
        sky = []
        for y in range(horizon):
            low = y / float(horizon)
            row = []
            for x in range(W):
                dx, dy = x - sun_x, y - sun_y
                r = math.sqrt(dx * dx + dy * dy)
                v = 5 + 33 * low * low * low + 40 * math.exp(-r / 7.5)
                cloud = math.sin(x * 0.11 + y * 1.3 + phase[0] + t * 1.5) + math.sin(x * 0.05 - y * 0.8 + phase[1] - t)
                if y > 5 and cloud > 0.75:
                    v += 11 * (cloud - 0.75) * (0.4 + 2 * math.exp(-r / 12))
                if r < 5.2:
                    v += 60 * smooth(5.2 - r)
                row.append(min(95, int(v)))
            sky.append(row)
        rows = [list(r) for r in sky]
        for sx, sy, light in stars:
            splat(rows, sx, sy, light, 96, 31, 14)

        # The other world: a thin lit edge towards the sun, and its rings.
        mx, my = moon_x - 1.5 * side * t, 8.0 - 1.2 * t
        for y in range(horizon - 1):
            for x in range(W):
                dx, dy = x - mx, y - my
                if abs(dx) > 14 or abs(dy) > 8:
                    continue
                r = math.sqrt(dx * dx + dy * dy)
                if r < 5.5:
                    lit = max(0.0, (-dx * side * 0.85 + dy * 0.4) / 5.5 + 0.15)
                    band = 0.85 + 0.15 * math.sin(dy * 2.2 + dx * 0.4)
                    rows[y][x] = 96 + int(min(1.0, 0.1 + lit * band) * 31 * min(1.0, 5.9 - r))
                q = (dy + dx * 0.24 * side) * 4.0
                ring = math.sqrt(dx * dx + q * q)
                if ring > 7.6 and ring < 12.6 and (r > 5.5 or q > 0):
                    rows[y][x] = 96 + int(10 + 15 * abs(math.sin((ring - 7.6) * 1.25)))

        # The sea is the sky upside down, broken up by waves that get
        # longer towards you.
        for y in range(horizon, H):
            near = y - horizon + 1.0
            z = 40 / near
            row = []
            roll = 1.0 + near * 0.42
            source = rows[max(0, int(horizon - near * 1.25))]
            for x in range(W):
                k = (x - 31.5) * (0.05 + 0.5 / (near + 2))
                wave = math.sin(z * 2.1 + k + t * 17 + phase[2]) + 0.7 * math.sin(z * 3.7 - k * 1.9 + t * 23 + phase[3])
                sx = int(x + wave * roll)
                v = source[max(0, min(63, sx))]
                if v >= 96:
                    v = 8 + (v - 96)
                glint = math.exp(-abs(x - sun_x + wave * roll * 0.8) / (1.6 + near * 0.33))
                v = v * 0.55 + 62 * glint * (0.75 + 0.3 * wave) + 2.5 * wave
                row.append(max(1, min(95, int(v))))
            rows.append(row)
        light, white = opening(f)
        add_frame(gif, flat(colors, light, white), rows)

def galaxy(gif):
    """A spiral galaxy, wheeling away."""
    look = [
        ["#000004", "#0a0838", "#2440b0", "#7c60e0", "#f088c0", "#ffdca0", "#ffffff"],
        ["#000004", "#02183c", "#0858a0", "#20b0d0", "#a0e8d0", "#fff0b8", "#ffffff"],
        ["#040004", "#280838", "#8c1c80", "#f04880", "#ff9c60", "#ffe8a0", "#ffffff"],
    ][random.number(0, 2)]
    colors = ramp(look, 96) + ramp(["#12162c", "#98a4d8", "#ffffff"], 32)
    arms = random.number(2, 3)
    wind = random.number(28, 38) / 10.0
    side = [-1, 1][random.number(0, 1)]
    phase = random.number(0, 628) / 100.0
    # Brightness by distance and angle, before it turns.
    tex = []
    for i in range(64):
        r = (i + 0.5) / 64.0
        row = []
        for j in range(128):
            a = TAU * j / 128
            s = 0.5 + 0.5 * math.sin(arms * a + wind * arms * 0.55 * math.log(r + 0.03) * 2)
            knot = 0.75 + 0.35 * math.sin(7 * a + 23 * r + phase) * math.sin(3 * a - 31 * r)
            v = 1.5 * math.exp(-r * 2.7) * (0.1 + 1.25 * s * s * s * knot) * smooth((1 - r) / 0.4)
            row.append(v + 2.6 * math.exp(-r * r * 160) + 0.55 * math.exp(-r * 11))
        tex.append(row)
    stars = [(random.number(0, 630) / 10.0, random.number(0, 310) / 10.0, random.number(15, 85) / 100.0) for _ in range(45)]
    for f in range(ARRIVE):
        t = f / float(ARRIVE)
        size = 1 / (74 - 40 * smooth(t * 1.1))
        tilt = 1 / math.cos((66 - 26 * smooth(t)) * math.pi / 180)
        a = side * (0.65 - 0.5 * t)
        ca, sa = math.cos(a) * size, math.sin(a) * size
        spin = side * (1.1 + 1.5 * t) + phase + TAU * 2
        rows = []
        for y in range(H):
            dy = y - 15.5
            row = []
            for x in range(W):
                dx = x - 31.5
                px, py = dx * ca + dy * sa, (dy * ca - dx * sa) * tilt
                r = math.sqrt(px * px + py * py)
                if r >= 0.999:
                    row.append(0)
                    continue
                v = tex[int(r * 64)][int((math.atan2(py, px) * side + spin * side + TAU * 4) * 20.3718) % 128]
                row.append(int(47.99 * (1 - math.exp(-1.7 * v))) * 95 // 47)
            rows.append(row)
        for sx, sy, light in stars:
            k = 1.25 - 0.25 * t
            splat(rows, 31.5 + (sx - 31.5) * k, 15.5 + (sy - 15.5) * k, light, 96, 31, 9)
        light, white = opening(f)
        add_frame(gif, flat(colors, light, white), rows)

def giant(gif):
    """Low over a ringed giant, as the sun comes round its edge."""
    look = [
        ["#000000", "#1c0a10", "#6c2c1c", "#c87030", "#f0b468", "#fff0cc"],
        ["#000000", "#04102c", "#0c4078", "#2c90b8", "#90dcd8", "#f4ffff"],
        ["#000000", "#140828", "#50207c", "#a848b0", "#f090b8", "#fff0e8"],
    ][random.number(0, 2)]
    colors = ramp(look, 84) + ramp(["#0c0c18", "#6c6470", "#d8ccb8", "#ffffff"], 44)
    side = [-1, 1][random.number(0, 1)]
    phase = random.number(0, 628) / 100.0
    stars = [(random.number(0, 630) / 10.0, random.number(0, 310) / 10.0, random.number(15, 80) / 100.0) for _ in range(40)]
    bands = [0.72 + 0.17 * math.sin(i * 0.31 + phase) + 0.13 * math.sin(i * 0.83 + 2 * phase) for i in range(80)]
    rings = []
    for i in range(80):
        r = 1.28 + i / 80.0
        gap = 0.3 if r > 1.80 and r < 1.93 else 1.0
        rings.append(gap * smooth((r - 1.3) / 0.08) * smooth((2.25 - r) / 0.1) * (0.62 + 0.3 * math.sin(i * 0.2 + phase)))
    for f in range(ARRIVE):
        t = f / float(ARRIVE)
        radius = 25 - 13.5 * smooth(t * 1.15)
        cx, cy = 31.5 + side * (12 - 11 * smooth(t)), 15.5 + 9 * (1 - smooth(t * 1.1))
        lean = side * (0.42 - 0.16 * t)
        ca, sa = math.cos(lean) / radius, math.sin(lean) / radius
        open_ = 0.24 + 0.12 * smooth(t)
        # The sun swings from behind to the side.
        sun = (-0.3 + 1.6 * smooth(t * 1.1))
        lx, lz = -side * math.cos(sun - 0.35), math.sin(sun - 0.35)
        rows = []
        for y in range(H):
            dy = y - cy
            row = []
            for x in range(W):
                dx = x - cx
                px, py = dx * ca + dy * sa, dy * ca - dx * sa
                r2 = px * px + py * py
                v = 0
                if r2 < 1.12:
                    edge = min(1.0, max(0.0, (1.0 - math.sqrt(r2)) * radius + 0.5))
                    pz = math.sqrt(max(0.0, 1 - r2))
                    day = px * lx * 0.95 + pz * lz - py * 0.25
                    lat = py * 0.95 + pz * open_ + 0.018 * math.sin(px * 9 + py * 30 + t * 9)
                    b = bands[max(0, min(79, int((lat + 1.2) * 33)))]
                    lit = max(0.0, day + 0.08) * b * 1.05 + 0.02
                    # Air, catching the light along the edge.
                    rim = math.pow(1 - pz, 3) * max(0.0, px * lx + 0.35) * 0.85
                    v = int(min(1.0, (lit + rim) * edge) * 83)
                q = py / open_
                ring = math.sqrt(px * px + q * q)
                if ring > 1.29 and ring < 2.26 and (r2 > 1 or py > 0):
                    k = rings[min(79, int((ring - 1.28) * 80))]
                    # The planet's shadow falls across the rings behind it.
                    if px * lx < 0 and abs(q * lx * 0.9 - px * lz) < 0.95:
                        k = 0.0
                    if k > 0.08:
                        v = 84 + int(43 * min(1.0, k * (0.75 + 0.35 * abs(lx))))
                row.append(v)
            rows.append(row)
        for sx, sy, light in stars:
            splat(rows, sx - side * 5 * t, sy, light, 84, 43, 0)
        light, white = opening(f)
        add_frame(gif, flat(colors, light, white), rows)

ENDS = [("ocean", "The alien sea", ocean), ("galaxy", "The galaxy", galaxy), ("giant", "The ringed giant", giant)]

def main(config):
    seed = config.get("seed")
    if seed:
        random.seed(int(seed))
    names = sorted(DISCS.keys())
    disc = names[random.number(0, len(names) - 1)]
    end = random.number(0, len(ENDS) - 1)
    if config.get("disc") in DISCS:
        disc = config.get("disc")
    for i, (value, _, _) in enumerate(ENDS):
        if value == config.get("end"):
            end = i

    gif = [71, 73, 70, 56, 57, 97] + le(W) + le(H) + [0, 0, 0]
    black_hole(gif, ramp(DISCS[disc], 96))
    tunnel(gif)
    ENDS[end][2](gif)
    gif.append(0x3B)
    return render.Root(
        delay = DELAY,
        show_full_animation = True,
        child = render.Image(src = bytes(gif)),
    )

def get_schema():
    return schema.Schema(version = "1", fields = [
        schema.Dropdown(
            id = "disc",
            name = "Black hole",
            desc = "The colour of the gas falling in.",
            icon = "circleNotch",
            default = "auto",
            options = [schema.Option(display = "Different every time", value = "auto")] + [schema.Option(display = d.title(), value = d) for d in DISCS],
        ),
        schema.Dropdown(
            id = "end",
            name = "Where it leads",
            desc = "What's on the other side.",
            icon = "rocket",
            default = "auto",
            options = [schema.Option(display = "Different every time", value = "auto")] + [schema.Option(display = n, value = v) for v, n, _ in ENDS],
        ),
    ])
