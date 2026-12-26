# Retro Bowl Ultimate for Steam Deck

An installer that runs the [Retro Bowl Ultimate](https://github.com/jaxsonbunch/retro-bowl-modded) web mod as its own fullscreen, offline app on Steam Deck. It wraps the web game in Electron and does not need root.

This repo has no game files. The installer downloads them from the mod's own repo.

## Install

In Desktop Mode, download `install-retro-bowl.sh`, open Konsole and run:

```
bash ~/Downloads/install-retro-bowl.sh
```

If the game doesn't appear in Steam, use **Games > Add a Non-Steam Game** and tick Retro Bowl Ultimate. If the buttons do nothing, set the controller layout to **Gamepad**.

## Update

Run the same command again. Saves are kept.

## Uninstall

```
bash ~/Downloads/install-retro-bowl.sh --uninstall
```

Saves stay in `~/.config/retro-bowl-ultimate`.

## Status

Tested on desktop Linux at 1280x800 with a simulated controller. Not yet confirmed on a real Steam Deck.

## Credits

Mod by Jaxson Bunch, original mod by TFM. Retro Bowl belongs to New Star Games. This project is unofficial and not affiliated with any of them.

## License

The installer is under the [MIT License](LICENSE). That does not cover the game or the mod, which belong to their owners.
