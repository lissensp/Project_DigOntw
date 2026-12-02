"""Snake simulator — functional model of src/games/snake_game.v."""
import sys, random

GW, GH, MAXLEN = 40, 30, 128
D_LEFT, D_DOWN, D_RIGHT, D_UP = 0, 1, 2, 3
DELTA = {D_LEFT: (-1,0), D_DOWN: (0,1), D_RIGHT: (1,0), D_UP: (0,-1)}
OPP = {D_LEFT: D_RIGHT, D_RIGHT: D_LEFT, D_UP: D_DOWN, D_DOWN: D_UP}


class SnakeGame:
    def __init__(self, seed=1):
        self.rng = random.Random(seed)
        self.reset()

    def reset(self):
        self.body = [(10,15),(9,15),(8,15)]   # head first
        self.dir = D_RIGHT
        self.food = (20,15)
        self.state = "IDLE"

    def start(self):
        self.reset(); self.state = "PLAY"

    def set_dir(self, d):
        if self.state == "PLAY" and d != OPP[self.dir]:
            self.dir = d

    def tick(self):
        if self.state != "PLAY":
            return
        hx, hy = self.body[0]
        dx, dy = DELTA[self.dir]
        n = (hx+dx, hy+dy)
        if not (0 <= n[0] < GW and 0 <= n[1] < GH) or n in self.body:
            self.state = "LOSE"; return
        self.body.insert(0, n)
        if n == self.food:
            if len(self.body) >= MAXLEN:
                self.state = "WIN"; return
            self._spawn_food()
        else:
            self.body.pop()

    def _spawn_food(self):
        while True:
            f = (self.rng.randrange(GW), self.rng.randrange(GH))
            if f not in self.body:
                self.food = f; return

    def render(self):
        grid = [[" "]*GW for _ in range(GH)]
        for i,(x,y) in enumerate(self.body):
            grid[y][x] = "@" if i==0 else "o"
        grid[self.food[1]][self.food[0]] = "*"
        return "\n".join("".join(r) for r in grid)


def run_tests():
    fails = []
    g = SnakeGame(); g.start()

    # T1: moves right
    g.tick()
    if g.body[0] != (11,15): fails.append("T1 head did not move")

    # T2: reverse direction rejected
    g.set_dir(D_LEFT); g.tick()
    if g.body[0] != (12,15): fails.append("T2 reverse accepted")

    # T3: wall collision -> LOSE
    g2 = SnakeGame(); g2.start()
    for _ in range(40): g2.tick()
    if g2.state != "LOSE": fails.append("T3 no lose on wall")

    # T4: eating grows
    g3 = SnakeGame(); g3.start()
    g3.food = (11,15)
    g3.tick()
    if len(g3.body) != 4 or g3.body[0] != (11,15): fails.append("T4 no growth")

    # T5: self collision
    g4 = SnakeGame(); g4.start()
    g4.body = [(5,5),(5,6),(6,6),(6,5),(4,5),(4,6)]
    g4.dir = D_DOWN  # head (5,5) -> (5,6) which is body[1]
    g4.tick()
    if g4.state != "LOSE": fails.append("T5 no lose on self")

    if fails:
        print("FAILURES:", *fails, sep="\n  "); return 1
    print("All snake_sim tests passed (5)")
    return 0


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "--play":
        g = SnakeGame(seed=int(sys.argv[2]) if len(sys.argv)>2 else 2)
        g.start()
        for t in range(120):
            g.set_dir(g.rng.choice((D_UP,D_DOWN,D_LEFT,D_RIGHT)))
            g.tick()
            if t % 15 == 0 or g.state != "PLAY":
                print(f"--- tick {t} {g.state} len={len(g.body)} ---")
                print(g.render())
            if g.state != "PLAY": break
    else:
        sys.exit(run_tests())
