"""Offline tests: python -m unittest discover -s test/python (from packages/gleaner_engine).

The payloads have the shape TikTok answers with; every name and text is invented.
"""
import contextlib
import io
import json
import os
import pathlib
import sys
import tempfile
import unittest
import zipfile
from unittest import mock

HERE = pathlib.Path(__file__).parent
ENGINE = HERE.parent.parent
sys.path[:0] = [str(ENGINE / "python"), str(ENGINE / "third_party" / "tiktok-scraper")]

import gleaner_comments  # noqa: E402
import gleaner_reader  # noqa: E402
import gleaner_unpack  # noqa: E402
from tiktok import fetch, videos  # noqa: E402

URL = "https://www.tiktok.com/@sample.cook/video/7000000000000000001"
FIXTURE = json.loads((HERE / "tiktok_payloads.json").read_text("utf-8"))


class Thread:
    """A fake comment thread. serve[n] = how many top-level comments pass n shows."""

    def __init__(self, tops, serve, replies=None, page=50):
        self.rows = [{"id": f"c{i}", "reply_count": (replies or {}).get(i, 0)} for i in range(tops)]
        self.serve, self.page, self.replies = serve, page, replies or {}
        self.walks, self.requests, self.reply_requests = -1, 0, 0
        self.reply_serve = None
        self.now = 0.0

    def comments(self, cursor):
        self.requests += 1
        if cursor is None:
            self.walks += 1
        shown = self.rows[: self.serve[min(self.walks, len(self.serve) - 1)]]
        start = int(cursor or 0)
        end = start + self.page
        return [dict(r) for r in shown[start:end]], str(end) if end < len(shown) else None

    def reply_page(self, cid, cursor):
        self.reply_requests += 1
        count = self.replies[int(cid[1:])]
        if self.reply_serve is not None:
            count = min(count, self.reply_serve.pop(0) if self.reply_serve else count)
        start = int(cursor or 0)
        rows = [{"id": f"{cid}r{n}", "reply_count": 0} for n in range(count)][start:start + 20]
        return rows, str(start + 20) if start + 20 < count else None

    def collect(self, total, **limits):
        def sleep(seconds):
            self.now += seconds
        return gleaner_comments.collect(self.comments, self.reply_page, total, sleep=sleep, clock=lambda: self.now, **limits)


class Completeness(unittest.TestCase):
    def test_early_end_is_refilled_and_nothing_is_lost(self):
        r = Thread(120, [60, 30, 120]).collect(120)
        # Pass 2 shows less than pass 1: nothing new, so it stops. Held stays 60.
        self.assertEqual((r["held"], r["passes"], r["complete"]), (60, [60, 60], False))
        r = Thread(120, [60, 100, 120]).collect(120)
        self.assertEqual((r["held"], r["passes"], r["complete"]), (120, [60, 100, 120], True))
        self.assertEqual(len({c["id"] for c in r["comments"]}), 120)

    def test_complete_first_pass_asks_once(self):
        t = Thread(70, [70])
        r = t.collect(70)
        self.assertEqual((r["passes"], r["complete"], t.requests), ([70], True, 2))

    def test_refill_is_bounded_by_passes(self):
        t = Thread(500, [10, 20, 30, 40, 50, 60])
        self.assertEqual(t.collect(500)["passes"], [10, 20, 30, 40])

    def test_refill_is_bounded_by_time(self):
        t = Thread(5000, [2000, 5000], page=10)
        r = t.collect(5000)
        self.assertFalse(r["complete"])
        first = 200 * gleaner_comments.PAUSE
        self.assertLessEqual(t.now, first + gleaner_comments.REFILL_SECONDS + 1)

    def test_preset_limits_hold_and_are_not_called_missing(self):
        t = Thread(300, [300], replies={0: 45, 1: 3})
        r = t.collect(348, top=100, per=10)
        self.assertEqual(len(r["comments"]), 100)
        self.assertEqual({k: len(v) for k, v in r["replies"].items()}, {"c0": 10, "c1": 3})
        self.assertTrue(r["complete"])
        self.assertEqual(len(r["passes"]), 1)

    def test_replies_page_and_refill(self):
        t = Thread(2, [2], replies={0: 45})
        self.assertEqual(len(t.collect(47)["replies"]["c0"]), 45)
        t = Thread(2, [2], replies={0: 9})
        t.reply_serve = [4, 9]
        r = t.collect(11)
        self.assertEqual((r["passes"], r["complete"]), ([6, 11], True))

    def test_reply_thread_that_gives_nothing_more_is_asked_only_once_more(self):
        t = Thread(3, [1, 2, 3], replies={0: 9})
        t.reply_serve = [4] * 9
        r = t.collect(12)
        self.assertEqual(t.reply_requests, 2)
        self.assertEqual((r["held"], r["complete"]), (7, False))

    def test_error_keeps_what_is_held(self):
        t = Thread(120, [120])
        real = t.comments

        def fails_later(cursor):
            if cursor == "100":
                raise fetch.TikTokBlocked("HTTP 429")
            return real(cursor)
        t.comments = fails_later
        r = t.collect(120)
        self.assertEqual((r["held"], r["complete"]), (100, False))
        self.assertIsInstance(r["error"], fetch.TikTokBlocked)

    def test_requests_are_paced(self):
        t = Thread(200, [200])
        t.collect(200)
        self.assertEqual(t.now, 3 * gleaner_comments.PAUSE)


class Reader(unittest.TestCase):
    def setUp(self):
        self.answers = json.loads(json.dumps(FIXTURE))
        self.patches = [
            mock.patch.object(videos, "api", self.api),
            mock.patch.object(fetch, "get_text", lambda url, **_: self.answers["captions"][url]),
            mock.patch.object(gleaner_comments.time, "sleep", lambda _: None),
            mock.patch.object(gleaner_comments, "PAUSE", 0),
        ]
        for p in self.patches:
            p.start()
            self.addCleanup(p.stop)
        self.dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.dir.cleanup)

    def api(self, path, params, **_):
        key = path.strip("/").split("/", 1)[1]
        if key == "comment/list/reply":
            key += "/" + params["comment_id"]
        answer = self.answers[key]
        if isinstance(answer, str):
            raise fetch.TikTokBlocked(answer)
        return answer

    def run_main(self, *args):
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = gleaner_reader.main(list(args))
        return code, out.getvalue(), err.getvalue()

    def reap(self, *args):
        code, out, err = self.run_main("reap", URL, "--out", self.dir.name, *args)
        self.assertEqual(code, 0, err)
        return json.loads(pathlib.Path(self.dir.name, "r.info.json").read_text("utf-8")), out

    def test_probe_uses_yt_dlp_field_names(self):
        code, out, _ = self.run_main("probe", URL)
        j = json.loads(out)
        self.assertEqual(code, 0)
        self.assertEqual((j["id"], j["extractor_key"], j["channel"], j["uploader"]),
                         ("7000000000000000001", "TikTok", "Sample Cook", "sample.cook"))
        self.assertEqual((j["comment_count"], j["duration"], j["timestamp"]), (4, 21, 1790000000))
        self.assertEqual(j["title"], "Three things to do with old bread")

    def test_reap_writes_comments_replies_and_captions(self):
        j, out = self.reap("--top", "all", "--replies", "all", "--langs", "orig,en")
        self.assertEqual([(c["id"], c["parent"]) for c in j["comments"]],
                         [("11", "root"), ("111", "11"), ("112", "11"), ("12", "root")])
        first = j["comments"][0]
        self.assertEqual((first["author"], first["like_count"], first["is_pinned"], first["author_is_uploader"]),
                         ("@reader.one", 7, True, False))
        self.assertTrue(j["comments"][1]["author_is_uploader"])
        self.assertTrue(j["_gleaner"]["comments"]["complete"])
        self.assertEqual(j["_gleaner"]["transcripts"],
                         [{"lang": "ar-SA", "kind": "automatic"}, {"lang": "en-US", "kind": "translated"}])
        self.assertIn("WEBVTT", pathlib.Path(self.dir.name, "r.ar-SA.vtt").read_text("utf-8"))
        self.assertIn("[gleaner] comments 4/4", out)

    def test_limits_reach_the_requests(self):
        j, _ = self.reap("--top", "1", "--replies", "1")
        self.assertEqual([c["id"] for c in j["comments"]], ["11", "111"])
        self.assertTrue(j["_gleaner"]["comments"]["complete"])

    def test_no_comments_wanted_sends_no_comment_request(self):
        self.answers["comment/list"] = "must not be asked"
        j, _ = self.reap("--top", "0")
        self.assertNotIn("comments", j)

    def test_blocked_comments_still_give_the_rest(self):
        self.answers["comment/list"] = "HTTP 403"
        j, _ = self.reap("--top", "all", "--replies", "all")
        self.assertEqual((j["comments"], j["comment_count"]), ([], 4))
        self.assertFalse(j["_gleaner"]["comments"]["complete"])
        self.assertIn("HTTP 403", j["_gleaner"]["errors"][0])

    def test_failure_is_one_error_line_and_exit_1(self):
        self.answers["item/detail"] = "HTTP 403"
        code, _, err = self.run_main("probe", URL)
        self.assertEqual(code, 1)
        self.assertEqual(err.strip().splitlines()[-1], "ERROR: [TikTok] TikTokBlocked: HTTP 403")

    def test_captions(self):
        def track(lang, source, fmt="webvtt"):
            return {"language": lang, "format": fmt, "is_translation": source == "MT", "is_auto_generated": source == "ASR"}

        def pick(tracks, langs, own):
            found, missing = gleaner_reader.pick_tracks(tracks, langs, own, videos._ISO3)
            return [(tag, kind) for _, tag, kind in found], missing
        self.assertEqual(pick([track("eng-US", "ASR")], ["orig", "en"], "en"), ([("en-US", "automatic")], []))
        # A "translation" into the video's own language is the original.
        self.assertEqual(pick([track("eng-US", "MT")], ["orig", "en"], "en"), ([("en-US", "automatic")], []))
        self.assertEqual(pick([track("eng-US", "MT"), track("ara-SA", "ASR")], ["orig"], "ar"), ([("ar-SA", "automatic")], []))
        self.assertEqual(pick([], ["orig", "en"], "ar"), ([], [["noTranscript", "orig"], ["translationUnavailable", "en"]]))
        self.assertEqual(pick([track("ara-SA", "ASR", "creator_caption")], ["orig"], "ar"), ([], [["noTranscript", "orig"]]))
        self.assertEqual(gleaner_reader.language_tag("cmn-Hans-CN", videos._ISO3), "zh-Hans-CN")

    def test_version(self):
        self.assertEqual(self.run_main("--version")[:2], (0, gleaner_reader.VERSION + "\n"))


class Unpack(unittest.TestCase):
    def test_reads_a_zip_behind_a_script_line_and_refuses_paths_outside(self):
        with tempfile.TemporaryDirectory() as root:
            source, target = os.path.join(root, "a"), os.path.join(root, "out")
            os.mkdir(target)
            data = io.BytesIO()
            with zipfile.ZipFile(data, "w") as z:
                z.writestr("pkg/__init__.py", "x = 1")
            pathlib.Path(source).write_bytes(b"#!/usr/bin/env python3\n" + data.getvalue())
            self.assertEqual(gleaner_unpack.main([source, target]), 0)
            self.assertTrue(os.path.exists(os.path.join(target, "pkg", "__init__.py")))
            with zipfile.ZipFile(source, "w") as z:
                z.writestr("../evil.py", "")
            with self.assertRaises(ValueError):
                gleaner_unpack.main([source, target])
            self.assertFalse(os.path.exists(os.path.join(root, "evil.py")))


if __name__ == "__main__":
    unittest.main()
