# receptionOS Visualizer

<!-- Audience: external -->

I built and delivered a dental scan viewer for [receptionOS](https://receptionos.com/) on Apple Vision Pro. A dentist can slide a window across a patient’s face scan to show where the tooth roots sit in the jaw. The rest of the face stays visible.

I wrote the visionOS interface in SwiftUI and the 3D viewer in Unity and C#. I used the alignment data from the clinic’s scanner exports to match facial and intraoral scans to jaw models reconstructed from cone-beam CT (CBCT). The app runs offline on the headset.

**Implementation** · [Architecture](#architecture) · [HLSL code](code/cross-section/Window.hlsl) · [Shader Graph](code/cross-section#try-it-in-shader-graph) · [Tooth separation](#from-two-meshes-to-30-individual-teeth) · [Swift examples](#swift-examples)

**Evaluation** · [Metal experiment](code/cross-section/precision.md) · [Reproduce the results](code/cross-section/precision.md#reproduce-the-comparison) · [Verification](verification.md) · [Proposed user study](#what-i-would-test-with-people)

<p align="center">
  <img src="media/registration.webp" alt="On the left, the upper and lower dental scans align with the jaws. On the right, the face scan aligns with the same teeth."><br>
  <em>Two views of the same case, recorded on Apple Vision Pro.</em>
</p>

## A window through the face

A single clipping plane would cut across the whole face. I limited the cut to a rectangle that follows the dentist’s hand.

<p align="center">
  <a href="https://majewski.studio/assets/work/visualizer-layers.mp4"><img src="media/layers.webp" alt="A window in the face scan reveals the teeth and jaw. The colour scans line up with the jaws. A row lifts out, then individual teeth return to their sockets."></a><br>
  <a href="media/visualizer-layers.mp4">Cross-section and scan layers · MP4&nbsp;·&nbsp;35.7&nbsp;s</a>
</p>

## Architecture

![SwiftUI sends commands through an Objective-C++ bridge to a shared Unity scene. Unity handles the meshes, surface queries and hand input, sends state back to the windows and renders on Metal.](media/architecture.svg)

Several SwiftUI windows control one Unity scene. SwiftUI posts commands as JSON. An Objective-C++ bridge forwards them to C# through `UnitySendMessage` and sends the scene state back to SwiftUI through `NotificationCenter`.

When a dentist switches tools, one window can lose focus before the next becomes active. If Unity receives the first event immediately, it can pause rendering mid-switch. I delay the pause by 100 ms and cancel it if another window becomes active. The [Swift example](code/scene-lifecycle) reproduces that sequence.

### What the shader does

When the frame moves, I update its centre, axes and size on the face material. The [HLSL clipping code](code/cross-section/Window.hlsl) discards a fragment only if it lies inside the frame and on the cut side of the plane. The jaw is already underneath. Neither mesh needs to change.

You can trace the same three points through the [section drawing](code/cross-section) and the [C++ test](code/cross-section/check.cpp). I also rebuilt the mask as a [Unity Sub Graph](code/cross-section/WindowMask.shadersubgraph) so you can try it on another mesh.

### Where the colour comes from

The intraoral scans store colour at vertices on the crowns and gums. The CBCT reconstruction gives me the shape of each tooth down to its roots. The two meshes have different vertices, so I transfer colour by position.

After checking the arch and alignment, I distribute each colour sample across the eight corners of a 3D grid cell. Dark or gum-coloured samples carry less weight. For each vertex on the reconstructed tooth, I interpolate the colour from the eight corners of the cell that contains it.

The vertex shader reads the colours and weights from a texture for each tooth. The optical scan covered 28 of the 30 teeth well enough to transfer colour. I kept a neutral material on the two rearmost upper molars. Root colours are illustrative.

## Measuring across scans

I keep the alignment supplied by the scanner separate from the size and position of the model in the room. When the files lack alignment data, the app marks the placement as unverified.

With snapping on, the viewer searches a bounding volume hierarchy (BVH) for the nearest surface point at each end of the ruler. The endpoints can lie on different meshes in the same aligned group. I divide the distance by the group’s display scale so enlarging the model leaves the reading in millimetres unchanged.

<p align="center">
  <a href="https://majewski.studio/assets/work/visualizer-distances.mp4"><img src="media/distances.webp" alt="The ruler spans two points on a colour scan and then two points on a reconstruction from cone-beam CT."></a><br>
  <a href="media/visualizer-distances.mp4">Intraoral and CBCT measurements · MP4&nbsp;·&nbsp;7.9&nbsp;s</a>
</p>

## From two meshes to 30 individual teeth

The client’s CT export had one tooth mesh per arch. I split those meshes into 16 upper and 14 lower teeth before import. Each new case needs its own boundaries.

I marked a search region between each pair of neighbouring teeth and used a minimum cut on the triangle adjacency graph to find the seam. The cut follows existing mesh edges. I added a small patch where the scan lacks a surface between touching teeth. The patch appears only when the teeth separate.

### Which part should move?

The same pinch on a crown can move the jaw, lift a row or pick up a single tooth. I use the contact point to identify the surface and the active tool to decide what moves. In **Move parts**, a seated tooth moves with its jaw. In **Take out teeth**, the dentist chooses one tooth or the whole row. **What moves** selects a specific layer when scans overlap.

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

**Geometry.** After reassembly, the triangle coordinates and winding matched the two original arches once I excluded four zero-area triangles. The added contact patches approximate surfaces that the scan could not capture. [Geometry checks](verification.md#tooth-separation-and-reassembly)

**Rendering.** Translating the scan and window together should leave the cut unchanged. I tested 460,800 synthetic points near the boundaries on an Apple M3 Pro. Rounding world positions to 16 bits changed 27,264 visibility decisions. Rounding the offsets from the window centre to 16 bits changed none. The 32-bit world positions used by the viewer also gave zero errors on this grid. [Metal experiment](code/cross-section/precision.md) · [Recorded results](code/cross-section/results.csv)

To check the GPU results on a CPU, run the [Python reference](code/cross-section/verify.py) from the repository root with Python 3.9 or later. It compares all 540 groups of points, including the order of the visibility decisions.

```sh
python3 code/cross-section/verify.py
```

### What I would test with people

Can dentists match a crown to its roots more accurately with the window than with the same scans side by side?

I would mark a crown on the intraoral scan and ask each dentist to select the corresponding tooth on the CBCT model. Each dentist would use both views on different cases. I would balance the order of the views and the assignment of cases across participants.

I would score the first selection against a tooth label assigned in advance. The main outcome would be the difference in each dentist’s error rate between the two views. I would also record completion time.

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
