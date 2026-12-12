#!/usr/bin/env python3
# -----------------------------------------------------------------------------
# elite_training.selftest.py -- offline determinism proof for Elite Training.
#
# The game server cannot be unit-tested from the shell, so this loads the two
# custom Lua files in an embedded Lua (via the Python `lupa` package), stubs the
# handful of globals they touch at load time, and exercises E.rollAugments.
#
#   pip install lupa      (once)
#   python modules/custom/lua/elite_training.selftest.py
#
# Exit 0 = all checks pass. It changes nothing and never contacts the server.
# -----------------------------------------------------------------------------
import sys, os, statistics
from lupa import LuaRuntime

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "elite_training_data.lua")
ENG  = os.path.join(HERE, "elite_training.lua")

lua = LuaRuntime(unpack_returned_tuples=True)
g = lua.globals()
lua.execute("""
xi = { regime = {},
       augment  = { kind = { HAS_AUGMENTS = 1 }, subKind = { STANDARD = 0 } },
       itemFlag = { EXCLUSIVE = 0x4000, RARE = 0x8000 }, objType = { MOB = 0x04 },
       allegiance = { MOB = 0 }, mobMod = { NO_DROPS = 0, NO_DESPAWN = 1 } }
bit = { band=function(a,b) return a & b end, bor=function(a,b) return a | b end,
        lshift=function(a,b) return a << b end }
-- The engine require()s module_utils + caskets and registers a casket override via the module
-- framework; none of that exists in this sandbox, so stub them so the file still loads.
require = function() return nil end
Module = { new = function() return { addOverride = function() end } end }
""")

# syntax-compile first (clear error if a file is malformed), then load
for f in (DATA, ENG):
    code = open(f, encoding="utf-8").read()
    try:
        lua.compile(code)
    except Exception as e:
        print(f"SYNTAX FAIL {f}\n  {e}"); sys.exit(1)
    lua.execute(code)

E = g.xi.regime.elite
fails, checks = [], 0
def ok(c, m):
    global checks; checks += 1
    if not c: fails.append(m)

zones = list(E.zone.keys())
ok(len(zones) == 30, f"expected 30 zones, got {len(zones)}")
tc = {}
for zid in zones:
    z = E.zone[zid]; t = int(z.tier); tc[t] = tc.get(t, 0) + 1
    ok(0 <= t <= 7, f"zone {zid} tier {t} out of range")
    ok(z.family is not None and E.template[z.family] is not None,
       f"zone {zid} family '{z.family}' has no template")
    ok(int(z.equipLvl) >= 1 and int(z.sealCap) >= 1 and int(z.gilCap) >= 1,
       f"zone {zid} bad caps")
for t in range(8):
    ok(t in tc, f"no zone for tier {t}")
    ok(E.tierLevel[t] is not None and int(E.tierLevel[t]) > 0, f"tierLevel[{t}] missing")

for _ in range(4000):
    out = list(E.rollAugments(3, False).values())
    ok(1 <= len(out) <= 3, f"normal count {len(out)} out of 1..3")
    ids = [int(a.id) for a in out]
    ok(len(ids) == len(set(ids)), "normal: duplicate augment id")

# Cursed augments are identified by augment id (the stat-DOWN ids in E.negativePool), NOT by a
# negative value. The fix stores a POSITIVE magnitude on a down-id (e.g. VIT- = id 521, value 2) so
# the 5-bit unsigned potency field never wraps (-2 -> +31). Assert cursed augments both roll in
# random mode AND are always positive -- a non-positive one would reintroduce the wrap bug.
cursed_ids = set(int(e.id) for e in list(E.negativePool.values()))
curs = False
def vals(tier, n=3000):
    global curs; out = []
    for _ in range(n):
        lst = list(E.rollAugments(tier, True).values())
        ok(1 <= len(lst) <= 4, f"random count {len(lst)} out of 1..4 (tier {tier})")
        ids = [int(a.id) for a in lst]
        ok(len(ids) == len(set(ids)), "random: duplicate augment id")
        for a in lst:
            v = int(a.value); out.append(v)
            if int(a.id) in cursed_ids:
                curs = True
                ok(v > 0, f"cursed augment id {int(a.id)} value {v} not positive (5-bit wrap risk)")
    return out
p0 = statistics.mean([abs(x) for x in vals(0)])
p7 = statistics.mean([abs(x) for x in vals(7)])
ok(p7 > p0 * 1.5, f"scaling weak: tier0={p0:.2f} tier7={p7:.2f}")
ok(curs, "random mode produced no cursed augment in 6000 rolls")

print(f"checks: {checks}  |  tier zone counts: {dict(sorted(tc.items()))}")
print(f"random scaling: tier0 mean|v|={p0:.2f}  tier7 mean|v|={p7:.2f}  (x{p7/p0:.1f})")
print(f"cursed augment observed: {curs}")
if fails:
    print(f"\n{len(fails)} FAILURES:")
    for m in fails[:25]: print("  -", m)
    sys.exit(1)
print("\nALL PASS")
