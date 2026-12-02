"""Duke Nukem-lite platformer simulator — model of src/games/duke_game.v."""
import sys

GROUND, LEFT_LIM, RIGHT_LIM = 400, 32, 608
N_EN = 6


class DukeGame:
    def __init__(self):
        self.reset()

    def reset(self):
        self.x, self.y = 100, GROUND
        self.vy = 0
        self.on_ground = True
        self.face = 1
        self.enemies = [(200 + e*70, GROUND) for e in range(N_EN)]
        self.alive = [True]*N_EN
        self.bullet = None          # (x, y, dir)
        self.score = 0
        self.state = "IDLE"

    def start(self):
        self.reset(); self.state = "PLAY"

    def tick(self, move=0, jump=False, fire=False):
        if self.state != "PLAY":
            return
        if move > 0 and self.x < RIGHT_LIM: self.x += 3; self.face = 1
        if move < 0 and self.x > LEFT_LIM:  self.x -= 3; self.face = 0
        if jump and self.on_ground:
            self.vy, self.on_ground = -12, False
        if not self.on_ground:
            self.y += self.vy; self.vy += 1
            if self.y >= GROUND:
                self.y, self.vy, self.on_ground = GROUND, 0, True
        if fire and self.bullet is None:
            self.bullet = [self.x + (24 if self.face else -8), self.y - 16, self.face]
        if self.bullet is not None:
            self.bullet[0] += 8*self.bullet[2]
            bx, by, _ = self.bullet
            if bx > 640 or bx < 4:
                self.bullet = None
            else:
                for e, (ex, ey) in enumerate(self.enemies):
                    if self.alive[e] and ex <= bx+8 and bx <= ex+20 \
                            and ey-28 <= by+8 and by <= ey:
                        self.alive[e] = False
                        self.bullet = None
                        self.score += 100
                        break
        for e, (ex, ey) in enumerate(self.enemies):
            if self.alive[e] and self.x+16 > ex and self.x < ex+20 \
                    and self.y+32 > ey-28:
                self.state = "LOSE"
        if all(not a for a in self.alive):
            self.state = "WIN"


def run_tests():
    fails = []
    g = DukeGame(); g.start()

    # T1: jump lands back on ground
    g.tick(jump=True)
    if g.on_ground: fails.append("T1 jump did not leave ground")
    for _ in range(40): g.tick()
    if not g.on_ground or g.y != GROUND: fails.append("T1 never landed")

    # T2: bullet kills enemy, scores
    g2 = DukeGame(); g2.start()
    g2.x = 160; g2.face = 1
    for _ in range(30):
        g2.tick(fire=True)
        if g2.score >= 100: break
    if g2.score < 100 or g2.alive[0]: fails.append("T2 bullet missed enemy")

    # T3: touch enemy -> lose
    g3 = DukeGame(); g3.start()
    g3.x = g3.enemies[0][0] - 10
    g3.tick()
    if g3.state != "LOSE": fails.append("T3 no lose on touch")

    # T4: all dead -> win
    g4 = DukeGame(); g4.start()
    g4.alive = [False]*N_EN
    g4.tick()
    if g4.state != "WIN": fails.append("T4 no win")

    # T5: move respects bounds
    g5 = DukeGame(); g5.start()
    g5.x = LEFT_LIM
    g5.tick(move=-1)
    if g5.x < LEFT_LIM: fails.append("T5 out of bounds")

    if fails:
        print("FAILURES:", *fails, sep="\n  "); return 1
    print("All duke_sim tests passed (5)")
    return 0


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "--play":
        g = DukeGame(); g.start()
        for t in range(200):
            g.tick(move=1, fire=(t % 8 == 0), jump=(t % 30 == 0))
            if t % 25 == 0 or g.state != "PLAY":
                print(f"t={t} x={g.x} score={g.score} state={g.state} "
                      f"alive={sum(g.alive)}")
            if g.state != "PLAY": break
    else:
        sys.exit(run_tests())
