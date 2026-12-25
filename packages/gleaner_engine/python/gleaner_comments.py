"""Collects a comment thread as completely as the platform allows.

TikTok often says "no more pages" too early, with no error. A second walk over
the same pages returns more. So the first pass is followed by a few refill
passes while the platform's own counter says something is missing. Comments are
merged by id and nothing that is held is ever dropped.

No network code here: the caller passes the two fetch functions.
"""
import time

REFILL_PASSES = 3
REFILL_SECONDS = 90
PAUSE = 0.5            # seconds between requests


def collect(fetch_comments, fetch_replies, total, top=None, per=None, report=lambda held: None,
            sleep=time.sleep, clock=time.monotonic):
    """Walk the thread, then refill.

    fetch_comments(cursor) and fetch_replies(comment_id, cursor) return
    (list of comments, next cursor or None). A comment is a dict with `id` and
    `reply_count`. total: the platform's counter, or None. top and per: most
    top-level comments and most replies under each, None for all.

    Returns {"comments", "replies": {id: [...]}, "held", "complete", "error",
    "passes": [held after each pass]}.
    """
    comments, replies, stuck = {}, {}, set()
    requests = 0
    error = None

    def held():
        return len(comments) + sum(len(r) for r in replies.values())

    def wanted_replies(comment):
        count = comment.get("reply_count") or 0
        return count if per is None else min(count, per)

    def short():
        return [c for c in comments.values() if len(replies.get(c["id"], ())) < wanted_replies(c)]

    def top_missing():
        if top is not None and len(comments) >= top:
            return False
        # Replies left out by the preset are not missing: count what is known to exist.
        return total is not None and len(comments) + sum(c.get("reply_count") or 0 for c in comments.values()) < total

    def walk(fetch, into, limit, deadline):
        """Read pages into the dict until the last page, the limit or the deadline."""
        nonlocal requests
        cursor, seen = None, set()
        while limit is None or len(into) < limit:
            if deadline is not None and clock() >= deadline:
                return
            if requests:
                sleep(PAUSE)
            requests += 1
            rows, cursor = fetch(cursor)
            for row in rows:
                if row["id"] in into:
                    # The counter may have grown; the text stays as first read.
                    into[row["id"]]["reply_count"] = max(into[row["id"]].get("reply_count") or 0, row.get("reply_count") or 0)
                elif limit is None or len(into) < limit:
                    into[row["id"]] = row
            report(held())
            if cursor is None or cursor in seen:
                return
            seen.add(cursor)

    passes = []
    deadline = None
    for number in range(1 + REFILL_PASSES):
        before = held()
        try:
            if number == 0 or top_missing():
                walk(fetch_comments, comments, top, deadline)
            for comment in short():
                cid = comment["id"]
                if cid in stuck:
                    continue
                if deadline is not None and clock() >= deadline:
                    break
                mine = replies.setdefault(cid, {})
                had = len(mine)
                walk(lambda cursor, cid=cid: fetch_replies(cid, cursor), mine, per, deadline)
                if number and len(mine) == had:
                    stuck.add(cid)       # asked again, nothing new
        except Exception as e:           # keep what is held; the caller reports the reason
            error = e
        passes.append(held())
        if error or not (top_missing() or short()):
            break
        if number and held() == before:
            break
        deadline = deadline or clock() + REFILL_SECONDS

    return {
        "comments": list(comments.values()),
        "replies": {cid: list(rows.values()) for cid, rows in replies.items()},
        "held": held(),
        "complete": error is None and not top_missing() and not short(),
        "error": error,
        "passes": passes,
    }
