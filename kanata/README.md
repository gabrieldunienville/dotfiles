# Kanata: ThinkPad built-in keyboard

Remaps the laptop keyboard to feel like my **ZSA Voyager**. The Voyager is my main
keyboard; this setup is only for occasional use on the go.

## Preferences
- **Mirror the Voyager layout. Don't invent new mappings.** It uses non-standard
  home-row mods (not GACS). That's deliberate, so keep it.
- Skip Voyager features I never adopted, e.g. the `'` double-tap for `"`.
- Voyager layout: Oryx "Adjusted Defaults",
  https://configure.zsa.io/voyager/layouts/LNj5L/pjxqLX/0.
  The Oryx page only works in a browser. To pull the layout as JSON, use the
  GraphQL API:
  ```sh
  curl -s https://oryx.zsa.io/graphql -H 'Content-Type: application/json' \
    -d '{"query":"query { layout(hashId: \"LNj5L\", geometry: \"voyager\", revisionId: \"pjxqLX\") { title revision { layers { title position keys } } } }"}'
  ```
  Key order in the JSON: left 4 rows (6 keys each), left thumbs (2),
  right 4 rows, right thumbs (2).

## Current mapping (tap / hold)
Thumbs (the small thumb key sits above the big one):

| Laptop key            | Tap / Hold          |
|-----------------------|---------------------|
| TrackPoint left btn   | Tab / Ctrl          |
| TrackPoint right btn  | Bspc / Shift        |
| Space                 | Space / `sym` (L2)  |
| Left Alt              | Enter / `num` (L1)  |

Home row and others:
- Caps → Esc / Super. Tab → Caps Word.
- A → Meh. F → Ctrl+Alt (nvim `<C-M-*>` workspace keys).
- S, L → Alt. This is the only plain Alt; Right Alt is AltGr for `altgr-intl`.
- D, K → `intl` (L3): A/S/U/O → ä/ß/ü/ö through AltGr.

Layers:
- `num` (L1): number row = F1–F11 (F12 on rsft); left = Super+1..0 workspaces,
  Super+H/L, Super+Shift+Q; right = numpad (0 on space).
- `sym` (L2): brackets, `$#!+=`, `&^%@`, arrows on HJKL.

Tap-hold timing is 200ms. Thumbs and caps use `tap-hold-release`, so a hold
starts early once another key is pressed and released. Letter keys use plain
timeout `tap-hold`, like the Voyager's QMK default, so typing rolls don't misfire.

Not ported, on purpose: the `'` double-tap, `/` → RAlt and V → Shift (the laptop
has physical keys for these), and L4. The TrackPoint middle button is free.

## Layout
- `kanata/thinkpad.kbd`: the config, stowed to `~/.config/kanata/`
- `systemd/user/kanata.service`: user service, stowed to `~/.config/systemd/user/`
- `../uinput-rules/99-uinput.rules`: lets the `uinput` group use `/dev/uinput`
  (system stow package, needs sudo)

Both stow targets are in the repo `Makefile`.

## Key facts
- Kanata only grabs these two devices (`linux-dev`):
  - built-in keyboard: `platform-i8042-serio-0-event-kbd`
  - TrackPoint, which owns the 3 physical buttons above the touchpad:
    `platform-i8042-serio-2-event-mouse`

  The touchpad and external keyboards/mice aren't touched. Remapping the TrackPoint
  buttons works, and movement and middle-button scroll still pass through.
- **Hardware quirk:** the T15's physical Left Alt sends `lalt`+`F4` at the same
  instant (seen in raw evdev with kanata stopped). So `f4` is blocked (F-keys live
  on the num layer), and the lalt thumb uses plain timeout `tap-hold`. Don't change
  it to `tap-hold-release`: the stray F4 would force the hold and produce Alt+F4,
  which closes windows (or Ctrl+Alt+F4, which switches to tty4).
- `process-unmapped-keys yes`: only keys listed in `defsrc` need entries.
- Binary: `cargo install --locked kanata` into `~/.cargo/bin`. The prebuilt GitHub
  binaries need a newer glibc than Debian 12 has.
- Built without `cmd` support, which is fine.

## Usage
```sh
kanata --check --cfg ~/.config/kanata/thinkpad.kbd   # validate after editing
systemctl --user restart kanata                      # apply
journalctl --user -u kanata -f                       # logs
```
Emergency exit: press `lctl+spc+esc` together (physical keys).
