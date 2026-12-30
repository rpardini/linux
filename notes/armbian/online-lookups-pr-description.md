# armbian-firstrun-gui: ONLINE_LOOKUPS=no asks no server for the network check

Follow-up to #334.

- The wizard fetches `https://ipinfo.io/ip` to check the network, also with `SET_LANG_BASED_ON_LOCATION=n`.
- With `ONLINE_LOOKUPS=no` in `/etc/default/armbian-online-lookups`, a default route (IPv4 or IPv6) is enough: the check sends nothing.
- The location lookup is then off too, unless a preset sets `SET_LANG_BASED_ON_LOCATION=y`.
- No file, or any other value: as before.
- A separate armbian/build PR will write that file for images built with `IMAGE_ONLINE_LOOKUPS=no`. There, `armbian-firstlogin`, the login message and the featured feed read it too.

With the setting, a captive portal counts as online: there is a default route, and nothing is asked.

Tested:

- `cargo test` on trixie arm64: 89 ok, with new tests for the setting and the default route.

Not tested:

- The wizard on a device with the setting.
- Package builds.

No version bump and no changelog entry here.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
