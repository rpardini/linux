# armbian-firstrun-gui: mouse cursor, optional geolocation, Enter key

Three changes for the first-run wizard, one commit each.

**Slint 1.19: the mouse cursor shows**

- The graphical wizard showed no cursor. The mouse worked: hover and clicks. The software renderer of the Slint 1.13 LinuxKMS backend does not draw it. Fixed upstream in slint-ui/slint#14197, first in 1.19.0.
- Slint 1.19 needs Rust 1.95: `rustc-web` 1.96 on trixie, `rustc-1.97` on noble and resolute, `rustc` on forky and sid. The same pattern as `whisrs` and `nala`.
- New build dependency: `libfontconfig-dev`. `ratatui` 0.30: version 0.29 pins a `unicode-width` that Slint cannot use.
- The row-pitch patch is gone: Slint has it. The rotated-input patch is ported.

**No location lookup with `SET_LANG_BASED_ON_LOCATION=n`**

- The country of the network does not always match the keyboard of the user.
- With this preset in `/root/.not_logged_in_yet`, the wizard asks no location service. The time zone, locale and keyboard of the image stay the defaults. The network check stays.
- `armbian-firstlogin` knows this preset already. The default does not change.
- A build option for images, `FIRSTRUN_GEOLOCATION=no`, comes in a separate armbian/build PR.

**Enter goes to the next account field**

- Enter on a valid username showed "Enter a password." Now: username, password, confirmation, finish. The text wizard has the same order.
- An invalid username shows its error and keeps the focus.

Tested:

- `cargo test`: 82 ok.
- arm64 `.deb` with Slint 1.19 builds on trixie, forky, noble and resolute. With all three commits: on trixie.
- Mekotronics R35 (RK3539, vendor 6.1, HDMI, USB mouse), dry run: the cursor shows, Enter goes through the fields.

Not tested:

- A touchscreen on a rotated panel, with the ported patch.
- The text wizard on a console, with `ratatui` 0.30.
- amd64 and riscv64 builds.

Slint 1.19 turns off the console keyboard while the wizard runs. The wizard exits without the Slint cleanup, so it stays off until the getty starts and resets it. Checked on the R35.

No version bump and no changelog entry here.
