"""Cut T's Meshy turnaround frames into side / back views (background removed, cropped).

python3 tools/forma/rider/cut_views.py VIDEO.mp4 OUT_DIR
T (2026-12-09): a screen recording of T's Meshy model turning (no free download).
Views: right side (she faces screen-right), back, left side (she faces screen-left).
Background = the viewer's dark low-saturation gradient: flood fill from the edges over
smooth dark grey (a step limit keeps the near-black outfit). The UI bars are cropped off.
"""
import os, subprocess, sys
from collections import deque
import numpy as np
from PIL import Image, ImageFilter

VIEWS = {"right": 7.5, "back": 17.0, "left": 21.9}     # seconds into T's video (picked by eye)
CROP = (0.0, 0.21, 1.0, 0.80)                        # the model area, inside the app's UI bars

def frame(video, t, out):
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-ss", str(t), "-i", video, "-frames:v", "1", out], check=True)

def cut(path, step=7):
    im = Image.open(path).convert("RGB")
    w, h = im.size
    im = im.crop((int(CROP[0] * w), int(CROP[1] * h), int(CROP[2] * w), int(CROP[3] * h)))
    a = np.asarray(im).astype(int); hh, ww, _ = a.shape
    # background = close to this ROW's colour at the frame edges (the viewer's gradient); the
    # near-black outfit is darker than the gradient, so it stays (a plain "dark" test ate it)
    rowbg = (a[:, :8].mean(1) + a[:, -8:].mean(1)) * 0.5
    bgish = np.abs(a - rowbg[:, None, :]).max(2) < 11
    seen = np.zeros((hh, ww), bool); q = deque()
    for x in range(ww):
        for y in (0, hh - 1):
            if bgish[y, x]: seen[y, x] = True; q.append((y, x))
    for y in range(hh):
        for x in (0, ww - 1):
            if bgish[y, x] and not seen[y, x]: seen[y, x] = True; q.append((y, x))
    while q:
        y, x = q.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < hh and 0 <= nx < ww and not seen[ny, nx] and bgish[ny, nx] and abs(a[ny, nx] - a[y, x]).max() <= step:
                seen[ny, nx] = True; q.append((ny, nx))
    # pass 2: the viewer's dark SPOTLIGHT HALO around the model: grow the background over
    # smooth dark grey from pass 1 (step <= 4 per pixel: the outfit's black has a hard edge)
    mx = a.max(2); sat = mx - a.min(2)
    halo = (sat < 30) & (mx < 75) & (mx >= 30)   # the halo is LIGHTER than the frame edge (43-50 vs 34-39); the outfit black is under 30
    q = deque(zip(*np.where(seen)))
    while q:
        y, x = q.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < hh and 0 <= nx < ww and not seen[ny, nx] and halo[ny, nx] and abs(a[ny, nx] - a[y, x]).max() <= 4:
                seen[ny, nx] = True; q.append((ny, nx))
    fg = ~seen
    # keep the largest blob
    lab = np.zeros((hh, ww), np.int32); n = 0; best = (0, 0)
    for sy, sx in zip(*np.where(fg)):
        if lab[sy, sx]: continue
        n += 1; lab[sy, sx] = n; qq = deque([(sy, sx)]); c = 0
        while qq:
            y, x = qq.popleft(); c += 1
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                ny, nx = y + dy, x + dx
                if 0 <= ny < hh and 0 <= nx < ww and fg[ny, nx] and not lab[ny, nx]:
                    lab[ny, nx] = n; qq.append((ny, nx))
        if c > best[0]: best = (c, n)
    sizes = np.bincount(lab.ravel())
    fg = np.isin(lab, [i for i in range(1, n + 1) if sizes[i] > best[0] * 0.01])   # keep big parts (a dark band can split the body)
    al = np.asarray(Image.fromarray((fg * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(3)))
    ys, xs = np.where(al > 0)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    return Image.fromarray(np.dstack([a.astype(np.uint8), al])[y0:y1, x0:x1], "RGBA")

if __name__ == "__main__":
    video, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    for name, t in VIEWS.items():
        raw = os.path.join(out, "_raw_%s.png" % name)
        frame(video, t, raw)
        c = cut(raw); c.save(os.path.join(out, "view_%s.png" % name)); os.remove(raw)
        print(name, c.size)
