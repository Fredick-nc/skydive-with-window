"""Small RFB client for the probe: log in with a Mac account, look, type, click."""
import hashlib, os, socket, struct, sys, time, zlib
from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes

class VNC:
    def __init__(self, port, user, password, init=0xc1):
        self.s = socket.create_connection(("127.0.0.1", port), 10); self.s.settimeout(20)
        print("server", self.read(12)); self.s.sendall(b"RFB 003.889\n")
        types = list(self.read(self.read(1)[0])); print("security", types)
        self.s.sendall(bytes([30]))
        gen, n = struct.unpack(">HH", self.read(4)); prime = int.from_bytes(self.read(n), "big"); peer = int.from_bytes(self.read(n), "big")
        secret = int.from_bytes(os.urandom(n), "big") % prime
        key = hashlib.md5(pow(peer, secret, prime).to_bytes(n, "big")).digest()
        field = lambda t: t.encode().ljust(64, b"\0")
        e = Cipher(algorithms.AES(key), modes.ECB()).encryptor()
        self.s.sendall(e.update(field(user) + field(password)) + pow(gen, secret, prime).to_bytes(n, "big"))
        result = struct.unpack(">I", self.read(4))[0]; print("auth", result)
        if result: print(self.s.recv(400)); sys.exit(3)
        self.s.sendall(bytes([init]))
        head = self.read(24); self.w, self.h = struct.unpack(">HH", head[:4]); name = self.read(struct.unpack(">I", head[20:])[0]); print("screen", self.w, self.h, name.hex())
        flags = struct.unpack(">I", name[2:6])[0] if init & 0x40 else 0; print("flags", hex(flags))
        if flags & 4:
            info = self.read(struct.unpack(">H", self.read(2))[0]); print("session question: allowed", hex(struct.unpack(">I", info[2:6])[0]), "console user", info[10:].split(b"\0")[0])
            e = Cipher(algorithms.AES(key), modes.ECB()).encryptor()
            body = struct.pack(">HIBx", 2, 0, 2) + b"Skydive Window".ljust(64, b"\0") + e.update(field(user) + field(password))
            self.s.sendall(struct.pack(">H", len(body)) + body); t = time.time()
            self.s.settimeout(60); r = self.read(struct.unpack(">H", self.read(2))[0]); print("session answer", r.hex(), f"after {time.time()-t:.1f}s"); self.s.settimeout(20)
        self.s.sendall(struct.pack(">BxxxBBBBHHHBBBxxx", 0, 32, 24, 0, 1, 255, 255, 255, 16, 8, 0))
        self.s.sendall(struct.pack(">BxHi", 2, 1, 0) + b"")
        self.fb = bytearray(self.w * self.h * 4)
    def read(self, n):
        b = b""
        while len(b) < n:
            c = self.s.recv(min(65536, n - len(b)))
            if not c: raise EOFError(f"closed after {len(b)} of {n}: {b[:80]}")
            b += c
        return b
    def frame(self, path):
        self.s.sendall(struct.pack(">BBHHHH", 3, 0, 0, 0, self.w, self.h)); left = self.w * self.h; end = time.time() + 25
        while left > 0 and time.time() < end:
            t = self.read(1)[0]
            if t == 0:
                for _ in range(struct.unpack(">xH", self.read(3))[0]):
                    x, y, w, h, enc = struct.unpack(">HHHHi", self.read(12))
                    if enc: print("encoding", enc); return
                    d = self.read(w * h * 4); left -= w * h
                    for r in range(h):
                        o = ((y + r) * self.w + x) * 4
                        if y + r < self.h: self.fb[o:o + w * 4] = d[r * w * 4:(r + 1) * w * 4]
            elif t == 2: pass
            elif t == 3: self.read(struct.unpack(">xxxI", self.read(7))[0])
            else: print("message", t, self.s.recv(200).hex()); 
        self.save(path)
    def save(self, path):
        rows = b"".join(b"\0" + b"".join(bytes((self.fb[i+2], self.fb[i+1], self.fb[i])) for i in range(y*self.w*4, (y+1)*self.w*4, 4)) for y in range(self.h))
        chunk = lambda k, d: struct.pack(">I", len(d)) + k + d + struct.pack(">I", zlib.crc32(k + d))
        open(path, "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", self.w, self.h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(rows, 3)) + chunk(b"IEND", b""))
        print("frame", path)
    def watch(self, seconds, path):
        """Ask the Mac to push changes, and report what comes."""
        self.s.sendall(struct.pack(">BxHIHHHH", 9, 1, 0, 0, 0, self.w, self.h)); self.s.sendall(struct.pack(">BBHHHH", 3, 0, 0, 0, self.w, self.h))
        end = time.time() + seconds; self.s.settimeout(3); start = time.time(); k = 0
        while time.time() < end:
            try: t = self.read(1)[0]
            except TimeoutError: k += 1; self.point(400 + 20 * k, 300); print(f"{time.time()-start:.1f}s quiet, moved"); self.s.sendall(struct.pack(">BBHHHH", 3, k % 2, 0, 0, self.w, self.h)); continue
            self.s.settimeout(20)
            if t == 0:
                for _ in range(struct.unpack(">xH", self.read(3))[0]):
                    x, y, w, h, enc = struct.unpack(">HHHHi", self.read(12)); d = self.read(w * h * 4) if enc == 0 else b""
                    print(f"{time.time()-start:.1f}s rect {x},{y} {w}x{h} enc {enc} brightest {max(d[::97] or b'-')}")
                    for r in range(h if enc == 0 else 0): o = ((y + r) * self.w + x) * 4; self.fb[o:o + w * 4] = d[r * w * 4:(r + 1) * w * 4]
            elif t == 3: self.read(struct.unpack(">xxxI", self.read(7))[0])
            else: print("message", t, self.s.recv(200).hex())
            self.s.settimeout(3)
        self.save(path)
    def key(self, k):
        for down in (1, 0): self.s.sendall(struct.pack(">BBxxI", 4, down, k)); time.sleep(.03)
    def type(self, t):
        for c in t: self.key(ord(c))
    def point(self, x, y, b=0): self.s.sendall(struct.pack(">BBHH", 5, b, x, y)); time.sleep(.05)
    def click(self, x, y): self.point(x, y); self.point(x, y, 1); self.point(x, y)
