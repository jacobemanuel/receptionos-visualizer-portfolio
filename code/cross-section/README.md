# A clipping window in Unity

<!-- Audience: external -->

[Case study](../../README.md) · [HLSL](Window.hlsl) · [Unity Sub Graph](#try-it-in-shader-graph) · [C++ test](#check-the-boundary-on-the-cpu) · [Metal experiment](precision.md)

I use a rectangular window to show the jaw through the cheek. The viewer runs a hand-written Unity URP shader. The [HLSL excerpt](Window.hlsl) below decides which fragments of the face to hide. I rebuilt that calculation in Shader Graph so you can inspect the nodes or try it on your own mesh.

![Two projections of the same three points. A and C share a negative depth. A is inside the frame, C is above it. B has positive depth. Only A is discarded.](../../media/window-mask.svg)

Both views show height $v$ relative to the centre $O$. The horizontal axis changes from position $u$ to depth $d$. **A and C line up in the side view because they have the same depth.** The hatching marks the cut for points within the width of the frame.

These are the three points in the [C++ test](check.cpp). The frame extends two units left and right of the centre and one unit up and down.

| Point | $u$ | $v$ | $d$ | What the shader does |
| --- | ---: | ---: | ---: | --- |
| A | −1 | 0.5 | −1 | Discard. Inside the frame, on the cut side. |
| B | 1 | −0.5 | 1 | Keep. Inside the frame, on the visible side. |
| C | 0.5 | 1.5 | −1 | Keep. Above the frame. |

## What the app runs

For a fragment at position $P$, I project $P - O$ onto the frame’s right, up and normal vectors to get $u$, $v$ and $d$. The frame has width $2a$ and height $2b$. With clipping enabled and a valid normal, the shader discards the fragment when all three conditions hold.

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

Points on the edges count as inside. A point on the plane itself stays visible because [HLSL clip](https://learn.microsoft.com/en-us/windows/win32/direct3dhlsl/dx-graphics-hlsl-clip) discards only negative values. A disabled window or a normal of length 0.1 or less leaves the mesh visible.

## Try it in Shader Graph

[Download WindowMask.shadersubgraph](https://raw.githubusercontent.com/jacobemanuel/receptionos-visualizer-portfolio/main/code/cross-section/WindowMask.shadersubgraph)

The [Unity Sub Graph](https://docs.unity3d.com/Packages/com.unity.shadergraph@17.0/manual/Sub-graph.html) returns **Keep**. A value of 1 keeps the fragment and 0 hides it when connected as shown below. The file contains just the mask, so it works without the scan data or the viewer.

1. Save the file in the `Assets` folder of a Unity project. I used Unity 6000.3.19f1 and URP 17.3. Open it to see the nodes.
2. Create a URP Unlit Shader Graph and enable **Alpha Clipping**. Drag the Sub Graph into it. Connect a **Position** node set to **Absolute World** to **Position WS**.
3. Connect **Keep** to the fragment’s **Alpha** input and set **Alpha Clip Threshold** to `0.5`. Use a solid colour for the base colour. Apply this material to the surface you want to cut.
4. For a quick check, put a 1 m cube at the origin and look at its front from negative Z. Set **Half Size** to `(0.20, 0.12)`. Leave the remaining inputs at their defaults. The window hides a 40 × 24 cm rectangle on the front of the cube. Move **Centre WS** along X or Y to slide it across the surface.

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

You should see `18 checks, 0 failures`. The standalone [C++ test](check.cpp) includes `Window.hlsl` directly. It supplies CPU equivalents for the vector operations and records whether `clip` would discard the fragment. The viewer runs the shader on the GPU.

The test places the window centre at (4, 5, 6) in world space. The table gives positions relative to that centre in the window’s own axes.

| Local position | Expected result |
| --- | --- |
| (2, 1, −1) | Discard. The rectangle includes the corner. |
| (2.001, 0, −1) | Keep. The point is outside the right edge. |
| (0, 0, 0) | Keep. The point on the plane has zero depth. |

For the three points in the drawing, I use the viewer’s convention. The normal initially points along negative Z. For example, A at (3, 5.5, 7) has local coordinates (−1, 0.5, −1). I then rotate the frame and all three points by a quarter turn about the Y axis so the normal points along positive X. Their local coordinates stay the same. Only A disappears in both orientations.

## Precision near the edge

The [Metal runner](Precision.swift) uses the same block in an offscreen render. The [experiment](precision.md) compares full-precision positions with two ways of rounding coordinates. [verify.py](verify.py) checks the recorded masks on the CPU. The [verification notes](../../verification.md) describe the separate comparison with the node graph.
