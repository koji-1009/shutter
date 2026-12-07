## Refactor

For a refactor, a dependency upgrade, or any change that should leave the screen as it is:

* Name every file under `lib/` with previews, those annotated with a `MultiPreview` subclass included.
* Shoot them all in one before run and one after run.
* Report the count from `summary:`.
