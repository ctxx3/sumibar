<p align="center">
  <img src="assets/banner.png" alt="sumibar" width="100%">
      yet another opinionated menu bar for macOS
</p>

> [!WARNING]
> sumibar is in early alpha, don't be surprised if something is unstable / unpolished

## Why?

all common solutions like SketchyBar or simple-bar have too many moving parts or use interpreted languages (yuck). Sumibar is written in pure swift, idles at 0.3% cpu usage and takes ~50mb of ram

current widgets are:

- workspaces (req. [Aerospace])
- now playing
- containers (req. [OrbStack])
- cpu graph
- vpn status (req. [Viscosity])
- Wi-fi
- volume
- battery
- date and clock

it also works around the notch and shows on every display, almost everything is event driven apart from cpu and orbStack which are polled

<p align="center">
  <img src="assets/screenshot.png" alt="preview of how the bar looks like" width="100%">
</p>

## Install

you need macOS 15 and Xcode 16 or later

```sh
./run.sh
```

this builds sumibar and runs it, press Ctrl+C to quit

sumibar renders under the default menu bar, so turn on auto-hiding in system settings

## Start at login

```sh
./run.sh --install
```

after changing the code run it again to rebuild and restart. To remove it:

```sh
./run.sh --uninstall
```

## Contributing

feel free to open PR's / issues or just poke around the code... With that said a fair warning, if your PR includes "Co-authored by:" or any obvious ai-slop, you might get blocked

## License

Copyright (C) 2026 ctx3

sumibar is free software, licensed under [GPL-3.0-or-later](LICENSE)

[AeroSpace]: https://github.com/nikitabobko/AeroSpace
[OrbStack]: https://orbstack.dev
[Viscosity]: https://www.viscosityvpn.com
