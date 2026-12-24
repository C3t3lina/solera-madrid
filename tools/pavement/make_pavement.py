"""Crea las texturas de la acera y del bordillo. Todo sale de este código: no usa fotos ni material de nadie.
Uso: python3 tools/pavement/make_pavement.py assets/textures/pavement"""
import sys
import cv2
import numpy as np

N = 2048          # 3,2 m de acera
TILES = 8         # losas de 40 cm
rng = np.random.default_rng(7945)


def noise(size, cells):
    """Ruido suave que casa por los bordes."""
    grid = rng.random((cells, cells), dtype=np.float32)
    grid = np.pad(grid, 3, mode="wrap")
    step = size / cells
    big = cv2.resize(grid, None, fx=step, fy=step, interpolation=cv2.INTER_CUBIC)
    off = int(3 * step)
    return big[off:off + size, off:off + size]


def normals(height, strength):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    size = np.sqrt(dx * dx + dy * dy + 1.0)
    return np.dstack([1.0 / size, dy / size, -dx / size]) * 0.5 + 0.5   # BGR, eje Y hacia arriba


def save(path, img):
    cv2.imwrite(path, np.clip(img * 255.0, 0, 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 92])


def slabs(out):
    tile = N // TILES
    y, x = np.mgrid[0:N, 0:N]
    row = y // tile
    sx = (x + (row % 2) * (tile // 2)) % N       # a matajunta
    col = sx // tile
    ex = np.minimum(sx % tile, tile - 1 - sx % tile)
    ey = np.minimum(y % tile, tile - 1 - y % tile)
    edge = np.minimum(ex, ey).astype(np.float32)
    joint = np.clip(1.0 - (edge - 1.5) / 2.0, 0, 1)
    bevel = np.clip(edge / 9.0, 0, 1)
    tone = rng.normal(0, 1, (TILES, TILES)).astype(np.float32)[row, col]
    warm = rng.normal(0, 1, (TILES, TILES)).astype(np.float32)[row, col]
    fine = rng.random((N, N), dtype=np.float32)
    grain = cv2.GaussianBlur(fine, (0, 0), 1.2, borderType=cv2.BORDER_REFLECT)
    grain = (grain - grain.mean()) / grain.std()
    cloud = noise(N, 6) * 0.6 + noise(N, 20) * 0.4
    macro = noise(N, 4) * 0.55 + noise(N, 9) * 0.3 + noise(N, 24) * 0.15
    shade = 0.56 + tone * 0.022 + grain * 0.022 + (cloud - 0.5) * 0.10
    shade -= np.exp(-edge / 14.0) * 0.05         # suciedad pegada a la junta
    for _ in range(26):                          # chicles y manchas viejas
        cx, cy, r = rng.integers(40, N - 40), rng.integers(40, N - 40), rng.uniform(3, 9)
        d = np.hypot(x[cy-40:cy+40, cx-40:cx+40] - cx, y[cy-40:cy+40, cx-40:cx+40] - cy)
        shade[cy-40:cy+40, cx-40:cx+40] -= np.clip((r - d) / 2.0, 0, 1) * 0.10
    shade = shade * (1 - joint) + 0.33 * joint
    color = np.dstack([shade * (0.925 - warm * 0.008), shade * 0.975, shade * (1.0 + warm * 0.008)])
    save(out + "/color.jpg", color)
    height = bevel * 3.0 + grain * 0.10 + tone * 0.25 * bevel - joint * 1.5
    save(out + "/normal.jpg", normals(height, 0.55))
    rough = np.clip(0.84 + grain * 0.02 + joint * 0.12 - (cloud - 0.5) * 0.12, 0, 1)
    ao = 1.0 - joint * 0.55
    save(out + "/orm.jpg", np.dstack([macro, rough, ao]))


def kerb(out):
    n = 1024                                    # un metro de bordillo de granito
    speck = cv2.GaussianBlur(rng.random((n, n), dtype=np.float32), (0, 0), 1.5)
    speck = (speck - speck.mean()) / speck.std()
    black = cv2.GaussianBlur(rng.random((n, n), dtype=np.float32), (0, 0), 2.2)
    black = np.clip((black - black.mean()) / black.std() - 1.2, 0, 1)
    cloud = noise(n, 5)
    x = np.tile(np.arange(n), (n, 1))
    edge = np.minimum(x, n - 1 - x).astype(np.float32)
    joint = np.clip(1.0 - (edge - 3.0) / 3.0, 0, 1)
    shade = 0.66 + speck * 0.035 - black * 0.22 + (cloud - 0.5) * 0.10
    shade = shade * (1 - joint) + 0.28 * joint
    save(out + "/kerb.jpg", np.dstack([shade * 0.97, shade * 0.985, shade]))


slabs(sys.argv[1])
kerb(sys.argv[1])
