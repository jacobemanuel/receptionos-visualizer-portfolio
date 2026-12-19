# Comparing two scans in one view

<!-- Audience: external -->

The [Visualizer case study](../../README.md) shows how a dentist can look at the teeth inside a face scan. This small Swift package models one part of that workflow using synthetic scan identifiers.

In this example the first face and the upper arch are visible. A second face, the lower arch and the bone start hidden. The dentist can bring up the second face for comparison, then return to the first face with the upper arch still in place.

| View | Visible surfaces | IDs in the example |
|---|---|---|
| Starting view | First face and upper arch | `z`, `u` |
| Second capture | Second face | `a` |
| Inside the original view | Upper arch | `u` |
| Restored view | First face and upper arch | `z`, `u` |

The [implementation](Sources/LayerReview/Review.swift) saves the starting set once. Each choice returns a complete visible set or `nil` for an invalid request. List order determines which capture comes first. The names carry no information about time or treatment.

A confirmed group is required. The caller increments the revision whenever membership, roles or alignment change. Unknown roles keep their starting visibility. The example assumes a single writer during review.

## Run the tests

From the repository root, run

```sh
swift test --package-path code/layer-review
```

The [tests](Tests/LayerReviewTests/ReviewTests.swift) cover all 32 starting visibility patterns for the five layers, including the empty set, which is rejected. They also cover invalid selections and a change of scene during review.
