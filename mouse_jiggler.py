"""Mouse Jiggler - a small Windows system-tray utility.

The PyInstaller build bundles pystray and Pillow inside the executable, so the
end user does not need Python, pip, or administrator rights.
"""

from __future__ import annotations

import ctypes
import sys
import threading
import tkinter as tk
from ctypes import wintypes
from tkinter import messagebox, ttk

try:
    import pystray
    from PIL import Image, ImageDraw
except ImportError as exc:  # Helpful diagnostic if a broken/incomplete build is run.
    _root = tk.Tk()
    _root.withdraw()
    messagebox.showerror(
        "Mouse Jiggler - missing component",
        "A component bundled with Mouse Jiggler could not be loaded.\n\n"
        f"Details: {exc}\n\n"
        "Please obtain a fresh copy of MouseJiggler.exe.",
    )
    _root.destroy()
    raise SystemExit(1)


if sys.platform != "win32":
    raise SystemExit("Mouse Jiggler is a Windows-only application.")


# Windows APIs used for mouse input, cursor positioning, and power management.
class POINT(ctypes.Structure):
    _fields_ = [("x", wintypes.LONG), ("y", wintypes.LONG)]


class MOUSEINPUT(ctypes.Structure):
    _fields_ = [
        ("dx", wintypes.LONG),
        ("dy", wintypes.LONG),
        ("mouseData", wintypes.DWORD),
        ("dwFlags", wintypes.DWORD),
        ("time", wintypes.DWORD),
        # ULONG_PTR is pointer-sized on both 32-bit and 64-bit Windows.
        ("dwExtraInfo", ctypes.c_size_t),
    ]


class INPUT_UNION(ctypes.Union):
    _fields_ = [("mi", MOUSEINPUT)]


class INPUT(ctypes.Structure):
    _fields_ = [
        ("type", wintypes.DWORD),
        ("u", INPUT_UNION),
    ]


_user32 = ctypes.WinDLL("user32", use_last_error=True)
_user32.GetCursorPos.argtypes = [ctypes.POINTER(POINT)]
_user32.GetCursorPos.restype = wintypes.BOOL
_user32.SetCursorPos.argtypes = [ctypes.c_int, ctypes.c_int]
_user32.SetCursorPos.restype = wintypes.BOOL
_user32.GetSystemMetrics.argtypes = [ctypes.c_int]
_user32.GetSystemMetrics.restype = ctypes.c_int

_INPUT_MOUSE = 0
_MOUSEEVENTF_MOVE = 0x0001
_user32.SendInput.argtypes = [
    ctypes.c_uint,
    ctypes.POINTER(INPUT),
    ctypes.c_int,
]
_user32.SendInput.restype = ctypes.c_uint

_kernel32 = ctypes.WinDLL("kernel32", use_last_error=True)
_kernel32.SetThreadExecutionState.argtypes = [wintypes.DWORD]
_kernel32.SetThreadExecutionState.restype = wintypes.DWORD

_ES_CONTINUOUS = 0x80000000
_ES_SYSTEM_REQUIRED = 0x00000001
_ES_DISPLAY_REQUIRED = 0x00000002


# GetSystemMetrics indices for the complete virtual desktop (all monitors).
_SM_XVIRTUALSCREEN = 76
_SM_CXVIRTUALSCREEN = 78


def get_cursor_position() -> tuple[int, int]:
    point = POINT()
    if not _user32.GetCursorPos(ctypes.byref(point)):
        raise ctypes.WinError(ctypes.get_last_error())
    return point.x, point.y


def set_cursor_position(x: int, y: int) -> None:
    if not _user32.SetCursorPos(int(x), int(y)):
        raise ctypes.WinError(ctypes.get_last_error())


def set_keep_awake(enabled: bool) -> None:
    """Request that Windows keep the system and display awake on this thread."""
    flags = _ES_CONTINUOUS
    if enabled:
        flags |= _ES_SYSTEM_REQUIRED | _ES_DISPLAY_REQUIRED

    ctypes.set_last_error(0)
    previous_state = _kernel32.SetThreadExecutionState(flags)
    if previous_state == 0:
        raise ctypes.WinError(ctypes.get_last_error() or 1)


def send_mouse_move(dx: int, dy: int = 0) -> None:
    """Inject a relative mouse movement event into the Windows input stream."""
    event = INPUT()
    event.type = _INPUT_MOUSE
    event.u.mi = MOUSEINPUT(
        int(dx),
        int(dy),
        0,
        _MOUSEEVENTF_MOVE,
        0,
        0,
    )

    ctypes.set_last_error(0)
    sent = _user32.SendInput(
        1,
        ctypes.byref(event),
        ctypes.sizeof(INPUT),
    )
    if sent != 1:
        # UIPI and desktop restrictions do not always provide a useful last error.
        raise ctypes.WinError(ctypes.get_last_error() or 5)


def make_tray_image() -> Image.Image:
    """Create a simple mouse-pointer-style tray icon without an external file."""
    image = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    # Rounded blue tile with a white pointer and a small green movement accent.
    draw.rounded_rectangle((3, 3, 61, 61), radius=13, fill=(38, 105, 190, 255))
    draw.polygon(
        [(19, 12), (19, 47), (27, 39), (34, 53), (41, 50), (34, 36), (46, 35)],
        fill=(255, 255, 255, 255),
        outline=(15, 44, 82, 255),
    )
    draw.line((43, 13, 52, 13), fill=(117, 232, 151, 255), width=4)
    draw.line((47, 9, 47, 18), fill=(117, 232, 151, 255), width=4)
    return image


class MouseJigglerApp:
    def __init__(self, root: tk.Tk) -> None:
        self.root = root
        self.root.title("Mouse Jiggler")
        self.root.geometry("350x260")
        self.root.minsize(350, 260)
        self.root.resizable(False, False)
        self.root.protocol("WM_DELETE_WINDOW", self.hide_to_tray)
        self.root.bind("<Unmap>", self._on_unmap)

        self.interval = tk.IntVar(value=30)
        self.running = False
        self.closing = False
        self.keep_awake_active = False
        self.input_unavailable = False
        self.interval_job: str | None = None
        self.return_job: str | None = None
        self.original_position: tuple[int, int] | None = None
        self.jiggle_position: tuple[int, int] | None = None

        self._build_ui()
        self._create_tray_icon()
        self._update_status()

    def _build_ui(self) -> None:
        outer = ttk.Frame(self.root, padding=(20, 18))
        outer.pack(fill="both", expand=True)

        ttk.Label(outer, text="Mouse Jiggler", font=("Segoe UI", 16, "bold")).pack(anchor="w")
        ttk.Label(
            outer,
            text="Keep your PC awake and gently move the pointer.",
            font=("Segoe UI", 9),
        ).pack(anchor="w", pady=(2, 15))

        interval_row = ttk.Frame(outer)
        interval_row.pack(fill="x")
        ttk.Label(interval_row, text="Mouse movement interval").pack(side="left")
        self.interval_value = ttk.Label(
            interval_row, text="30 seconds", font=("Segoe UI", 9, "bold")
        )
        self.interval_value.pack(side="right")

        self.interval_scale = tk.Scale(
            outer,
            from_=3,
            to=59,
            orient="horizontal",
            resolution=1,
            showvalue=False,
            variable=self.interval,
            command=self._on_interval_changed,
            highlightthickness=0,
            bd=0,
            length=300,
        )
        self.interval_scale.pack(fill="x", pady=(0, 12))

        self.start_stop_button = ttk.Button(
            outer, text="Start", command=self.toggle_running
        )
        self.start_stop_button.pack(fill="x", ipady=5)

        self.status_label = ttk.Label(outer, text="Status: Stopped")
        self.status_label.pack(anchor="w", pady=(11, 0))

        ttk.Label(
            outer,
            text="Minimise or close this window to keep running in the tray.\nUse the tray menu → Exit to quit.",
            font=("Segoe UI", 8),
            foreground="#666666",
            justify="left",
        ).pack(anchor="w", pady=(8, 0))

    def _create_tray_icon(self) -> None:
        menu = pystray.Menu(
            pystray.MenuItem("Open Mouse Jiggler", self._tray_open, default=True),
            pystray.MenuItem("Start", self._tray_start),
            pystray.MenuItem("Stop", self._tray_stop),
            pystray.Menu.SEPARATOR,
            pystray.MenuItem("Exit", self._tray_exit),
        )
        self.tray_icon = pystray.Icon(
            "MouseJiggler",
            make_tray_image(),
            "Mouse Jiggler - Stopped",
            menu=menu,
        )

        def run_tray() -> None:
            try:
                self.tray_icon.run()
            except Exception as exc:  # Keep UI alive and explain the tray failure.
                if not self.closing:
                    self._call_ui(lambda: self._tray_failed(exc))

        self.tray_thread = threading.Thread(
            target=run_tray, name="MouseJigglerTray", daemon=True
        )
        self.tray_thread.start()

    def _call_ui(self, callback) -> None:
        if self.closing:
            return
        try:
            self.root.after(0, callback)
        except tk.TclError:
            pass

    def _tray_failed(self, error: Exception) -> None:
        self.status_label.configure(text="Status: System tray unavailable")
        messagebox.showerror(
            "Mouse Jiggler",
            "The system-tray icon could not be created. Keep the window open.\n\n"
            f"Details: {error}",
            parent=self.root,
        )

    # Tray callbacks run on the tray thread; dispatch all Tk operations to Tk's thread.
    def _tray_open(self, _icon, _item) -> None:
        self._call_ui(self.show_window)

    def _tray_start(self, _icon, _item) -> None:
        self._call_ui(self.start)

    def _tray_stop(self, _icon, _item) -> None:
        self._call_ui(self.stop)

    def _tray_exit(self, _icon, _item) -> None:
        self._call_ui(self.exit_app)

    def _on_unmap(self, event) -> None:
        # A user clicking the normal Windows minimise button should hide the window.
        if event.widget is self.root and self.root.state() == "iconic":
            self.root.after_idle(self.root.withdraw)

    def hide_to_tray(self) -> None:
        if not self.closing:
            self.root.withdraw()

    def show_window(self) -> None:
        if self.closing:
            return
        self.root.deiconify()
        self.root.state("normal")
        self.root.lift()
        self.root.focus_force()

    def _on_interval_changed(self, _value: str) -> None:
        seconds = self.interval.get()
        self.interval_value.configure(text=f"{seconds} seconds")
        if self.running and self.return_job is None:
            self._schedule_next_jiggle()
        elif self.running:
            # The new interval will be used immediately after the cursor is returned.
            pass
        self._update_status()
        self._update_tray_title()

    def toggle_running(self) -> None:
        if self.running:
            self.stop()
        else:
            self.start()

    def start(self) -> None:
        if self.running or self.closing:
            return

        # Apply the Windows power request immediately, rather than waiting
        # for the first timed mouse movement.
        try:
            set_keep_awake(True)
        except OSError as exc:
            messagebox.showerror(
                "Mouse Jiggler",
                f"Windows could not enable keep-awake mode.\n\nDetails: {exc}",
                parent=self.root,
            )
            return

        self.keep_awake_active = True
        self.input_unavailable = False
        self.running = True
        self.start_stop_button.configure(text="Stop")
        self._update_status()
        self._update_tray_title()
        # Reset the interactive idle timer immediately; subsequent movements
        # are scheduled after the selected interval.
        self._jiggle()

    def stop(self) -> None:
        if not self.running and not self.keep_awake_active:
            return

        self.running = False
        self._cancel_job("interval_job")
        if self.return_job is not None:
            self._cancel_job("return_job")
            self._return_cursor_if_unchanged()

        release_error = None
        if self.keep_awake_active:
            try:
                set_keep_awake(False)
                self.keep_awake_active = False
            except OSError as exc:
                release_error = exc

        self.start_stop_button.configure(text="Start")
        self._update_status()
        self._update_tray_title()

        if release_error is not None:
            messagebox.showerror(
                "Mouse Jiggler",
                "Windows could not release the keep-awake request.\n\n"
                f"Details: {release_error}",
                parent=self.root,
            )

    def _cancel_job(self, attribute: str) -> None:
        job = getattr(self, attribute)
        if job is not None:
            try:
                self.root.after_cancel(job)
            except tk.TclError:
                pass
            setattr(self, attribute, None)

    def _schedule_next_jiggle(self) -> None:
        self._cancel_job("interval_job")
        if self.running:
            self.interval_job = self.root.after(self.interval.get() * 1000, self._jiggle)

    def _jiggle(self) -> None:
        self.interval_job = None
        if not self.running:
            return

        try:
            x, y = get_cursor_position()
            left = _user32.GetSystemMetrics(_SM_XVIRTUALSCREEN)
            width = _user32.GetSystemMetrics(_SM_CXVIRTUALSCREEN)
            right = left + max(width, 1) - 1

            # Inject a small relative movement event. Unlike SetCursorPos alone,
            # SendInput places mouse input into the Windows input stream.
            if x + 2 <= right:
                dx = 2
            elif x - 2 >= left:
                dx = -2
            else:
                self._schedule_next_jiggle()
                return

            send_mouse_move(dx)
            new_position = get_cursor_position()
            self.input_unavailable = False
            self._update_status()
            self._update_tray_title()

            # If Windows clipped the movement at a screen edge, the input event
            # was still submitted; simply wait until the next interval.
            if new_position == (x, y):
                self._schedule_next_jiggle()
                return

            self.original_position = (x, y)
            self.jiggle_position = new_position
            # Return the pointer briefly later, unless the user moves it first.
            self.return_job = self.root.after(100, self._return_cursor)

        except OSError:
            # The secure lock desktop or a higher-integrity process can reject
            # injected input. Keep the power request active and retry later.
            self.input_unavailable = True
            self._update_status()
            self._update_tray_title()
            self._schedule_next_jiggle()

        except Exception as exc:
            self.stop()
            messagebox.showerror(
                "Mouse Jiggler",
                f"An unexpected error occurred while moving the mouse.\n\nDetails: {exc}",
                parent=self.root,
            )

    def _return_cursor_if_unchanged(self) -> None:
        if self.original_position is None or self.jiggle_position is None:
            return
        try:
            # Do not overwrite genuine user movement made during the 100 ms interval.
            if get_cursor_position() == self.jiggle_position:
                set_cursor_position(*self.original_position)
        except Exception:
            pass
        self.original_position = None
        self.jiggle_position = None

    def _return_cursor(self) -> None:
        self.return_job = None
        self._return_cursor_if_unchanged()
        if self.running:
            self._schedule_next_jiggle()

    def _update_status(self) -> None:
        if not self.running:
            self.status_label.configure(text="Status: Stopped")
        elif self.input_unavailable:
            self.status_label.configure(
                text="Status: Keep Awake (mouse input retrying)"
            )
        else:
            self.status_label.configure(
                text=f"Status: Keep Awake · mouse every {self.interval.get()}s"
            )

    def _update_tray_title(self) -> None:
        try:
            if not self.running:
                state = "Stopped"
            elif self.input_unavailable:
                state = "Keep Awake (mouse retrying)"
            else:
                state = f"Keep Awake ({self.interval.get()}s)"
            self.tray_icon.title = f"Mouse Jiggler - {state}"
        except Exception:
            pass

    def exit_app(self) -> None:
        if self.closing:
            return
        self.closing = True
        self.running = False

        # Release the request on the same Tk thread that enabled it.
        if self.keep_awake_active:
            try:
                set_keep_awake(False)
            except OSError:
                pass
            self.keep_awake_active = False

        for attribute in ("interval_job", "return_job"):
            job = getattr(self, attribute)
            if job is not None:
                try:
                    self.root.after_cancel(job)
                except tk.TclError:
                    pass
                setattr(self, attribute, None)
        self._return_cursor_if_unchanged()
        try:
            self.tray_icon.stop()
        except Exception:
            pass
        self.root.destroy()


def main() -> None:
    root = tk.Tk()
    # Use a modern-looking native Windows theme when available.
    try:
        ttk.Style(root).theme_use("vista")
    except tk.TclError:
        pass
    MouseJigglerApp(root)
    root.mainloop()


if __name__ == "__main__":
    main()
