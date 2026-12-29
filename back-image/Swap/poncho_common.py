"""Small shared helpers for the Enkydu Holliday back-image kit.

ROOT is the kit folder (the folder that holds Swap, Tools and Back Image).
"""
import os
import re
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SWAP = Path(__file__).resolve().parent

FALLBACK_ADDONS = [
    r"C:\Program Files (x86)\Steam\steamapps\common\Deadlock\game\citadel\addons",
    r"C:\Program Files\Steam\steamapps\common\Deadlock\game\citadel\addons",
    r"C:\SteamLibrary\steamapps\common\Deadlock\game\citadel\addons",
    r"D:\Steam\steamapps\common\Deadlock\game\citadel\addons",
    r"D:\SteamLibrary\steamapps\common\Deadlock\game\citadel\addons",
    r"E:\Steam\steamapps\common\Deadlock\game\citadel\addons",
    r"E:\SteamLibrary\steamapps\common\Deadlock\game\citadel\addons",
    r"F:\SteamLibrary\steamapps\common\Deadlock\game\citadel\addons",
]


def _steam_roots():
    """Steam install folders from the Windows registry and libraryfolders.vdf."""
    roots = []
    try:
        import winreg
    except ImportError:
        return roots
    sources = [
        (winreg.HKEY_CURRENT_USER, r"Software\Valve\Steam", "SteamPath"),
        (winreg.HKEY_LOCAL_MACHINE, r"SOFTWARE\WOW6432Node\Valve\Steam", "InstallPath"),
        (winreg.HKEY_LOCAL_MACHINE, r"SOFTWARE\Valve\Steam", "InstallPath"),
    ]
    for hive, sub, name in sources:
        try:
            with winreg.OpenKey(hive, sub) as key:
                val, _ = winreg.QueryValueEx(key, name)
        except OSError:
            continue
        root = str(val).replace("/", "\\").rstrip("\\")
        if root and root not in roots:
            roots.append(root)
    extra = []
    for root in list(roots):
        vdf = Path(root) / "steamapps" / "libraryfolders.vdf"
        try:
            text = vdf.read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue
        for m in re.finditer(r'"path"\s+"([^"]+)"', text):
            lib = m.group(1).replace("\\\\", "\\").rstrip("\\")
            if lib and lib not in roots and lib not in extra:
                extra.append(lib)
    return roots + extra


def find_addons_dirs():
    out = []
    for root in _steam_roots():
        out.append(str(Path(root) / "steamapps" / "common" / "Deadlock" / "game" / "citadel" / "addons"))
    out.extend(FALLBACK_ADDONS)
    seen, res = set(), []
    for p in out:
        key = p.lower()
        if key not in seen:
            seen.add(key)
            res.append(Path(p))
    return res


def addons_dir():
    """The Deadlock addons folder (PONCHO_ADDONS_DIR overrides the search)."""
    env = os.environ.get("PONCHO_ADDONS_DIR")
    if env:
        return Path(env)
    cands = [p for p in find_addons_dirs() if p.is_dir()]
    for p in cands:
        if (p / "pak14_dir.vpk").is_file():
            return p
    if cands:
        return cands[0]
    raise SystemExit(
        "Deadlock addons folder not found. Install Deadlock (and this mod) first, or set "
        "PONCHO_ADDONS_DIR to ...\\Deadlock\\game\\citadel\\addons."
    )


def documents_dir():
    """The user's Documents folder (follows OneDrive redirection on Windows)."""
    if os.name == "nt":
        try:
            import ctypes
            buf = ctypes.create_unicode_buffer(260)
            if ctypes.windll.shell32.SHGetFolderPathW(None, 5, None, 0, buf) == 0 and buf.value:
                return Path(buf.value)
        except Exception:
            pass
    return Path.home() / "Documents"


def mod_install_paks():
    """Install\\pak14_dir.vpk copies to keep in step, when they exist.

    - ROOT\\Install\\pak14_dir.vpk (the author's mod folder layout)
    - <Documents>\\Deadlock Mods\\Enkydu Holliday\\Install\\pak14_dir.vpk (the installer layout;
      PONCHO_MODS_DIR overrides the folder)
    """
    out = []
    env = os.environ.get("PONCHO_MODS_DIR")
    folder = Path(env) if env else (documents_dir() / "Deadlock Mods" / "Enkydu Holliday")
    cands = [ROOT / "Install" / "pak14_dir.vpk", folder / "Install" / "pak14_dir.vpk"]
    seen = set()
    for c in cands:
        if c.is_file():
            key = str(c.resolve()).lower()
            if key not in seen:
                seen.add(key)
                out.append(c)
    return out


def require_writable(path, hint="Close Deadlock and try again."):
    try:
        with open(path, "r+b"):
            pass
    except PermissionError:
        raise SystemExit(f"{Path(path).name} is locked. {hint}")


def replace_copy(src, dst, suffix=".tmp"):
    tmp = dst.with_name(dst.name + suffix)
    shutil.copy2(src, tmp)
    os.replace(tmp, dst)
