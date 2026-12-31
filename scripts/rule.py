#!/usr/bin/env python3
"""Add or remove the DJI button rule in karabiner.json. All other rules and devices stay.

rule.py install CONFIG_JSON KARABINER_JSON    write the merged file to KARABINER_JSON.new
rule.py remove  KARABINER_JSON                same, without this rule
rule.py print   CONFIG_JSON                   print the rule for the Karabiner linter
"""
import json
import sys

PREFIX = "DJI Mic button"
IDS = {"vendor_id": 11427, "product_id": 16401}  # "Wireless Mic Rx": DJI Mic Mini receiver
NOW = "system.now.milliseconds"
DIR = "$HOME/.config/karabiner/dji-selector"
DEFAULTS = {
    "mode": "both",            # "both" = selector, "flow" = one press starts and stops Wispr Flow
    "safe_ms": 600,            # the mic changes its connection mode if two presses are faster than about 550 ms
    "slot_ms": 2000,           # time that each icon stays lit
    "overlay_delay_ms": 350,   # time from the press until the selector is on the screen
    "flow_key": "spacebar",
    "flow_modifiers": ["fn"],
}


def load_config(path):
    with open(path) as f:
        config = {**DEFAULTS, **json.load(f)}
    if config["mode"] not in ("both", "flow"):
        raise SystemExit("config: mode must be 'both' or 'flow'")
    if config["safe_ms"] < 550:
        raise SystemExit("config: safe_ms must be 550 or more, else the mic can change its connection mode")
    return config


def build_rule(c):
    def expr(text):
        return {"type": "expression_if", "expression": text}

    def is_on(name):
        return {"type": "variable_if", "name": name, "value": 1}

    def put(name, value):
        return {"set_variable": {"name": name, "value": value}}

    def stamp(name):
        return {"set_variable": {"name": name, "expression": NOW}}

    def run(script):
        return {"shell_command": f'/bin/sh "{DIR}/{script}" >/dev/null 2>&1 &'}

    flow = {"key_code": c["flow_key"], "repeat": False}
    if c["flow_modifiers"]:
        flow["modifiers"] = c["flow_modifiers"]
    swap = c["safe_ms"] + c["slot_ms"] + c["overlay_delay_ms"]
    end = swap + c["slot_ms"]
    too_fast = ([expr(f"{NOW} - dji_last < {c['safe_ms']}")], [{"key_code": "vk_none"}])

    if c["mode"] == "flow":
        steps = [too_fast, ([], [stamp("dji_last"), flow])]
    else:
        steps = [
            too_fast,
            # Flow listens: stop it. After 20 minutes the state is too old to trust.
            ([is_on("dji_flow_on"), expr(f"{NOW} - dji_start < 1200000")],
             [put("dji_flow_on", 0), stamp("dji_last"), flow]),
            # The selector is open: the time of the press selects the app.
            ([is_on("dji_open"), expr(f"{NOW} - dji_sel < {swap}")],
             [put("dji_open", 0), stamp("dji_last"), run("skydive.sh")]),
            ([is_on("dji_open"), expr(f"{NOW} - dji_sel < {end}")],
             [put("dji_open", 0), put("dji_flow_on", 1), stamp("dji_start"), stamp("dji_last"), flow,
              {"shell_command": "/usr/bin/pkill -x dji-selector"}]),
            # Nothing is open: press.sh stops Skydive or shows the selector.
            ([], [put("dji_flow_on", 0), put("dji_open", 1), stamp("dji_sel"), stamp("dji_last"), run("press.sh")]),
        ]
    device = {"type": "device_if", "identifiers": [IDS]}
    return {
        "description": f"{PREFIX} -> " + ("selector: Skydive, then Wispr Flow" if c["mode"] == "both" else "Wispr Flow"),
        "manipulators": [
            {"type": "basic", "conditions": [device] + conditions,
             "from": {"consumer_key_code": key, "modifiers": {"optional": ["any"]}}, "to": to}
            for conditions, to in steps for key in ("volume_increment", "volume_decrement")
        ],
    }


def is_ours(device):
    ident = device.get("identifiers", {})
    return all(ident.get(k) == v for k, v in IDS.items())


def merge(karabiner, rule):
    """Return the config with the rule, or without it when rule is None."""
    profiles = karabiner.setdefault("profiles", [])
    if not profiles:
        profiles.append({"name": "Default profile", "selected": True,
                         "virtual_hid_keyboard": {"keyboard_type_v2": "ansi"}})
    profile = next((p for p in profiles if p.get("selected")), profiles[0])
    rules = profile.setdefault("complex_modifications", {}).setdefault("rules", [])
    rules[:] = [r for r in rules if not r.get("description", "").startswith(PREFIX)]
    devices = profile.setdefault("devices", [])
    if rule is None:
        devices[:] = [d for d in devices if not is_ours(d)]
        return karabiner
    rules.append(rule)
    # Karabiner ignores devices that are not keyboards unless an entry turns them on.
    entry = {"identifiers": {"is_consumer": True, **IDS}, "ignore": False, "manipulate_caps_lock_led": False}
    for d in devices:
        if is_ours(d):
            d.update(entry)
            break
    else:
        devices.append(entry)
    return karabiner


def main(args):
    if args[:1] == ["print"] and len(args) == 2:
        print(json.dumps({"title": "DJI Mic Switch", "rules": [build_rule(load_config(args[1]))]}, indent=2))
        return
    if args[:1] == ["install"] and len(args) == 3:
        rule, path = build_rule(load_config(args[1])), args[2]
    elif args[:1] == ["remove"] and len(args) == 2:
        rule, path = None, args[1]
    else:
        raise SystemExit(__doc__)
    try:
        with open(path) as f:
            karabiner = json.load(f)
    except FileNotFoundError:
        karabiner = {}
    with open(path + ".new", "w") as f:
        json.dump(merge(karabiner, rule), f, indent=4)
        f.write("\n")


if __name__ == "__main__":
    main(sys.argv[1:])
