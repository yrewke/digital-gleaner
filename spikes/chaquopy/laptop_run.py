"""Run the app's Python steps on a computer: python laptop_run.py [youtube_url] [tiktok_url]"""
import os
import sys
import tempfile
from pathlib import Path

here = Path(__file__).parent
sys.path[:0] = [str(here / "app/src/main/python"), str(here / "third_party/tiktok-scraper")]
sys.stdout.reconfigure(encoding="utf-8")
os.environ.setdefault("SPIKE_HOME", tempfile.gettempdir())

import spike  # noqa: E402

URLS = ["https://www.youtube.com/watch?v=aircAruvnKk", "https://www.tiktok.com/@nasa/video/7707774305056083213"]
youtube, tiktok = sys.argv[1:3] if len(sys.argv) > 2 else URLS
for index in range(spike.count()):
    print(spike.run_step(index, youtube, tiktok), flush=True)
