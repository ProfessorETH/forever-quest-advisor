"""Windows installer for the optional Forever Quest Advisor HD map."""

import ctypes
import os
import queue
import re
import subprocess
import sys
import tempfile
import threading
import tkinter as tk
import winreg
from pathlib import Path
from tkinter import filedialog, ttk

from generate import ADDON, LOCALES, generate


def find_root(path):
    path = Path(path).expanduser().resolve()
    for candidate in (path, *path.parents):
        if ((candidate / ".build.info").is_file() and (candidate / "Data" / "data").is_dir()
                and (candidate / "_forever_" / "Wow.exe").is_file()):
            return candidate


def registry_paths():
    for hive in (winreg.HKEY_CURRENT_USER, winreg.HKEY_LOCAL_MACHINE):
        for view in (winreg.KEY_WOW64_32KEY, winreg.KEY_WOW64_64KEY):
            for key, name in (
                (r"SOFTWARE\Blizzard Entertainment\World of Warcraft", "InstallPath"),
                (r"SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\World of Warcraft", "InstallLocation"),
            ):
                try:
                    with winreg.OpenKey(hive, key, access=winreg.KEY_READ | view) as entry:
                        value = winreg.QueryValueEx(entry, name)[0]
                        if value:
                            yield os.path.expandvars(value)
                except OSError:
                    continue


def detect_games():
    paths = [Path(sys.argv[0]).resolve().parent, *registry_paths()]
    for name in ("ProgramFiles", "ProgramFiles(x86)", "ProgramW6432"):
        if os.environ.get(name):
            paths.append(Path(os.environ[name]) / "World of Warcraft")
    mask = ctypes.windll.kernel32.GetLogicalDrives()
    for index in range(26):
        if not (mask & (1 << index)):
            continue
        drive = f"{chr(65 + index)}:\\"
        if ctypes.windll.kernel32.GetDriveTypeW(drive) != 3:
            continue
        for folder in ("", "Games", "Battle.net", "Blizzard", "Program Files", "Program Files (x86)"):
            paths.append(Path(drive) / folder / "World of Warcraft")
    roots = {}
    for path in paths:
        try:
            root = find_root(path)
        except OSError:
            continue
        if root:
            roots[os.path.normcase(str(root))] = root
    return list(roots.values())


def installed_locale(game):
    config = game / "_forever_" / "WTF" / "Config.wtf"
    if config.is_file():
        match = re.search(r'^SET textLocale "([a-zA-Z]+)"', config.read_text(encoding="utf-8", errors="replace"), re.M)
        if match and match[1] in LOCALES:
            return match[1]
    rows = (game / ".build.info").read_text(encoding="utf-8-sig").splitlines()
    fields = [name.split("!")[0] for name in rows[0].split("|")]
    product, active, tags = (fields.index(name) if name in fields else -1 for name in ("Product", "Active", "Tags"))
    if min(product, active, tags) >= 0:
        for line in rows[1:]:
            values = line.split("|")
            if len(values) <= max(product, active, tags) or values[active] != "1":
                continue
            if values[product] in ("wowf", "wow_classic_beta"):
                match = re.search(r"\b([a-z]{2}[A-Z]{2})\s+text\b", values[tags])
                if match and match[1] in LOCALES:
                    return match[1]
    return "enUS"


class Installer:
    def __init__(self, root):
        self.root = root
        self.messages = queue.Queue()
        self.busy = False
        self.russian = ctypes.windll.kernel32.GetUserDefaultUILanguage() & 0x3FF == 0x19
        root.title("Forever Quest Advisor HD")
        root.geometry("530x224")
        root.resizable(False, False)
        root.protocol("WM_DELETE_WINDOW", self.close)
        panel = ttk.Frame(root, padding=20)
        panel.pack(fill="both", expand=True)
        ttk.Label(panel, text=self.t("HD-карта для WoW Forever", "HD map for WoW Forever"),
                  font=("Segoe UI", 16, "bold")).pack(anchor="w")
        self.path = ttk.Combobox(panel, state="readonly")
        self.path.pack(fill="x", pady=(12, 6))
        self.status = tk.StringVar(value=self.t("Ищу установленную игру…", "Looking for the game…"))
        ttk.Label(panel, textvariable=self.status, wraplength=480).pack(anchor="w")
        self.progress = ttk.Progressbar(panel, mode="indeterminate")
        self.progress.pack(fill="x", pady=8)
        buttons = ttk.Frame(panel)
        buttons.pack(fill="x", pady=4)
        self.browse = ttk.Button(buttons, text=self.t("Выбрать папку", "Choose folder"), command=self.choose)
        self.browse.pack(side="left")
        self.install = ttk.Button(buttons, text=self.t("Установить HD", "Install HD"), command=self.start, state="disabled")
        self.install.pack(side="right")
        root.after(100, self.detect)
        root.after(80, self.poll)

    def t(self, ru, en):
        return ru if self.russian else en

    def detect(self):
        if len(sys.argv) > 1:
            game = find_root(sys.argv[1])
            if game:
                self.use_games([game])
                return
        self.use_games(detect_games())

    def use_games(self, games):
        self.path["values"] = [str(game) for game in games]
        if not games:
            self.status.set(self.t("Выбери папку World of Warcraft или _forever_.",
                                   "Select the World of Warcraft or _forever_ folder."))
            return
        self.path.current(0)
        self.install.config(state="normal")
        if len(games) == 1:
            self.start()
        else:
            self.status.set(self.t("Выбери установку WoW Forever.", "Choose a WoW Forever installation."))

    def choose(self):
        selected = filedialog.askdirectory(parent=self.root)
        if not selected:
            return
        game = find_root(selected)
        if game:
            self.use_games([game])
        else:
            self.status.set(self.t("В этой папке нет WoW Forever.", "WoW Forever was not found in this folder."))

    def start(self):
        if self.busy or not self.path.get():
            return
        game = Path(self.path.get())
        output = game / "_forever_" / "Interface" / "AddOns" / ADDON
        self.busy = True
        for control in (self.path, self.browse, self.install):
            control.config(state="disabled")
        self.status.set(self.t("Читаю файлы игры. Это может занять несколько минут…",
                               "Reading game files. This can take a few minutes…"))
        self.progress.config(mode="indeterminate")
        self.progress.start(14)

        def worker():
            try:
                output.parent.mkdir(parents=True, exist_ok=True)
                with tempfile.TemporaryFile(dir=output.parent):
                    pass
                done, total = generate(game, output, installed_locale(game),
                                       lambda count, size: self.messages.put(("progress", (count, size))))
                self.messages.put(("done", (done, total)))
            except PermissionError as error:
                self.messages.put(("permission", str(error)))
            except Exception as error:
                self.messages.put(("error", str(error)))

        threading.Thread(target=worker, daemon=True).start()

    def elevate(self):
        if getattr(sys, "frozen", False):
            exe = sys.executable
            args = [self.path.get()]
        else:
            exe = sys.executable
            args = [str(Path(__file__).resolve()), self.path.get()]
        code = ctypes.windll.shell32.ShellExecuteW(None, "runas", exe, subprocess.list2cmdline(args), None, 1)
        if code > 32:
            self.root.destroy()
        else:
            self.status.set(self.t("Windows не выдала разрешение на запись.", "Windows did not grant write access."))

    def poll(self):
        while not self.messages.empty():
            state, message = self.messages.get_nowait()
            self.progress.stop()
            if state == "progress":
                done, total = message
                self.progress.config(mode="determinate", value=done, maximum=total)
                self.status.set(self.t(f"Готовлю текстуры… {done} из {total}", f"Preparing textures… {done} of {total}"))
                continue
            self.busy = False
            self.path.config(state="readonly")
            self.browse.config(state="normal")
            if state == "done":
                done, total = message
                self.progress.config(mode="determinate", value=total, maximum=total)
                self.status.set(self.t(f"Готово. Текстур {done} из {total}. Перезапусти WoW.",
                                       f"Done. Installed {done} of {total} textures. Restart World of Warcraft."))
                self.install.config(text=self.t("Готово", "Done"), command=self.root.destroy, state="normal")
            elif state == "permission":
                self.status.set(self.t("Нужно разрешение Windows на запись в папку игры.",
                                       "Windows needs permission to write to the game folder."))
                self.install.config(text=self.t("Разрешить запись", "Allow write access"),
                                    command=self.elevate, state="normal")
            else:
                self.status.set(self.t("Ошибка установки. ", "Installation failed. ") + message[:190])
                self.install.config(command=self.start, state="normal")
        self.root.after(80, self.poll)

    def close(self):
        if not self.busy:
            self.root.destroy()


if __name__ == "__main__":
    root = tk.Tk()
    Installer(root)
    root.mainloop()
