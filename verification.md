# What the numbers cover

<!-- Audience: external -->

[receptionOS Visualizer](README.md) runs on Apple Vision Pro. The footage is a headset recording. I checked the import and interactions on one prepared case. The separate shader tests use synthetic points.

## Texture placement

The original export contained eight meshes with **2,713,727 triangles**. I checked the UV pair at each triangle corner against the source face files. Counting corners matters because adjacent triangles can share a vertex in space and still use different texture coordinates along a seam.

| Face texture | Pixels | Corners checked | Mismatches |
| --- | ---: | ---: | ---: |
| 1 | 3,732 × 3,684 | 582,672 | 0 |
| 2 | 3,732 × 3,684 | 605,127 | 0 |

I estimate exposure from up to 16,384 samples per face texture. A GPU pass adjusts local contrast and highlights. The UV check tests where the texture lands. The colour pass can change pixel values without changing UVs. Colour fidelity would require a separate reference and evaluation.

## Interaction

The prepared demonstration has 36 meshes. Two face captures, two colour arches and two jawbones share the scene with 30 separate teeth. The four starting views choose which groups are visible.

| Replay | Failure condition | Observation |
| --- | --- | --- |
| Direct contact | A contact in Move parts selects an individual tooth or a row. | 8 points × 256 visibility settings. No unintended tooth or row selections. Misses were allowed. |
| Return | A rotated and enlarged tooth fails to settle at its matching seat. | All 30 regained their original orientation, position and scale after a 1.72× enlargement and release 42 mm from the seat. |
| Independent movement | Changing the target moves another visible scan, or a hidden face follows a group drag. | The tested sequences passed from all four starting views. |
| Second hand | A partial pinch takes control or releasing the second hand moves a stationary first grip. | Synthetic input sequences passed at 60, 90 and 120 samples per second with either hand starting. |

The full project run covered 144 Unity Edit Mode tests and 34 Play Mode tests. These include import, rendering, session state and tools. The public [Swift packages](code) are separate, runnable examples. They reproduce specific logic without distributing the demonstration meshes or the client application.

## Checking the window boundary

The public [cross-section test](code/cross-section) runs the application’s [clipping block](code/cross-section/Window.hlsl) with synthetic inputs. It includes the rectangle’s corners, points just outside it, the two sides of the plane and a rotated window. All 12 checks passed on the CPU.

As a negative control, I disabled the rectangle condition in a temporary copy. Three checks failed, one outside each extent and one after rotation.

## Coordinate precision on the GPU

I ran the [clipping block in Metal](code/cross-section/precision.md) with 460,800 synthetic points per representation. The 32-bit world positions and 16-bit offsets from the window centre produced no errors on this grid. Rounding the world positions to 16 bits changed 27,264 decisions. All 540 visibility masks from the GPU matched the [CPU calculation](code/cross-section/verify.py).

The [results](code/cross-section/results.csv) come from an offscreen render on an Apple M3 Pro. GitHub Actions recomputes the CPU reference and compares it with those recorded results. The workflow does not require a GPU.

## Limits

The replays use scripted contacts. They cannot establish a headset frame rate, how a new user will aim, or whether the viewer saves time in a clinic. The ruler is a visual aid. The prepared surfaces and colours do not predict treatment outcomes.
