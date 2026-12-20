# Returning a tooth to a moving jaw

<!-- Audience: external -->

In the [Visualizer demo](../../README.md), I can take out a tooth, move its jaw and still put it back. This Swift package isolates the geometry behind that interaction.

Imagine a model tooth at **(2, 0, 0)** and a jaw centred at the origin. Turn the jaw 90° around the z axis, double its size and put its centre at **(10, 3, 0)**. The socket now lies at **(10, 7, 0)**. The tooth is still two units from the jaw’s centre in local coordinates. Doubling the scale puts the socket four units above the new centre in the room.

[Seat.swift](Sources/ToothReturn/Seat.swift) stores that offset as a translation, a quaternion and a positive uniform scale. In matrix notation, with column vectors and transforms that map local coordinates into the room,

```text
localSeat   = inverse(jawAtCapture) × toothAtCapture
destination = currentJaw × localSeat
```

Once the offset exists, the position and scale used to inspect the loose tooth have no effect on its destination. Changing the room frame changes the destination by the same transform. The [tests](Tests/ToothReturnTests/SeatTests.swift) check this property for 72 rotations at three scales, plus a worked example, invalid input and an attempt to attach to the wrong jaw.

Run the tests from the repository root on macOS with Swift 5.9 or later.

```sh
swift test --package-path code/tooth-return
```

This example uses invented coordinates. The app implements interaction in Unity and also handles hand input, alternate row positions, contact surfaces and animation. Those parts are outside this example.
