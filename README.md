                    _                       __
                  /   \                  /      \
                 '      \              /          \
                |       |Oo          o|            |
                `    \  |OOOo......oOO|   /        |
                 `    \\OOOOOOOOOOOOOOO\//        /
                   \ _o\OOOOOOOOOOOOOOOO//. ___ /
               ______OOOOOOOOOOOOOOOOOOOOOOOo.___
                --- OO'* `OOOOOOOOOO'*  `OOOOO--
                    OO.   OOOOOOOOO'    .OOOOO o
                    `OOOooOOOOOOOOOooooOOOOOO'OOOo
                  .OO "OOOOOOOOOOOOOOOOOOOO"OOOOOOOo
              __ OOOOOO`OOOOOOOOOOOOOOOO"OOOOOOOOOOOOo
             ___OOOOOOOO_"OOOOOOOOOOO"_OOOOOOOOOOOOOOOO
               OOOOO^OOOO0`(____)/"OOOOOOOOOOOOO^OOOOOO
               OOOOO OO000/000000\000000OOOOOOOO OOOOOO
               OOOOO O0000000000000000 ppppoooooOOOOOO
               `OOOOO 0000000000000000 QQQQ "OOOOOOO"
                o"OOOO 000000000000000oooooOOoooooooO'
                OOo"OOOO.00000000000000000000OOOOOOOO'
               OOOOOO QQQQ 0000000000000000000OOOOOOO
              OOOOOO00eeee00000000000000000000OOOOOOOO.
             OOOOOOOO000000000000000000000000OOOOOOOOOO
             OOOOOOOOO00000000000000000000000OOOOOOOOOO
             `OOOOOOOOO000000000000000000000OOOOOOOOOOO
               "OOOOOOOO0000000000000000000OOOOOOOOOOO'
                 "OOOOOOO00000000000000000OOOOOOOOOO"
      .ooooOOOOOOOo"OOOOOOO000000000000OOOOOOOOOOO"
    .OOO"""""""""".oOOOOOOOOOOOOOOOOOOOOOOOOOOOOo
    OOO         QQQQO"'                     `"QQQQ
    OOO
    `OOo.
      `"OOOOOOOOOOOOoooooooo.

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
5. When it completes, find the standalone executable at:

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
