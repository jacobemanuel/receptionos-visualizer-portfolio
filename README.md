# receptionOS Visualizer

<!-- Audience: external -->

I built this Apple Vision Pro app for [receptionOS](https://receptionos.com/) so dentists can review a case and explain it to a patient. A small window through the face scan reveals the roots and jaw underneath. The surrounding face stays visible.

I wrote the visionOS interface in SwiftUI and the 3D viewer in Unity and C#. The app imports and renders the scans locally. The main engineering problem was keeping the scans aligned while letting a user take the model apart, measure it and put it back together.

[Shader code and 12 checks](code/cross-section) · [Swift examples](#swift-examples) · [Verification](#verification)

![The intraoral scans meet the jaws on the left. The face settles over the same anatomy on the right.](media/registration.webp)

*The same case with two sets of layers visible. Recorded on Apple Vision Pro.*

[Scan layers and cross-section](#from-scanner-coordinates-to-the-headset) · [Measurements](#measuring-a-scan-at-any-display-scale) · [Reassembly](#returning-parts-to-a-moving-jaw)

## From scanner coordinates to the headset

The original case came as eight meshes with 2,713,727 triangles. The intraoral scans capture the exposed surfaces of the teeth and gums in colour. The jaw surfaces come from cone-beam CT (CBCT). The face scan shows how much of each tooth is visible in the smile.

I read the alignment transforms supplied with the scans and keep them separate from the position and scale of the model in the room. When the source files lack alignment data, the viewer flags the placement as unverified.

[![Taking the colour scans apart, exposing the roots and moving a cross-section through the face.](media/layers.webp)](https://majewski.studio/assets/work/visualizer-layers.mp4)

[Scan layers and cross-section · MP4 · 35.7 s](media/visualizer-layers.mp4)

SwiftUI manages file selection, the case library and tool windows. A native bridge passes commands to a single Unity scene. Unity renders the meshes on Metal using the Universal Render Pipeline.

I estimate exposure from up to 16,384 samples per face texture. A GPU pass adjusts local contrast and highlights at full resolution. The original texture remains available for comparison.

### The cross-section shader

A plane alone would cut across the entire face. I project the fragment onto the window's right and up axes first. Only fragments inside the rectangle reach the depth test, so the dentist can move the window without rebuilding the mesh.

This is the clipping block from the Unity fragment shader.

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

[Run the test](code/cross-section) · [HLSL source](code/cross-section/Window.hlsl) · [C++ harness](code/cross-section/check.cpp)

The harness includes the same block and checks 12 cases on the CPU. For example, a point at the corner on the cut side disappears. Move it 0.001 units beyond the right edge and it stays visible. The test also turns the window 90° to catch a depth calculation tied to the wrong axis.

## Measuring a scan at any display scale

The ruler needs to report the same distance when the dentist enlarges the model. I use a bounding volume hierarchy to find the surface under each endpoint, then remove the display scale when converting the distance to millimetres. The endpoints can lie on different surfaces of the same aligned case.

[![The ruler first follows the colour scan of the arch, then the CBCT reconstruction.](media/distances.webp)](https://majewski.studio/assets/work/visualizer-distances.mp4)

[Intraoral and CBCT measurements · MP4 · 7.9 s](media/visualizer-distances.mp4)

## Selecting overlapping surfaces

At the front of the mouth, the face scan, the intraoral scan and a separate tooth can all describe the same crown. A nearest-surface query alone cannot tell which one the user intends to move.

I separated the surface touched from the part that moves. In **Move parts**, grabbing a seated crown moves the jaw with its teeth. The user can also choose a specific scan when several layers overlap. In **Take out teeth**, the same contact can select one tooth or its row.

A missed contact is possible in either mode. The test below checks specifically for unintended tooth or row selection.

## Returning parts to a moving jaw

If I take out a molar and move the jaw, the molar's original position in the room is now wrong. I store its pose relative to the jaw and calculate the destination again when the user brings it back.

```text
localSeat   = inverse(jawAtCapture) × toothAtCapture
destination = currentJaw × localSeat
```

This also works after the user enlarges the tooth for inspection. The [Swift example](code/tooth-return) uses synthetic coordinates and includes tests for changes in rotation and scale.

[![Separated teeth and jawbones come back together in the headset.](media/assembly.webp)](https://majewski.studio/assets/work/visualizer-assembly.mp4)

[Reassembling the jaws and teeth · MP4 · 1.83 s](media/visualizer-assembly.mp4)

I prepared 30 individually removable teeth for this case. Separating neighbouring teeth can reveal a sharp cut where they touched. I switch just the affected vertices to an alternate contact surface while the teeth are apart. The original surface returns when the teeth meet. These contact surfaces are illustrative. Individual tooth removal requires prepared geometry.

## Verification

| What I checked | Method | Result |
| --- | --- | --- |
| Face texture placement | Compare the UV coordinates at every triangle corner with the two source face scans. | 0 mismatches across 1,187,799 corners. |
| Accidental tooth selection | Query eight contact points under each of 256 visibility settings in Move parts. | 0 individual teeth or rows selected in 2,048 queries. |
| Return to the correct seat | Rotate each tooth, enlarge it to 1.72 times its size and release it 42 mm from its seat in a scripted replay. | All 30 recovered their original position, orientation and scale. |

These checks cover one case. A separate question is whether people can identify the same tooth across scans more reliably with a local window or with separate views. I would compare first-attempt errors and completion time in a user study. The automated checks cannot answer that question.

[Verification setup and limits](verification.md)

## Swift examples

These three packages run on a Mac with Swift. They isolate parts of the viewer using synthetic data, so you can run the tests without a headset or patient scans.

| Example | What to try |
| --- | --- |
| [Returning a tooth](code/tooth-return) | Change the jaw’s position, orientation and scale while the tooth is out. |
| [Restoring a layer selection](code/layer-review) | Switch between two captures, then restore exactly the starting layers. |
| [Window lifecycle](code/scene-lifecycle) | Switch tools while a delayed pause is pending. |

```sh
swift test --package-path code/tooth-return
swift test --package-path code/layer-review
swift test --package-path code/scene-lifecycle
```

[Majewski Studio](https://majewski.studio/#p2) · The demonstration is shown with permission. The Unity project, source scans and client build remain private.
