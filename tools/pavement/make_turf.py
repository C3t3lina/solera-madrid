"""Crea la textura de hierba vista desde arriba. Todo sale de este código.
Uso: python3 tools/pavement/make_turf.py assets/textures/turf"""
import sys
import cv2
import numpy as np

N = 2048           # 2,5 m de suelo
rng = np.random.default_rng(1492)
color = np.full((N, N, 3), (26, 44, 46), np.uint8)      # tierra a la sombra (BGR)
height = np.zeros((N, N), np.uint8)
COUNT = 90000
for i in range(COUNT):
    depth = i / COUNT                                    # las últimas briznas quedan encima
    x, y = rng.uniform(0, N, 2)
    turn = rng.uniform(0, 2 * np.pi)
    long = rng.uniform(16, 46)
    bend = rng.uniform(-0.6, 0.6)
    light = 0.45 + 0.55 * depth + rng.normal(0, 0.09)
    dry = rng.random() < 0.10
    base = np.array((70, 158, 158) if dry else (48 + rng.uniform(-8, 10), 138 + rng.uniform(-14, 14), 100 + rng.uniform(-18, 22)))
    tone = tuple(float(v) for v in np.clip(base * light, 0, 255))
    mid = (x + np.cos(turn) * long * 0.5, y + np.sin(turn) * long * 0.5)
    tip = (mid[0] + np.cos(turn + bend) * long * 0.5, mid[1] + np.sin(turn + bend) * long * 0.5)
    pts = np.array([(x, y), mid, tip])
    # Las que se salen por un borde se repiten por el otro, para que case.
    for ox in {0, N if pts[:, 0].min() < 4 else 0, -N if pts[:, 0].max() > N - 4 else 0}:
        for oy in {0, N if pts[:, 1].min() < 4 else 0, -N if pts[:, 1].max() > N - 4 else 0}:
            p = ((pts + (ox, oy)) * 16).astype(np.int32).reshape(-1, 1, 2)
            cv2.polylines(color, [p], False, tone, 3, cv2.LINE_AA, 4)
            cv2.polylines(height, [p], False, int(70 + 180 * depth), 3, cv2.LINE_AA, 4)
cv2.imwrite(sys.argv[1] + "/color.jpg", color, [cv2.IMWRITE_JPEG_QUALITY, 90])
h = cv2.GaussianBlur(height, (0, 0), 1.0).astype(np.float32) / 255.0 * 3.0
dx = np.roll(h, -1, 1) - np.roll(h, 1, 1)
dy = np.roll(h, -1, 0) - np.roll(h, 1, 0)
size = np.sqrt(dx * dx + dy * dy + 1.0)
normal = np.dstack([1.0 / size, dy / size, -dx / size]) * 0.5 + 0.5
cv2.imwrite(sys.argv[1] + "/normal.jpg", (normal * 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 90])
