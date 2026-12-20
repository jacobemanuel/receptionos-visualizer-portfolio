# receptionOS Visualizer

<!-- Audience: external -->

I built a dental scan viewer for [receptionOS](https://receptionos.com/) on Apple Vision Pro. A dentist can move a window over a patient’s smile to show where a tooth sits in the jaw. The rest of the face stays visible.

I wrote the visionOS interface in SwiftUI and the 3D viewer in Unity and C#. The viewer uses the alignment in the files to combine face and intraoral scans with jaw surfaces reconstructed from cone-beam CT. It runs offline on the headset.

[Architecture](#architecture) · [HLSL code](code/cross-section/Window.hlsl) · [Shader Graph](code/cross-section) · [Tooth separation](#from-two-meshes-to-30-individual-teeth) · [Swift examples](#swift-examples) · [Verification](verification.md)

<p align="center">
  <img src="media/registration.webp" alt="The colour arches settle over the jaws on the left. The face scan lines up with the same teeth on the right."><br>
  <em>Two views of the same case, recorded on Apple Vision Pro.</em>
</p>

## A window through the face

A single clipping plane would cut across the whole face. I limited the cut to a rectangle that follows the dentist’s hand.

<p align="center">
  <a href="https://majewski.studio/assets/work/visualizer-layers.mp4"><img src="media/layers.webp" alt="The window reveals the jaw through the smile. The colour scans meet the bone, then the teeth separate from the jaw."></a><br>
  <a href="media/visualizer-layers.mp4">Cross-section and scan layers · MP4&nbsp;·&nbsp;35.7&nbsp;s</a>
</p>

## Architecture

![SwiftUI sends commands through an Objective-C++ bridge to a shared Unity scene. Unity handles the meshes, surface queries and hand input, sends state back to the windows and renders on Metal.](media/architecture.svg)

Several SwiftUI windows control one Unity scene. SwiftUI posts commands as JSON. An Objective-C++ bridge forwards them to C# through `UnitySendMessage` and sends the scene state back to SwiftUI through `NotificationCenter`.

When switching tools, one window can lose focus before the next becomes active. Forwarding both events immediately can pause the renderer. I wait 100 ms before pausing and cancel the pause if another window takes focus. The [Swift example](code/scene-lifecycle) reproduces that sequence.

### What the shader does

When the frame moves, I update its centre, axes and size on the face material. The [HLSL clipping code](code/cross-section/Window.hlsl) discards a fragment only if it lies inside the frame and on the cut side of the plane. The jaw is already underneath. Neither mesh needs to change.

You can trace the same three points through the [section drawing](code/cross-section) and the [C++ test](code/cross-section/check.cpp). I also rebuilt the mask as a [Unity Sub Graph](code/cross-section/WindowMask.shadersubgraph) so you can try it on another mesh.

### Where the colour comes from

The intraoral scanner records colour at vertices on the crowns and gums. The cone-beam CT reconstruction gives me the shape of the teeth down to the roots. The meshes have different vertices, so I match colours by position.

After checking the arch and alignment, I distribute each optical sample across the eight corners of a 3D grid cell. I give less weight to dark or gum-coloured samples. Each vertex of the CT mesh then reads the weighted colour from its own eight neighbours.

I stored each tooth’s vertex colours and weights in a texture. The vertex shader reads it as the tooth moves. The optical scan had too little overlap with the last upper molar on each side, so I left both with a neutral material. Root colours are illustrative.

## Measuring across scans

I keep the alignment supplied by the scanner separate from the size and position of the model in the room. When the files lack alignment data, the app marks the placement as unverified.

With snapping on, a bounding volume hierarchy helps me find the closest point on the surface for each end of the ruler. The endpoints can sit on different meshes. Dividing the distance by the shared display scale keeps the reading in millimetres as the dentist enlarges the model.

<p align="center">
  <a href="https://majewski.studio/assets/work/visualizer-distances.mp4"><img src="media/distances.webp" alt="The ruler spans two points on a colour scan and then two points on a reconstruction from cone-beam CT."></a><br>
  <a href="media/visualizer-distances.mp4">Intraoral and CBCT measurements · MP4&nbsp;·&nbsp;7.9&nbsp;s</a>
</p>

## From two meshes to 30 individual teeth

The client’s CT export had one tooth mesh per arch. I split those meshes into 16 upper and 14 lower teeth before import. Each new case needs its own boundaries.

I marked a search region between each pair of neighbouring teeth and used a minimum cut on the triangle adjacency graph to find the seam. The cut follows existing mesh edges. I added a small patch where the scan lacks a surface between touching teeth. The patch appears only when the teeth separate.

### Which part should move?

In an early version I pinched a crown to move the jaw and pulled out a whole row. I separated the surface I touch from the part that moves. In **Move parts**, a seated tooth moves with its jaw. In **Take out teeth**, I can pick one tooth or its row. When several scans overlap, I can select the layer I want to move.

### Returning a tooth after the jaw moves

If I take out a molar and move the jaw, the molar’s old position in the room is now wrong. I keep the socket in the jaw’s coordinate system. The [Swift example](code/tooth-return) shows how the target follows the jaw even if I enlarge the loose tooth.

```text
seat = jaw⁻¹ × tooth
target = newJaw × seat
```

<p align="center">
  <a href="https://majewski.studio/assets/work/visualizer-assembly.mp4"><img src="media/assembly.webp" alt="Separated teeth return to their sockets as the two jaws come together."></a><br>
  <a href="media/visualizer-assembly.mp4">Reassembling the jaws and teeth · MP4&nbsp;·&nbsp;1.83&nbsp;s</a>
</p>

## What I checked

**Geometry.** After reassembly, the triangle coordinates and winding matched the two original arches once I excluded four zero-area triangles. This checks that the pieces fit back together. The shape of the contact patches remains an approximation. [Geometry checks](verification.md)

**Rendering.** Translating the scan and window together should leave the cut unchanged. I tested 460,800 synthetic points near the boundaries on an Apple M3 Pro. Rounding world positions to 16 bits gave 27,264 wrong visibility decisions. Rounding the offsets from the window centre gave zero, as did the 32-bit world positions I use in the viewer. [Metal experiment](code/cross-section/precision.md) · [CPU reference](code/cross-section/verify.py) · [Recorded results](code/cross-section/results.csv)

### What I would test with people

Can people match a marked crown to its root more accurately with the window than with side-by-side scans? I would have each participant try both views on different cases, balancing the order and cases across participants. The primary measure would be the proportion of incorrect first choices, scored against a known pairing. Completion time would be secondary. The rendering tests leave this question open.

## Swift examples

These packages use synthetic data and run on a Mac without patient scans or a headset.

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

[Majewski Studio](https://majewski.studio/#p2) · The application, original scans and client build remain private.
