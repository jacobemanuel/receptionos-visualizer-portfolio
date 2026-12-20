# A clipping window in Unity

<!-- Audience: external -->

[receptionOS Visualizer](../../README.md) · [Unity Sub Graph](WindowMask.shadersubgraph) · [HLSL](Window.hlsl) · [Metal experiment](precision.md) · [Results](results.csv)

I use a rectangular window to reveal the teeth and jaw under a face scan. Moving the frame changes what the GPU draws. The original mesh stays in memory with the same vertices and triangles.

![Front and side views of the window. Point A is inside the frame at negative depth and is discarded. B is inside with positive depth. C is outside. Both B and C stay.](../../media/window-mask.svg)

In (a), the frame has width $2a$ and height $2b$. In (b), the hatched region marks the side that gets cut inside the frame. Only **A** disappears. **B** is on the other side of the plane. **C** has the same depth as **A** but lies above the frame.

## What the app runs

The application uses a hand-written Unity URP shader. The controller sends the frame centre, three directions and two half extents to the materials that should respond to the window. To show the jaw through the cheek, I apply the cut to the face and leave the jaw visible.

For a fragment at world position `P`, I subtract the window centre `C`. Dot products with the right, up and normal vectors give its coordinates in the frame. Call those coordinates $u$, $v$ and $d$. When clipping is active, the shader discards the fragment if all three conditions hold.

$$|u| \le a, \qquad |v| \le b, \qquad d < 0.$$

```hlsl
if (_ClipEnabled > 0.5 && length(_ClippingPlaneNorm.xyz) > 0.1)
{
    float3 rel = input.positionWS - _ClippingPlanePos.xyz;
    float2 card = float2(dot(rel, _ClippingPlaneRight.xyz), dot(rel, _ClippingPlaneUp.xyz));
    float insideCard = step(abs(card.x), _ClippingPlaneHalfSize.x) * step(abs(card.y), _ClippingPlaneHalfSize.y);
    float dist = dot(rel, _ClippingPlaneNorm.xyz);
    if (insideCard > 0.5)
    {
        clip(dist); // If dist < 0 inside the card, pixel is discarded.
    }
}
```

This is the [clipping block](Window.hlsl) from the app with indentation removed. Points on the edges count as inside. A point on the plane itself stays visible because [HLSL clip](https://learn.microsoft.com/en-us/windows/win32/direct3dhlsl/dx-graphics-hlsl-clip) discards only negative values. A disabled window or a normal of length 0.1 or less leaves the mesh visible.

## Try it in Shader Graph

[Download WindowMask.shadersubgraph](https://raw.githubusercontent.com/jacobemanuel/receptionos-visualizer-portfolio/main/code/cross-section/WindowMask.shadersubgraph)

I rebuilt the clipping calculation with standard nodes so it can be inspected without the rest of the app. A [Unity Sub Graph](https://docs.unity3d.com/Packages/com.unity.shadergraph@17.0/manual/Sub-graph.html) works like a function in a larger graph. This one returns a scalar called **Keep**. It contains the mask only. Lighting, materials and hand tracking stay in the application.

1. Save the file in the `Assets` folder of a Unity project. I used Unity 6000.3.19f1 and URP 17.3. Open it to see the nodes.
2. Create a URP Unlit Shader Graph and enable **Alpha Clipping**. Drag the Sub Graph into it. Connect a **Position** node set to **Absolute World** to **Position WS**.
3. Connect **Keep** to the fragment’s **Alpha** input and set **Alpha Clip Threshold** to `0.5`. Use a solid colour for the base colour. Apply this material to the surface you want to cut.
4. For a quick check, put a 1 m cube at the origin and look at its front from negative Z. Set **Half Size** to `(0.20, 0.12)`. With the defaults below, the window hides a 40 × 24 cm rectangle on the front of the cube. Move **Centre WS** along X or Y to slide it across the surface.

| Input | Meaning | Default |
| --- | --- | --- |
| Position WS | Fragment position in world space | Connect the Position node |
| Centre WS | Centre of the frame | (0, 0, 0) |
| Right WS | Unit vector along the frame’s width | (1, 0, 0) |
| Up WS | Unit vector along its height | (0, 1, 0) |
| Half Size | Half width and half height in world units | (0.048, 0.032) |
| Normal WS | Unit vector pointing towards the side to keep | (0, 0, 1) |
| Enabled | The cut is active above 0.5 | 1 |

Keep the three axes perpendicular. The viewer takes right and up from the frame transform and uses negative forward for the normal. Each half extent is half the absolute size of the frame along that axis. In the graph, **Step** and **One Minus** turn these tests into a 0 or 1. The host material performs the discard.

## Check the boundary on the CPU

From this directory, run the following with a C++17 compiler.

```sh
c++ -std=c++17 check.cpp -o window-check && ./window-check
```

Expected output is `12 checks, 0 failures`. [check.cpp](check.cpp) includes the same HLSL block directly. It supplies CPU equivalents for the vector operations and records whether `clip` would discard the fragment.

For a window centred at the origin with half extents (2, 1), the following positions illustrate three boundary cases.

| Local position | Expected result |
| --- | --- |
| (2, 1, −1) | Discard. The rectangle includes the corner. |
| (2.001, 0, −1) | Keep. The point is outside the right edge. |
| (0, 0, 0) | Keep. The point on the plane has zero depth. |

The tests also turn the window 90° about the Y axis. After rotation, X determines the depth. The last three checks catch code that assumes a fixed world axis.

## Precision near the edge

The [Metal runner](Precision.swift) uses the same block in an offscreen render. The [experiment](precision.md) compares full-precision positions with two ways of rounding coordinates. [verify.py](verify.py) checks the recorded masks on the CPU. The [verification notes](../../verification.md) describe the separate comparison with the node graph.
