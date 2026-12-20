# When does rounding move the edge of a cut?

<!-- Audience: external -->

[receptionOS Visualizer](../../README.md) · [Clipping block](Window.hlsl) · [Metal runner](Precision.swift) · [CPU reference](verify.py) · [Results](results.csv)

The viewer uses a movable window to show the jaw through the face. If I translate a point and the window together, the point should stay on the same side of the cut. I tested whether that still holds when I round the position to half precision.

Consider two coordinates, 1.0000 m and 1.0001 m. Both round to 1 m in binary16. If I subtract first, the 0.1 mm offset survives rounding. I tested the same idea with a rotated window and the clipping code from the app.

## Results

I ran three versions of the same fragment test on an Apple M3 Pro. Each version used the same 460,800 synthetic points. A false cut hides a point that should be visible. A false keep leaves a point visible that should disappear.

| Position | False cuts | False keeps | Total errors |
| --- | ---: | ---: | ---: |
| `world32` | 0 | 0 | 0 |
| `world16` | 13,711 | 13,553 | 27,264 |
| `relative16` | 0 | 0 | 0 |

At a fixed margin of 0.1 mm, the error count for `world16` rose from 132 to 11,508 as I moved the window centre from 0.25 m to 3 m from the coordinate origin. The origin is fixed in the scene, independent of the viewer’s head position.

The table shows errors for `world16` only. Each cell covers 30,720 points at the indicated distance from a boundary.

| Margin | 0.25 m | 1 m | 3 m |
| ---: | ---: | ---: | ---: |
| 0.10 mm | 132 | 5,308 | 11,508 |
| 0.25 mm | 0 | 109 | 7,163 |
| 0.50 mm | 0 | 0 | 3,044 |
| 1.00 mm | 0 | 0 | 0 |
| 2.00 mm | 0 | 0 | 0 |

The gap between adjacent binary16 values grows with the magnitude of a coordinate. The window stays the same size, so subtracting its centre before rounding keeps the values small even when the window moves across the room.

## Reproduce the comparison

From the repository root, run the CPU check with Python 3.9 or later. It uses only the standard library.

```sh
cd code/cross-section
python3 verify.py
```

The script checks every row of [results.csv](results.csv) and prints one summary for each combination of radius and margin. It exits with an error at the first mismatch.

To repeat the GPU run, use the same directory on an Apple silicon Mac with Swift and Metal. I used macOS 26.7.3 and Swift 6.4.4. The runner writes the GPU name to standard error and the CSV to standard output.

```sh
swift Precision.swift > /tmp/visualizer-precision.csv
python3 verify.py /tmp/visualizer-precision.csv
diff -u results.csv /tmp/visualizer-precision.csv
```

## What changed between runs

The [runner](Precision.swift) reads the [HLSL block](Window.hlsl) from disk. It supplies the inputs in Metal Shading Language and maps `clip` to `discard_fragment` for negative distances. A single triangle covers a 768 × 600 offscreen target. Each fragment reads one point from a buffer. A discarded fragment leaves a zero in the cleared texture. A kept fragment writes white.

I generated the points in double precision and converted positions, window centres and axes to binary32. Only the position passed into the clipping block changes.

- **world32** passes the position through unchanged. This matches the declared position precision in the viewer.
- **world16** rounds each world coordinate to binary16 and converts it back to binary32.
- **relative16** subtracts the centre in binary32, rounds that offset to binary16, then adds it back to the centre in binary32.

The window parameters and clipping arithmetic stay at 32 bits. The two 16-bit variants are experimental. The application still uses a 32-bit world position.

## Sample construction

The window is 96 × 64 mm. I placed its centre in 12 directions on a Fibonacci sphere at each of three radii. At each position I tested four pitch angles (−30°, −10°, 10°, 30°) followed by eight yaw angles in 45° steps.

For each orientation I sampled both sides of five boundaries at the five margins in the table. On each of the four edges, I placed eight points 10 mm behind the plane, spaced 6 mm apart from −21 mm to 21 mm along the edge. For the plane itself, I used the same eight values along the diagonal `(t, −t)` inside the window.

That gives 12 directions × 3 radii × 32 orientations × 5 boundaries × 5 margins × 8 positions × 2 sides, or **460,800 points per variant**. The Swift runner labels each point from the sign of its local offset before rotation and translation.

The Python reference uses rotation matrices instead of Swift’s quaternions. It applies the local clipping rule to get the expected result and emulates position rounding with Python’s `struct` module. I compared both error counts and the ordered visibility mask for each group of 2,560 points. Each mask uses one byte per point, 0 for discard and 255 for keep. All 540 SHA-256 digests matched between CPU and GPU. Comparing the masks catches cases where the same number of errors occurs at different points.

## Limits

This grid deliberately concentrates samples near boundaries. Its error fractions cannot predict the fraction of visible pixels affected in a headset. The experiment isolates the clipping decision on a Mac. It does not measure interpolation across the scan triangles, stereo rendering, frame time, tracking or clinical accuracy.
