# ColorForge V2

ColorForge is a standalone SwiftUI photo editor prototype for iPhone and iPad. V2 focuses on detailed mobile color correction.

## MVP Features

- Basic exposure, brightness, contrast, saturation, vibrance, temperature, and tint controls
- Saturation Compression: compresses highly saturated colors while preserving lower-saturation color separation
- Preset saving and applying
- Tone Curve-style controls for shadows, darks, lights, and highlights
- HSL controls for red, orange, yellow, green, aqua, blue, purple, and magenta
- Five saturation-range controls with saturation, temperature, and tint
- Shadow, midtone, and highlight controls with saturation, temperature, and tint
- One-tap before/after preview
- Photos import through `PhotosPicker`
- Full-resolution render and save back to the Photos library

## Implementation

- UI: SwiftUI `NavigationSplitView`
- Image pipeline: Core Image
- RAW-friendly direction: the pipeline is ready to extend with `CIRAWFilter` for DNG/ProRAW handling
- No third-party dependencies

## Next Steps

- Add a richer curve editor with draggable points
- Add histogram and clipping warnings
- Add Apple Photos editing extension target
- Add a Core ML denoise model as a second-stage feature
