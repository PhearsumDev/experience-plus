"""Builds ExperiencePlus/Locales/*.lua from tools/translations/*.py.
   python3 tools/translate.py          build
   python3 tools/translate.py --list   show English text with no translation, and unused keys"""
import importlib.util, json, pathlib, re, sys
ROOT = pathlib.Path(__file__).resolve().parent.parent
ADDON = ROOT / "ExperiencePlus"
LANGS = {"deDE": ("German", ["deDE"]), "frFR": ("French", ["frFR"]),
         "esES": ("Spanish (Spain and Latin America)", ["esES", "esMX"]),
         "ruRU": ("Russian", ["ruRU"]), "ptBR": ("Brazilian Portuguese", ["ptBR"])}

def code_files():
    return sorted(p for p in ADDON.glob("*.lua"))

def used_keys():
    """Every English text the code can translate: L["..."], and text looked up through a table."""
    keys = []
    for p in code_files():
        src = p.read_text(encoding="utf-8")
        found = re.findall(r'L\["((?:[^"\\]|\\.)*)"\]', src)
        found += [k for pair in re.findall(r'Plural\([^"\n]*"([^"]*)", "([^"]*)"\)', src) for k in pair]
        found += re.findall(r'name = "([^"]+)",\s+hex', src)
        keys += found
    return list(dict.fromkeys(keys))

def load(loc):
    path = ROOT / "tools/translations" / f"{loc}.py"
    spec = importlib.util.spec_from_file_location(loc, path)
    m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
    return m.T

def build():
    keys = used_keys()
    for loc, (name, codes) in LANGS.items():
        raw = load(loc)
        out = [f"-- ExperiencePlus: {name} translation. Corrections are welcome in the CurseForge comments.",
               "-- Built by tools/translate.py. Keys are the English text; anything missing shows in English.", "",
               "local ADDON, ns = ...", "", "ns.AddLocale({ %s }, {" % ", ".join(f'"{c}"' for c in codes)]
        out += [f'\t["{k}"] = "{raw[k]}",' for k in keys if k in raw]
        out += ["})", ""]
        (ADDON / "Locales" / f"{loc}.lua").write_text("\n".join(out), encoding="utf-8")
    print("built", len(LANGS), "languages,", len(keys), "texts")

if __name__ == "__main__":
    if "--list" in sys.argv:
        keys = used_keys()
        for loc in LANGS:
            raw = load(loc)
            print(loc, "missing", [k for k in keys if k not in raw], "unused", [k for k in raw if k not in keys])
    else:
        build()
