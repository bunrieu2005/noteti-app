"""Chụp nội dung cửa sổ app Noteti (kể cả khi bị che) -> PNG.

    python promo/grab.py out.png
"""
import ctypes
import sys
from ctypes import wintypes

from PIL import Image

u = ctypes.windll.user32
g = ctypes.windll.gdi32
u.SetProcessDPIAware()

hwnd = u.FindWindowW(None, "noteti")
if not hwnd:
    sys.exit("Không thấy cửa sổ 'noteti' — app đang chạy chưa?")

r = wintypes.RECT()
u.GetClientRect(hwnd, ctypes.byref(r))
w, h = r.right, r.bottom

hdc = u.GetDC(hwnd)
mdc = g.CreateCompatibleDC(hdc)
bmp = g.CreateCompatibleBitmap(hdc, w, h)
g.SelectObject(mdc, bmp)
# PW_CLIENTONLY | PW_RENDERFULLCONTENT: lấy được cả nội dung vẽ bằng GPU.
u.PrintWindow(hwnd, mdc, 1 | 2)


class BITMAPINFOHEADER(ctypes.Structure):
    _fields_ = [("biSize", wintypes.DWORD), ("biWidth", wintypes.LONG),
                ("biHeight", wintypes.LONG), ("biPlanes", wintypes.WORD),
                ("biBitCount", wintypes.WORD), ("biCompression", wintypes.DWORD),
                ("biSizeImage", wintypes.DWORD), ("biXPelsPerMeter", wintypes.LONG),
                ("biYPelsPerMeter", wintypes.LONG), ("biClrUsed", wintypes.DWORD),
                ("biClrImportant", wintypes.DWORD)]


bi = BITMAPINFOHEADER(ctypes.sizeof(BITMAPINFOHEADER), w, -h, 1, 32, 0, 0, 0, 0, 0, 0)
buf = ctypes.create_string_buffer(w * h * 4)
g.GetDIBits(mdc, bmp, 0, h, buf, ctypes.byref(bi), 0)
img = Image.frombuffer("RGB", (w, h), buf, "raw", "BGRX", 0, 1)
img.save(sys.argv[1])

g.DeleteObject(bmp)
g.DeleteDC(mdc)
u.ReleaseDC(hwnd, hdc)
print(img.size)
