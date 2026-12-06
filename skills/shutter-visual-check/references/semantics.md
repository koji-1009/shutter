## Semantics

When a change touches what TalkBack or VoiceOver read (a `Semantics`, `ExcludeSemantics`, or `MergeSemantics` widget, a label, tooltip, or `semanticLabel`, a widget swapped for another kind), shoot it before and after with `shutter semantics` too, naming the same preview files with the same options as `shot` but `--keyboard-tint`:

```bash
shutter semantics lib/preview/login_preview.dart   # before
# edit
shutter semantics lib/preview/login_preview.dart   # after
shutter diff latest~1 latest --composite
```

* The image is the semantics tree, drawn as Flutter's `SemanticsDebugger` draws it: a box per node with its label and what it is or does (`button`, `textfield`, `checked`, ...). A screenshot does not show it, so a change can be `unchanged` in `shot` and `changed` here.
* Diff a `semantics` run against a `semantics` run: `diff` prints `image:` when the two runs differ in it. `latest~N` counts the `shot` runs too, so when you shoot both, diff with the `run:` directories the two `semantics` runs printed.
* A node's value, its hint, and flags such as a header are not drawn: a change to only those is `unchanged`.
