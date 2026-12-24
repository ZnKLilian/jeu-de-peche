"""Sculpte et peint des poissons.

  python tools/poissons/faire.py [espèce ...] [--vers dossier] [--brouillon]     (sans nom : tous ; par défaut : assets/models/poissons)

Demande numpy, opencv-python-headless et l'OpenVDB de Blender 5.2 (variable BLENDER_PYTHON s'il est ailleurs).
"""
import os
import sys
import time
import traceback
from concurrent.futures import ProcessPoolExecutor

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))


def toutes():
    """Rassemble les fiches de tous les fichiers d'espèces."""
    import importlib
    from especes import ESPECES
    for name in ("riviere", "boss", "profondeurs_etang", "profondeurs_riviere"):
        if os.path.exists(os.path.join(os.path.dirname(os.path.abspath(__file__)), name + ".py")):
            importlib.import_module(name)
    return ESPECES


def one(job):
    import cv2
    from sculpture import Fish, load_vdb
    ESPECES = toutes()
    cv2.setNumThreads(2); load_vdb(); t = time.time()
    try:
        Fish(ESPECES[job[0]]).build().save(job[1], job[2])
    except Exception:                          # un poisson raté n'arrête pas les autres
        return f"{job[0]} : ÉCHEC\n{traceback.format_exc(limit=-3)}"
    return f"{job[0]} : {time.time() - t:.0f} s"


if __name__ == "__main__":
    if "--brouillon" in sys.argv:
        os.environ["BROUILLON"] = "1"             # lu quand l'atelier se charge
    from sculpture import ROOT
    ESPECES = toutes()
    a = sys.argv[1:]; out = os.path.join(ROOT, "assets", "models", "poissons")
    if "--brouillon" in a:
        a.remove("--brouillon")
    if "--vers" in a:
        i = a.index("--vers"); out = a[i + 1]; del a[i:i + 2]
    jobs = [(n, out, "--vers" not in sys.argv) for n in (a or ESPECES)]
    if len(jobs) == 1:
        print(one(jobs[0]))
    else:
        with ProcessPoolExecutor(min(3, len(jobs))) as pool:
            for r in pool.map(one, jobs):
                print(r, flush=True)
