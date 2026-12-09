"""Build the optional HD atlas from a local World of Warcraft installation."""

import argparse
import io
import os
import tempfile
from pathlib import Path

from PIL import Image, ImageEnhance, ImageFilter


TOOL_DIR = Path(__file__).resolve().parent
ADDON = "ForeverQuestAdvisorHD"
LOCALES = ("enUS", "enGB", "ruRU", "deDE", "frFR", "esES", "esMX", "itIT", "ptBR", "koKR", "zhCN", "zhTW")


def game_directory():
    default = Path(os.environ.get("ProgramFiles(x86)", "C:/Program Files (x86)")) / "World of Warcraft"
    return next((parent for parent in TOOL_DIR.parents if (parent / ".build.info").is_file()), default)


def convert_tile(data, target):
    with Image.open(io.BytesIO(data)) as original:
        color = original.convert("RGB")
        alpha = original.convert("RGBA").getchannel("A")
        size = (color.width * 2, color.height * 2)
        larger = color.resize(size, Image.Resampling.LANCZOS)
        larger = larger.filter(ImageFilter.UnsharpMask(radius=0.95, percent=38, threshold=6))
        larger = ImageEnhance.Color(larger).enhance(1.035)
        if alpha.getextrema() != (255, 255):
            larger.putalpha(alpha.resize(size, Image.Resampling.BICUBIC))
        larger.save(target, compress_level=3)


def generate(game, output, locale, progress=lambda *_: None):
    import casc

    ids = [int(line) for line in (TOOL_DIR / "forever-map-files.txt").read_text().splitlines()]
    output.parent.mkdir(parents=True, exist_ok=True)
    casc.LOCALE = casc.LOCALES[locale]
    source = casc.Casc(str(game), "wowf")
    with tempfile.TemporaryDirectory(prefix="fqa-hd-", dir=output.parent) as temp:
        staging = Path(temp)
        textures = staging / "Textures"
        textures.mkdir()
        converted = []
        for file_id in ids:
            try:
                data = source.read(file_id)
            except KeyError:
                continue
            convert_tile(data, textures / f"{file_id}.png")
            converted.append(file_id)
            if len(converted) % 25 == 0:
                progress(len(converted), len(ids))
        if not converted:
            raise ValueError("No map tiles found. Verify the WoW Forever installation and client language.")

        manifest = "ForeverQuestAdvisorHD = {\n"
        manifest += "".join(f"    [{file_id}] = true,\n" for file_id in converted)
        (staging / "Textures.lua").write_text(manifest + "}\n", encoding="utf-8")
        (staging / f"{ADDON}.toc").write_text(
            "## Interface: 16001\n"
            "## Title: Forever Quest Advisor HD\n"
            "## Notes: Map textures generated from this WoW installation\n"
            "## Version: 1\n"
            "Textures.lua\n",
            encoding="utf-8",
        )
        destination = output / "Textures"
        destination.mkdir(parents=True, exist_ok=True)
        for tile in textures.iterdir():
            tile.replace(destination / tile.name)
        for name in ("Textures.lua", f"{ADDON}.toc"):
            (staging / name).replace(output / name)
    return len(converted), len(ids)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--wow", type=Path, default=game_directory(), help="WoW folder containing Data and .build.info")
    parser.add_argument("--locale", choices=LOCALES, default="enUS", help="Installed WoW language")
    parser.add_argument("--output", type=Path, help="Override the destination for the HD companion add-on")
    args = parser.parse_args()
    if not (args.wow / ".build.info").is_file():
        parser.error("Pass your World of Warcraft installation folder with --wow.")
    output = args.output or args.wow / "_forever_" / "Interface" / "AddOns" / ADDON
    done, total = generate(args.wow, output, args.locale,
                           lambda count, _: print(f"Processed {count} tiles", flush=True) if count % 250 == 0 else None)
    print(f"Installed {done} of {total} HD map tiles in {output}")


if __name__ == "__main__":
    main()
