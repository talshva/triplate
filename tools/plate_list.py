"""The plates of every vehicle in the registry, for counting finds without internet. Only numbers, nothing else.

Plates run in series by their last two digits (all of 123-45-601, 123-46-601...), and inside a series nearly every
number exists. So each series is a row of bits, one for every possible beginning: exact, small, and quick to look up.

The file, little-endian: "TPL1", the date (yyyymmdd) u32, how many plates u32, how many series u16,
then for each series: length of the plate u8, last two digits u8, where its bits start u32; then the bits.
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

    def pack(self):
        keys = sorted(self.series)
        count = sum(bin(int.from_bytes(self.series[k], "little")).count("1") for k in keys)
        day = datetime.date.today()
        head = b"TPL1" + struct.pack("<IIH", day.year * 10000 + day.month * 100 + day.day, count, len(keys))
        at = len(head) + 6 * len(keys)
        table = b""
        for k in keys:
            table += struct.pack("<BBI", k[0], k[1], at)
            at += len(self.series[k])
        return head + table + b"".join(bytes(self.series[k]) for k in keys), count

    def write(self, path):
        """Raw deflate, which is what the phone's own zlib reads."""
        data, count = self.pack()
        packer = zlib.compressobj(9, zlib.DEFLATED, -15)
        small = packer.compress(data) + packer.flush()
        with open(path, "wb") as f:
            f.write(small)
        by = {}
        for (n, _), bits in self.series.items():
            by[n] = by.get(n, 0) + 1
        return f"plate list: {count:,} plates, series by length {by}, {len(data):,} bytes open, {len(small):,} packed"
