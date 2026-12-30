# Vesper Home for Fire TV (unofficial fork)

Fire TV builds of [Vesper Home](https://github.com/KC900/vesper-home) by KC900. Not made or supported by the official developer.

**To install it:** follow the [installation guide](Vesper-Fire-TV-Install-Guide.pdf). Downloader code: **8045425**. It needs Fire OS 7 or newer; older Fire TVs, and the newest sticks with Vega OS, can't run it.

- Every 3 hours, GitHub looks for a new official version. It takes the newest official version, adds the Fire TV changes in `firetv-changes/`, builds it, runs Vesper's own regression checks and publishes the signed app under [Releases](../../releases).
- In the app: **Settings → Backup & updates → About & updates**, then **Install now**.
- A version such as `1.9.0.133` is official 1.9.0, Fire TV build 133.
- Changes that no longer fit a new official version are left out and named in the release. If a required one doesn't fit, nothing is published and an issue is opened here.
- These builds have their own signing key, so they can't install over the official app, or the other way round.

Licence: GPL-3.0, like Vesper Home (`LICENSE`, `NOTICE`). Each release has the full source of its app attached.
