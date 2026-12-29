"""Gửi click (tọa độ client) vào cửa sổ Flutter của app noteti, không di chuột thật.
    python promo/click.py X Y
"""
import ctypes, sys, time
from ctypes import wintypes

u = ctypes.windll.user32
u.SetProcessDPIAware()
top = u.FindWindowW(None, "noteti")
view = u.FindWindowExW(top, None, "FLUTTERVIEW", None) or top
x, y = int(sys.argv[1]), int(sys.argv[2])
# Đổi tọa độ client của cửa sổ chính -> client của view.
pt = wintypes.POINT(x, y)
u.ClientToScreen(top, ctypes.byref(pt))
u.ScreenToClient(view, ctypes.byref(pt))
lp = (pt.y << 16) | (pt.x & 0xFFFF)
u.PostMessageW(view, 0x0200, 0, lp)        # WM_MOUSEMOVE
time.sleep(0.05)
u.PostMessageW(view, 0x0201, 1, lp)        # WM_LBUTTONDOWN
time.sleep(0.05)
u.PostMessageW(view, 0x0202, 0, lp)        # WM_LBUTTONUP
time.sleep(0.6)
