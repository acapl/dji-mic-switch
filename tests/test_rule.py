"""Tests for the Karabiner rule. Run: python3 -m unittest discover tests"""
import json, os, sys, tempfile, unittest
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "scripts"))
import rule  # noqa: E402

KEY = "volume_increment"


class Button:
    """Small simulator of the Karabiner features that the rule uses."""
    def __init__(self, r):
        self.steps = [m for m in r["manipulators"] if m["from"]["consumer_key_code"] == KEY]
        self.vars = {}

    def holds(self, cond, now):
        if cond["type"] == "variable_if":
            return self.vars.get(cond["name"], 0) == cond["value"]
        if cond["type"] == "expression_if":
            left, limit = cond["expression"].split(" < ")
            return now - self.vars.get(left.split(" - ")[1], 0) < int(limit)
        return True

    def press(self, ms):
        now = 10_000_000 + ms
        step = next(m for m in self.steps if all(self.holds(c, now) for c in m["conditions"]))
        for e in step["to"]:
            if "set_variable" in e:
                v = e["set_variable"]
                self.vars[v["name"]] = now if "expression" in v else v["value"]
        for e in step["to"]:
            if "press.sh" in e.get("shell_command", ""): return "selector"
            if "skydive.sh" in e.get("shell_command", ""): return "skydive"
            if e.get("key_code") == "spacebar": return "flow"
        return "ignored"


def button(**settings):
    return Button(rule.build_rule({**rule.DEFAULTS, **settings}))


class Presses(unittest.TestCase):
    def check(self, b, *presses):
        for ms, expected in presses:
            self.assertEqual(b.press(ms), expected, f"press at {ms} ms")

    def test_choose_skydive(self):
        self.check(button(), (0, "selector"), (1500, "skydive"))

    def test_choose_flow_then_stop(self):
        self.check(button(), (0, "selector"), (3500, "flow"), (60_000, "flow"), (70_000, "selector"))

    def test_fast_second_press_is_ignored(self):
        self.check(button(), (0, "selector"), (300, "ignored"), (1500, "skydive"))

    def test_timeout_opens_selector_again(self):
        self.check(button(), (0, "selector"), (6000, "selector"), (7500, "skydive"))

    def test_flow_only(self):
        self.check(button(mode="flow"), (0, "flow"), (200, "ignored"), (5000, "flow"))

    def test_one_shell_command_per_press(self):
        for m in rule.build_rule(rule.DEFAULTS)["manipulators"]:
            self.assertLessEqual(sum("shell_command" in e for e in m["to"]), 1)


class Merge(unittest.TestCase):
    def setUp(self):
        self.other = {"description": "My own rule", "manipulators": []}
        self.device = {"identifiers": {"vendor_id": 1, "product_id": 2}, "ignore": True}
        self.config = {"global": {"x": 1}, "profiles": [{"name": "A"}, {
            "name": "B", "selected": True, "devices": [self.device], "complex_modifications": {"rules": [self.other]}}]}

    def test_keeps_other_rules_and_does_not_duplicate(self):
        r = rule.build_rule(rule.DEFAULTS)
        out = rule.merge(rule.merge(self.config, r), r)
        p = out["profiles"][1]
        self.assertEqual([x["description"] for x in p["complex_modifications"]["rules"]], ["My own rule", r["description"]])
        self.assertEqual(len(p["devices"]), 2)
        self.assertEqual(out["global"], {"x": 1})
        self.assertEqual(out["profiles"][0], {"name": "A"})

    def test_remove_restores_the_original(self):
        before = json.loads(json.dumps(self.config))
        self.assertEqual(rule.merge(rule.merge(self.config, rule.build_rule(rule.DEFAULTS)), None), before)

    def test_new_config(self):
        self.assertEqual(len(rule.merge({}, rule.build_rule(rule.DEFAULTS))["profiles"]), 1)

    def test_unsafe_gap_is_refused(self):
        with tempfile.NamedTemporaryFile("w", suffix=".json") as f:
            f.write('{"safe_ms": 300}'); f.flush()
            with self.assertRaises(SystemExit): rule.load_config(f.name)


if __name__ == "__main__":
    unittest.main()
