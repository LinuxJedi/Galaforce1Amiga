"""Just enough PNG writing to look at things."""
import struct
import zlib


def write(path, rows, zoom=1):
    """rows: lists of (r, g, b) tuples."""
    raw = b""
    for row in rows:
        line = b"".join(bytes(p) * zoom for p in row)
        raw += (b"\0" + line) * zoom

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n"
                + chunk(b"IHDR", struct.pack(">IIBBBBB", len(rows[0]) * zoom, len(rows) * zoom, 8, 2, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))


def rgb(c):
    """An Amiga $RGB colour as a tuple."""
    return ((c >> 8 & 15) * 17, (c >> 4 & 15) * 17, (c & 15) * 17)
