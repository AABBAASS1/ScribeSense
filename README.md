# ScribeSense

ScribeSense is an iOS SwiftUI app for scanning documents and highlighting potentially risky legal language on-device.

## What it does

- Scans documents with VisionKit.
- Imports document photos and files.
- Runs OCR with Vision.
- Scores clauses using keyword rules and a bundled Core ML model.
- Displays detected risk regions in the document flow.
- Includes a live AR scanning prototype using ARKit and RealityKit.

## Technology

Swift 6, SwiftUI, Vision, VisionKit, Core ML, ARKit, RealityKit, and Natural Language.

## Running locally

Open the package in Xcode 15 or newer and run it on an iPhone or iPad. Camera and AR features require a physical device with the relevant hardware support.

The bundled Core ML model is included under `Resources/` and is used locally by the analysis engine.
