# SpareBeams

**Turn your spare Mac displays into soft lights for video calls.**

I spent all my money on monitors. Then I saw myself on a video call and discovered I should have budgeted for a lamp.

A perfectly good light was $20. It came with one more cord to hang behind the desk, where the other cords are already raising a family. So I asked AI to help me build a Mac app that makes a rectangle white.

Then I added a slider. We're dangerously close to a product.

![SpareBeams turns three monitors into soft lights around a video call.](SpareBeams.gif?v=4)

[Watch the 20-second demo](https://github.com/rangerrick337/SpareBeams/releases/download/v1.0.0/SpareBeams-lighting.mp4) · [Animation source](demo.py)

## Get it

**Source only (no prebuilt `.app` or `.dmg`).** Requires macOS 13 Ventura or later on Apple silicon or Intel. [Download the source](https://github.com/rangerrick337/SpareBeams/archive/refs/heads/main.zip) and follow the [build instructions](#build-it-yourself). Once it's running, look for the lightbulb in your menu bar.

## Get lit, professionally

1. Open your usual camera preview on your main display. Click the bulb and check which displays are selected. SpareBeams starts with the lights off and selects external displays other than your main one by default.
2. Choose **Turn Lights On**. Drag the color temperature slider on your topmost lit screen. Try **5600K** by a window or **4500K** in the evening. Use the arrow keys on a focused panel for 50K steps. Your face gets the deciding vote.
3. Adjust brightness in the bulb menu. It dims the color drawn on screen. Your monitor's backlight is still up to you.
4. Use **⌘Tab** to bring another app forward. Click any exposed part of a panel to bring it back, or choose **Bring Lights Forward** if your inbox has eaten the entire screen.
5. Press **Esc** with a light panel focused or use the bulb menu to switch everything off.

One display? Select it manually, then bring your call window forward and leave a border of light around it. Mirrored displays show the same thing. The Kelvin numbers are estimates, and different screens can look different at the same setting.

## What it can see

Nothing. SpareBeams draws solid colors. It doesn't capture your screen, camera or microphone. It has no analytics, network calls, third-party dependencies or AI running inside it. Your display choices, brightness and temperature stay in local Mac preferences. The app runs in Apple's App Sandbox.

## Build it yourself

If you need Apple's Command Line Tools, run `xcode-select --install` in Terminal and finish the installation. Unpack the source ZIP, then run these commands in Terminal from the unpacked folder.

```sh
./build.sh
open build/SpareBeams.app
```

The script builds both CPU architectures locally and signs the app with an ad hoc signature. It doesn't install anything or change system settings.

## Or spend 10 minutes saving $20, like I did

The first version took under 10 minutes. It also lit up the screen I was using for the meeting. Then I started having opinions about shades of white.

Here's a prompt to give your AI of choice.

> Build a macOS 13+ menu bar app in Swift and AppKit that turns selected monitors into video call lights. Start with the lights off. Leave the main display free by default. Use ordinary borderless windows so I can switch to Mail, then click the light back into place. Give me a live 2700–6500K slider on the topmost lit screen, brightness controls, local preferences, and a way to bring covered lights forward. Handle unplugged displays and make Escape work when a panel is focused. Sandbox it. Use no network, camera, microphone, screen capture, global keyboard hooks or external packages. Include a local universal build script and explain how I can check the permissions.

If you've only got one monitor and you're considering buying a second one to use this app, I have some exciting news about lamps.
