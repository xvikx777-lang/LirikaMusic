import zlib, struct, math, os
os.makedirs('assets', exist_ok=True)
w = h = 512
raw = bytearray()
for y in range(h):
    raw.append(0)
    for x in range(w):
        d = math.hypot(x - 256, y - 256)
        if (175 <= x <= 220 and 135 <= y <= 375) or (175 <= x <= 340 and 330 <= y <= 375):
            raw += b'\xff\xff\xff'
        elif d < 205:
            raw += b'\xff\x6d\x00'
        elif d < 222:
            raw += b'\xff\xd5\x4f'
        else:
            raw += b'\x0a\x0a\x0c'
def chunk(t, b):
    return struct.pack('>I', len(b)) + t + b + struct.pack('>I', zlib.crc32(t + b) & 0xffffffff)
png = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(bytes(raw), 9)) + chunk(b'IEND', b'')
open('assets/icon.png', 'wb').write(png)
