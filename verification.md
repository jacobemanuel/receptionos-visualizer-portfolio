# What the numbers cover

<!-- Audience: external -->

[receptionOS Visualizer](README.md) runs on Apple Vision Pro. The footage is a headset recording. The results here come from a controlled import and replay of the prepared case.

## Texture placement

The original export contained eight meshes with **2,713,727 triangles**. I checked the UV pair at each triangle corner against the source face files. Counting corners matters because adjacent triangles can share a vertex in space and still use different texture coordinates along a seam.

| Face texture | Pixels | Corners checked | Mismatches |
| --- | ---: | ---: | ---: |
| 1 | 3,732 × 3,684 | 582,672 | 0 |
| 2 | 3,732 × 3,684 | 605,127 | 0 |

This tests where the texture lands. The colour pass can change pixel values without changing UVs. Colour fidelity would require a separate reference and evaluation.

## Interaction

The prepared demonstration has 36 meshes. Two face captures, two colour arches and two jawbones share the scene with 30 separate teeth. The four starting views choose which groups are visible.

| Replay | Failure condition | Observation |
| --- | --- | --- |
| Direct contact | A contact test in Move parts returns a tooth as the movement target. | 8 points × 256 combinations of visible groups. Each result was a visible part or no hit. |
| Return | A rotated and enlarged tooth fails to settle at its matching seat. | All 30 regained their original orientation, position and scale after a 1.72× enlargement. |
| Independent movement | Changing the target moves another visible scan, or a hidden face follows a group drag. | The tested sequences passed from all four starting views. |
| Second hand | A partial pinch takes control or releasing the second hand moves a stationary first grip. | Synthetic input sequences passed at 60, 90 and 120 samples per second with either hand starting. |

The full project run covered 144 Unity Edit Mode tests and 34 Play Mode tests. These include import, rendering, session state and tools. The public [Swift packages](code) are separate, runnable examples. They reproduce specific logic without distributing the demonstration meshes or the client application.

## Limits

The replays use scripted contacts. They cannot establish a headset frame rate, how a new user will aim, or whether the viewer saves time in a clinic. The ruler is a visual aid. The prepared surfaces and colours do not predict treatment outcomes.
