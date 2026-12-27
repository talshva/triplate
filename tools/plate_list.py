"""The plates of every vehicle in the registry, for counting finds without internet. Only numbers, nothing else.

Plates run in series by their last two digits (all of 123-45-601, 123-46-601...), and inside a series nearly every
number exists. So each series is a row of bits, one for every possible beginning: exact, small, and quick to look up.

The file, little-endian: "TPL1", the date (yyyymmdd) u32, how many plates u32, how many series u16,
then for each series: length of the plate u8, last two digits u8, where its packed bits start u32 and how long they are u32.
Each series is packed by itself (raw deflate, which the phone's own zlib reads), so a lookup opens only one.
Bit i of a series (lowest bit of a byte first) is the plate i*100 + last two digits.
"""
import datetime
import struct
import zlib


class PlateList:
    def __init__(self):
        self.series = {}

    def add(self, plate):
        s = str(plate)
        if not s.isdigit() or not 5 <= len(s) <= 8:
            return
        i, last = divmod(int(s), 100)
        key = (len(s), last)
        if key not in self.series:
            self.series[key] = bytearray(10 ** (len(s) - 2) // 8)
        self.series[key][i >> 3] |= 1 << (i & 7)

    def write(self, path):
        keys = sorted(self.series)
        count = sum(bin(int.from_bytes(self.series[k], "little")).count("1") for k in keys)
        day = datetime.date.today()
        head = b"TPL1" + struct.pack("<IIH", day.year * 10000 + day.month * 100 + day.day, count, len(keys))
        at = len(head) + 10 * len(keys)
        table, body = b"", b""
        for k in keys:
            packer = zlib.compressobj(9, zlib.DEFLATED, -15)
            small = packer.compress(bytes(self.series[k])) + packer.flush()
            table += struct.pack("<BBII", k[0], k[1], at + len(body), len(small))
            body += small
        with open(path, "wb") as f:
            f.write(head + table + body)
        by = {}
        for n, _ in keys:
            by[n] = by.get(n, 0) + 1
        return f"plate list: {count:,} plates, series by length {by}, {at + len(body):,} bytes"


def read(path):
    """How the phone looks a plate up; for checking."""
    data = open(path, "rb").read()
    _, count, n = struct.unpack_from("<IIH", data, 4)
    table = {}
    for i in range(n):
        length, last, at, size = struct.unpack_from("<BBII", data, 14 + 10 * i)
        table[length, last] = (at, size)

    def has(plate):
        i, last = divmod(int(plate), 100)
        if (len(str(plate)), last) not in table:
            return False
        at, size = table[len(str(plate)), last]
        return zlib.decompress(data[at:at + size], -15)[i >> 3] >> (i & 7) & 1 == 1
    return has, count
