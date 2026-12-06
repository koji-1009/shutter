## Network

HTTP is blocked while shooting, so an `Image.network` is an `error` shot.
Fetch the image first and serve it with `--network-image <url>=<file>` (repeatable), the same in the before and after shots:

```bash
shutter shot lib/preview/profile_preview.dart --network-image https://example.com/avatar.png=.dart_tool/shutter/images/avatar.png
```

Only `NetworkImage` is served, not `package:http`.
