# Project_DigOntw — FPGA Game Library on PYNQ-Z2

This branch (`feature/game-library`) extends the Pac-Man branch into a
**game library** that keeps the exact same signaling logic (VGA timing,
debounced buttons, RGB/sync outputs) but multiplexes several games behind a
switch-selectable top level.

## Games (`iSel`)

| iSel  | Game                | Module                                   |
|-------|---------------------|------------------------------------------|
| 000   | Pac-Man             | `src/pacman/*` (as on the pacman branch) |
| 001   | Snake               | `src/games/snake_game.v`                 |
| 010   | Bubble Breaker      | `src/games/bubble_game.v`                |
| 011   | DOOM-lite           | `src/games/raycast_game.v` VARIANT=0     |
| 100   | DUKE 3D-lite        | `src/games/raycast_game.v` VARIANT=1     |
| 101   | DUKE-lite platform  | `src/games/duke_game.v`                  |

### Honest scope note on Doom / Duke Nukem

Full ports of Doom or Duke Nukem are not feasible as bespoke FPGA game logic
(they are ~100k-line software engines). What is implemented instead:

- **DOOM-lite / DUKE 3D-lite**: a real texture-mapped-style raycasting
  engine (DDA-style ray march, fixed point, per-column wall heights,
  distance shading, muzzle flash). The DUKE variant shares the engine with a
  different map and palette — the same relationship Duke3D had to its genre.
- **DUKE-lite platform**: a Duke Nukem 1/2-style side-view run/jump/shoot
  game with enemies and scoring — this covers the other "versions" of Duke.

## Common signaling contract

Every game module exposes the same interface:

```
iClk, iRst, iStart, iDirReq[3:0] ({up,down,left,right}), iFire,
iCountH[9:0], iCountV[9:0], iActive -> oRed/oGreen/oBlue[7:0], oState[2:0]
```

`top_games.v` owns the `VideoTimeModule` and button debouncers and muxes the
selected game's RGB onto the VGA port.

## Layout

```
src/shared/   VGA timing, counters, button debounce
src/pacman/   Pac-Man map/logic/render
src/games/    snake, bubble breaker, raycaster (doom+duke3d), duke platformer
src/top_games.v   selectable top level
tb/           Verilog testbenches (tb_pacman.v, tb_games.v)
sim/          Python software simulators with self-tests
constrs/      PYNQ-Z2 pin constraints
```

## Simulation

Software simulators (stdlib only):

```
python sim/run_all_tests.py        # all game tests
python sim/pacman_sim.py --play 60 # ASCII demo of each game
python sim/snake_sim.py  --play
python sim/bubble_sim.py --play
python sim/doom_sim.py   --play    # ASCII raycast render
python sim/duke_sim.py   --play
```

RTL testbenches (Icarus Verilog or Vivado xsim):

```
iverilog -o tb_pacman tb/tb_pacman.v src/top_pacman.v src/shared/*.v src/pacman/*.v
vvp tb_pacman
iverilog -o tb_games tb/tb_games.v src/top_games.v src/shared/*.v src/pacman/*.v src/games/*.v
vvp tb_games
```
