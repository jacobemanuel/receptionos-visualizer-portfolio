# receptionOS Visualizer

<!-- Audience: external -->

I built this Apple Vision Pro app for [receptionOS](https://receptionos.com/) so a dentist could start with a patient’s smile and look through the cheek to see where the teeth sit in the jaw. The app brings face scans, colour scans of the teeth and gums, and surfaces reconstructed from cone-beam CT (CBCT) into one scene. Everything runs on the headset, including import and rendering.

[![I turn a colour scan above the desk, scale the jaw with both hands, lift a row of teeth and open a window in the face.](media/study.webp)](media/visualizer-2.2.mp4)

*Recorded on Apple Vision Pro. The prepared case in version 2.2 has 30 individually movable teeth.* [Watch the 10-second film](media/visualizer-2.2.mp4) · [Run the examples](#swift-examples)

## What should follow your hand?

At the front of the mouth, one pinch can land on several overlapping surfaces. The face scan may already include a smile. The colour scan includes the crowns. The reconstruction underneath has individual teeth with roots. Picking the nearest surface alone can give you the wrong object.

I made the action depend on what the person is trying to move. In **Move parts**, touching a seated crown moves its jaw. The teeth go with it. If two scans overlap, I can choose just one surface and keep the others still. In **Take out teeth**, the same pinch can lift one tooth or the entire row. I can leave a loose tooth on the desk and keep working on the jaw.

| A front tooth with the face still visible | Placing the ruler on the scan |
| --- | --- |
| ![A hand lifts one incisor out of an open smile.](media/incisor.webp) | ![The ruler follows two fingertips across a colour scan.](media/ruler.webp) |

## Putting a tooth back after moving the jaw

I can lift a molar, enlarge it, then turn the jaw and move it across the room. Restoring the molar’s original room coordinates would put it back in empty space.

I keep its seat relative to the jaw. Near the matching gap, the app checks both the crown and the grip point. When I release, the tooth turns and scales back into place. A separated row can also accept its missing tooth. The [small geometry example](code/tooth-return) isolates the moving reference frame with synthetic coordinates.

There is a second problem at the contact between two teeth. Separating them can expose a sharp cut. For this demonstration I prepared two versions of each affected contact area. When neighbouring teeth separate, I update only those ranges of the vertex buffers. As the teeth meet again, the original seated surface returns. These exposed surfaces are illustrative. Individual removal is specific to the prepared case.

## How the scans stay aligned

I used SwiftUI for the local case library, Files picker and tool windows. A native bridge carries commands to a single Unity scene. Unity imports the meshes, indexes their triangles for interaction and renders them through the Universal Render Pipeline on Metal.

- **Alignment.** The importer reads the scanner’s accompanying transforms. The viewer keeps the source coordinates separate from the position and scale chosen for display. If the alignment cannot be confirmed, the viewer reports it.
- **Cross-section.** The shader projects each fragment onto the two axes of the moving rectangle. Only fragments inside it are subject to the depth cut. The jaw comes into view while the cheek outside the frame remains intact. Moving the window requires no mesh rebuild.
- **Ruler.** A bounding volume hierarchy narrows the search for the surface under each endpoint. The app factors out the display scale when it reports the distance. Enlarging an aligned group leaves the source distance unchanged.
- **Colour.** I estimate exposure from up to 16,384 samples across each face texture. A GPU pass adjusts local contrast and highlights at full resolution. The original texture remains available. Teeth and bone have separate shading.

## What I checked

| Question | Check | Result |
| --- | --- | --- |
| Did the face texture land on the right triangles? | Compare imported UV coordinates with the original PLY data for two face scans. | All 1,187,799 triangle corners matched. |
| Can a pinch in Move parts select an individual tooth? | Query eight contact points for each of 256 layer combinations. | No individual tooth targets in 2,048 queries. |
| Can an enlarged tooth recover its seated pose? | Remove, rotate, enlarge and return each prepared tooth in Unity. | All 30 returned to their matching seats. |

These are engineering checks on one case. The recordings show the interaction on the headset. The automated replays do not measure hand-tracking accuracy, clinical accuracy or time saved in a practice. [Test setup and limits](verification.md)

## Swift examples

The examples use synthetic data and run on a Mac with Swift. The first two model decisions made in the viewer. The third shows how I keep Unity running when focus moves between native windows.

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
