"""Use the bundled 06 interpreter and the offline 05 wheels."""
from pathlib import Path
from zipfile import ZipFile
import os
import sys
import re

root = Path(__file__).resolve().parent
os.chdir(root)
asr = root / "UW05" / "asr"
sys.stdout.reconfigure(encoding="utf-8")
session = sys.argv[2]
if not re.fullmatch(r"[A-Za-z0-9_-]{1,70}",session):
    raise ValueError("Invalid session")
wav = Path(sys.argv[1]).resolve()
# Windows locks native libraries until exit. Cache only in this unpacked project.
cache = root / "asr_cache"
cache.mkdir(exist_ok=True)
for wheel in sorted((asr / "wheels").glob("*.whl")):
    marker = cache / (wheel.name + ".ready")
    if not marker.exists():
        with ZipFile(wheel) as archive:
            archive.extractall(cache)
        marker.touch()
sys.path[:0] = [str(asr),str(cache)]
from subtitles import load_model, transcribe
transcribe(load_model(),wav,wav.parent/"subtitles",session,timed=False)
