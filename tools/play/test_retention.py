import json
import unittest
from datetime import date, timedelta

from retention import DAY, GAP, report

START = date(2026, 1, 1)
BASE = (START - date(1970, 1, 1)).days * DAY


def event(name, at, user="private", **params):
    fields = [{"key": k, "value": {"string_value" if isinstance(v, str) else "int_value": str(v)}}
              for k, v in params.items()]
    return {"user_pseudo_id": user, "event_timestamp": str(BASE + at),
            "event_name": "pc_" + name, "event_params": fields}


def activity(at, kind="start", user="private", **changes):
    data = dict(type=kind, sessionsCount=1, flush=0, cycle=0, balance=100,
                count=0, seconds=0, playSeconds=0)
    return event("activity", at, user, **(data | changes))


class RetentionReport(unittest.TestCase):
    def test_partial_follow_up(self):
        rows = [activity(0), activity(200, "resume"), activity(GAP+300, "resume"),
                activity(DAY, "start", sessionsCount=2), activity(6*DAY, user="late"),
                activity(8*DAY, user="future"), activity(2*DAY, user="existing", flush=2)]
        result = report(reversed(rows), START + timedelta(days=7))
        self.assertEqual(result["early_opt_in_installs"], 2)
        self.assertEqual(result["same_day_second_session"]["percent"], 50)
        self.assertEqual(result["retention"]["D1"]["n"], 1)
        self.assertEqual(result["retention"]["D7"]["eligible"], 1)
        self.assertIsNone(result["retention"]["D30"]["percent"])
        self.assertIsNone(result["gtp_at_least_2000"])
        self.assertNotIn("private", json.dumps(result))

    def test_funnel(self):
        rows = [activity(0), activity(60_000_000, "pulse", seconds=60, count=180, playSeconds=60),
                event("flush_result", 360_000_000, flush=1, cycle=0, playSeconds=360),
                event("flush_result", 800_000_000, flush=2, cycle=0, playSeconds=800),
                event("offer_shown", 900_000_000, product="starter_pack"),
                event("iap_success", 910_000_000, product="starter_pack", playSeconds=910),
                event("ad_impression", 1300_000_000, type="interstitial"),
                event("ad_impression", 2000_000_000, type="interstitial"),
                activity(DAY, "resume", playSeconds=2500),
                event("ad_impression", DAY+500, type="rewarded"),
                event("ad_impression", DAY+900, type="rewarded"),
                event("rewarded_view", DAY+950),
                event("flush_result", DAY+1000, flush=25, cycle=0, playSeconds=17000),
                event("flush_result", DAY+1200, flush=1, cycle=1, playSeconds=18000),
                activity(10*DAY, balance=2000)]
        result = report(rows, START + timedelta(days=10))
        self.assertEqual(result["flush_active_seconds"]["1"]["median"], 360)
        self.assertEqual(result["manual_taps_per_active_second"]["median"], 3)
        self.assertEqual(result["by_first_session_interstitials"]["2+"]["D1"]["n"], 1)
        self.assertEqual(result["no_return_7d_after_first_interstitial"]["n"], 0)
        self.assertEqual(result["no_return_7d_after_f25"]["n"], 1)
        self.assertEqual(result["no_f50_within_7d_after_f25"]["n"], 1)
        self.assertEqual(result["rewarded_completion"]["percent"], 50)
        self.assertEqual(result["starter_purchase_per_f2_72h"]["n"], 1)
        self.assertEqual(result["starter_card_open"]["n"], 0)
        self.assertEqual(result["first_purchase_active_seconds"]["median"], 910)
        self.assertTrue(result["gtp_at_least_2000"])
        partial = report(rows, START + timedelta(days=1))
        self.assertIsNone(partial["starter_purchase_per_f2_72h"]["percent"])
        self.assertIsNone(partial["no_return_7d_after_f25"]["percent"])

    def test_empty(self):
        result = report([], START)
        self.assertEqual(result["early_opt_in_installs"], 0)
        self.assertIsNone(result["rewarded_completion"]["percent"])
