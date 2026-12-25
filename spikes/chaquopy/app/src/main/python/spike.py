"""Spike steps, shared by the phone app and laptop_run.py.

run_step returns plain text: PASS or FAIL, elapsed ms, details. It never raises:
full tracebacks go into the text. Text only: no media is requested.
"""
import importlib
import importlib.metadata as md
import os
import platform
import sys
import time
import traceback

RUNS = 0            # how often run_step(1) ran in this process: run 1 is cold


def _version(dist):
    try:
        return md.version(dist)
    except md.PackageNotFoundError:
        return "not installed"


def _timed(lines, label, fn):
    """Run fn, log its time; return (result, None) or (None, exception)."""
    start = time.perf_counter()
    try:
        value = fn()
    except Exception as exc:
        lines.append(f"FAIL {label}: {round((time.perf_counter() - start) * 1000)} ms")
        lines.append(traceback.format_exc().rstrip())
        return None, exc
    lines.append(f"ok   {label}: {round((time.perf_counter() - start) * 1000)} ms")
    return value, None


# ---- step 1 ---------------------------------------------------------------

def step_versions(lines, youtube, tiktok):
    global RUNS
    RUNS += 1
    lines.append(f"run number in this process: {RUNS} ({'cold' if RUNS == 1 else 'interpreter already loaded'})")
    lines.append(f"python {sys.version}")
    lines.append(f"platform {sys.platform} {platform.machine()}")
    _, err = _timed(lines, "import yt_dlp", lambda: importlib.import_module("yt_dlp"))
    _timed(lines, "import _cffi_backend", lambda: importlib.import_module("_cffi_backend"))
    for dist in ("yt-dlp", "yt-dlp-ejs", "curl_cffi", "cffi", "requests", "certifi"):
        lines.append(f"{dist} {_version(dist)}")
    backend = sys.modules.get("_cffi_backend")
    if backend:
        lines.append(f"_cffi_backend {backend.__version__} loaded from {os.path.basename(backend.__file__)}")
    return err is None and backend is not None


# ---- step 2 ---------------------------------------------------------------

def step_curl_cffi(lines, youtube, tiktok):
    _, err = _timed(lines, "import curl_cffi.requests", lambda: importlib.import_module("curl_cffi.requests"))
    ok = err is None
    if ok:
        import curl_cffi
        lines.append(f"libcurl {curl_cffi.Curl().version().decode()}")

        def fetch():
            with curl_cffi.requests.Session(impersonate="chrome") as session:
                return session.get("https://www.youtube.com/robots.txt", timeout=30)
        resp, err = _timed(lines, "impersonated HTTPS GET (chrome)", fetch)
        if resp is not None:
            lines.append(f"HTTP {resp.status_code}, protocol id {resp.http_version}, {len(resp.content)} bytes")
        ok = resp is not None and resp.status_code == 200

    def targets():
        with _ydl([]) as ydl:
            return [(str(target), handler) for target, handler in ydl._get_available_impersonate_targets()]
    found, _ = _timed(lines, "list yt-dlp impersonate targets", targets)
    found = found or []
    lines.append(f"{len(found)} targets: " + ", ".join(f"{t} ({h})" for t, h in found))
    return ok and bool(found)


# ---- steps 3 and 4 --------------------------------------------------------

class _Log:
    def __init__(self, sink):
        self.sink = sink

    def debug(self, msg):
        # keep only the line that names the target; the rest is noise
        if "Impersonation target" in msg:
            self.sink.append(msg)

    def info(self, msg):
        pass

    def warning(self, msg):
        self.sink.append(f"WARNING {msg}")

    def error(self, msg):
        pass    # the same error is raised; its traceback is in the report


def _ydl(log):
    import yt_dlp
    return yt_dlp.YoutubeDL({
        "logger": _Log(log),
        "verbose": True,
        "skip_download": True,
        "writesubtitles": True,               # TikTok lists its tracks only when this is on
        "ignore_no_formats_error": True,      # only text is wanted
        "check_formats": False,               # else TikTok formats are probed by fetching media bytes
        "noplaylist": True,
        "socket_timeout": 30,
        "cachedir": os.path.join(os.environ.get("SPIKE_HOME") or os.environ["HOME"], "yt-dlp-cache"),
        # every runtime yt-dlp knows, so the report shows what the device has
        "js_runtimes": {"deno": {}, "node": {}, "quickjs": {}, "bun": {}},
    })


def _pick_track(info):
    """(kind, language, vtt url) of one track in the video's own language."""
    own = (info.get("language") or "en").split("-")[0]
    for kind in ("subtitles", "automatic_captions"):
        tracks = info.get(kind) or {}
        names = [n for n in tracks if n == own or n == f"{own}-orig" or n.split("-")[0] == own]
        for name in sorted(names, key=lambda n: (not n.endswith("-orig"), len(n))):
            for fmt in tracks[name]:
                if fmt.get("ext") == "vtt":
                    return kind, name, fmt["url"]
    return None


def _youtube_once(lines, label, url):
    log = []
    with _ydl(log) as ydl:
        info, _ = _timed(lines, f"{label}: metadata", lambda: ydl.extract_info(url, download=False))
        lines.extend(f"     {line}" for line in log)
        if info is None:
            return False
        runtimes = {name: (rt.info.version if rt and rt.info else None) for name, rt in ydl._js_runtimes.items()}
        lines.append(f"     JS runtimes found: { {k: v for k, v in runtimes.items() if v} or 'none'}")
        lines.append(f"     title={info.get('title')!r} duration={info.get('duration')} views={info.get('view_count')} "
                     f"comments={info.get('comment_count')} formats={len(info.get('formats') or [])}")
        lines.append(f"     manual tracks={len(info.get('subtitles') or {})} "
                     f"automatic tracks={len(info.get('automatic_captions') or {})}")
        track = _pick_track(info)
        if track is None:
            lines.append("     FAIL no subtitle track in the video's own language")
            return False
        kind, name, track_url = track
        text, _ = _timed(lines, f"{label}: subtitle text ({kind} {name})",
                         lambda: ydl.urlopen(track_url).read().decode("utf-8"))
        if not text:
            return False
        lines.append(f"     {len(text)} characters, {text.count(' --> ')} cues")
        return " --> " in text


def step_youtube(lines, youtube, tiktok):
    first = _youtube_once(lines, "first call", youtube)
    second = _youtube_once(lines, "second call", youtube)
    return first and second


def _tiktok_once(lines, label, url):
    log = []
    with _ydl(log) as ydl:
        info, _ = _timed(lines, label, lambda: ydl.extract_info(url, download=False))
    lines.extend(f"     {line}" for line in log)
    if info is None:
        return False
    lines.append(f"     title={(info.get('title') or '')[:80]!r} duration={info.get('duration')} "
                 f"views={info.get('view_count')} comments={info.get('comment_count')}")
    lines.append(f"     subtitle tracks: {', '.join(info.get('subtitles') or {}) or 'none'}")
    return bool(info.get("title"))


def step_tiktok_ytdlp(lines, youtube, tiktok):
    # TikTok answered some laptop runs with HTTP 403 and the next one normally,
    # so one failure gets one retry. Both attempts stay in the report.
    if _tiktok_once(lines, "metadata, attempt 1", tiktok):
        return True
    return _tiktok_once(lines, "metadata, attempt 2", tiktok)


# ---- step 5 ---------------------------------------------------------------

def step_tiktok_reader(lines, youtube, tiktok):
    reader, err = _timed(lines, "import reader", lambda: importlib.import_module("tiktok.videos"))
    if err:
        return False
    from tiktok import refs
    ref = refs.resolve_video(tiktok)

    details, _ = _timed(lines, "details", lambda: reader.get_details(ref))
    if details:
        lines.append(f"     video's own comment counter: {details['stats']['comment_count']}")

    transcript, _ = _timed(lines, "transcript", lambda: reader.get_transcript(ref))
    if transcript:
        lines.append(f"     language={transcript['language']} segments={transcript['segment_count']} "
                     f"characters={len(transcript['text'])}")

    page, _ = _timed(lines, "first comment page", lambda: reader.get_comments(ref))
    replies = None
    if page:
        lines.append(f"     {page['comment_count']} comments, total reported by the list: {page['total_count']}, "
                     f"more pages: {page['has_more']}")
        parent = next((c for c in page["comments"] if c["reply_count"]), None)
        if parent:
            replies, _ = _timed(lines, "replies of one comment",
                                lambda: reader.get_comment_replies(ref, parent["id"]))
            if replies:
                lines.append(f"     {replies['reply_count']} replies, the comment says {parent['reply_count']}")
        else:
            lines.append("     FAIL no comment on the first page has replies; try another video")
    return bool(details and transcript and transcript["segments"] and page and page["comments"]
                and replies and replies["replies"])


# ---- step 6 ---------------------------------------------------------------

def step_stability(lines, youtube, tiktok):
    """Many curl_cffi sessions against a server inside this process.

    No outside traffic. Added after the app process died in step 5 on the CI
    emulator. The one crash log we have blames the emulator's arm64 translator,
    not this code; on a real phone this step is the cheap way to be sure.
    """
    import threading
    from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
    from curl_cffi import requests as curl_requests
    body = b"x" * 200_000

    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            self.send_response(200)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, *args):
            pass

    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    url = f"http://127.0.0.1:{server.server_port}/"

    def loop():
        for _ in range(100):
            session = curl_requests.Session(impersonate="chrome")
            for _ in range(3):
                assert session.get(url, timeout=30).content == body
            session.close()
        return True
    try:
        done, _ = _timed(lines, "100 sessions, 300 local requests", loop)
    finally:
        server.shutdown()
        server.server_close()
    return bool(done)


STEPS = [
    ("1. Python, yt-dlp and versions", step_versions),
    ("2. curl_cffi and impersonation", step_curl_cffi),
    ("3. yt-dlp: YouTube metadata and subtitles", step_youtube),
    ("4. yt-dlp: TikTok metadata", step_tiktok_ytdlp),
    ("5. TikTok reader: transcript, comments, replies", step_tiktok_reader),
    ("6. curl_cffi stability, local requests only", step_stability),
]


def count():
    return len(STEPS)


def title(index):
    return STEPS[index][0]


def run_step(index, youtube, tiktok):
    lines = []
    start = time.perf_counter()
    try:
        ok = bool(STEPS[index][1](lines, youtube.strip(), tiktok.strip()))
    except BaseException:
        ok = False
        lines.append(traceback.format_exc().rstrip())
    ms = round((time.perf_counter() - start) * 1000)
    return f"[{'PASS' if ok else 'FAIL'}] {title(index)}: {ms} ms\n" + "\n".join(lines) + "\n"
