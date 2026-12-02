# Dhaka Velocity — Mobile Driving Controls Specification

## Reference target
Use the user's MadOut2 mobile gameplay screenshots as the control-layout reference. Recreate the interaction pattern and usability, not copyrighted artwork or a pixel-for-pixel copy of the game's HUD.

## Landscape driving HUD
- Left thumb zone: two distinct left/right steering buttons, placed side by side near the lower-left corner.
- Right thumb zone: a visibly larger accelerator near the lower-right corner.
- Brake and reverse are separate buttons immediately to the left of the accelerator, vertically separated.
- Nitro, drift and horn remain smaller secondary actions above the pedal area.
- Enter/exit vehicle remains separate from driving pedals.
- Controls use translucent dark circular/rounded surfaces with clear light borders and distinct accent colors.
- Controls must stay anchored to screen corners and remain usable at common Android landscape aspect ratios.

## Input behavior
- Every driving button owns its own touch pointer so steering and accelerator can be held simultaneously.
- Releasing one steering button must not cancel the opposite button if the opposite thumb is still holding it.
- Releasing both steering buttons returns steering to center.
- Virtual steering-wheel mode remains optional; button steering is the default.
- Steering response eases at higher speed to reduce sudden oversteer; drift temporarily adds steering response.
- Accelerator, brake, reverse, nitro, drift and horn remain independently addressable.

## Regression acceptance checks
- Two steering controls exist.
- Accelerator, brake, reverse and secondary controls exist.
- Accelerator and brake meet minimum thumb-friendly hit-area dimensions.
- Left press steers left; right press steers right.
- Simultaneous opposite steering presses cancel; releasing one preserves the other.
- Releasing both returns steering input to zero.
- Godot headless scene launch and gameplay smoke tests pass.

## Known limitation
Automated CI validates scripts, scene startup and control logic. It cannot establish real-device touch feel, screen comfort, frame rate, heat or battery impact. Those require a later manual Android test.
