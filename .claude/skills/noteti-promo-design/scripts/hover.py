"""Gửi WM_MOUSEMOVE tới (X, Y) client của app (để tắt tooltip/hover)."""
import ctypes, sys, time
from ctypes import wintypes
u = ctypes.windll.user32; u.SetProcessDPIAware()
top = u.FindWindowW(None, "noteti")
view = u.FindWindowExW(top, None, "FLUTTERVIEW", None) or top
pt = wintypes.POINT(int(sys.argv[1]), int(sys.argv[2]))
u.ClientToScreen(top, ctypes.byref(pt)); u.ScreenToClient(view, ctypes.byref(pt))
u.PostMessageW(view, 0x0200, 0, (pt.y << 16) | (pt.x & 0xFFFF))
time.sleep(1.2)
