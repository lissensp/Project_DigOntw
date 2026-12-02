"""Bubble Breaker simulator — functional model of src/games/bubble_game.v."""
import sys, random

BW, BH = 12, 10
EMPTY = -1
CHARS = "RGB."


class BubbleGame:
    def __init__(self, seed=1):
        self.rng = random.Random(seed)
        self.reset()

    def reset(self):
        self.board = [self.rng.randrange(3) for _ in range(BW*BH)]
        self.cur = [0, 0]
        self.score = 0
        self.state = "IDLE"

    def start(self):
        self.reset(); self.state = "PLAY"

    def move_cursor(self, dx, dy):
        self.cur[0] = max(0, min(BW-1, self.cur[0]+dx))
        self.cur[1] = max(0, min(BH-1, self.cur[1]+dy))

    def _group(self, x, y):
        c = self.board[y*BW+x]
        if c == EMPTY: return set()
        seen, todo = {(x,y)}, [(x,y)]
        while todo:
            cx, cy = todo.pop()
            for nx, ny in ((cx-1,cy),(cx+1,cy),(cx,cy-1),(cx,cy+1)):
                if 0 <= nx < BW and 0 <= ny < BH and (nx,ny) not in seen \
                        and self.board[ny*BW+nx] == c:
                    seen.add((nx,ny)); todo.append((nx,ny))
        return seen

    def fire(self):
        if self.state != "PLAY": return 0
        grp = self._group(*self.cur)
        if len(grp) < 2:
            return 0
        for x, y in grp:
            self.board[y*BW+x] = EMPTY
        self.score += len(grp)**2
        self._gravity()
        return len(grp)

    def _gravity(self):
        for x in range(BW):                          # collapse columns down
            col = [self.board[y*BW+x] for y in range(BH) if self.board[y*BW+x] != EMPTY]
            for y in range(BH):
                self.board[y*BW+x] = col[y-(BH-len(col))] if y >= BH-len(col) else EMPTY
        cols = [c for c in range(BW)                 # shift empty columns left
                if any(self.board[y*BW+c] != EMPTY for y in range(BH))]
        newb = [EMPTY]*(BW*BH)
        for nci, c in enumerate(cols):
            for y in range(BH):
                newb[y*BW+nci] = self.board[y*BW+c]
        self.board = newb

    def has_moves(self):
        for y in range(BH):
            for x in range(BW):
                if len(self._group(x, y)) >= 2:
                    return True
        return False

    def render(self):
        out = []
        for y in range(BH):
            row = ""
            for x in range(BW):
                ch = CHARS[self.board[y*BW+x]]
                row += ("[" + ch + "]") if [x,y] == self.cur else " " + ch + " "
            out.append(row)
        return "\n".join(out)


def run_tests():
    fails = []
    g = BubbleGame(seed=5); g.start()

    # T1: board is full of 3 colours
    if any(c not in (0,1,2) for c in g.board): fails.append("T1 bad board")

    # T2: popping removes whole group, scores n^2
    g.board = [0]*(BW*BH)
    g.cur = [3,4]
    n = g.fire()
    if n != BW*BH or g.score != (BW*BH)**2: fails.append("T2 pop/score wrong")
    if any(c != EMPTY for c in g.board): fails.append("T2 board not cleared")

    # T3: lone bubble can't be popped
    g = BubbleGame(seed=5); g.start()
    g.board = [EMPTY]*(BW*BH); g.board[5*BW+5] = 1
    g.cur = [5,5]
    if g.fire() != 0 or g.board[5*BW+5] != 1: fails.append("T3 lone pop")

    # T4: gravity pulls down (and lone column slides to x=0)
    g.board = [EMPTY]*(BW*BH)
    g.board[0*BW+2] = 0; g.board[1*BW+2] = 0; g.board[3*BW+2] = 1
    g.cur = [2,1]   # group of 2 zeros
    g.fire()
    if g.board[(BH-1)*BW+0] != 1: fails.append("T4 gravity wrong")

    # T5: empty column removed, left-shift
    g.board = [EMPTY]*(BW*BH)
    for y in range(BH):
        g.board[y*BW+0] = 0; g.board[y*BW+1] = 1; g.board[y*BW+2] = 2
    g.cur = [0,0]
    g.fire()  # pops column 0 -> columns 1,2 slide left
    if g.board[(BH-1)*BW+0] != 1 or g.board[(BH-1)*BW+1] != 2:
        fails.append("T5 no left shift")

    if fails:
        print("FAILURES:", *fails, sep="\n  "); return 1
    print("All bubble_sim tests passed (5)")
    return 0


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "--play":
        g = BubbleGame(seed=int(sys.argv[2]) if len(sys.argv)>2 else 4)
        g.start()
        print(g.render())
        moves = 0
        while g.has_moves() and moves < 25:
            found = False
            for y in range(BH):
                for x in range(BW):
                    if len(g._group(x,y)) >= 2 and not found:
                        g.cur = [x,y]; n = g.fire(); found = True; break
                if found: break
            moves += 1
            print(f"--- pop {n} score={g.score} ---")
            print(g.render())
    else:
        sys.exit(run_tests())
