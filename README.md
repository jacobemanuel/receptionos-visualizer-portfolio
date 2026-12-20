# receptionOS Visualizer

<!-- Audience: external -->

I built a dental scan viewer for [receptionOS](https://receptionos.com/) on Apple Vision Pro. A dentist can show a patient their own smile, then slide a window over one tooth to reveal its roots and the bone around them.

I wrote the visionOS interface in SwiftUI and the 3D viewer in Unity and C#. The app reads the alignment stored in the scan files and combines the face, colour scans of both dental arches and jaw surfaces reconstructed from cone-beam CT. Import and rendering run locally on the headset.

[Metal experiment](code/cross-section/precision.md) · [Swift examples](#swift-examples) · [Verification](#verification)

<p align="center">
  <img src="media/registration.webp" alt="The colour arches settle over the jaws on the left. The face scan lines up with the same teeth on the right."><br>
  <em>Two views of the same case, recorded on Apple Vision Pro.</em>
</p>

## A window through the face

A single clipping plane would hide an entire side of the face. I wanted to expose the roots of a few teeth and leave the rest of the smile visible.

I project each fragment onto the window’s horizontal and vertical axes. Outside the rectangle the face stays visible. Inside it, the sign of the distance to the plane determines which fragments to discard. The dentist can move the window without rebuilding the mesh.

<p align="center">
  <a href="https://majewski.studio/assets/work/visualizer-layers.mp4"><img src="media/layers.webp" alt="The colour scans separate from the jaws. A rectangular window moves through the face to reveal the teeth and bone."></a><br>
  <a href="media/visualizer-layers.mp4">Scan layers and cross-section · MP4&nbsp;·&nbsp;35.7&nbsp;s</a>
</p>

### Does it matter where the window is in the room?

Moving a point and the window together should leave the point on the same side of the cut. I tested what happens when I reduce the precision of the position passed to the shader. With 16-bit coordinates, the result depends on whether I subtract the window centre before or after rounding.

| Position sent to the clipping block | Wrong decisions out of 460,800 |
| --- | ---: |
| Keep the world position at 32 bits per coordinate, as in the viewer | 0 |
| Round the world position to 16 bits | 27,264 |
| Subtract the window centre first, then round the offset to 16 bits | 0 |

I ran the same [clipping block](code/cross-section/Window.hlsl) on an Apple M3 Pro GPU with synthetic points on both sides of each boundary. A separate Python implementation reproduced the GPU’s decision at every point. I deliberately sampled near the boundaries, so the counts apply only to this test grid.

[Run the experiment](code/cross-section/precision.md) · [Metal runner](code/cross-section/Precision.swift) · [Results](code/cross-section/results.csv) · [CPU check](code/cross-section/verify.py)

<details>
<summary>Clipping code from the Unity fragment shader</summary>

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

The [C++ test](code/cross-section) includes this block directly. Its 12 checks cover the corners, the depth plane, a rotated window and points just outside the edges.

</details>

## From scanner coordinates to millimetres

SwiftUI manages the case library and tool windows. A native bridge passes commands to a single Unity scene running on Metal. [This example](code/scene-lifecycle) shows how I keep the scene running when one window closes before the next opens.

The original export contained eight meshes with 2,713,727 triangles. I keep the transforms supplied by the scanner separate from the transform used to place and enlarge the model in the room. If the files lack alignment data, the viewer marks the alignment as unverified.

If I double the size of the model, the two ends of the ruler move twice as far apart in the room. To get the original distance in millimetres, I divide by the shared display scale. With snapping on, I use a bounding volume hierarchy to find the closest point on the scan surface for each endpoint.

<p align="center">
  <a href="https://majewski.studio/assets/work/visualizer-distances.mp4"><img src="media/distances.webp" alt="The ruler spans two points on a colour scan and then two points on a reconstruction from cone-beam CT."></a><br>
  <a href="media/visualizer-distances.mp4">Intraoral and CBCT measurements · MP4&nbsp;·&nbsp;7.9&nbsp;s</a>
</p>

## Which part should move?

In an earlier version, I pinched a crown to move the jaw and pulled out a whole row of teeth. The same contact can mean “move the jaw” or “take out this tooth”.

I separated the surface I touch from the part that moves. In **Move parts**, a seated tooth moves with its jaw. When scans overlap, I can pick the layer to move and leave the others in place. In **Take out teeth**, the same pinch can lift one tooth or a whole row.

## Returning a tooth after the jaw moves

If I take out a molar and move the jaw, the molar’s original position in the room is now wrong. I use the inverse of the original jaw transform to store the tooth’s pose relative to the jaw. When I put the tooth back, I apply the jaw’s current transform, `newJaw`.

```text
seat = jaw⁻¹ × tooth
target = newJaw × seat
```

The [Swift example](code/tooth-return) lets you change the jaw’s rotation and scale while the tooth is out.

<p align="center">
  <a href="https://majewski.studio/assets/work/visualizer-assembly.mp4"><img src="media/assembly.webp" alt="Separated teeth return to their sockets as the two jaws come together."></a><br>
  <a href="media/visualizer-assembly.mp4">Reassembling the jaws and teeth · MP4&nbsp;·&nbsp;1.83&nbsp;s</a>
</p>

I prepared 30 separate teeth for this case. Pulling neighbouring teeth apart can expose a sharp edge where they used to touch. I switch only the affected vertices to an alternate surface and restore the original geometry when the teeth meet. These contact surfaces are illustrative. Individual tooth removal requires prepared geometry.

## Verification

I checked the import and replayed the interactions on one prepared case. The [test notes](verification.md) describe what each check can establish.

| What I checked | Procedure | Result |
| --- | --- | --- |
| Face texture placement | Compare the UV coordinates at every triangle corner with the two source face scans. | 0 mismatches across 1,187,799 corners. |
| Accidental tooth selection | Query eight contact points under each of 256 visibility settings in Move parts. | 0 selections of a tooth or row in 2,048 queries. A missed contact was allowed. |
| Return to the correct socket | Rotate each tooth, enlarge it to 1.72 times its size and release it 42 mm from its seat. | All 30 returned to their original position, orientation and scale relative to the jaw. |

**Can people match a tooth in a face scan to its root more reliably with a local window or with the scans side by side?** I would ask each participant to try both views on different cases. I would vary the order and which cases appear in each view, then compare first-attempt errors and completion times. This comparison still needs a user study.

## Swift examples

These packages use synthetic data. You can run them on a Mac without a headset or patient scans.

| Example | What to try |
| --- | --- |
| [Returning a tooth](code/tooth-return) | Move the jaw while the tooth is out, then restore the tooth at its original size. |
| [Restoring a layer selection](code/layer-review) | Switch between two captures, then restore the starting layers. |
| [Window lifecycle](code/scene-lifecycle) | Switch tools while a delayed pause is pending. |

```sh
swift test --package-path code/tooth-return
swift test --package-path code/layer-review
swift test --package-path code/scene-lifecycle
```

[Majewski Studio](https://majewski.studio/#p2) · I have permission to show this case. The Unity project, source scans and client build remain private.
