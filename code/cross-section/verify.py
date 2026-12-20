"""Cross-check the Metal CSV using explicit rotations. Python 3, no dependencies."""
import csv
import hashlib
import math
from pathlib import Path
import struct
import sys


def rounder(fmt):
    codec = struct.Struct(fmt)
    return lambda x: codec.unpack(codec.pack(x))[0]


half, single = rounder("e"), rounder("f")


def axes(yaw, pitch):
    a, b = math.cos(yaw), math.sin(yaw)
    c, d = math.cos(pitch), math.sin(pitch)
    return (a, 0, -b), (b*d, c, a*d), (b*c, -d, a*c)


def points(microns):
    for i in range(8):
        t = (i - 3.5) * 0.006
        for sign in (-1, 1):
            d = sign * microns / 1e6
            yield 0.048+d, t, -0.01
            yield -0.048-d, t, -0.01
            yield t, 0.032+d, -0.01
            yield t, -0.032-d, -0.01
            yield t, -t, d


def cut(x, y, z):
    return abs(x) <= single(0.048) and abs(y) <= single(0.032) and z < 0


def reference(direction, radius, microns):
    z = 1 - (direction + 0.5) / 6
    theta = math.pi * (3 - math.sqrt(5)) * direction
    r = math.sqrt(1 - z*z)
    centre = [radius*v for v in (r*math.cos(theta), r*math.sin(theta), z)]
    origin = list(map(single, centre))
    counts = {name: [0, 0] for name in ("world32", "world16", "relative16")}
    masks = {mode: bytearray() for mode in counts}
    for yaw in range(8):
        for pitch in (-30, -10, 10, 30):
            basis = axes(yaw*math.pi/4, math.radians(pitch))
            rows = list(zip(*basis))
            gpu_axes = [tuple(map(single, axis)) for axis in basis]
            for x, y, z in points(microns):
                expected = cut(x, y, z)
                world = [single(a*x+b*y+c*z+o) for (a,b,c),o in zip(rows, centre)]
                for name, errors in counts.items():
                    delta = []
                    for value, o in zip(world, origin):
                        if name == "world16":
                            value = half(value)
                        elif name == "relative16":
                            value = single(o + half(single(value-o)))
                        delta.append(value-o)
                    u, v, w = delta
                    # Invert the orthonormal rotation using its transpose.
                    local = [single(single(single(a*u)+single(b*v))+single(c*w))
                             for a,b,c in gpu_axes]
                    actual = cut(*local)
                    masks[name].append(0 if actual else 255)
                    if actual != expected:
                        errors[int(expected)] += 1
    return {name: (len(masks[name]), *errors, hashlib.sha256(masks[name]).hexdigest())
            for name, errors in counts.items()}


def verify(path):
    with open(path, newline="") as stream:
        data = list(csv.DictReader(stream))
    if len(data) != 540:
        raise ValueError("Expected 540 rows")
    observed = {}
    for row in data:
        key = (row["representation"], int(row["direction"]),
               float(row["origin_m"]), int(row["margin_um"]))
        if key in observed:
            raise ValueError(f"Duplicate group {key}")
        observed[key] = (int(row["probes"]), int(row["false_cut"]),
                         int(row["false_keep"]), row["mask_sha256"])
    print("origin_m,margin_um,world32_errors,world16_errors,relative16_errors")
    for radius in (0.25, 1.0, 3.0):
        for microns in (100, 250, 500, 1000, 2000):
            totals = [0, 0, 0]
            for i in range(12):
                for column, (mode, result) in enumerate(reference(i, radius, microns).items()):
                    key = (mode, i, radius, microns)
                    if observed.get(key) != result:
                        raise ValueError((key, observed.get(key), result))
                    totals[column] += result[1] + result[2]
            print(radius, microns, *totals, sep=",")


if __name__ == "__main__":
    verify(sys.argv[1] if len(sys.argv) > 1 else Path(__file__).with_name("results.csv"))
