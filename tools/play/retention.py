"""Read a single test build's Firebase events as NDJSON. Emit aggregates only."""

import argparse
import json
import sys
from collections import defaultdict
from datetime import date
from statistics import median

DAY = 86_400_000_000  # event_timestamp is in microseconds
GAP = DAY // 48
EVENTS = {"pc_activity", "pc_flush_result", "pc_ad_impression", "pc_rewarded_view",
          "pc_iap_success", "pc_offer_shown", "pc_offer_open"}
FIELDS = {"type", "product", "flush", "cycle", "playSeconds", "count", "seconds",
          "balance", "sessionsCount"}


def events_by_install(records, end):
    grouped = defaultdict(list)
    for row in records:
        name = row["event_name"]
        if name not in EVENTS or not row.get("user_pseudo_id"):
            continue
        stamp = int(row["event_timestamp"])
        if stamp >= end:
            continue
        event = {"name": name, "time": stamp, "day": stamp // DAY}
        for param in row.get("event_params", []):
            key = param["key"]
            if key not in FIELDS:
                continue
            value = param["value"]
            if value.get("int_value") is not None:
                event[key] = int(value["int_value"])
            else:
                event[key] = value.get("string_value")
        grouped[row["user_pseudo_id"]].append(event)
    return grouped.values()


def distribution(values):
    return {"n": len(values), "median": round(median(values), 4) if values else None}


def ratio(count, eligible):
    return {"n": count, "eligible": eligible,
            "percent": round(count * 100 / eligible, 2) if eligible else None}


def report(records, through):
    last_day = (through - date(1970, 1, 1)).days
    end = (last_day + 1) * DAY
    cohort = []
    balances, rates, durations, purchases = [], [], [], []
    flushes = {1: [], 10: [], 25: []}
    following_ad, following_25, stalled, starter, starter_clicks = [], [], [], [], []
    impressions = completions = 0
    for rows in events_by_install(records, end):
        rows.sort(key=lambda e: e["time"])
        activity = [e for e in rows if e["name"] == "pc_activity"]
        if not activity:
            continue
        if activity[-1]["day"] == last_day:
            balances.append(activity[-1]["balance"])
        seconds = sum(e["seconds"] for e in activity if e["seconds"] > 0)
        if seconds:
            rates.append(sum(e["count"] for e in activity if e["seconds"] > 0) / seconds)
        ads = [e for e in rows if e["name"] == "pc_ad_impression"]
        impressions += sum(e["type"] == "rewarded" for e in ads)
        completions += sum(e["name"] == "pc_rewarded_view" for e in rows)
        # Exclude installs first observed after the initial session or first Flush
        # from acquisition metrics. Never backfill pre-consent events.
        start = activity[0]
        if start["type"] != "start" or start["sessionsCount"] != 1 or start["flush"] or start["cycle"]:
            continue
        rows = [e for e in rows if e["time"] >= start["time"]]
        sessions = [start]
        for a, b in zip(activity, activity[1:]):
            if b["time"] - a["time"] >= GAP:
                sessions.append(b)
        boundary = sessions[1]["time"] if len(sessions) > 1 else end
        if len(sessions) > 1 or end - activity[-1]["time"] >= GAP:
            durations.append(max(e["playSeconds"] for e in activity if e["time"] < boundary))
        inter = [e for e in rows if e["name"] == "pc_ad_impression" and e["type"] == "interstitial"]
        cohort.append({"age": last_day - start["day"],
                       "days": {e["day"] - start["day"] for e in activity},
                       "second": len(sessions) > 1 and sessions[1]["day"] == start["day"],
                       "ads": min(2, sum(e["time"] < boundary for e in inter))})

        def no_return(event):
            # Require a separate session in the seven days following the event.
            return not any(event["time"] < s["time"] <= event["time"] + 7 * DAY for s in sessions[1:])

        if inter and inter[0]["time"] + 7 * DAY < end:
            following_ad.append(no_return(inter[0]))
        milestones = {}
        for e in rows:
            if e["name"] == "pc_flush_result" and e["cycle"] == 0:
                milestones.setdefault(e["flush"], e)
        for level, values in flushes.items():
            if level in milestones:
                values.append(milestones[level]["playSeconds"])
        if 25 in milestones and milestones[25]["time"] + 7 * DAY < end:
            following_25.append(no_return(milestones[25]))
            stalled.append(50 not in milestones or milestones[50]["time"] > milestones[25]["time"] + 7 * DAY)
        paid = [e for e in rows if e["name"] == "pc_iap_success"]
        if paid:
            purchases.append(paid[0]["playSeconds"])
        if 2 in milestones:
            opened = milestones[2]["time"]
            if opened + 3 * DAY <= end:
                starter.append(any(e["product"] == "starter_pack" and opened <= e["time"] < opened + 3 * DAY
                                   for e in paid))
        cards = [e for e in rows if e.get("product") == "starter_pack"]
        if any(e["name"] == "pc_offer_shown" for e in cards):
            starter_clicks.append(any(e["name"] == "pc_offer_open" for e in cards))

    def retention(group, day):
        mature = [p for p in group if p["age"] >= day]
        return ratio(sum(day in p["days"] for p in mature), len(mature))

    return {
        "through_utc": through.isoformat(), "early_opt_in_installs": len(cohort),
        "flush_active_seconds": {str(k): distribution(v) for k, v in flushes.items()},
        "manual_taps_per_active_second": distribution(rates),
        "first_session_observed_seconds": distribution(durations),
        "same_day_second_session": ratio(sum(p["second"] for p in cohort), len(cohort)),
        "retention": {f"D{d}": retention(cohort, d) for d in (1, 7, 30)},
        "by_first_session_interstitials": {
            group: {f"D{d}": retention([p for p in cohort if p["ads"] == n], d) for d in (1, 7)}
            for n, group in enumerate(("0", "1", "2+"))},
        "no_return_7d_after_first_interstitial": ratio(sum(following_ad), len(following_ad)),
        "no_return_7d_after_f25": ratio(sum(following_25), len(following_25)),
        "no_f50_within_7d_after_f25": ratio(sum(stalled), len(stalled)),
        "rewarded_completion": ratio(completions, impressions),
        "rewarded_unmatched": completions > impressions,
        "starter_purchase_per_f2_72h": ratio(sum(starter), len(starter)),
        "starter_card_open": ratio(sum(starter_clicks), len(starter_clicks)),
        "first_purchase_active_seconds": distribution(purchases),
        "active_gtp_last_day": distribution(balances),
        "gtp_at_least_2000": median(balances) >= 2000 if balances else None,
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--through", required=True, type=date.fromisoformat,
                        help="Last complete UTC day, YYYY-MM-DD")
    args = parser.parse_args()
    try:
        result = report((json.loads(line) for line in sys.stdin if line.strip()), args.through)
    except (ValueError, KeyError, TypeError, AttributeError):
        sys.exit("Invalid or incompatible event export. Check the build and parameter schema.")
    print(json.dumps(result, indent=2))
