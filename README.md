# receptionOS Visualizer

<!-- Audience: external -->

I built a dental scan viewer for [receptionOS](https://receptionos.com/) on Apple Vision Pro. A dentist can show a patient their own smile, then reveal the roots of a single tooth without hiding the rest of the face.

I wrote the visionOS interface in SwiftUI and the 3D viewer in Unity and C#. The app reads the alignment stored in the scan files and combines the face, colour scans of both dental arches and jaw surfaces reconstructed from cone-beam CT. Everything runs on the headset.

[Architecture](#architecture) · [Shader graph](code/cross-section) · [Tooth separation](#from-two-meshes-to-30-individual-teeth) · [Swift examples](#swift-examples) · [Verification](verification.md)

<p align="center">
  <img src="media/registration.webp" alt="The colour arches settle over the jaws on the left. The face scan lines up with the same teeth on the right."><br>
  <em>Two views of the same case, recorded on Apple Vision Pro.</em>
</p>

## A window through the face

A plane on its own would cut across the entire face. I limited the cut to a window the dentist can move across the smile.

<p align="center">
  <a href="https://majewski.studio/assets/work/visualizer-layers.mp4"><img src="media/layers.webp" alt="The window reveals the jaw through the smile. The colour scans meet the bone, then the teeth separate from the jaw."></a><br>
  <a href="media/visualizer-layers.mp4">Cross-section and scan layers · MP4&nbsp;·&nbsp;35.7&nbsp;s</a>
</p>

## Architecture

![SwiftUI sends commands through an Objective-C++ bridge to a shared Unity scene. Unity handles the meshes, surface queries and hand input, sends state back to the windows and renders on Metal.](media/architecture.svg)

The SwiftUI windows share one Unity scene. The native bridge sends commands as JSON through `UnitySendMessage`. Unity sends the scene state back through `NotificationCenter`. I keep the scene running when one window closes before the next opens. The [Swift example](code/scene-lifecycle) reproduces that timing problem.

### What the shader does

When the dentist moves the frame, I send its position, axes and size to the selected materials. The face shader discards a fragment only if it falls inside the rectangle and on the cut side of the plane. The jaw shows through. The triangles stay intact.

The [section drawing](code/cross-section) shows which points survive the cut. I wrote the [original mask in HLSL](code/cross-section/Window.hlsl) and rebuilt it as a [Unity Sub Graph](code/cross-section/WindowMask.shadersubgraph) you can use on your own mesh.

### Where the colour comes from

The intraoral scanner records colour at vertices on the crowns and gums. The cone-beam CT reconstruction gives me the shape of the teeth down to the roots. The two meshes have different vertices, so copying colours by vertex number would put them in the wrong places.

After checking the arch and alignment, I distribute each optical sample across the eight corners of a 3D grid cell. I give less weight to dark or gum-coloured samples. Each vertex of the CT mesh then reads the weighted colour from its own eight neighbours.

For this case I stored the colour and a weight for each vertex in a texture attached to its tooth. The vertex shader reads it as the tooth moves. The optical scan had too little overlap with the last upper molar on each side, so I left both with a neutral material. Root colours are illustrative.

## Measuring across scans

I keep the alignment supplied by the scanner separate from the size and position of the model in the room. When the files lack alignment data, the app marks the placement as unverified.

With snapping on, a bounding volume hierarchy helps me find the closest point on the surface for each end of the ruler. The endpoints can sit on different meshes. Dividing the distance by the shared display scale keeps the reading in millimetres as the dentist enlarges the model.

<p align="center">
  <a href="https://majewski.studio/assets/work/visualizer-distances.mp4"><img src="media/distances.webp" alt="The ruler spans two points on a colour scan and then two points on a reconstruction from cone-beam CT."></a><br>
  <a href="media/visualizer-distances.mp4">Intraoral and CBCT measurements · MP4&nbsp;·&nbsp;7.9&nbsp;s</a>
</p>

## From two meshes to 30 individual teeth

The client supplied one mesh per dental arch. I separated the upper mesh into 16 teeth and the lower one into 14. I prepare the boundaries for each client’s scans before import. Once I load a prepared set, the dentist can take out a single tooth or a whole row from any of the four views.

I marked a search region between each pair of neighbouring teeth and used a minimum cut on the triangle adjacency graph to find the seam. The cut follows existing mesh edges. I added a small patch where the scan lacks a surface between touching teeth. The patch appears only when the teeth separate.

### Which part should move?

In an early version I pinched a crown to move the jaw and pulled out a whole row. I separated the surface I touch from the part that moves. In **Move parts**, a seated tooth moves with its jaw. In **Take out teeth**, I can pick one tooth or its row. When several scans overlap, I can select the layer I want to move.

### Returning a tooth after the jaw moves

If I take out a molar and move the jaw, the molar’s original position in the room is now wrong. I store its pose relative to the jaw. When I put it back, I apply the jaw’s current transform.

```text
seat = jaw⁻¹ × tooth
target = newJaw × seat
```

<p align="center">
  <a href="https://majewski.studio/assets/work/visualizer-assembly.mp4"><img src="media/assembly.webp" alt="Separated teeth return to their sockets as the two jaws come together."></a><br>
  <a href="media/visualizer-assembly.mp4">Reassembling the jaws and teeth · MP4&nbsp;·&nbsp;1.83&nbsp;s</a>
</p>

## What I checked

**Geometry.** I checked every contiguous group of teeth in each arch, including single teeth. After reassembly, the triangle coordinates and winding matched the source arches once I excluded four zero-area triangles. [Geometry checks and limits](verification.md)

**Rendering.** Moving the scan and window together should leave the cut unchanged. In a [Metal experiment](code/cross-section/precision.md), I found that rounding world positions to 16 bits changed the result for 27,264 of 460,800 points near the boundaries. Subtracting the window centre before rounding gave zero errors on the same grid. [Code and recorded results](code/cross-section)

### What I would test with people

Can people match a tooth in the smile to its root more reliably with the window or with the scans side by side? I would give each participant both views on different cases, balance the order and case assignments across participants, and compare first-attempt errors and completion times.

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

[Majewski Studio](https://majewski.studio/#p2) · I have permission to show this case. The application, original scans and client build remain private.
