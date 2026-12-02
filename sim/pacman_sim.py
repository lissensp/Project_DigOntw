"""Pac-Man software simulator — functional model of the RTL game logic.

Mirrors src/pacman/pacman_logic.v and pacman_map.v so the game can be
exercised and regression-tested without FPGA tools.

Usage:
    python sim/pacman_sim.py            # run tests
    python sim/pacman_sim.py --play 60  # render 60 ticks of demo play
"""
import sys, random

MAP_STR = [
    "1111111111111111111111111111",
    "1000000000000110000000000001",
    "1011110111110110111110111101",
    "1011110111110110111110111101",
    "1011110111110110111110111101",
    "1000000000000000000000000001",
    "1011110110111111110110111101",
    "1011110110111111110110111101",
    "1000000110000110000110000001",
    "1111110111110110111110111111",
    "0000010111110110111110100000",
    "0000010110000000000110100000",
    "0000010110111001110110100000",
    "1111110110100000010110111111",
    "0000000000100000010000000000",
    "1111110110100000010110111111",
    "0000010110111111110110100000",
    "0000010110000000000110100000",
    "0000010110111111110110100000",
    "1111110110111111110110111111",
    "1000000000000110000000000001",
    "1011110111110110111110111101",
    "1011110111110110111110111101",
    "1000110000000000000000110001",
    "1110110110111111110110110111",
    "1110110110111111110110110111",
    "1000000110000110000110000001",
    "1011111111110110111111111101",
    "1011111111110110111111111101",
    "1000000000000000000000000001",
    "1111111111111111111111111111",
]
W, H = 28, 31
LEFT, DOWN, RIGHT, UP = 0, 1, 2, 3          # same encoding as RTL
DELTA = {LEFT: (-1, 0), DOWN: (0, 1), RIGHT: (1, 0), UP: (0, -1)}
REV = {LEFT: RIGHT, RIGHT: LEFT, UP: DOWN, DOWN: UP}
DCH = {LEFT: "<", DOWN: "v", RIGHT: ">", UP: "^"}


def is_wall(x, y):
    if 0 <= x < W and 0 <= y < H:
        return MAP_STR[y][x] == "1"
    return True


class PacmanGame:
    def __init__(self, seed=1):
        self.rng = random.Random(seed)
        self.reset()

    def reset(self):
        self.pellets = [[c == "0" for c in row] for row in MAP_STR]
        self.pellet_count = sum(r.count(True) for r in self.pellets)
        self.pac = [14, 23]
        self.ghosts = [[13, 11], [14, 11]]
        self.dir = self.dir_want = LEFT
        self.gdir = [LEFT, RIGHT]
        self.score = 0
        self.state = "IDLE"

    def start(self):
        self.reset()
        self.state = "PLAY"

    def free(self, x, y):
        return [not is_wall(*self._step(x, y, d)) for d in (LEFT, DOWN, RIGHT, UP)]

    @staticmethod
    def _step(x, y, d):
        dx, dy = DELTA[d]
        return x + dx, y + dy

    def _best_dir(self, g, gi):
        free = self.free(*g)
        cur = self.gdir[gi]
        best, bestd = cur, 1 << 30
        for d in (LEFT, DOWN, RIGHT, UP):
            if free[d] and d != REV[cur]:
                nx, ny = self._step(*g, d)
                dist = abs(nx - self.pac[0]) + abs(ny - self.pac[1])
                if dist < bestd:
                    best, bestd = d, dist
        return REV[cur] if bestd == 1 << 30 else best

    def set_dir_req(self, d):
        self.dir_want = d

    def tick(self):
        if self.state != "PLAY":
            return
        # pac
        pf = self.free(*self.pac)
        if pf[self.dir_want]:
            self.dir = self.dir_want
            self.pac = list(self._step(*self.pac, self.dir_want))
        elif pf[self.dir]:
            self.pac = list(self._step(*self.pac, self.dir))
        # eat
        x, y = self.pac
        if self.pellets[y][x]:
            self.pellets[y][x] = False
            self.pellet_count -= 1
            self.score += 10
        # ghosts
        self.gdir[0] = self._best_dir(self.ghosts[0], 0)
        self.ghosts[0] = list(self._step(*self.ghosts[0], self.gdir[0]))
        gf = self.free(*self.ghosts[1])
        cand = self.rng.choice((LEFT, DOWN, RIGHT, UP))
        if gf[cand] and cand != REV[self.gdir[1]]:
            self.gdir[1] = cand
        elif not gf[self.gdir[1]]:
            self.gdir[1] = REV[self.gdir[1]]
        self.ghosts[1] = list(self._step(*self.ghosts[1], self.gdir[1]))
        # outcomes
        if self.pac in self.ghosts:
            self.state = "LOSE"
        elif self.pellet_count == 0:
            self.state = "WIN"

    def render(self):
        rows = [list(r) for r in MAP_STR]
        for y in range(H):
            for x in range(W):
                if rows[y][x] == "0" and self.pellets[y][x]:
                    rows[y][x] = "."
                elif rows[y][x] == "0":
                    rows[y][x] = " "
                else:
                    rows[y][x] = "#"
        for i, (gx, gy) in enumerate(self.ghosts):
            rows[gy][gx] = "R" if i == 0 else "P"
        rows[self.pac[1]][self.pac[0]] = "C"
        return "\n".join("".join(r) for r in rows)


def run_tests():
    g = PacmanGame()
    fails = []

    # T1: pellet count at start
    g.start()
    assert g.pellet_count == 380, g.pellet_count

    # T2: pac blocked by wall — dir up from a tile with wall above
    g.pac = [1, 2]              # (1,2) is '1'? ensure below open test tile
    g.pac = [2, 1]              # open tile row1
    g.dir = g.dir_want = UP
    g.tick()
    if g.pac != [2, 1]:
        fails.append("T2 pac moved into wall")

    # T3: eats pellet
    g.pac = [1, 5]; g.dir = g.dir_want = RIGHT
    before = g.pellet_count
    g.tick()
    if g.pellet_count != before - 1:
        fails.append("T3 pellet not eaten")

    # T4: ghost never enters wall after many ticks
    g = PacmanGame(seed=7); g.start()
    for _ in range(300):
        g.set_dir_req(g.rng.choice((LEFT, DOWN, RIGHT, UP)))
        g.tick()
        for gx, gy in g.ghosts:
            if is_wall(gx, gy):
                fails.append("T4 ghost in wall")
        if is_wall(*g.pac):
            fails.append("T4 pac in wall")
        if g.state != "PLAY":
            break

    # T5: collision -> LOSE
    g = PacmanGame(); g.start()
    g.ghosts[0] = g.pac.copy()
    g.tick()
    if g.state != "LOSE":
        fails.append("T5 no lose on collision")

    # T6: win when pellets gone
    g = PacmanGame(); g.start()
    g.pellet_count = 1; g.pellets[g.pac[1]][g.pac[0]] = True
    g.dir = g.dir_want = LEFT   # stays (wall), but eat on tile still counts
    g.tick()
    if g.state != "WIN":
        fails.append("T6 no win when pellets exhausted")

    if fails:
        print("FAILURES:", *fails, sep="\n  ")
        return 1
    print("All pacman_sim tests passed (6)")
    return 0


def play(ticks):
    g = PacmanGame(seed=3)
    g.start()
    for t in range(ticks):
        g.set_dir_req(g.rng.choice((LEFT, DOWN, RIGHT, UP)))
        g.tick()
        if t % 10 == 0 or g.state != "PLAY":
            print(f"--- tick {t} state={g.state} score={g.score} ---")
            print(g.render())
        if g.state != "PLAY":
            break


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "--play":
        play(int(sys.argv[2]) if len(sys.argv) > 2 else 60)
    else:
        sys.exit(run_tests())
