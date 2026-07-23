# TouchResearchApp

iOS research app that captures detailed touch properties from UITouch events for analysis.

## What it does

Intercepts all touch events and logs:

- UITouch properties: majorRadius, majorRadiusTolerance, type, force, altitude/azimuth angles, phase, tapCount, estimatedProperties, estimatedPropertiesExpectingUpdates, coalesced/predicted touch counts
- IOHIDEvent data: senderID, isBuiltIn, isDisplayIntegrated, quality, density, irregularity, digitizer coordinates, pressure, twist
- Context signals: CallKit (active call), ReplayKit (recording/broadcasting), screen capture state, external display, SharePlay eligibility
- Darwin notifications during test sessions

## How to run

1. Open `TouchResearchApp.xcodeproj` in Xcode
2. Select your physical device (not simulator)
3. Set your personal development team in Signing & Capabilities
4. Run on device

## How to test

1. Select a scenario from the list
2. Tap "Start Recording"
3. Interact with the screen for 30 seconds (vary touch types: fingertip, thumb, full palm, scroll)
4. Tap "Stop & Export"
5. Share the exported JSON

## Scenarios to test

Focus on these scenarios with different hand sizes:

- **Normal Touch**: Tap, scroll, navigate normally
- **Fast Scroll**: Scroll up/down as fast as possible
- **Multi-touch**: Pinch to zoom with two fingers
- **Rapid Tap**: Tap repeatedly as fast as possible
- **Display Zoom ON**: Enable in Settings > Display & Brightness > Display Zoom, then touch normally

## Requirements

- Xcode 16+
- iOS 18+ device (some features require iOS 18)
- Physical device required (simulator does not produce real touch data)
