"""Runs every check: python3 test/run.py   (needs: pip install lupa)"""
import pathlib, re, sys
from lupa import lua51
ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import translate
ADDON = ROOT / "ExperiencePlus"
LOCALES = ["enUS", "deDE", "frFR", "esES", "esMX", "ruRU", "ptBR"]
FILES = [l.strip().replace("\\", "/") for l in (ADDON / "ExperiencePlus.toc").read_text(encoding="utf-8").splitlines() if l.strip().endswith(".lua")]
SOURCES = {f: (ADDON / f).read_text(encoding="utf-8") for f in FILES}
fails = passed = 0
def report(ok, name, detail=""):
    global fails, passed
    if ok: passed += 1
    else: fails += 1; print("FAIL ", name, "\n      ", detail)

def world(loc):
    L = lua51.LuaRuntime(unpack_returned_tuples=True)
    L.globals().LOCALE = loc
    L.execute((ROOT / "test/game.lua").read_text(encoding="utf-8"))
    def load():
        L.execute("ns = {} FRAMES = {} G.timers = {} SETTINGS = {} PAGES = {} CONTROLS = {} LibStub = nil")
        for f in FILES: L.globals().LoadAddonFile(f, SOURCES[f])
    load(); L.globals().RELOAD = load
    L.execute("TEST = {}")
    return L

# behaviour, in every language
for suite in sorted((ROOT / "test").glob("*.lua")):
    if suite.name == "game.lua": continue
    src = suite.read_text(encoding="utf-8")
    names = re.findall(r'^TEST\["(.*?)"\]', src, re.M)
    for loc in LOCALES:
        for name in names:
            L = world(loc)
            L.execute(src)
            res = L.eval("function(n) return xpcall(TEST[n], function(e) return tostring(e) .. '\\n' .. debug.traceback('', 2) end) end")(name)
            ok, err = res if isinstance(res, tuple) else (res, "")
            report(ok, f"[{loc}] {suite.stem}: {name}", str(err)[:900])

# translations: complete, matching placeholders, and built from the current sources
keys = translate.used_keys()
ph = lambda s: re.findall(r"%[-0-9.]*[sdf%]", s)
DATES = {"%d %b", "%d %b %H:%M"}
for loc in translate.LANGS:
    t = translate.load(loc)
    report(not [k for k in keys if k not in t], f"{loc}: untranslated text", [k for k in keys if k not in t])
    report(not [k for k in t if k not in keys], f"{loc}: text no longer used", [k for k in t if k not in keys])
    bad = [k for k in keys if k in t and k not in DATES and ph(k) != ph(t[k])]
    report(not bad, f"{loc}: placeholders differ", bad)
    built = SOURCES[f"Locales/{loc}.lua"]
    report(all(f'["{k}"] = "{t[k]}"' in built for k in keys if k in t), f"{loc}: run tools/translate.py", "Locales file is out of date")

# English words shown to players without going through L[...]
WORDS = re.compile(r"\b(XP|quests?|rested|kills?|levels?|hours?|session|time|zone|played|gold)\b", re.I)
SAFE = re.compile(r'##|^[\w.]+$|\\\\|^/xpp|Experience Plus')
for f, src in SOURCES.items():
    if "/" in f: continue
    for n, line in enumerate(src.splitlines(), 1):
        code = re.split(r"(?<!-)--(?!\[)", line)[0]
        if "Plural(" in code or "Cmd(" in code: continue
        for m in re.finditer(r'(L\[)?"((?:[^"\\]|\\.)*)"', code):
            text = m.group(2)
            if m.group(1) or (SAFE.search(text) and text != "XP") or not WORDS.search(text): continue
            if re.search(r'(COMBATLOG_|ERR_)\w+ or $', code[:m.start()]): continue
            report(False, f"{f}:{n} shows English in every language", text)
report(True, "scan")
print(f"{passed} passed, {fails} failed")
sys.exit(1 if fails else 0)
