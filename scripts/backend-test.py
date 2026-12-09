#!/usr/bin/env python3
"""End-to-end tests for the Seni Supabase backend (RPCs + RLS), using throwaway test users.

    python3 -I scripts/backend-test.py

Creates users through the admin API (service role, from Secrets/supabase.env), signs them in
with the password grant, exercises every RPC including the failure paths, and deletes the users
again. Exits non-zero on the first failed expectation.
"""
import json
import os
import secrets
import sys
import time
import urllib.error
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ENV = {}
for line in open(os.path.join(ROOT, "Secrets", "supabase.env")):
    if "=" in line:
        k, v = line.strip().split("=", 1)
        ENV[k] = v
URL = ENV["SUPABASE_URL"]
ANON = ENV["SUPABASE_ANON_KEY"]
SERVICE = ENV["SUPABASE_SERVICE_ROLE_KEY"]


def call(method, path, body=None, token=None, key=ANON):
    req = urllib.request.Request(URL + path, method=method,
                                 data=None if body is None else json.dumps(body).encode())
    req.add_header("apikey", key)
    req.add_header("Content-Type", "application/json")
    req.add_header("Authorization", "Bearer " + (token or key))
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read().decode()
            return r.status, (json.loads(raw) if raw else None)
    except urllib.error.HTTPError as e:
        raw = e.read().decode()
        try:
            return e.code, json.loads(raw)
        except ValueError:
            return e.code, raw


passed = 0


def check(cond, label, detail=None):
    global passed
    if not cond:
        print("FAIL:", label, detail if detail is not None else "")
        cleanup()
        sys.exit(1)
    passed += 1
    print("  ok ", label)


users = []


def make_user(tag):
    email = f"test-{tag}-{secrets.token_hex(4)}@seni.test"
    password = secrets.token_urlsafe(18)
    s, u = call("POST", "/auth/v1/admin/users", {"email": email, "password": password, "email_confirm": True},
                key=SERVICE)
    assert s == 200, (s, u)
    users.append(u["id"])
    s, t = call("POST", "/auth/v1/token?grant_type=password", {"email": email, "password": password})
    assert s == 200, (s, t)
    return {"id": u["id"], "token": t["access_token"]}


def cleanup():
    for uid in users:
        call("DELETE", f"/auth/v1/admin/users/{uid}", key=SERVICE)


def rpc(user, name, **args):
    return call("POST", f"/rest/v1/rpc/{name}", args, token=user["token"] if user else None)


def err(resp):
    """The error message of a failed call, None for a successful one."""
    s, body = resp
    if 200 <= s < 300:
        return None
    return body.get("message") if isinstance(body, dict) else str(body)


try:
    print("users")
    a, b, c = make_user("a"), make_user("b"), make_user("c")

    print("anonymous access is refused")
    s, _ = call("POST", "/rest/v1/rpc/corner_snapshot", {})
    check(s in (401, 403, 404), "anon cannot call corner_snapshot", s)
    s, body = call("GET", "/rest/v1/corners?select=*")
    check(s in (401, 403) or body == [], "anon cannot read corners", (s, body))

    print("create corner")
    trackers = [{"id": "together", "title": "Birlikte kaç gün", "style": "daysSince"},
                {"id": "reunion", "title": "Kavuşmaya kaç gün", "style": "daysUntil"},
                {"id": "poop", "title": "Tuvalet ligi", "style": "versus"},
                {"id": "distance", "title": "Aranızda kaç km", "style": "distance"}]
    check(err(rpc(a, "create_corner", p_kind="love", p_my_name="  ", p_since="2025-01-01")) == "name_required",
          "empty name refused")
    s, corner = rpc(a, "create_corner", p_kind="love", p_my_name="Kaan", p_since="2025-01-01",
                    p_reunion="2026-12-24", p_trackers=trackers)
    check(s == 200 and isinstance(corner, str), "corner created", (s, corner))
    check(err(rpc(a, "create_corner", p_kind="love", p_my_name="Kaan", p_since="2025-01-01")) == "already_in_corner",
          "second corner refused")
    s, snap = rpc(a, "corner_snapshot")
    check(snap["kind"] == "love" and len(snap["members"]) == 1 and len(snap["trackers"]) == 4, "snapshot shape", snap)
    code = snap["inviteCode"]
    check(len(code) == 8 and code.isalnum() and code.upper() == code, "invite code format", code)

    print("strangers see nothing")
    s, snap_c = rpc(c, "corner_snapshot")
    check(snap_c is None, "outsider snapshot is null", snap_c)
    s, rows = call("GET", "/rest/v1/corners?select=*", token=c["token"])
    check(rows == [], "outsider cannot select corners", rows)
    check(err(rpc(c, "bump_tracker", p_corner=corner, p_tracker="poop")) == "not_member", "outsider cannot bump")
    check(err(rpc(c, "send_nudge", p_corner=corner)) == "not_member", "outsider cannot nudge")
    s, locs = call("GET", "/rest/v1/locations?select=*", token=a["token"])
    check(s in (401, 403) or locs == [], "locations table not readable", (s, locs))

    print("invites")
    s, peek = rpc(b, "peek_invite", p_code=code.lower() + " ")
    check(peek and peek["host"] == "Kaan" and peek["isFull"] is False, "peek (case/space-insensitive)", peek)
    s, none = rpc(b, "peek_invite", p_code="ZZZZZZZZ")
    check(none is None, "unknown code peeks null", none)
    check(err(rpc(b, "join_corner", p_code="ZZZZZZZZ", p_my_name="Ece")) == "invite_not_found", "bad code refused")
    s, joined = rpc(b, "join_corner", p_code=code, p_my_name="Ece")
    check(joined == corner, "b joined", joined)
    s, again = rpc(b, "join_corner", p_code=code, p_my_name="Ece")
    check(again == corner, "joining twice is idempotent", again)
    check(err(rpc(c, "join_corner", p_code=code, p_my_name="Mert")) == "corner_full", "pair capacity is 2")
    s, peek = rpc(c, "peek_invite", p_code=code)
    check(peek["isFull"] is True, "peek says full", peek)

    print("status, steps, distance")
    check(rpc(b, "set_status", p_state="onTheWay", p_source="auto", p_battery=0.42)[0] in (200, 204), "b set status")
    check(err(rpc(b, "set_status", p_state="flying")) is not None, "unknown state refused")
    rpc(b, "set_steps", p_steps=5320, p_day=time.strftime("%Y-%m-%d", time.gmtime()))
    rpc(a, "set_location", p_lat=41.0082, p_lon=28.9784)   # İstanbul
    rpc(b, "set_location", p_lat=39.9334, p_lon=32.8597)   # Ankara
    s, snap = rpc(a, "corner_snapshot")
    ece = next(m for m in snap["members"] if m["name"] == "Ece")
    me = next(m for m in snap["members"] if m["name"] == "Kaan")
    check(ece["status"]["state"] == "onTheWay" and ece["status"]["battery"] == 0.42, "a sees b's status", ece)
    check(ece["km"] is not None and 340 < ece["km"] < 360, "distance ~350 km", ece["km"])
    check(me["km"] is None, "no distance to self", me)
    check("lat" not in json.dumps(snap) and "lon" not in json.dumps(snap), "snapshot has no coordinates")
    check(ece["status"]["steps"] == 5320, "steps visible today", ece["status"])
    rpc(b, "clear_location")
    s, snap = rpc(a, "corner_snapshot")
    check(next(m for m in snap["members"] if m["name"] == "Ece")["km"] is None, "cleared location → no km")

    print("trackers")
    s, n = rpc(a, "bump_tracker", p_corner=corner, p_tracker="poop")
    check(n == 1, "a +1", n)
    rpc(b, "bump_tracker", p_corner=corner, p_tracker="poop")
    rpc(b, "bump_tracker", p_corner=corner, p_tracker="poop")
    s, n = rpc(a, "bump_tracker", p_corner=corner, p_tracker="poop", p_delta=-1)
    check(n == 0, "a -1 back to 0", n)
    s, n = rpc(a, "bump_tracker", p_corner=corner, p_tracker="poop", p_delta=-1)
    check(n == 0, "never below 0", n)
    check(err(rpc(a, "bump_tracker", p_corner=corner, p_tracker="poop", p_delta=5)) == "bad_delta", "delta ±1 only")
    # lead push: b went 1·1 → 2·1 (a real overtake) → exactly one record, for b; a's first +1 against 0 is not one
    s, leads = call("GET", f"/rest/v1/lead_pushes?corner_id=eq.{corner}&select=user_id,tracker_id", key=SERVICE)
    check(s == 200 and leads == [{"user_id": b["id"], "tracker_id": "poop"}], "overtake records one lead push (b)", (s, leads))
    rpc(a, "bump_tracker", p_corner=corner, p_tracker="poop")
    rpc(a, "bump_tracker", p_corner=corner, p_tracker="poop")
    rpc(a, "bump_tracker", p_corner=corner, p_tracker="poop")  # a 3 · b 2: a overtakes
    rpc(b, "bump_tracker", p_corner=corner, p_tracker="poop")
    rpc(b, "bump_tracker", p_corner=corner, p_tracker="poop")  # b 4 · a 3: b again, within 10 min
    s, leads = call("GET", f"/rest/v1/lead_pushes?corner_id=eq.{corner}&select=user_id,at&order=user_id", key=SERVICE)
    check(s == 200 and len(leads) == 2, "a's overtake recorded, b's repeat within 10 min not doubled", leads)
    s, outsider = call("GET", f"/rest/v1/lead_pushes?corner_id=eq.{corner}", token=a["token"])
    check(s in (401, 403) or outsider == [], "lead_pushes not readable by users", (s, outsider))
    for _ in range(3):
        rpc(a, "bump_tracker", p_corner=corner, p_tracker="poop", p_delta=-1)
    for _ in range(2):
        rpc(b, "bump_tracker", p_corner=corner, p_tracker="poop", p_delta=-1)  # back to a 0 · b 2 for the checks below
    s, snap = rpc(b, "corner_snapshot")
    poop = next(t for t in snap["trackers"] if t["id"] == "poop")
    check(poop["counts"].get(b["id"]) == 2 and poop["counts"].get(a["id"]) == 0, "counts per member", poop)
    print("goals")
    import datetime
    today = datetime.date.today().isoformat()
    rpc(a, "set_trackers", p_corner=corner, p_trackers=trackers + [{"id": "gym", "title": "Spor günleri", "style": "goal"}])
    s, on = rpc(a, "toggle_goal_day", p_corner=corner, p_tracker="gym", p_day=today)
    check(s == 200 and on is True, "a marks today", (s, on))
    s, snap = rpc(b, "corner_snapshot")
    gym = next(t for t in snap["trackers"] if t["id"] == "gym")
    check(gym["style"] == "goal" and gym["days"].get(a["id"]) == [today], "b sees a's day", gym)
    s, on = rpc(a, "toggle_goal_day", p_corner=corner, p_tracker="gym", p_day=today)
    check(on is False, "tapping again unmarks", on)
    check(err(rpc(a, "toggle_goal_day", p_corner=corner, p_tracker="poop", p_day=today)) == "not_goal", "only goals take days")
    check(err(rpc(a, "toggle_goal_day", p_corner=corner, p_tracker="gym", p_day="2020-01-01")) == "bad_day", "old days refused")
    check(err(rpc(c, "toggle_goal_day", p_corner=corner, p_tracker="gym", p_day=today)) == "not_member", "outsider cannot mark")
    s, rows = call("POST", "/rest/v1/tracker_days", {"corner_id": corner, "tracker_id": "gym", "user_id": a["id"], "day": today}, token=a["token"])
    check(s in (401, 403), "tracker_days not writable directly", s)
    rpc(a, "set_trackers", p_corner=corner, p_trackers=trackers[:2] + [{"id": "custom-x", "title": "Bulaşık", "style": "versus", "isCustom": True}])
    s, snap = rpc(b, "corner_snapshot")
    check([t["id"] for t in snap["trackers"]] == ["together", "reunion", "custom-x"], "set_trackers replaces + orders", snap["trackers"])

    print("corner edits")
    rpc(b, "update_corner", p_corner=corner, p_reunion="2027-01-05")
    s, snap = rpc(a, "corner_snapshot")
    check(snap["reunion"] == "2027-01-05", "reunion updated by member", snap["reunion"])
    rpc(b, "update_corner", p_corner=corner, p_clear_reunion=True)
    s, snap = rpc(a, "corner_snapshot")
    check(snap["reunion"] is None, "reunion cleared", snap["reunion"])
    rpc(b, "set_my_name", p_name="Ecem")
    s, snap = rpc(a, "corner_snapshot")
    check(any(m["name"] == "Ecem" for m in snap["members"]), "rename shows to partner")

    print("nudges")
    s, nid = rpc(b, "send_nudge", p_corner=corner, p_kind="miss")
    check(s == 200 and isinstance(nid, int), "b nudges", (s, nid))
    check(err(rpc(b, "send_nudge", p_corner=corner, p_kind="miss")) == "too_fast", "rate limited")
    s, snap = rpc(a, "corner_snapshot")
    check(snap["lastNudge"]["from"] == b["id"] and snap["lastNudge"]["kind"] == "miss", "a sees last nudge", snap["lastNudge"])
    s, snap = rpc(b, "corner_snapshot")
    check(snap["lastNudge"] is None, "own nudges are not 'received'", snap["lastNudge"])

    print("premium")
    check(err(rpc(c, "set_premium", p_corner=corner, p_until="2030-01-01T00:00:00Z")) == "not_member", "outsider cannot set premium")
    rpc(a, "set_premium", p_corner=corner, p_until="2027-01-01T00:00:00Z")
    rpc(a, "set_premium", p_corner=corner, p_until="2026-12-01T00:00:00Z")
    s, snap = rpc(b, "corner_snapshot")
    check(snap["premiumUntil"].startswith("2027-01-01"), "premium never shrinks, visible to member", snap["premiumUntil"])

    print("crew capacity 6")
    s, crew = rpc(c, "create_corner", p_kind="crew", p_my_name="Mert", p_since="2020-05-05", p_name="Kızlar")
    s, snap = rpc(c, "corner_snapshot")
    ccode = snap["inviteCode"]
    extra = [make_user(f"x{i}") for i in range(6)]
    results = [err(rpc(u, "join_corner", p_code=ccode, p_my_name=f"Üye{i}")) for i, u in enumerate(extra)]
    check(results[:5] == [None] * 5 and results[5] == "corner_full", "5 join, the 7th is refused", results)

    print("leave + ownership")
    rpc(a, "leave_corner", p_corner=corner)
    s, snap = rpc(b, "corner_snapshot")
    check(snap["createdBy"] == b["id"] and len(snap["members"]) == 1, "creator left → b owns", snap.get("createdBy"))
    s, snap = rpc(a, "corner_snapshot")
    check(snap is None, "a has no corner after leaving", snap)
    s, rejoin = rpc(a, "join_corner", p_code=code, p_my_name="Kaan")
    check(rejoin == corner, "a can rejoin with the same code", rejoin)

    print("delete account")
    s, _ = rpc(b, "delete_my_account")
    check(s in (200, 204), "b deleted", s)
    users.remove(b["id"])
    s, snap = rpc(a, "corner_snapshot")
    check(len(snap["members"]) == 1 and snap["createdBy"] == a["id"], "b gone from corner, a owns", snap)
    s, snap = rpc(c, "corner_snapshot")
    check(snap["kind"] == "crew", "other corners untouched")

    print(f"\nALL {passed} CHECKS PASSED")
finally:
    cleanup()
