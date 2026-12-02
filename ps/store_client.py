"""Game Store client — runs on the PYNQ-Z2 ARM (PYNQ Linux image).

Flow (OAuth2-style device authorization grant against the homelab):
  1. POST {base}/device/code          -> device_code, user_code, verify URL
  2. Render QR(verify_url?c=code)     -> upload bitmap to PL qr_overlay via AXI GPIO
  3. Poll  POST {base}/device/token   -> bearer token once approved on the phone
  4. GET  {base}/roms/index.json      -> list games, pick one
  5. GET  {base}/roms/<file>          -> download bitstream + load overlay
                                       (or just set iSel if using the library bit)

Stdlib only on the client side. On PYNQ it uses pynq.Overlay/GPIO; outside
PYNQ it prints what it would do (dev mode).

Usage:
  python3 store_client.py --base https://games.lissensp.be [--list] [--select N]
"""
import argparse, json, os, sys, time, urllib.request, urllib.error

# AXI GPIO base address — assigned by Vivado's Address Editor
# (Window > Address Editor, or the generated .hwh / xparameters.h).
# One peripheral, one base: ch1 data @+0x00, ch2 data @+0x08.
# First axi_gpio in a design typically lands at 0x4120_0000.
GPIO_BASE  = 0x4120_0000
GPIO1_OFF  = 0x00          # {phys_en, fire, start, sel[2:0]}
GPIO2_OFF  = 0x08          # {show, we, addr, data}
QR_NBYTES  = 137


# ---------- low-level PL access ----------
class PlControl:
    """Write AXI GPIO through /dev/mem (fallback: dry-run print)."""
    def __init__(self, dry=False):
        self.dry = dry
        self.mm = None
        if not dry:
            try:
                import mmap, os
                self.fd = os.open("/dev/mem", os.O_RDWR | os.O_SYNC)
                self.mm = mmap.mmap(self.fd, 0x1000, mmap.MAP_SHARED,
                                    mmap.PROT_READ | mmap.PROT_WRITE,
                                    offset=GPIO_BASE)
            except OSError:
                self.dry = True

    def _w32(self, m, off, val):
        m[off:off+4] = val.to_bytes(4, "little")

    def select(self, sel, phys_en=False):
        """Set game select (0-5). bit5 keeps physical button control."""
        v = (0x20 if phys_en else 0) | (sel & 7)
        if self.dry: print(f"[dry] iSel={sel} phys={phys_en}")
        else: self._w32(self.mm, GPIO1_OFF, v)

    def press(self, start=False, fire=False):
        """Pulse start/fire high then low via GPIO (independent of sel bits)."""
        cur = self._sel_cache if hasattr(self, "_sel_cache") else 0
        v = cur | (0x08 if start else 0) | (0x10 if fire else 0)
        if not self.dry: self._w32(self.mm, GPIO1_OFF, v)
        time.sleep(0.05)
        if not self.dry: self._w32(self.mm, GPIO1_OFF, cur)

    def upload_qr(self, bits, show=True):
        """bits: list of 137 bytes (QR bitmap, row-major, MSB-first)."""
        for addr, byte in enumerate(bits[:QR_NBYTES]):
            # word layout (matches top_store.v): byte@[7:0] addr@[14:8] we@15
            v = (byte & 0xFF) | ((addr & 0x7F) << 8) | (1 << 15)
            if self.dry:
                if addr == 0: print("[dry] uploading QR bitmap ...")
            else:
                self._w32(self.mm, GPIO2_OFF, v)
        self.show_qr(show)

    def show_qr(self, show=True):
        if self.dry: print(f"[dry] QR overlay {'shown' if show else 'hidden'}")
        else:
            self._w32(self.mm, GPIO2_OFF, (1 << 16) if show else 0)


# ---------- QR generation ----------
def make_qr_bytes(text):
    """137-byte row-major MSB bitmap: 29x29 QR code + 2-module border = 33x33.
    Uses vendored segno (ps/vendor). Falls back to a test pattern."""
    try:
        sys.path.insert(0, os.path.join(os.path.dirname(__file__), "vendor"))
        import segno
        qr = segno.make(text, error="l")          # v3 for <=53-char payloads
        m = qr.matrix                              # 29x29 rows of booleans
        # continuous bit packing, pos = y*33+x (matches qr_overlay.v)
        out = bytearray(QR_NBYTES)
        for y in range(33):
            for x in range(33):
                on = (2 <= x < 31 and 2 <= y < 31) and m[y-2][x-2]
                if on:
                    pos = y * 33 + x
                    out[pos >> 3] |= 1 << (7 - (pos & 7))
        return list(out)
    except ImportError:
        return [(0xA5 if (i // 5) % 2 else 0x5A) for i in range(QR_NBYTES)]


# ---------- device flow ----------
def http_json(method, url, data=None, token=None):
    req = urllib.request.Request(url, method=method)
    if data is not None:
        req.data = json.dumps(data).encode()
        req.add_header("Content-Type", "application/json")
    if token:
        req.add_header("Authorization", f"Bearer {token}")
    with urllib.request.urlopen(req, timeout=15) as r:
        return json.load(r)


def device_login(base, pl):
    """Run the device-code flow; show QR on the VGA overlay; return token."""
    d = http_json("POST", f"{base}/device/code", {})
    code, dev = d["user_code"], d["device_code"]
    verify = f"{d['verification_url']}?c={code}"
    print(f"Scan QR or open {verify}")
    pl.upload_qr(make_qr_bytes(verify))
    deadline = time.time() + d.get("expires_in", 300)
    while time.time() < deadline:
        try:
            t = http_json("POST", f"{base}/device/token",
                          {"device_code": dev})
            pl.show_qr(False)
            print("Login approved.")
            return t["access_token"]
        except urllib.error.HTTPError as e:
            if e.code == 428:          # authorization_pending
                time.sleep(d.get("interval", 3))
            else:
                raise
    pl.show_qr(False)
    raise TimeoutError("device code expired")


# ---------- store ----------
def list_roms(base, token):
    return http_json("GET", f"{base}/roms/index.json", token=token)["roms"]

def download(base, token, rom, dest):
    req = urllib.request.Request(f"{base}/roms/{rom['file']}")
    req.add_header("Authorization", f"Bearer {token}")
    with urllib.request.urlopen(req, timeout=60) as r, open(dest, "wb") as f:
        f.write(r.read())
    return dest


def load_game(path):
    """Program the PL with a downloaded overlay bitstream."""
    try:
        from pynq import Overlay
        Overlay(path)
        print(f"Loaded overlay {path}")
    except ImportError:
        print(f"[dev] would program PL with {path}")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--base", default="https://games.lissensp.be")
    ap.add_argument("--list", action="store_true")
    ap.add_argument("--select", type=int, default=None)
    ap.add_argument("--dry", action="store_true")
    a = ap.parse_args()

    pl = PlControl(dry=a.dry)
    token = device_login(a.base, pl)

    roms = list_roms(a.base, token)
    for i, r in enumerate(roms):
        print(f"[{i}] {r['name']}  sel={r.get('sel')}  {r.get('file','-')}")

    if a.select is not None:
        rom = roms[a.select]
        if rom.get("file"):                       # dedicated bitstream
            load_game(download(a.base, token, rom, f"/tmp/{rom['file']}"))
        else:                                     # library bitstream: set iSel
            pl.select(rom["sel"])
        pl.press(start=True)


if __name__ == "__main__":
    main()
