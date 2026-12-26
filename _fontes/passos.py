# Pés no chão: resolve as pernas de quem anda sobre duas para a sola pousar onde deve, sem afundar nem patinar.
#   andar(...)  = ciclo de caminhada pela trajetória dos pés (contato, apoio, impulso e balanço)
#   firmar(...) = nas outras animações cada pé fica plantado; quando a pose pede outro lugar, ele dá um passinho
import math
import numpy as np

COXA, CANELA, QUADRIL, LADO = 12.6, 12.5, 25.0, 2.9
SOLA = [np.array((-1.6, 0, -CANELA)), np.array((4.2, 0, -CANELA))]
PI = math.pi


def rot(rx, ry, rz):
    a, b, c = math.radians(rx), math.radians(ry), math.radians(rz)
    ca, sa, cb, sb, cc, sc = math.cos(a), math.sin(a), math.cos(b), math.sin(b), math.cos(c), math.sin(c)
    return np.array([[cc * cb, cc * sb * sa - sc * ca, cc * sb * ca + sc * sa], [sc * cb, sc * sb * sa + cc * ca, sc * sb * ca - cc * sa], [-sb, cb * sa, cb * ca]])


def seis(v):
    return tuple(v) + (0,) * (6 - len(v))


def raiz(pose):
    r = seis(pose.get("root", ()))
    return rot(*r[:3]), np.array(r[3:], float)


def pe(pose, s):
    """(tornozelo-sola, calcanhar e ponta) no mundo, pela pose"""
    n = "L" if s > 0 else "R"
    M, o = raiz(pose)
    A = seis(pose.get("leg" + n, ()))
    B = seis(pose.get("shin" + n, ()))
    L = M @ rot(*A[:3])
    hip = M @ np.array((0, s * LADO, QUADRIL)) + o
    S = L @ rot(*B[:3])
    kn = hip + L @ np.array((0, 0, -COXA))
    return kn + S @ np.array((0, 0, -CANELA)), [kn + S @ q for q in SOLA], kn


def perna(pose, s, xy, k):
    """perna com o joelho dobrado k (radianos) e o meio da sola na vertical de xy. Devolve a altura do ponto
    mais baixo da sola"""
    M, o = raiz(pose)
    hip = M @ np.array((0, s * LADO, QUADRIL)) + o
    dx, dy = xy[0] - hip[0], xy[1] - hip[1]
    L = math.sqrt(COXA ** 2 + CANELA ** 2 + 2 * COXA * CANELA * math.cos(k))
    d = math.hypot(dx, dy)
    if d > L * 0.98:
        dx, dy = dx * L * 0.98 / d, dy * L * 0.98 / d
    dz = -math.sqrt(L * L - dx * dx - dy * dy)
    v = M.T @ np.array((dx, dy, dz))
    px, pz = -CANELA * math.sin(k), -(COXA + CANELA * math.cos(k))
    rx = math.asin(max(-1, min(1, v[1] / -pz)))
    z1 = pz * math.cos(rx)
    ry = math.atan2(v[0] * z1 - v[2] * px, v[0] * px + v[2] * z1)
    q = math.sin(ry + k)
    return hip[2] + dz - max(4.2 * q, -1.6 * q), (math.degrees(rx), math.degrees(ry), 0), math.degrees(k)


def pousar(pose, s, xy, h=0.0):
    """perna com a parte mais baixa da sola na altura h, com o joelho o mais esticado possível.
    Devolve quanto faltou de perna"""
    n = "L" if s > 0 else "R"
    lo, k = 0.06, 0.06
    f = perna(pose, s, xy, k)
    miss = max(0.0, f[0] - h)
    if not miss and f[0] < h - 0.45:
        while f[0] < h and k < 2.7:
            lo, k = k, k + 0.09
            f = perna(pose, s, xy, k)
        hi = k
        for _ in range(9):
            m = (lo + hi) / 2
            f = perna(pose, s, xy, m)
            lo, hi = (m, hi) if f[0] < h else (lo, m)
    pose["leg" + n], pose["shin" + n] = f[1], (0, f[2], 0)
    return miss


def andar(base, passada, arms=True, lean=3, bob=1.1, n=16, amp=26, apoio=0.6, ergue=3.4):
    """ciclo completo. passada = quanto o corpo avança num ciclo; o pé de apoio recua exatamente isso"""
    meio = passada * apoio / 2
    # o pé pousa um pouco à frente do quadril e sai bem atrás dele
    x0 = meio * 0.94
    out = []
    for k in range(n + 1):
        t = k / n
        a, c = math.sin(t * 2 * PI), math.cos(t * 4 * PI)
        p = dict(base)
        tb, hb = seis(base.get("torso", ())), seis(base.get("head", ()))
        # quadril: gira com a perna que vai à frente, pende para o lado do balanço e sobe no meio do apoio
        giro, pende, lado = -a * 5.0, 1.7 * math.cos(t * 2 * PI + 0.5), 0.55 * math.cos(t * 2 * PI + 0.35)
        P = {}
        for s, q in ((1, (t - 0.25) % 1), (-1, (t - 0.75) % 1)):
            if q <= apoio:
                P[s] = (x0 - passada * q, 0.0)
            else:
                f = (q - apoio) / (1 - apoio)
                # sai e chega na velocidade do chão: a curva não dá tranco no contato
                w = (1 - apoio) * passada
                g = f * f * (3 - 2 * f)
                x = (x0 - 2 * meio) + g * (2 * meio) + (-w * f * (1 - f) * (1 - 2 * f)) * 0.8
                P[s] = (x, ergue * math.sin(PI * f ** 0.8) ** 1.25)
        z = 0.0
        for _ in range(4):
            p["root"] = (pende * 0.5, 0, giro, 0, lado, z - bob * 0.5 * (1 + c) - 0.2)
            m = max(pousar(p, s, (P[s][0], s * 2.5), P[s][1]) for s in P if P[s][1] < 0.4)
            if m < 0.02:
                break
            z -= m
        out.append((t, p, z, a, giro, pende, tb, hb))
    # a descida do quadril é a mesma onda suave no ciclo inteiro, não um solavanco só onde faltou perna
    Z = np.array([q[2] for q in out[:-1]])
    Z = np.minimum(Z, np.roll(Z, n // 2))
    for _ in range(3):
        Z = np.minimum(Z, (np.roll(Z, 1) + 2 * Z + np.roll(Z, -1)) / 4)
    keys = []
    for k, (t, p, z, a, giro, pende, tb, hb) in enumerate(out):
        r = p["root"]
        p["root"] = r[:5] + (r[5] - z + float(Z[k % n]),)
        for s, q in ((1, (t - 0.25) % 1), (-1, (t - 0.75) % 1)):
            f = (q - apoio) / (1 - apoio)
            xy, h = (x0 - passada * q, 0) if q <= apoio else ((x0 - 2 * meio) + f * f * (3 - 2 * f) * 2 * meio - (1 - apoio) * passada * f * (1 - f) * (1 - 2 * f) * 0.8, ergue * math.sin(PI * f ** 0.8) ** 1.25)
            pousar(p, s, (xy, s * 2.5), h)
        late = math.sin((t - 0.045) * 2 * PI)              # braços e cabeça chegam um pouco depois do quadril
        if arms:
            p["armL"], p["armR"] = (5, late * amp * 0.9 + 2, 0), (-5, -late * amp * 0.9 + 2, 0)
            e = math.sin((t - 0.09) * 2 * PI)
            p["foreL"], p["foreR"] = (0, -20 - max(0, -e) * 26, 0), (0, -20 - max(0, e) * 26, 0)
        # tronco contra o quadril: os ombros giram para o outro lado, a cabeça olha para a frente
        p["torso"] = (tb[0] - pende * 0.9, tb[1] + lean + 0.8 * math.cos(t * 4 * PI + 0.6), tb[2] - giro + late * 5) + tb[3:]
        p["head"] = (hb[0] + pende * 0.4, hb[1] - lean * 0.6 - 0.7 * math.cos(t * 4 * PI + 0.3), hb[2] - late * 4.4)
        keys.append((t, p))
    return keys


def curva(e, f):
    return f if e == 0 else f * f * (3 - 2 * f) if e == 1 else f * f if e == 2 else 1 - (1 - f) ** 2


def firmar(a, n=20):
    """replanta os pés de uma animação que não anda. Mexe só nas pernas (e abaixa o quadril se faltar perna)"""
    K = a["keys"]
    # joelho no chão ou corpo deitado: a pose já diz tudo
    marcas = []
    for k in K:
        m = {}
        for s in (1, -1):
            c, sola, kn = pe(k["pose"], s)
            m[s] = np.array(c[:2])
        marcas.append(m)
    # agachado, o pé vai para baixo do joelho: a canela fica em pé e a sola inteira no chão
    for k, m in zip(K, marcas):
        M, o = raiz(k["pose"])
        for s in (1, -1):
            hip = M @ np.array((0, s * LADO, QUADRIL)) + o
            d = m[s] - hip[:2]
            h = (hip[2] - CANELA) / COXA
            fr = M[:2, 0] / max(1e-6, float(np.linalg.norm(M[:2, 0])))
            if h < 0.93 and float(d @ fr) > -5:
                bom = COXA * math.sqrt(max(0.0, 1 - h * h))
                m[s] = m[s] + fr * (bom - float(d @ fr))
    # um pé que só mexeria um tico fica onde está
    for i in range(1, len(K)):
        for s in (1, -1):
            if np.linalg.norm(marcas[i][s] - marcas[i - 1][s]) < 2.4:
                marcas[i][s] = marcas[i - 1][s]
    if a["loop"] or np.linalg.norm(marcas[-1][1] - marcas[0][1]) + np.linalg.norm(marcas[-1][-1] - marcas[0][-1]) < 5:
        marcas[-1] = marcas[0]
        for s in (1, -1):
            for i in range(len(K) - 2, 0, -1):
                if np.linalg.norm(marcas[i][s] - marcas[i + 1][s]) < 2.4:
                    marcas[i][s] = marcas[i + 1][s]
                else:
                    break
    ts = sorted(set([round(q / n, 4) for q in range(n + 1)] + [k["t"] for k in K]))
    out = []
    for t in ts:
        i = 0
        while i < len(K) - 2 and t >= K[i + 1]["t"]:
            i += 1
        A, B = K[i], K[i + 1]
        w = min(1, max(0, (t - A["t"]) / max(1e-6, B["t"] - A["t"])))
        f = curva(B.get("e", 0), w)
        pose = {}
        for q in set(A["pose"]) | set(B["pose"]):
            u, v = np.array(seis(A["pose"].get(q, ())), float), np.array(seis(B["pose"].get(q, ())), float)
            pose[q] = tuple(u + (v - u) * f)
        # de pé e quase sem dobrar o joelho, é o corpo que sobe um pouco: sem isso ele acabaria na ponta dos pés
        falta = []
        for s in (1, -1):
            n_ = "L" if s > 0 else "R"
            if "shin" + n_ in pose and pose["shin" + n_][1] > 66:
                falta = [9]
                break
            falta.append(-perna(pose, s, marcas[i][s] + (marcas[i + 1][s] - marcas[i][s]) * f, 0.06)[0])
        if 0 < min(falta) < 2.2:
            r = seis(pose.get("root", ()))
            pose["root"] = r[:5] + (r[5] + (max(falta) if max(falta) - min(falta) < 0.5 else min(falta)),)
        for s in (1, -1):
            u, v = marcas[i][s], marcas[i + 1][s]
            d = float(np.linalg.norm(v - u))
            n_ = "L" if s > 0 else "R"
            if pose["shin" + n_][1] > 66 if "shin" + n_ in pose else False:
                ajoelhar(pose, s)
                continue
            for _ in range(4):
                m = pousar(pose, s, u + (v - u) * f, min(2.6, d * 0.3) * math.sin(PI * f) if d > 0.1 else 0)
                if m < 0.05:
                    break
                r = seis(pose.get("root", ()))
                pose["root"] = r[:5] + (r[5] - m * 1.15,)
        e = {"t": t, "pose": pose, "e": 0}
        if t == A["t"] and "hide" in A:
            e["hide"] = A["hide"]
        if t == B["t"] and "hide" in B:
            e["hide"] = B["hide"]
        out.append(e)
    # se o quadril desceu depois de resolver a primeira perna, a outra acompanha
    for e in out:
        p = e["pose"]
        for s in (1, -1):
            n_ = "L" if s > 0 else "R"
            if p.get("shin" + n_, (0, 0))[1] > 66:
                continue
            c, sola, _ = pe(p, s)
            low = min(q[2] for q in sola)
            if low < -0.05:
                pousar(p, s, c[:2], 0)
    # onde a solução troca de joelho de um quadro para o outro, a troca se espalha pelos vizinhos
    nomes = ("legL", "shinL", "legR", "shinR")
    for _ in range(3):
        for q in (("legL", "shinL"), ("legR", "shinR")):
            V = [np.array(seis(e["pose"].get(q[0], ())) + seis(e["pose"].get(q[1], ())), float) for e in out]
            for i in range(1, len(out)):
                if abs(V[i] - V[i - 1]).max() > 17 and out[i]["t"] - out[i - 1]["t"] < 0.09:
                    d = (V[i] - V[i - 1]) * 0.27
                    for j, w in ((i - 1, d), (i, -d)):
                        if 0 < j < len(out) - 1:
                            V[j] = V[j] + w
            for e, v in zip(out, V):
                e["pose"][q[0]], e["pose"][q[1]] = tuple(v[:6]), tuple(v[6:])
    a["keys"] = out
    return a


def vestir(a, R=None):
    """a saia da roupa pende do quadril: acompanha as coxas e balança com o passo. Com R (queda), as armas que
    ficaram na mão deitam no chão"""
    for k in a["keys"]:
        p = k["pose"]
        L, D, T = seis(p.get("legL", ())), seis(p.get("legR", ())), seis(p.get("torso", ()))
        lado, giro, fim = T[0] * 0.5 + (L[0] + D[0]) * 0.2, T[2] * 0.4, tuple(T[3:])
        # a frente sobe com a coxa que vai adiante, as costas com a que fica para trás
        meio = (L[1] + D[1]) * 0.08 + T[1] * 0.06
        p["skirt"] = (lado, min(meio, min(L[1], D[1]) * 0.85 + 8), giro) + fim
        p["aba"] = (lado, max(meio, max(L[1], D[1]) * 0.85 - 8), giro) + fim
        if R is None or k["t"] < 0.8:
            continue
        from unidades import euler, unit
        W = {}
        for q in R.parts:
            v = seis(p.get(q["n"], ()))
            M, o = rot(*v[:3]), np.array(q["piv"], float) + np.array(v[3:], float)
            if q["par"]:
                PM, PO = W[q["par"]]
                M, o = PM @ M, PO + PM @ o
            n = R.idx[q["n"]]
            if q["n"] in ("sword", "spear", "shield", "bow", "musket", "bag"):
                PM = W[q["par"]][0]
                x = (PM @ rot(0, -90, 0))[:, 0] if q["n"] != "shield" else M[:, 0]
                x = np.array((x[0], x[1], 0.0))
                x = unit(x) if np.linalg.norm(x) > 0.35 else np.array((-0.3, -0.95 if "R" in R.parts[q["par"] - 1]["n"] else 0.95, 0.0))
                h = {"shield": 1.4, "bag": 3.0}.get(q["n"], 1.2)
                y = np.array((0, 0, 1.0))
                N = np.column_stack([x, y, np.cross(x, y)])
                M = N
                p[q["n"]] = euler(PM.T @ N) + tuple(PM.T @ np.array((0, 0, h - o[2])))
                o = np.array((o[0], o[1], h))
            W[n] = (M, o)
    return a


def ajoelhar(pose, s):
    """joelho apoiado: encosta no chão sem furar, e a ponta do pé também"""
    n = "L" if s > 0 else "R"
    A, B = list(seis(pose["leg" + n])), list(seis(pose["shin" + n]))
    for _ in range(40):
        pose["leg" + n], pose["shin" + n] = tuple(A), tuple(B)
        _, sola, kn = pe(pose, s)
        low, k = min(q[2] for q in sola), kn[2] - 2.0
        if low > -0.15 and k > -0.15:
            break
        if low <= -0.15:
            B[1] += 1.2
        if k <= -0.15:
            A[1] -= 1.5
            B[1] += 1.0


def enxugar(keys, tol=0.45):
    """tira os quadros que a reta entre os vizinhos já dá (rotação em graus, posição em décimos)"""
    if any(k.get("e") for k in keys):
        return keys
    nomes = sorted(set().union(*[k["pose"] for k in keys]))
    V = np.array([[x for q in nomes for x in seis(k["pose"].get(q, ()))] for k in keys], float)
    peso = np.array([1, 1, 1, 5, 5, 5] * len(nomes))
    T = np.array([k["t"] for k in keys])
    fica = {0, len(keys) - 1} | {i for i, k in enumerate(keys) if "hide" in k}
    pilha = sorted(fica)
    trechos = list(zip(pilha, pilha[1:]))
    while trechos:
        i, j = trechos.pop()
        if j - i < 2:
            continue
        f = ((T[i + 1:j] - T[i]) / max(1e-9, T[j] - T[i]))[:, None]
        d = (np.abs(V[i + 1:j] - (V[i] + (V[j] - V[i]) * f)) * peso).max(1)
        m = int(d.argmax())
        if d[m] > tol:
            m += i + 1
            fica.add(m)
            trechos += [(i, m), (m, j)]
    return [keys[i] for i in sorted(fica)]
