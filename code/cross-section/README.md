# A local cross-section through a face scan

<!-- Audience: external -->

[Back to receptionOS Visualizer](../../README.md)

A plane cut across the entire face would hide the cheek on one side of the plane. In the viewer, the dentist can move a rectangular window over one area and keep the rest of the face visible.

[Window.hlsl](Window.hlsl) contains the clipping block from the Unity fragment shader. Only indentation changed. The host shader supplies the fragment position and window axes in world space, along with two half extents. Projecting the position onto the right and up axes gives coordinates within the window. Only points inside its rectangle reach the depth test.

The [Metal experiment](precision.md) tests how the choice of coordinate origin affects the cut when the position is rounded to half precision. You can check the [GPU results](results.csv) on the CPU with Python.

## Run the C++ check

From this directory, with a C++17 compiler on macOS or Linux, run

```sh
c++ -std=c++17 check.cpp -o window-check && ./window-check
```

Expected output is `12 checks, 0 failures`.

[check.cpp](check.cpp) includes the same HLSL block directly. It supplies CPU equivalents for the vector operations and records whether `clip` would discard the fragment. All inputs are synthetic.

| Position relative to the centre | Expected result |
| --- | --- |
| (2, 1, −1) | Discard. The rectangle includes the corner. |
| (2.001, 0, −1) | Keep. The point is outside the right edge. |
| (0, 0, 0) | Keep. A point on the plane has zero depth. |

The window has half extents (2, 1). The tests also turn it 90° about the Y axis. After rotation, X determines the depth. The last three checks catch code that assumes a fixed world axis.

This C++ test only checks geometry. The [Swift runner](Precision.swift) compiles the clipping block for a separate offscreen Metal pass.
