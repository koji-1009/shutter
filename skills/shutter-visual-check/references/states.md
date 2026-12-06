## States

A preview shows the state its construction gives.
For a state a gesture or typing gives, act on the preview in the shot:

```bash
shutter shot lib/preview/button_preview.dart --press text:Save
shutter shot lib/preview/filter_preview.dart --tap 'type:DropdownButton<String>' --capture screen --viewport 390x400
shutter shot lib/preview/login_preview.dart --enter 'label:Email=example@example.com' --tap 'text:Sign in' --settle 700
```

* `--tap` and `--enter <target>=<text>` (both repeatable, run in the order given), then at most one of `--press`, `--hover`, `--focus`. A target is `key:<ValueKey<String>>`, `text:<Text data>`, `label:<semantics label>` (a text field's label or hint, a button's text), or `type:<Widget>`.
* The actions apply to every preview of the named files; a preview where the target matches no widget, or several, is an `error` shot. Name the files whose previews have the target, and give the same actions to the before and after shots.
* Menus, dialogs, bottom sheets, and tooltips open above the preview and are in the image only with `--capture screen`; `--viewport` gives a small preview the room they open into.
* `--settle` (default 300 ms) is how long after the last action the image is taken. A tapped button's ink is still fading at 300 ms and gone by 700 ms: pass `--settle 700` for the state after a tap without it.
* A page a tap navigates to is shot through its own preview, not through the tap.
* An animation is shot point by point: shoot again with another `--settle`. The clock is simulated, so the same `--settle` gives the same image, and `diff` pairs a shot across the runs.
* `--keyboard <height>` (experimental) lays the screen out as with an on-screen keyboard that many logical pixels high: a `Scaffold`, or any widget reading `MediaQuery.viewInsets`, makes room for it as on a device. Use it for a screen with a finite height, with the keyboard height of the device the screen is laid out for (`MediaQuery.viewInsetsOf(context).bottom` there, with the keyboard up).
* `--enter` raises no keyboard: for the state while typing, give both, `--enter 'label:Email=example@example.com' --keyboard 336`.
* The keyboard is not drawn: the band it covers shows the app's own background, and the image keeps the screen's full height. `--keyboard-tint 9E9E9E` paints the band gray, so the image shows where the keyboard is.
* Ink lands on the nearest `Material`, as a background does: an `InkWell` or `ListTile` wrapped in `Material` in the preview shows its press, hover, or focus; buttons carry their own.
