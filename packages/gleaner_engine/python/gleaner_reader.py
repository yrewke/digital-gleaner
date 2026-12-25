"""TikTok reader: public details, captions and comments of one video.

Writes the same files and fields as yt-dlp's info JSON, so the Dart side has
one parser. What yt-dlp has no field for is under "_gleaner".

    gleaner_reader --version
    gleaner_reader --self-test
    gleaner_reader probe <url>                        info JSON on stdout
    gleaner_reader reap <url> --out <dir> [--top N] [--replies N] [--langs orig,en]
                                                      <dir>/r.info.json, <dir>/r.<lang>.vtt

--top and --replies take a number or "all"; --top 0 skips comments.
A failure prints one ERROR line and exits with 1.
"""
import argparse
import json
import os
import sys
from datetime import datetime

# The release tag of the reader. Change it with every change to this code.
VERSION = "2026.12.25.1"


def _load():
    """The scraper modules, with short timeouts: yt-dlp is waiting as the second choice."""
    from tiktok import fetch, parsers, refs, videos
    fetch.API_TIMEOUT = fetch.PAGE_TIMEOUT = 20
    return fetch, parsers, refs, videos


# ---- mapping to yt-dlp's fields --------------------------------------------------------

def _epoch(iso):
    return int(datetime.fromisoformat(iso.replace("Z", "+00:00")).timestamp()) if iso else None


def _name(user):
    user = user or {}
    return f"@{user['username']}" if user.get("username") else user.get("nickname")


def info(details):
    """Video details in yt-dlp's field names."""
    author, stats, video = details["author"] or {}, details["stats"], details["video"] or {}
    text = details["description"] or ""
    music = details["music"] or {}
    return {
        "id": details["id"],
        "extractor_key": "TikTok",
        "webpage_url": details["link"],
        "title": " ".join((details["title"] or text or details["id"]).split()),
        "description": text or None,
        "channel": author.get("nickname") or author.get("username"),
        "channel_id": author.get("sec_uid"),
        "uploader": author.get("username"),
        "uploader_id": author.get("id"),
        "duration": video.get("duration_seconds"),
        "view_count": stats["play_count"],
        "like_count": stats["like_count"],
        "comment_count": stats["comment_count"],
        "repost_count": stats["repost_count"],
        "save_count": stats["save_count"],
        "channel_follower_count": (details["author_stats"] or {}).get("follower_count"),
        "artist": music.get("author_name"),
        "track": music.get("title"),
        "timestamp": _epoch(details["created_at"]),
        "thumbnail": details["cover"],
        "language": details["language"],
    }


def comment(row, parent, author_id):
    user = row["user"] or {}
    return {
        "id": row["id"],
        "parent": parent or "root",
        "text": row["text"] or "",
        "author": _name(user),
        "author_id": user.get("id"),
        "like_count": row["like_count"],
        "timestamp": _epoch(row["created_at"]),
        "is_pinned": row["is_pinned_by_author"],
        "author_is_uploader": bool(author_id) and user.get("id") == author_id,
    }


# ---- captions --------------------------------------------------------------------------

def language_tag(name, iso3):
    """TikTok's "eng-US" as the usual "en-US"."""
    first, _, rest = (name or "und").partition("-")
    short = next((two for two, three in iso3.items() if three == first.lower()), first)
    return f"{short}-{rest}" if rest else short


def pick_tracks(tracks, langs, own, iso3):
    """The caption tracks for the requested languages: ([(track, tag, kind)], [[warning, language]]).

    own: the video's language. TikTok marks some tracks in that language as
    machine translations; they are still the original for the reader.
    """
    def is_own(tag):
        return bool(own) and tag.lower().split("-")[0] == own.lower().split("-")[0]

    tagged = []
    for track in tracks:
        if (track["format"] or "").lower() == "webvtt":
            tag = language_tag(track["language"], iso3)
            kind = ("translated" if track["is_translation"] and not is_own(tag)
                    else "manual" if track["is_auto_generated"] is False and not track["is_translation"] else "automatic")
            tagged.append((track, tag, kind))
    tagged.sort(key=lambda x: x[2] == "translated")      # stable: originals first
    picked, missing = [], []
    for want in langs:
        if want == "orig":
            originals = [x for x in tagged if x[2] != "translated"]
            found = next((x for x in originals if is_own(x[1])), None) or next(iter(originals), None)
        else:
            found = next((x for x in tagged if (x[1].lower() + "-").startswith(want.lower() + "-")), None)
        if found is None:
            missing.append(["noTranscript" if want == "orig" else "translationUnavailable", want])
        elif not any(p[1] == found[1] for p in picked):
            picked.append(found)
    return picked, missing


# ---- commands --------------------------------------------------------------------------

def _say(line):
    print(line, flush=True)


def probe(url):
    _, _, refs, videos = _load()
    _say(json.dumps(info(videos.get_details(refs.resolve_video(url)))))


def reap(url, out, top, per, langs):
    import gleaner_comments

    fetch, _, refs, videos = _load()
    details = videos.get_details(refs.resolve_video(url))
    result = info(details)
    ref = {"id": details["id"]}
    extra = {"reader": VERSION, "transcripts": [], "missing": [], "errors": []}

    tracks, extra["missing"] = pick_tracks((details["video"] or {}).get("subtitles") or [], langs,
                                             details["language"], videos._ISO3)
    for track, tag, kind in tracks:
        try:
            text = fetch.get_text(track["link"])
        except Exception as e:
            extra["missing"].append(["noTranscript", tag])
            extra["errors"].append(f"captions {tag}: {type(e).__name__}: {e}")
            continue
        with open(os.path.join(out, f"r.{tag}.vtt"), "w", encoding="utf-8") as f:
            f.write(text)
        extra["transcripts"].append({"lang": tag, "kind": kind})
    _say("[gleaner] captions done")

    if top != 0:
        total = result["comment_count"]

        def comments_page(cursor):
            nonlocal total
            page = videos.get_comments(ref, cursor)
            total = max(total or 0, page["total_count"] or 0) or total
            return page["comments"], page["next_cursor"]

        def replies_page(comment_id, cursor):
            page = videos.get_comment_replies(ref, comment_id, cursor)
            return page["replies"], page["next_cursor"]

        found = gleaner_comments.collect(
            comments_page, replies_page, total, top, per,
            report=lambda held: _say(f"[gleaner] comments {held}/{max(held, total or 0)}"))
        author_id = result["uploader_id"]
        result["comments"] = []
        for row in found["comments"]:
            result["comments"].append(comment(row, None, author_id))
            result["comments"] += [comment(r, row["id"], author_id) for r in found["replies"].get(row["id"], [])]
        result["comment_count"] = total
        extra["comments"] = {key: found[key] for key in ("held", "complete", "passes")}
        if found["error"]:
            e = found["error"]
            extra["errors"].append(f"comments: {type(e).__name__}: {e}")

    result["_gleaner"] = extra
    with open(os.path.join(out, "r.info.json"), "w", encoding="utf-8") as f:
        json.dump(result, f, ensure_ascii=False)


def self_test():
    """Offline check of a freshly installed reader: everything imports, and a request can be signed."""
    import curl_cffi  # noqa: F401
    import gleaner_comments  # noqa: F401

    fetch, _, refs, _ = _load()
    query, _ = fetch.signer.sign([("itemId", "1")], fetch.USER_AGENT, ms_token="")
    if "itemId=1" not in query or refs.resolve_video("https://www.tiktok.com/@a/video/7000000000000000000")["id"] != "7000000000000000000":
        raise RuntimeError("the self test gave a wrong answer")
    _say("ok")


def _limit(text):
    return None if text == "all" else int(text)


def main(args):
    if args == ["--version"]:
        _say(VERSION)
        return 0
    parser = argparse.ArgumentParser(prog="gleaner_reader")
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("command", nargs="?", choices=["probe", "reap"])
    parser.add_argument("url", nargs="?")
    parser.add_argument("--out")
    parser.add_argument("--top", type=_limit, default=0)
    parser.add_argument("--replies", type=_limit, default=0)
    parser.add_argument("--langs", default="orig")
    a = parser.parse_args(args)
    try:
        if a.self_test:
            self_test()
        elif a.command == "probe":
            probe(a.url)
        elif a.command == "reap" and a.out:
            reap(a.url, a.out, a.top, a.replies, [lang for lang in a.langs.split(",") if lang])
        else:
            parser.error("nothing to do")
    except Exception as e:
        import traceback  # only when needed: it costs start time
        traceback.print_exc()
        print(f"ERROR: [TikTok] {type(e).__name__}: {e}", file=sys.stderr, flush=True)
        return 1
    return 0


if __name__ == "__main__":
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(encoding="utf-8", errors="replace")
    sys.exit(main(sys.argv[1:]))
