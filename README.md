# ScreenPicker

ScreenPicker is a small macOS menu bar app for enabling or disabling one
external display without disconnecting the MacBook. It is intended for a
MacBook setup where a switcher controls the keyboard, mouse, and display.

Owner: Sboada  
Last updated: 2026-10-26

## Overview

The app adds a display icon to the menu bar. Its menu lets you:

- Disable or enable the selected external display.
- Select a different external display when more than one is connected.
- Refresh the display list.

The MacBook's built-in display is never offered as a target.

macOS does not provide a public API for setting an external display's enabled
state. ScreenPicker calls the same private display-configuration service
directly through the system framework, so no third-party command-line tool is
required. Disabling a display makes it logically unavailable and black; it
does not switch off the display's power.

The private system entry point is not an App Store API and may change in a
future macOS release. This project is intended for local use on the Mac that
owns the display setup.

## Prerequisites

- macOS 13 or later.
- Swift 6 or Xcode command line tools to build the app.
- Full Xcode is required to run the XCTest suite with `make test`.

## Build and run

From this directory:

```sh
make app
open .build/ScreenPicker.app
```

The app is ad hoc signed for local use and runs as a menu bar-only app. To
start it automatically, add `ScreenPicker.app` under System Settings >
General > Login Items.

## Use

1. Connect the external display.
2. Start ScreenPicker.
3. Click the display icon in the menu bar.
4. Choose **Disable ...** for the selected external display.
5. Choose **Enable ...** later to restore it.

If there are multiple external displays, choose the intended one under
**Target display**. The selection is remembered between launches.

If the display is not listed after it has been disabled, ScreenPicker keeps
the saved display identifier and offers **Enable saved display**. If
enabling fails, reconnect the display, choose the newly detected display under
**Target display**, and try again.

## Validation

Run the unit tests and debug build with:

```sh
make test
make build
```

The tests cover display model behavior. Actual display enable/disable behavior
must be verified on a Mac with an external display connected. If only the
Xcode command line tools are installed, `make build` and `make app` work, but
XCTest is not available for `make test`; install full Xcode to run the suite.

## Troubleshooting

### The app says native display controls are unavailable

The app could not resolve macOS's private display configuration service. This
usually means the operating system has changed that private entry point.
Check that the Mac is running macOS 13 or later and rebuild the app.

### The display does not come back

Some display chains require unplugging and reconnecting the display before it
can be re-enabled. Reconnect it, open the ScreenPicker menu, choose **Refresh
displays**, select the external display again if its identifier changed, and
try **Enable ...** again.

### The app disappears from the menu bar

ScreenPicker is a menu bar-only app and intentionally does not show a Dock
icon. Check the right side of the menu bar or relaunch
`.build/ScreenPicker.app`.

## Scope and non-goals

ScreenPicker does not change display resolution, mirroring, rotation, or
arrangement. It also does not power down the monitor or manage keyboard and
mouse switching; those remain the responsibility of the hardware switcher.
