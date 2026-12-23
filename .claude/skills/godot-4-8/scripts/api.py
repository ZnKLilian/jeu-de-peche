#!/usr/bin/env python3
"""Consulte l'API exacte de Godot 4.8 dans la référence générée par le moteur (godot --doctool).

  python3 api.py OmniLight3D            # propriétés, méthodes, signaux et constantes de la classe
  python3 api.py OmniLight3D range      # seulement ce qui contient « range », classes parentes comprises
  python3 api.py --find look_at         # toutes les classes qui ont un membre contenant « look_at »

La référence est cherchée dans $GODOT_DOC, puis /opt/godot/doc (cloud) ou ~/.local/tools/godot-4.8/doc (Windows) ;
si elle manque, elle est générée avec `godot --headless --doctool`. Elle donne les signatures et les valeurs par défaut, pas les textes.
"""
import os
import shutil
import signal
import subprocess
import sys
import xml.etree.ElementTree as ET

DEFAULT_DOC = os.path.expanduser("~/.local/tools/godot-4.8/doc") if os.name == "nt" else "/opt/godot/doc"
DOC_DIRS = [os.environ.get("GODOT_DOC", ""), DEFAULT_DOC]


def doc_root() -> str:
    for d in DOC_DIRS:
        if d and os.path.isdir(os.path.join(d, "doc", "classes")):
            return d
    target = DOC_DIRS[0] or DEFAULT_DOC
    os.makedirs(target, exist_ok=True)
    godot = os.environ.get("GODOT") or shutil.which("godot")
    if not godot:
        sys.exit("Godot 4.8 introuvable : ajouter `godot` au PATH ou définir $GODOT.")
    subprocess.run([godot, "--headless", "--doctool", "."], cwd=target, check=False,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return target


def index(root: str) -> dict:
    files = {}
    for base, _dirs, names in os.walk(root):
        for n in names:
            if n.endswith(".xml"):
                files[n[:-4]] = os.path.join(base, n)
    return files


def entries(path: str) -> tuple:
    cls = ET.parse(path).getroot()
    out = []
    for m in cls.iter("member"):
        default = f" = {m.get('default')}" if m.get("default") is not None else ""
        out.append(("propriété", f"{m.get('name')}: {m.get('type')}{default}"))
    for tag, label in (("method", "méthode"), ("signal", "signal")):
        for m in cls.iter(tag):
            args = []
            for a in sorted(m.iter("param"), key=lambda p: int(p.get("index", 0))):
                d = f" = {a.get('default')}" if a.get("default") is not None else ""
                args.append(f"{a.get('name')}: {a.get('type')}{d}")
            ret = m.find("return")
            r = f" -> {ret.get('type')}" if ret is not None else ""
            q = f" ({m.get('qualifiers')})" if m.get("qualifiers") else ""
            out.append((label, f"{m.get('name')}({', '.join(args)}){r}{q}"))
    for c in cls.iter("constant"):
        enum = f" [{c.get('enum')}]" if c.get("enum") else ""
        out.append(("constante", f"{c.get('name')} = {c.get('value')}{enum}"))
    return cls.get("inherits"), out


def show(files: dict, name: str, needle: str) -> None:
    chain = name
    while chain:
        if chain not in files:
            print(f"Classe inconnue : {chain}")
            return
        parent, items = entries(files[chain])
        hits = [(k, s) for k, s in items if needle.lower() in s.lower()]
        if hits or not needle:
            print(f"== {chain}" + (f" (hérite de {parent})" if parent else ""))
            for k, s in hits:
                print(f"  {k:9} {s}")
        if not needle:
            return
        chain = parent


def main() -> None:
    sys.stdout.reconfigure(encoding="utf-8")
    if hasattr(signal, "SIGPIPE"):  # absent sous Windows
        signal.signal(signal.SIGPIPE, signal.SIG_DFL)  # sortie coupée par head : pas de trace
    args = sys.argv[1:]
    if not args:
        print(__doc__)
        return
    files = index(doc_root())
    if args[0] == "--find" and len(args) > 1:
        for cls in sorted(files):
            _p, items = entries(files[cls])
            for k, s in items:
                if args[1].lower() in s.split("(")[0].split(":")[0].lower():
                    print(f"{cls:28} {k:9} {s}")
        return
    show(files, args[0], args[1] if len(args) > 1 else "")


if __name__ == "__main__":
    main()
