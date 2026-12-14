# raven-mode

With inspiration from Nyanmode, here is raven-mode for Emacs.

A raven flies across a small landscape in the Emacs mode line to show
where point is in the buffer. Behind the raven the land lies at dusk.
Ahead of it the same land waits in the night, under stars and a moon.

When you save, it caws, and sometimes it finds a trinket.

![The raven bar, drawn three times its real size](images/bar.png)

This is how it looks in a real mode line, on a Retina Mac:

![raven-mode in a mode line](images/modeline.png)

It takes the place of the scroll percentage, like nyan-mode does. It is a
package for Emacs 29.1 and later.

## Install

raven-mode needs Emacs 29.1 or later. It has no other dependencies.

With `package-vc-install` (Emacs 29.1 and later):

```elisp
(package-vc-install "https://github.com/erikkallman/raven-mode")
(raven-mode 1)
```

With `use-package` and its `:vc` keyword (built in from Emacs 30.1):

```elisp
(use-package raven-mode
  :vc (:url "https://github.com/erikkallman/raven-mode" :rev :newest)
  :config
  (raven-mode 1))
```

By hand: clone the repository, then add it to your `load-path`:

```elisp
(add-to-list 'load-path "~/path/to/raven-mode")
(require 'raven-mode)
(raven-mode 1)
```

## The raven's poses

![The six poses, with and without the trinket](images/poses.png)

| Pose      | When it shows                                                  |
|-----------|----------------------------------------------------------------|
| perched   | Point is at the very start or the very end of the buffer.      |
| flap-up, flap-down | A command moved point. Each move swaps the wing frame. |
| glide     | Point has been still for `raven-glide-delay` seconds.          |
| sleep     | Emacs has been idle for `raven-sleep-delay` seconds.           |
| caw       | You saved the buffer, for `raven-caw-duration` seconds.        |

When more than one applies, the first in this order wins: caw, sleep,
perched, flap, glide.

While a file buffer has unsaved changes, the raven holds a gold trinket in
its beak. A sleeping raven keeps it on the branch. When you save, the raven
caws and drops it.

The raven only flaps in the selected window. In other windows it glides,
perches or sleeps.

The raven faces the way point last moved. Move down the buffer and it
flies right; move up and it turns and flies left. Each window keeps its
own heading. The landscape stays the same either way: dusk on the left,
night on the right.

## Click to jump (janky feature)

Click anywhere on the bar to jump to that part of the buffer. The left edge
is the start, the right edge is the end. The tooltip names the pose.

## Options

All options are in the `raven` customize group: `M-x customize-group RET raven`.

| Option                       | Default | Meaning                                               |
|------------------------------|---------|-------------------------------------------------------|
| `raven-bar-length`           | 32      | Length of the bar in units. Each unit is 8 px wide.   |
| `raven-minimum-window-width` | 64      | Windows narrower than this many columns get no bar.   |
| `raven-glide-delay`          | 0.5     | Seconds of stillness before the raven glides.         |
| `raven-sleep-delay`          | 60      | Idle seconds before the raven falls asleep.           |
| `raven-caw-duration`         | 1.5     | Seconds the raven caws after a save.                  |

The mode reads `raven-glide-delay` and `raven-sleep-delay` when it starts,
to set its redraw timers. After you change either one, turn the mode off
and on again.

## Mode line height

The bar is a picture 22 px high and, at the default length, 256 px wide.
If your mode line is less than 22 px high, Emacs makes it taller to fit
the bar, plus any box or padding your theme puts around it. On the
author's Mac the mode line grew from 24 px to 30 px.

The height is fixed. The landscape and the raven are pixel art drawn for
22 px. The bar always draws one art pixel per screen pixel (one point on
a Retina Mac). It ignores `image-scaling-factor`, because a scale like 1.4
blurs pixel art.

## Terminals, other displays and themes

- **Terminal frames** and Emacs builds without XPM support get a line
  of text instead of the picture. `~` marks the trail behind the raven,
  `-` the night ahead, and four characters stand for the raven, such as
  `-v>-` when it glides or `zZz-` when it sleeps. Clicks still work.
- **Themes**: the bar is an opaque picture with its own colors. It looks
  the same on a light or a dark theme.
- **Custom mode lines**: the mode puts the bar into `mode-line-position`.
  A package that replaces the whole mode line may not show that variable.
  Then add `(:eval (raven-create))` to your own mode line format.

## Development

```sh
make test       # run the ERT tests
make compile    # byte-compile; any warning fails
make lint       # checkdoc and package-lint
make            # all three
```

`make lint` installs package-lint from MELPA into `.elpa/` in the
repository. It does not touch your own Emacs setup. Use another Emacs with
`make EMACS=/path/to/emacs test`.

CI runs the tests on Emacs 29.1, 29.4, 30.2, 31.1 and a snapshot build.

`IMPLEMENTATION_PLAN.md` records how the package was built and why the
code looks the way it does.

## License

Apache License 2.0. See [LICENSE](LICENSE).
