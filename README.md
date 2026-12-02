# Project_DigOntw — FPGA Game(s) on PYNQ-Z2

This branch (`feature/pacman-game`) implements a **Pac-Man** game in Verilog
targeting the Digilent PYNQ-Z2 (VGA out, push buttons in). The original Vivado
project archive remains at the repo root as `project pacman.xpr.zip`.

## Layout

```
src/shared/      VGA timing (640x480@60), counters, button debounce
src/pacman/      pacman_map.v (maze ROM + pellet RAM)
                 pacman_logic.v (movement FSM, 2 ghosts, score, win/lose)
                 pacman_render.v (tile-based pixel renderer)
src/top_pacman.v top level: 125 MHz in, VGA + LEDs out
tb/tb_pacman.v   Verilog testbench (frame dump + assertions)
sim/             Python software simulators (functional models of the RTL)
constrs/         PYNQ-Z2 pin constraints
```

## Controls

`iBtn = {up, down, left, right}`, `iStart` starts/restarts. LEDs show
`{lose, win, in_game, alive}`.

## Simulation

Software simulator (no tools needed):

```
python sim/pacman_sim.py            # self-tests
python sim/pacman_sim.py --play 60  # ASCII-rendered demo game
python sim/run_all_tests.py         # all sims
```

RTL testbench (needs Icarus Verilog or Vivado xsim):

```
iverilog -o tb_pacman tb/tb_pacman.v src/top_pacman.v src/shared/*.v src/pacman/*.v
vvp tb_pacman        # writes frame.ppm and prints PASS/FAIL
```

## Notes vs. the original project

- `VideoTimeModule` vertical timing corrected to standard VGA (was 16/96/48,
  now FP=10, PW=2, BP=33 per the 640x480@60 spec).
- `Map_ROM.v` logic cleaned into `pacman_map.v`; same 28x31 maze and the same
  wall/pellet/around-pac signaling style.
- A 25 MHz pixel clock is expected; `top_pacman` uses a divider for
  portability — on hardware use a clocking wizard for an exact 25 MHz.
