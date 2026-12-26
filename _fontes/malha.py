# Espelho em Python do construtor de malhas do cliente (cl_assets.lua).
# Mesma regra: primitivas -> triângulos com uv do atlas e cor por vértice (luz fixa).
#
# Primitivas (todas aceitam tint=True para receber a cor do reino):
#   box  p={x0,y0,z0,x1,y1,z1} side top bot  (e px nx py ny pz nz para trocar uma face)
#   hexa h={4 pontos de cima, 4 de baixo} top side bot   (telhado, viga inclinada, qualquer bloco torto)
#   cyl  c={base} a={eixo} r={r0,r1} n  side cap         (tora, roda, torre redonda)
#   ball c r={rx,ry,rz} n={voltas,anéis} tile seed j flat lo hi   (pedra, elmo, cabeça)
#   tuft c r n s tile seed                               (copa: cachos de folha em volta de um miolo)
#   quad q={TL,TR,BR,BL} tile                            (placa, porta, pano, galho)
import math

TILE = 64.0
SUN = (-0.45, 0.55, 0.72)
_l = math.sqrt(sum(c * c for c in SUN))
SUN = tuple(c / _l for c in SUN)
PI = math.pi


def sub(a, b): return (a[0] - b[0], a[1] - b[1], a[2] - b[2])
def add(a, b): return (a[0] + b[0], a[1] + b[1], a[2] + b[2])
def mul(a, k): return (a[0] * k, a[1] * k, a[2] * k)
def dot(a, b): return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
def cross(a, b): return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def norm(a):
    l = math.sqrt(dot(a, a)) or 1
    return (a[0] / l, a[1] / l, a[2] / l)


def light(n):
    return 0.53 + 0.09 * n[2] + 0.46 * max(0.0, dot(n, SUN))


def hsh(a, b, c):
    """sorteio que dá o mesmo número no Python e no Lua"""
    v = math.sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453
    return v - math.floor(v)


class Builder:
    def __init__(self, atlas_regions, atlas_size, tiles, decals, ao=0.0):
        self.R = atlas_regions
        self.AW, self.AH = atlas_size
        self.tiles = tiles
        self.decals = decals
        self.tris = []      # (p1,p2,p3, uv1,uv2,uv3, c1,c2,c3)
        self.M = None
        self.T = (0, 0, 0)
        self.ci = 1         # cor do reino (1 a 16): escolhe a insígnia
        self.ao = ao        # escurece perto do chão (0 = nada)
        self.aoh = 30.0

    # ---- transformação
    def P(self, p):
        if self.M:
            p = mv(self.M, p)
        return (p[0] + self.T[0], p[1] + self.T[1], p[2] + self.T[2])

    def N(self, n):
        return mv(self.M, n) if self.M else n

    def shade(self, base, k, z):
        if self.ao:
            k *= 1 - self.ao * (1 - min(1.0, max(0.0, z / self.aoh)))
        return (min(255, base[0] * k), min(255, base[1] * k), min(255, base[2] * k))

    def uvmap(self, reg, u, v):
        x, y, w, h = reg
        return ((x + u * w) / self.AW, (y + v * h) / self.AH)

    def emit(self, pts, uvs, cols):
        for k in range(1, len(pts) - 1):
            self.tris.append((pts[0], pts[k], pts[k + 1], uvs[0], uvs[k], uvs[k + 1], cols[0], cols[k], cols[k + 1]))

    # polígono em coordenadas de ladrilho, recortado célula a célula (o atlas não repete sozinho)
    def tiled(self, P, UV, name, cols):
        reg = self.R[name]
        us = [t[0] for t in UV]
        vs = [t[1] for t in UV]
        i0, i1 = math.floor(min(us) + 1e-6), math.ceil(max(us) - 1e-6)
        j0, j1 = math.floor(min(vs) + 1e-6), math.ceil(max(vs) - 1e-6)
        for i in range(i0, max(i1, i0 + 1)):
            for j in range(j0, max(j1, j0 + 1)):
                poly = [(P[k], UV[k], cols[k]) for k in range(len(P))]
                for (axis, val, ge) in ((0, i, True), (0, i + 1, False), (1, j, True), (1, j + 1, False)):
                    poly = clip(poly, axis, val, ge)
                    if len(poly) < 3:
                        break
                if len(poly) < 3:
                    continue
                self.emit([q[0] for q in poly],
                          [self.uvmap(reg, min(1, max(0, q[1][0] - i)), min(1, max(0, q[1][1] - j))) for q in poly],
                          [q[2] for q in poly])

    def stretch(self, P, UV, name, cols):
        reg = self.R[name]
        self.emit(P, [self.uvmap(reg, u, v) for u, v in UV], cols)

    def face(self, TL, TR, BR, BL, name, tint, color, n=None, off=(0, 0), kk=None, uv=None):
        """quadrilátero já transformado. n: normal só para a luz (folhas, pano)"""
        g = cross(sub(BL, TL), sub(TR, TL))
        if dot(g, g) < 1e-6:
            g = cross(sub(BL, TR), sub(BR, TR))
        g = norm(g)
        base = color if tint else (255, 255, 255)
        if name == "em1":
            import brasoes
            c3 = tuple(int(v) for v in color[:3])
            name = "em%d" % (brasoes.CORES.index(c3) + 1 if c3 in brasoes.CORES else self.ci)
            base = (255, 255, 255)
        k = light(n or g)
        P = [TL, TR, BR, BL]
        cols = [self.shade(base, k * (kk[i] if kk else 1), p[2]) for i, p in enumerate(P)]
        if name in self.decals:
            u0, v0, u1, v1 = uv or (0, 0, 1, 1)
            self.stretch(P, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)], name, cols)
            return
        e = sub(TR, TL)
        if dot(e, e) < 1e-6:
            e = sub(BR, BL)
        ua = norm(e)
        va = norm(cross(ua, g))
        UV = [(dot(sub(p, TL), ua) / TILE + off[0], dot(sub(p, TL), va) / TILE + off[1]) for p in P]
        self.tiled(P, UV, name, cols)

    def prim(self, d, color):
        t = d["t"]
        tint = d.get("tint", False)
        P = self.P
        if t == "box":
            x0, y0, z0, x1, y1, z1 = d["p"]
            side, top = d["side"], d.get("top") or d["side"]
            a, b, c, e = P((x1, y0, z1)), P((x1, y1, z1)), P((x1, y1, z0)), P((x1, y0, z0))
            f, g, h, i = P((x0, y1, z1)), P((x0, y0, z1)), P((x0, y0, z0)), P((x0, y1, z0))
            off = (hsh(x0, y0, z0), hsh(y1, z1, x1))
            self.face(a, b, c, e, d.get("px") or side, tint, color, None, off)
            self.face(f, g, h, i, d.get("nx") or side, tint, color, None, off)
            self.face(b, f, i, c, d.get("py") or side, tint, color, None, off)
            self.face(g, a, e, h, d.get("ny") or side, tint, color, None, off)
            self.face(b, a, g, f, d.get("pz") or top, tint, color, None, off)
            if z0 > 3 or self.M:
                self.face(e, c, i, h, d.get("bot") or side, tint, color, None, off)
        elif t == "hexa":
            h = d["h"]
            Q = [P(tuple(h[k * 3:k * 3 + 3])) for k in range(8)]
            T, B = Q[:4], Q[4:]
            top, side, bot = d["top"], d.get("side") or d["top"], d.get("bot") or d.get("side") or d["top"]
            self.face(T[0], T[1], T[2], T[3], top, tint, color)
            # pontas; depois as laterais com o veio correndo no comprimento
            for (p, q, r, s) in ((T[1], T[0], B[0], B[1]), (T[3], T[2], B[2], B[3]), (B[0], T[0], T[3], B[3]), (T[1], B[1], B[2], T[2])):
                e = sub(p, q)
                if dot(e, e) > 1e-4:
                    self.face(p, q, r, s, side, tint, color)
            self.face(B[1], B[0], B[3], B[2], bot, tint, color)
        elif t == "cyl":
            self.cyl(d, color, tint)
        elif t == "ball":
            self.ball(d, color, tint)
        elif t == "mask":
            self.mask(d, color, tint)
        elif t == "tuft":
            self.tuft(d, color, tint)
        elif t == "mesh":
            self.mesh(d, color)
        elif t == "loft":
            self.loft(d, color, tint)
        elif t == "cloth":
            import obras
            for e in obras.cloth_quads(*d["p"]):
                self.prim(e, color)
        elif t == "quad":
            q = d["q"]
            Q = [P(tuple(q[k * 3:k * 3 + 3])) for k in range(4)]
            n = norm(self.N(tuple(d["n"]))) if d.get("n") else None
            self.face(Q[0], Q[1], Q[2], Q[3], d["tile"], tint, color, n, (0, 0), d.get("k"), d.get("uv"))

    def cyl(self, d, color, tint):
        c, a = tuple(d["c"]), tuple(d["a"])
        r0, r1 = d["r"]
        n = d.get("n", 8)
        L = math.sqrt(dot(a, a)) or 1
        ax = mul(a, 1 / L)
        ref = (0, 0, 1) if abs(ax[2]) < 0.9 else (1, 0, 0)
        u = norm(cross(ref, ax))
        v = cross(ax, u)
        base = color if tint else (255, 255, 255)
        per = 2 * PI * max(r0, r1)
        slope = (r0 - r1) / L
        e = add(c, a)
        ring = []
        ew, ed = d.get("e", (1, 1))
        for k in range(n + 1):
            t = k / n * 2 * PI
            dr = add(mul(u, math.cos(t) * ew), mul(v, math.sin(t) * ed))
            nn = self.N(norm(add(add(mul(u, math.cos(t) / ew), mul(v, math.sin(t) / ed)), mul(ax, slope))))
            p1, p0 = self.P(add(e, mul(dr, r1))), self.P(add(c, mul(dr, r0)))
            kk = light(nn)
            ring.append((p1, p0, self.shade(base, kk, p1[2]), self.shade(base, kk, p0[2]), k / n * per / TILE))
        o = hsh(c[0], c[1], c[2])
        for k in range(n):
            A, B = ring[k], ring[k + 1]
            self.tiled([A[0], B[0], B[1], A[1]], [(A[4], o), (B[4], o), (B[4], o + L / TILE), (A[4], o + L / TILE)],
                       d["side"], [A[2], B[2], B[3], A[3]])
        cap = d.get("cap") or d["side"]
        for (cc, r, s, idx) in ((e, r1, 1, 0), (c, r0, -1, 1)):
            if r < 0.05 or (s < 0 and d.get("open")):
                continue
            nn = self.N(mul(ax, s))
            kk = light(nn)
            pts = [ring[k][idx] for k in (range(n) if s > 0 else range(n - 1, -1, -1))]
            uvs = []
            for k in (range(n) if s > 0 else range(n - 1, -1, -1)):
                t = k / n * 2 * PI
                uvs.append((math.cos(t), math.sin(t)))
            cols = [self.shade(base, kk, p[2]) for p in pts]
            if cap in self.decals:
                self.stretch(pts, [(0.5 + x * 0.5, 0.5 + y * 0.5) for x, y in uvs], cap, cols)
            else:
                self.tiled(pts, [(0.5 + x * r / TILE, 0.5 + y * r / TILE) for x, y in uvs], cap, cols)

    def ball(self, d, color, tint):
        c, r = tuple(d["c"]), d["r"]
        nu, nv = d.get("n", [8, 5])
        seed, j = d.get("seed", 0), d.get("j", 0)
        lo, hi = d.get("lo", 0), d.get("hi", 1)
        base = color if tint else (255, 255, 255)
        G = []
        rm = max(r[0], r[1])
        for b in range(nv + 1):
            ph = (lo + (hi - lo) * b / nv) * PI            # 0 = topo
            row = []
            for a in range(nu + 1):
                aa = a % nu
                th = aa / nu * 2 * PI
                k = 1.0
                if j:
                    pole = b == 0 and lo == 0 or b == nv and hi == 1
                    k = 1 + (hsh(0 if pole else aa, b, seed) - 0.5) * 2 * j
                dr = (math.sin(ph) * math.cos(th), math.sin(ph) * math.sin(th), math.cos(ph))
                p = (c[0] + dr[0] * r[0] * k, c[1] + dr[1] * r[1] * k, c[2] + dr[2] * r[2] * k)
                nn = norm((dr[0] / r[0], dr[1] / r[1], dr[2] / r[2]))
                row.append((self.P(p), self.N(nn), a / nu * 2 * PI * rm / TILE, (lo + (hi - lo) * b / nv) * PI * r[2] / TILE))
            G.append(row)
        tile, top = d["tile"], d.get("top")
        for b in range(nv):
            for a in range(nu):
                q = [G[b][a], G[b][a + 1], G[b + 1][a + 1], G[b + 1][a]]
                tri = []
                if b == 0 and lo == 0:
                    tri = [[q[0], q[2], q[3]]]
                elif b == nv - 1 and hi == 1:
                    tri = [[q[0], q[1], q[2]]]
                elif d.get("flat"):
                    tri = [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]
                else:
                    tri = [q]
                for f in tri:
                    if d.get("flat"):
                        nn = cross(sub(f[-1][0], f[0][0]), sub(f[1][0], f[0][0]))
                        nn = norm(nn)
                        kk = light(nn)
                        cols = [self.shade(base, kk, w[0][2]) for w in f]
                        # pedra: a textura corre reta sobre a face, sem afinar nos polos
                        ua = norm(cross((0, 0, 1), nn)) if abs(nn[2]) < 0.85 else (1, 0, 0)
                        va = norm(cross(ua, nn))
                        uv = [(dot(w[0], ua) / TILE, dot(w[0], va) / TILE) for w in f]
                        nm = top if (top and nn[2] > 0.62) else tile
                    else:
                        cols = [self.shade(base, light(w[1]), w[0][2]) for w in f]
                        uv = [(w[2], w[3]) for w in f]
                        nm = tile
                    self.tiled([w[0] for w in f], uv, nm, cols)

    def mask(self, d, color, tint):
        """figura projetada de frente (+x) e assentada na curva de um elipsoide: rosto, barba"""
        c, r = tuple(d["c"]), d["r"]
        nu, nv = d["n"]
        wy, zt, zb, side = d["w"], d["zt"], d["zb"], d["a"] * PI / 180
        base = color if tint else (255, 255, 255)
        pt, pb = math.acos(max(-1, min(1, zt / r[2]))), math.acos(max(-1, min(1, zb / r[2])))
        G = []
        for b in range(nv + 1):
            ph = pt + (pb - pt) * b / nv
            row = []
            for a in range(nu + 1):
                th = -side + 2 * side * a / nu
                dr = (math.sin(ph) * math.cos(th), math.sin(ph) * math.sin(th), math.cos(ph))
                q = (dr[0] * r[0], dr[1] * r[1], dr[2] * r[2])
                n = norm((dr[0] / r[0], dr[1] / r[1], dr[2] / r[2]))
                uv = (max(0, min(1, 0.5 + q[1] / (2 * wy))), max(0, min(1, (zt - q[2]) / (zt - zb))))
                row.append((self.P((c[0] + q[0], c[1] + q[1], c[2] + q[2])), self.N(n), uv))
            G.append(row)
        for b in range(nv):
            for a in range(nu):
                f = [G[b][a], G[b][a + 1], G[b + 1][a + 1], G[b + 1][a]]
                self.stretch([w[0] for w in f], [w[2] for w in f], d["tile"], [self.shade(base, light(w[1]), w[0][2]) for w in f])

    def loft(self, d, color, tint):
        """pano ou membro por anéis [z, x, y, rx, ry, prega]: a mesma conta de PRIM.loft em cl_assets.lua"""
        c, R, n = d["c"], d["r"], d["n"]
        nf, sd, p = d.get("f", 0), d.get("sd", 0), 2 / d.get("p", 2)
        base = color if tint else (255, 255, 255)
        G = []
        for r in R:
            row = []
            for k in range(n):
                t = (k / n + 0.5) * 2 * PI
                ct, st = math.cos(t), math.sin(t)
                w = (math.sin(t * nf + math.sin(t * 2 + sd) * 1.3) * 0.7 + math.sin(t * (nf + 3) + sd) * 0.3) if nf else 0
                f = r[5] * w if len(r) > 5 else 0
                x = math.copysign(abs(ct) ** p, ct) * (r[3] + f)
                y = math.copysign(abs(st) ** p, st) * (r[4] + f)
                row.append(((c[0] + r[1] + x, c[1] + r[2] + y, c[2] + r[0]), 1 + 0.3 * w * min(1, (r[5] if len(r) > 5 else 0) * 2)))
            G.append(row)
        TL = TILE / d.get("k", 1)
        per = 2 * PI * max(max(r[3], r[4]) for r in R) / TL
        m = len(R)
        tot = sum(math.dist(G[i][0][0], G[i - 1][0][0]) for i in range(1, m)) / TL
        o = hsh(c[0], c[1], c[2] + R[0][0]) * max(0, 1 - tot)       # sem cortar os triângulos na emenda da textura
        V, acc = [], 0
        for i in range(m):
            if i:
                acc += math.dist(G[i][0][0], G[i - 1][0][0]) / TL
            row = []
            for k in range(n + 1):
                P0 = G[i][k % n]
                du = sub(G[i][(k + 1) % n][0], G[i][(k - 1) % n][0])
                dv = sub(G[min(i + 1, m - 1)][k % n][0], G[max(i - 1, 0)][k % n][0])
                nn = cross(du, dv)
                if R[m - 1][0] < R[0][0]:
                    nn = mul(nn, -1)
                nn = self.N(norm(nn))
                q = self.P(P0[0])
                row.append((q, (k / n * per, o + acc), self.shade(base, light(nn) * P0[1], q[2])))
            V.append(row)
        up = R[m - 1][0] > R[0][0]
        for i in range(m - 1):
            for k in range(n):
                if d.get("h") and (0.25 - abs((k + 0.5) / n - 0.5)) * d["h"] <= -0.045:
                    continue
                a, b, e, f = V[i][k], V[i][k + 1], V[i + 1][k + 1], V[i + 1][k]
                q = [f, e, b, a] if up else [a, b, e, f]
                self.tiled([v[0] for v in q], [v[1] for v in q], d["tile"], [v[2] for v in q])

    def mesh(self, d, color):
        """peça esculpida no Blender: a mesma leitura de PRIM.mesh em cl_assets.lua"""
        import malhas
        sc, a = d.get("s", 1.0), math.radians(d.get("yaw", 0))
        ca, sa = math.cos(a), math.sin(a)
        c = d.get("c", (0, 0, 0))
        for k, o in enumerate(malhas.get(d["m"])):
            v, n, uv, tri = o["lods"][max(getattr(self, "lod", 0), d.get("l", 0))]
            base = color if o["tint"] else (255, 255, 255)
            reg = self.R[malhas.region(d["m"], k)]
            P = [self.P(((x * ca - y * sa) * sc + c[0], (x * sa + y * ca) * sc + c[1], z * sc + c[2])) for x, y, z in v.tolist()]
            col = [self.shade(base, light(self.N((x * ca - y * sa, x * sa + y * ca, z))), p[2]) for (x, y, z), p in zip(n.tolist(), P)]
            T = [self.uvmap(reg, u, w) for u, w in uv.tolist()]
            for i, j, q in tri.tolist():
                self.tris.append((P[i], P[j], P[q], T[i], T[j], T[q], col[i], col[j], col[q]))

    def tuft(self, d, color, tint):
        c, r, n, s, seed = tuple(d["c"]), d["r"], d["n"], d["s"], d.get("seed", 0)
        base = color if tint else (255, 255, 255)
        lo = d.get("lo", -0.55)
        for i in range(n):
            # espiral de Fibonacci: cachos bem espalhados, sem buraco
            z = 1 - (i + 0.5) / n * (1 - lo)
            t = i * 2.399963 + hsh(i, 1, seed) * 0.9
            q = math.sqrt(max(0, 1 - z * z))
            dr = (q * math.cos(t), q * math.sin(t), z)
            m = 0.62 + hsh(i, 2, seed) * 0.26
            p = (c[0] + dr[0] * r[0] * m, c[1] + dr[1] * r[1] * m, c[2] + dr[2] * r[2] * m)
            nn = norm((dr[0] + (hsh(i, 3, seed) - 0.5) * 0.9, dr[1] + (hsh(i, 4, seed) - 0.5) * 0.9,
                       dr[2] * 0.7 + 0.35 + (hsh(i, 5, seed) - 0.5) * 0.7))
            ref = (0, 0, 1) if abs(nn[2]) < 0.9 else (1, 0, 0)
            u = norm(cross(ref, nn))
            v = cross(nn, u)
            a = hsh(i, 6, seed) * 2 * PI
            h = s * (0.8 + hsh(i, 7, seed) * 0.45) / 2
            ca, sa = math.cos(a) * h, math.sin(a) * h
            e1 = add(mul(u, ca), mul(v, sa))
            e2 = add(mul(u, -sa), mul(v, ca))
            ln = self.N(norm((dr[0], dr[1], dr[2] + 0.25)))
            kk = light(ln) * (0.74 + 0.34 * (z - lo) / (1 - lo))
            Q = [self.P(sub(add(p, e2), e1)), self.P(add(add(p, e2), e1)), self.P(add(sub(p, e2), e1)), self.P(sub(sub(p, e2), e1))]
            cols = [self.shade(base, kk, w[2] + 14) for w in Q]
            self.stretch(Q, [(0, 0), (1, 0), (1, 1), (0, 1)], d["tile"], cols)


def clip(poly, axis, val, ge):
    out = []
    n = len(poly)
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        da = a[1][axis] - val
        db = b[1][axis] - val
        ina = da >= -1e-9 if ge else da <= 1e-9
        inb = db >= -1e-9 if ge else db <= 1e-9
        if ina:
            out.append(a)
        if ina != inb:
            t = da / (da - db)
            out.append((tuple(a[0][i] + (b[0][i] - a[0][i]) * t for i in range(3)),
                        (a[1][0] + (b[1][0] - a[1][0]) * t, a[1][1] + (b[1][1] - a[1][1]) * t),
                        tuple(a[2][i] + (b[2][i] - a[2][i]) * t for i in range(3))))
    return out


# ------------------------------------------------------------ esqueletos

def rotm(rx, ry, rz):
    cx, sx = math.cos(math.radians(rx)), math.sin(math.radians(rx))
    cy, sy = math.cos(math.radians(ry)), math.sin(math.radians(ry))
    cz, sz = math.cos(math.radians(rz)), math.sin(math.radians(rz))
    return mm(((cz, -sz, 0), (sz, cz, 0), (0, 0, 1)),
              mm(((cy, 0, sy), (0, 1, 0), (-sy, 0, cy)), ((1, 0, 0), (0, cx, -sx), (0, sx, cx))))


def mm(A, B):
    return tuple(tuple(sum(A[i][k] * B[k][j] for k in range(3)) for j in range(3)) for i in range(3))


def mv(A, v):
    return tuple(A[i][0] * v[0] + A[i][1] * v[1] + A[i][2] * v[2] for i in range(3))


ZERO = (0, 0, 0, 0, 0, 0)


def sample(an, t):
    """pose no instante t (0..1): cada peça = 6 números (rotação xyz em graus, deslocamento xyz)"""
    K = an["k"]
    if len(K) == 1:
        return K[0]
    if an["loop"]:
        t = t % 1.0
    i = 0
    while i < len(K) - 2 and t >= K[i + 1]["t"]:
        i += 1
    a, b = K[i], K[i + 1]
    f = min(1, max(0, (t - a["t"]) / max(1e-6, b["t"] - a["t"])))
    e = b.get("e", 0)
    if e == 1:
        f = f * f * (3 - 2 * f)      # suave
    elif e == 2:
        f = f * f                    # acelera (golpe)
    elif e == 3:
        f = 1 - (1 - f) * (1 - f)    # freia
    out = {"h": a.get("h", []), "p": {}}
    for k in set(a["p"]) | set(b["p"]):
        x, y = a["p"].get(k, ZERO), b["p"].get(k, ZERO)
        out["p"][k] = tuple(x[m] + (y[m] - x[m]) * f for m in range(6))
    return out


def rig_mesh(B, rig, anim, frame, color):
    """frame: índice do quadro (0..n-1)"""
    an = rig["anims"].get(anim) or rig["anims"]["idle"]
    n = an["n"]
    t = frame / n if an["loop"] else (frame / (n - 1) if n > 1 else 0)
    rig_pose(B, rig, sample(an, t), color)


def rig_pose(B, rig, fr, color):
    hidden = set(fr.get("h", []))
    mats = []
    for i, p in enumerate(rig["parts"]):
        v = fr["p"].get(i + 1, ZERO)
        R = rotm(v[0], v[1], v[2]) if (v[0] or v[1] or v[2]) else ((1, 0, 0), (0, 1, 0), (0, 0, 1))
        piv = (p["piv"][0] + v[3], p["piv"][1] + v[4], p["piv"][2] + v[5])
        hid = (i + 1) in hidden
        if p["par"] == 0:
            M, T = R, piv
        else:
            PM, PT, ph = mats[p["par"] - 1]
            M, T, hid = mm(PM, R), add(PT, mv(PM, piv)), hid or ph
        mats.append((M, T, hid))
        if hid:
            continue
        B.M, B.T = M, T
        for d in p.get("g", []):
            B.prim(d, color)
    B.M, B.T = None, (0, 0, 0)
