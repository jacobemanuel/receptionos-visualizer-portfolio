# What the numbers cover

<!-- Audience: external -->

[receptionOS Visualizer](README.md) runs on Apple Vision Pro. The footage is a headset recording. I checked the import and interactions on one prepared case. The separate shader tests use synthetic points.

## What fits on the headset

The viewer accepts up to 10 ordinary scans in one scene. Each mesh can have up to 3 million triangles and 1.5 million runtime vertices. For meshes with UV coordinates, the importer budgets three vertices per triangle to allow for texture seams. The vertex limit can apply first.

The [on-device counter](media/diagnostics.jpg) reached 77.4 fps with seven models loaded. It samples roughly one second of rendering at a time. Sustained performance with ten scans remains unmeasured.

## Texture placement

The original export contained eight meshes with **2,713,727 triangles**. I checked the UV pair at each triangle corner against the source face files. Counting corners matters because adjacent triangles can share a vertex in space and still use different texture coordinates along a seam.

| Face texture | Pixels | Corners checked | Mismatches |
| --- | ---: | ---: | ---: |
| 1 | 3,732 × 3,684 | 582,672 | 0 |
| 2 | 3,732 × 3,684 | 605,127 | 0 |

I estimate exposure from up to 16,384 samples per face texture. A GPU pass adjusts local contrast and highlights. The UV check tests where the texture lands. The colour pass can change pixel values without changing UVs. Colour fidelity would require a separate reference and evaluation.

## Tooth separation and reassembly

The source export has one tooth mesh per arch. I treated adjacent triangles as nodes connected across shared edges. I constrained each cut to a region chosen for that pair of teeth. The edge weights account for edge length, the way the surface bends and distance from the suggested boundary. I used a minimum cut to assign the triangles to opposite sides.

I checked the same prepared geometry in Blender. An arch of `n` teeth has `n(n + 1) / 2` nonempty contiguous groups. For each group I joined coincident vertices, checked that each directed edge had a reverse partner, rejected zero-area faces and used a bounding volume hierarchy to look for intersections between triangles that share no vertex.

| Arch | Teeth | Groups checked | Source triangles | Zero-area triangles excluded | Triangles after return |
| --- | ---: | ---: | ---: | ---: | ---: |
| Upper | 16 | 136 | 254,888 | 2 | 254,886 |
| Lower | 14 | 105 | 207,456 | 2 | 207,454 |

All 241 groups passed these checks. I also compared the complete arches with the source by sorting the triangles by their coordinates, preserving the order of the three vertices within each triangle. Both sets matched after the exclusions above.

The contact patches fill gaps for display. The source does not tell us the true shape of the hidden surfaces. Preparing a different case requires new boundaries and checks. The viewer can load a compatible prepared set. It does not segment an arbitrary scan on import.

## Colour transfer

The optical colour and the CT shape have to refer to the same arch and alignment. For ordinary imports, the viewer skips the transfer if more than one source is eligible. For the prepared case I project a full arch at a time, split the result by tooth and keep a separate RGBA lookup for each supported tooth.

A sample contributes linear RGB to eight grid points with trilinear weights and a colour-based weight. On the way back I normalise the weighted sum and store local support in the alpha channel. I apply a minimum coverage check to each tooth before uploading a texture. The vertex shader blends the reference with the display material.

In this case, 28 teeth passed the coverage check. The terminal upper molars had too little overlap with the optical scan. Both used the fallback material. Support measures local sample coverage. It does not establish colour accuracy.

## Interaction

The viewer recognises a complete prepared case and applies different import limits. Replacing the two tooth meshes in the eight-mesh export with 30 individual teeth brings the total to 36 meshes. The other six are two face scans, two intraoral scans and two jawbones. Each of the four opening views shows a different selection.

| Replay | Failure condition | Observation |
| --- | --- | --- |
| Direct contact | A contact in Move parts selects an individual tooth or a row. | 8 points × 256 visibility settings. No unintended tooth or row selections. Misses were allowed. |
| Return | A rotated and enlarged tooth fails to settle at its matching seat. | All 30 regained their original orientation, position and scale after a 1.72× enlargement and release 42 mm from the seat. |
| Independent movement | Changing the target moves another visible scan, or a hidden face follows a group drag. | The tested sequences passed from all four starting views. |
| Second hand | A partial pinch takes control or releasing the second hand moves a stationary first grip. | Synthetic input sequences passed at 60, 90 and 120 samples per second with either hand starting. |

The full project run covered 144 Unity Edit Mode tests and 34 Play Mode tests. These include import, rendering, session state and tools. The public [Swift packages](README.md#swift-examples) are separate, runnable examples. They reproduce specific logic without distributing the demonstration meshes or the client application.

## Checking the window boundary

The public [cross-section test](code/cross-section) runs the application’s [clipping block](code/cross-section/Window.hlsl) with synthetic inputs. It includes the rectangle’s corners, points just outside it, the two sides of the plane and a rotated window. I also checked the three points in the drawing in two orientations. All 18 checks passed on the CPU.

As a negative control, I changed `insideCard > 0.5` to `insideCard >= 0.0` in a temporary copy. That extends the cut beyond the frame. Five checks failed, including point C in both orientations.

## Coordinate precision on the GPU

I ran the [clipping block in Metal](code/cross-section/precision.md) with 460,800 synthetic points per representation. The 32-bit world positions and 16-bit offsets from the window centre produced no errors on this grid. Rounding the world positions to 16 bits changed 27,264 decisions. All 540 visibility masks from the GPU matched the [CPU calculation](code/cross-section/verify.py).

The [results](code/cross-section/results.csv) come from an offscreen render on an Apple M3 Pro. GitHub Actions recomputes the CPU reference and compares it with those recorded results. The workflow does not require a GPU.

## Checking the node graph

I built the [Unity Sub Graph](code/cross-section/WindowMask.shadersubgraph) in a separate Unity 6000.3.19f1 project with URP 17.3. Unity imported seven inputs and one output. To check the logic, I ran the functions Unity generated for those nodes in the same offscreen Metal harness. I resolved the precision placeholder to float and adapted HLSL output parameters to Metal references.

The counts and ordered mask digests matched the [published CSV](code/cross-section/results.csv) in all three coordinate representations. That is a comparison with the HLSL implementation. Both implementations reproduce the errors when the world position is rounded to half precision. The experiment uses an enabled window with unit normals. The C++ checks cover a disabled window and a zero normal separately.

## Limits

The replays use scripted contacts. They cannot tell us how a new user will aim or whether the viewer saves time in a clinic. The ruler is a visual aid. The prepared surfaces and colours do not predict treatment outcomes.
