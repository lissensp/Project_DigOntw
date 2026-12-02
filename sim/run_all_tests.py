"""Run all game simulators' self-tests. Stdlib only."""
import importlib, sys, os

sys.path.insert(0, os.path.dirname(__file__))

GAMES = ["pacman_sim"]
try:
    GAMES += ["snake_sim", "bubble_sim", "doom_sim", "duke_sim"]
except Exception:
    pass

rc = 0
for name in GAMES:
    try:
        mod = importlib.import_module(name)
    except ImportError:
        continue
    print(f"== {name} ==")
    rc |= mod.run_tests()

sys.exit(rc)
