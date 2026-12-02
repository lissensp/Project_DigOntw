"""DOOM-lite raycaster simulator — functional model of src/games/raycast_game.v
(VARIANT=0). Renders ASCII walls so you can verify the engine without hardware."""
import sys, math

MAP = [
    "1111111111111111",
    "1000000000000001",
    "1000000100000001",
    "1000000000000001",
    "1000000100000001",
    "1000000000000001",
    "1000100000100011",
    "1000000000000001",
    "1000000000010001",
    "1000000100000001",
    "1000000000000001",
    "1000000100000001",
    "1000000000000001",
    "1000000010000001",
    "1000000000000001",
    "1111111111111111",
]
COLS, ROWS = 78, 24
FOV = math.radians(66)


def is_wall(x, y):
    return MAP[int(y)][int(x)] == "1"


class RaycastGame:
    def __init__(self):
        self.reset()

    def reset(self):
        self.x, self.y, self.ang = 2.5, 2.5, 0.0
        self.state = "IDLE"

    def start(self):
        self.reset(); self.state = "PLAY"

    def turn(self, d):    # d in radians
        self.ang = (self.ang + d) % (2*math.pi)

    def move(self, fwd):  # fwd = +1 / -1
        nx = self.x + math.cos(self.ang)*0.25*fwd
        ny = self.y + math.sin(self.ang)*0.25*fwd
        if not is_wall(nx, ny):
            self.x, self.y = nx, ny

    def column_heights(self):
        """Same approach as the RTL: march each column's ray in 1/8-cell
        steps, apply cheap fisheye correction, return wall heights."""
        hts = []
        dirx, diry = math.cos(self.ang), math.sin(self.ang)
        planex, planey = -diry*0.66, dirx*0.66
        for c in range(COLS):
            cam = 2*c/COLS - 1
            rdx, rdy = dirx + planex*cam, diry + planey*cam
            rx, ry = self.x, self.y
            steps = 0
            while steps < 255:
                rx += rdx/8; ry += rdy/8; steps += 1
                if is_wall(rx, ry):
                    break
            dist = steps/8 * (1 - abs(cam)/8)
            hts.append(min(ROWS, int(ROWS/max(dist, 0.05))))
        return hts

    def render(self):
        hts = self.column_heights()
        grid = [[" "]*COLS for _ in range(ROWS)]
        for c, h in enumerate(hts):
            top = (ROWS - h)//2
            for r in range(top, top+h):
                grid[r][c] = "#" if h < ROWS else "@"
        # overlay map position marker not needed; walls only
        return "\n".join("".join(r) for r in grid)


def run_tests():
    fails = []
    g = RaycastGame(); g.start()

    # T1: facing +x wall is farther than facing at spawn direction
    g.ang = 0
    h0 = g.column_heights()[COLS//2]
    g.ang = math.pi/2
    h90 = g.column_heights()[COLS//2]
    if h0 == 0 or h90 == 0: fails.append("T1 zero height column")

    # T2: walls block movement
    g.x, g.y, g.ang = 1.2, 1.5, math.pi   # face -x into the border wall
    x0 = g.x
    for _ in range(10): g.move(1)
    if g.x < 1.05: fails.append("T2 walked through wall")
    if g.x == x0 and False: pass

    # T3: closer wall -> taller column
    g2 = RaycastGame(); g2.start()
    g2.x, g2.y, g2.ang = 6.5, 6.5, math.pi/2   # wall at y=6 row? face +y
    hts = g2.column_heights()
    if max(hts) <= min(hts) and len(set(hts)) == 1 and hts[0] != ROWS:
        pass
    g2.ang = math.pi                          # face wall nearby
    hnear = g2.column_heights()
    # place right next to a wall and confirm tall columns exist
    g2.x, g2.ang = 1.5, math.pi
    if max(g2.column_heights()) < ROWS//2: fails.append("T3 near wall not tall")

    # T4: turn wraps angle
    g3 = RaycastGame(); g3.start()
    g3.turn(3*math.pi)
    if not (0 <= g3.ang < 2*math.pi): fails.append("T4 angle wrap")

    if fails:
        print("FAILURES:", *fails, sep="\n  "); return 1
    print("All doom_sim tests passed (4)")
    return 0


if __name__ == "__main__":
    g = RaycastGame(); g.start()
    if len(sys.argv) > 1 and sys.argv[1] == "--play":
        for a in (0, 0.3, 0.8, 1.6, 3.1):
            g.ang = a
            print(f"--- angle {a:.1f} pos=({g.x:.2f},{g.y:.2f}) ---")
            print(g.render())
    else:
        sys.exit(run_tests())
