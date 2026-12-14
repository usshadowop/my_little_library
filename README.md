# My Little Library

A World of Warcraft: Forever addon (interface 16001) that keeps every book, note, plaque, stone, library book and
Darkmoon fortune you read, so you can reread it later, and shows on the world map what you have and have not found.

## Install

1. Download [main.zip](https://github.com/usshadowop/my_little_library/archive/refs/heads/main.zip).
2. Open it. Inside the `my_little_library-main` folder is a folder called `MyLittleLibrary`.
3. Copy that `MyLittleLibrary` folder into your game's `Interface/AddOns` folder, so you end up with
   `Interface/AddOns/MyLittleLibrary/MyLittleLibrary.toc`.
4. Start the game (or `/reload`) and make sure My Little Library is ticked in the AddOns list.

## Use

- `/mll` or `/library`, or the minimap book button: open the library.
- `/mll shelf`: open the bookshelf.
- `/mll settings`: settings (also the cog on the library window, and Game Menu > Options > AddOns).
- `/mll detail 1|2|3`: how much the map gives away (continent counts, zone counts, or exact spots).
- `/mll lookback`: count library books you handed in before installing.
- `/mll help`: every command.

More detail is in [MyLittleLibrary/docs/README.md](MyLittleLibrary/docs/README.md). The `docs` and `tools` folders
inside the addon are notes and data scripts; the game ignores them.
