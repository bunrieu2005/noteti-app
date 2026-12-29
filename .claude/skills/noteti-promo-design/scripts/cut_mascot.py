"""Tách mascot ra khỏi ảnh đại diện -> PNG nền trong suốt."""
import sys
from collections import deque
from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
im = Image.open(src).convert("RGBA").crop((250, 290, 800, 675))
w, h = im.size
px = im.load()
bg = (255, 243, 238)

def near(c, tol=26):
    return all(abs(c[i] - bg[i]) <= tol for i in range(3))

seen = [[False] * h for _ in range(w)]
q = deque([(x, y) for x in range(w) for y in (0, h - 1)] + [(x, y) for y in range(h) for x in (0, w - 1)])
while q:
    x, y = q.popleft()
    if x < 0 or y < 0 or x >= w or y >= h or seen[x][y]:
        continue
    seen[x][y] = True
    if not near(px[x, y]):
        continue
    px[x, y] = (0, 0, 0, 0)
    q.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))

im = im.crop(im.getbbox())
im.save(dst)
print(im.size)
