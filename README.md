# Retro Bowl Ultimate for Steam Deck

An installer that runs the [Retro Bowl Ultimate](https://github.com/jaxsonbunch/retro-bowl-modded) web mod as its own fullscreen, offline app on Steam Deck. It wraps the web game in Electron and does not need root.

This repo has no game files. The installer downloads them from the mod's own repo.

## Install

### AppImage

1. In Desktop Mode, download `Retro_Bowl_Ultimate-x86_64.AppImage` from [Releases](../../releases/latest) and move it somewhere permanent.
2. Right-click it > **Properties > Permissions** and allow it to run as a program.
3. In Steam, use **Games > Add a Non-Steam Game > Browse** and pick the file.

The first launch downloads the game (about 75 MB). After that it plays offline, and when you're online it fetches new versions of the mod in the background for the next launch.

To build it yourself, run `appimage/build.sh`.

### Script

In Desktop Mode, download `install-retro-bowl.sh`, open Konsole and run:

```
bash ~/Downloads/install-retro-bowl.sh
```

If the game doesn't appear in Steam, use **Games > Add a Non-Steam Game** and tick Retro Bowl Ultimate. If the buttons do nothing, set the controller layout to **Gamepad**.

## Update

The AppImage updates the mod by itself. For the script, run the same command again. Saves are kept, and both versions share them.

## Uninstall

```
bash ~/Downloads/install-retro-bowl.sh --uninstall
```

For the AppImage, delete the file and `~/.local/share/retro-bowl-ultimate-appimage`.

Saves stay in `~/.config/retro-bowl-ultimate`.

## Status

Tested on desktop Linux at 1280x800 with a simulated controller. Not yet confirmed on a real Steam Deck.

## Credits

Mod by Jaxson Bunch, original mod by TFM. Retro Bowl belongs to New Star Games. This project is unofficial and not affiliated with any of them.

## License

The installer is under the [MIT License](LICENSE). That does not cover the game or the mod, which belong to their owners.
