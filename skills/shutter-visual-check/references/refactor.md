## Refactor

For a refactor, a dependency upgrade, or any change that should leave the screen as it is, shoot every preview the change can reach, before and after, and show what moved.

* Name every file under `lib/` with previews, those annotated with a `MultiPreview` subclass included.
* Shoot them all in one run before the change and in one after it, with the same options, and diff the two.
* Report the count from `summary:`, and attach the images of what changed.
