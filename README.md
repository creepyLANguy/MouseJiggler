# Mouse Jiggler for Windows

A small Windows utility with:

- An interval slider from **3 to 59 seconds**, inclusive.
- A **Start / Stop** button.
- Minimise-to-tray and close-to-tray behaviour.
- A tray menu with Open, Start, Stop and Exit.
- No administrator privileges required.
- A single-file `MouseJiggler.exe` distribution.

## End-user experience

The end user receives only `MouseJiggler.exe` and double-clicks it. They do not
need Python, pip, an installer, administrator privileges, or an internet
connection.

The third-party runtime dependencies (`pystray` and `Pillow`) are bundled into
the executable by PyInstaller. They are unpacked into PyInstaller's temporary
runtime directory when the EXE starts; they are not installed system-wide or
written into Program Files. This is preferable to running pip on every user's
PC and means the app works offline. If a bundled component is missing or the
EXE is damaged, the app displays an error asking the user to obtain a fresh copy.

## Build the EXE

Build on a Windows machine (PyInstaller does not produce a native Windows EXE
when run on Linux or macOS).

For a one-step build of the latest `main` branch, run
`Mouse Jiggler - Update and Install.bat`. It downloads the public GitHub ZIP
archive of the latest `main` branch, extracts it into a temporary folder, and
runs `Build-Windows.bat` from that fresh copy. Git for Windows and a GitHub
account are not required; an internet connection is needed.

1. Extract this project folder.
2. Double-click `Build-Windows.bat`.
3. The builder checks for Python 3.14. If it is missing, it downloads the
   official 64-bit Python 3.14.10 installer directly from python.org, verifies
   its SHA-256 checksum, and runs it silently as a per-user installation.
   It does not open a browser, use WinGet, modify the machine-wide PATH, or
   request administrator permissions.
4. The builder creates a local `.build-venv` and installs the packaging tools
   and dependencies there. An internet connection is needed on the build
   machine to download Python (if needed) and the build packages.
5. After packaging succeeds, the builder automatically launches `MouseJiggler.exe`.
   The standalone executable is saved at:

   `dist\\MouseJiggler.exe`

6. Test the EXE on a standard Windows account that does not have Python
   installed. Copy just that EXE to the test machine.

The Python 3.14 and the build environment are needed only on the machine that
builds the application. The end-user EXE contains its own Python runtime
and third-party dependencies.

## Behaviour notes

- The first cursor movement occurs after the selected interval has elapsed.
- Each movement is 2 pixels horizontally, held for about 100 ms, then returned
  to the starting position.
- If the user moves the pointer during that brief 100 ms window, the app does
  not force it back to the old position.
- Changing the slider while running applies the new interval to the next cycle.
- Clicking the window's X or Minimise button hides it in the system tray; it does
  **not** exit the application.
- To quit, right-click the tray icon and select **Exit**.

## Dependency and permissions model

There is no runtime `pip install` step. The EXE contains its Python runtime and
all third-party Python packages. At launch, Python imports those bundled
components from the EXE's extracted temporary directory. No machine-wide
Python package installation, registry configuration, service installation,
or administrator elevation is required.

Windows may display a SmartScreen warning for an unsigned executable downloaded
from the internet. Code signing and reputation are separate from administrator
permissions and are not included in this project.
