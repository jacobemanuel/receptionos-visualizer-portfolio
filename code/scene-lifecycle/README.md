# One Unity scene across several visionOS windows

<!-- Audience: external -->

In [receptionOS Visualizer](../../README.md), a dentist can open the model list and adjust the appearance of a scan while looking at the same 3D scene. The renderer needs to keep running as focus moves between those windows.

UIKit reports lifecycle events for each window. Unity expects one sequence for the app. If the library window resigns before the appearance window becomes active, forwarding both events directly can briefly pause the scene.

## How I combine the events

The [reducer](Sources/SceneLifecycle/SceneLifecycleReducer.swift) tracks connected, foreground and active windows. A transition towards the foreground takes effect immediately. In the other direction it waits 100 ms. If another window takes focus in that interval, the scene stays active.

When the app enters the background, the reducer sends the events to Unity in the order it expects, even when the windows report them in a different order. A generation number prevents an old timer from applying to the current state.

[The integration example](Example/AggregatingUnitySceneDelegate.swift) connects the reducer to Unity’s generated scene delegate. Only that example needs a Unity export. The Swift package uses Foundation and runs on its own.

## Run the tests

From the repository root, run

```sh
swift test --package-path code/scene-lifecycle
```

[![Scene lifecycle tests](https://github.com/jacobemanuel/receptionos-visualizer-portfolio/actions/workflows/scene-lifecycle.yml/badge.svg)](https://github.com/jacobemanuel/receptionos-visualizer-portfolio/actions/workflows/scene-lifecycle.yml)
