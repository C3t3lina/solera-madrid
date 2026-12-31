#!/usr/bin/env python3
"""Ruido repetible para el cielo. R: masas de nube, G: volutas, B: detalle, A: hebras altas. Sin fuentes ajenas."""
import numpy as np
from PIL import Image

N = 512
rng = np.random.default_rng(27)
yy, xx = np.mgrid[0:N, 0:N] / N


def perlin(cells, stretch=1):
    cx, cy = cells, cells * stretch
    angle = rng.random((cy, cx)) * 2 * np.pi
    gx, gy = np.cos(angle), np.sin(angle)
    x, y = xx * cx, yy * cy
    i, j = np.floor(x).astype(int), np.floor(y).astype(int)
    u, v = x - i, y - j

    def dot(a, b):
        return gx[(j + b) % cy, (i + a) % cx] * (u - a) + gy[(j + b) % cy, (i + a) % cx] * (v - b)

    s, t = u**3 * (u * (u * 6 - 15) + 10), v**3 * (v * (v * 6 - 15) + 10)
    top = dot(0, 0) * (1 - s) + dot(1, 0) * s
    low = dot(0, 1) * (1 - s) + dot(1, 1) * s
    return top * (1 - t) + low * t


def worley(cells):
    pts = rng.random((cells, cells, 2))
    x, y = xx * cells, yy * cells
    i, j = np.floor(x).astype(int), np.floor(y).astype(int)
    best = np.full((N, N), 9.0)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            p = pts[(j + b) % cells, (i + a) % cells]
            best = np.minimum(best, np.hypot(i + a + p[..., 0] - x, j + b + p[..., 1] - y))
    return 1 - np.clip(best, 0, 1)


def fbm(make, cells, octaves, **extra):
    return sum(make(cells * 2**k, **extra) * 0.5**k for k in range(octaves))


def level(a):
    """Reparte los valores por igual: así «cobertura 0,4» tapa el 40 % del cielo."""
    order = a.ravel().argsort().argsort().reshape(a.shape)
    return order / (a.size - 1)


mass = level(fbm(perlin, 4, 6) + 0.35 * fbm(worley, 6, 3))
puffs = level(fbm(worley, 8, 4))
fine = level(fbm(worley, 24, 3) + 0.4 * fbm(perlin, 32, 3))
wisps = level(fbm(perlin, 3, 6, stretch=5))
out = np.stack([mass, puffs, fine, wisps], -1)
Image.fromarray((out * 255).astype(np.uint8), "RGBA").save("assets/textures/sky/ruido.png", optimize=True)
