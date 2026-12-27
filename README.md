<p align="center">
  <img src="assets/banner.svg" alt="sumibar" width="100%">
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

sumibar renders under default menu bar, so turn on auto hidding in system settings

## Start at login

```sh
./run.sh --install
```

after changing the code run it again to rebuild and restart. To remove it:

```sh
./run.sh --uninstall
```

## Planned

- settings window for choosing and arranging items
- appearance options
- more widgets

[AeroSpace]: https://github.com/nikitabobko/AeroSpace
[OrbStack]: https://orbstack.dev
[Viscosity]: https://www.viscosityvpn.com
