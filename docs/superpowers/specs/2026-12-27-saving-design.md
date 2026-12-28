# Saving a run: design

Approved by the project owner on 2026-12-27.

Linear: MTU-104. Comes before [trading](2026-12-27-trading-design.md), whose full loan
makes a run last several hours.

Rules marked **(my call)** weren't decided by the project owner.

## Intent

You can stop partway through a long run and pick it up later exactly where you left it,
without ever thinking about saving.

## Decided by the project owner

- The game saves by itself every game day, which is 48 seconds at normal speed.
- There's one saved run, and you continue from its latest point. You can't go back to an
  earlier one.

## Not included

- Named saves, a "save now" button, or saves shared between computers.
- Saving the camera or which panel was open.

## How it works

### Saving

- The run is saved at the start of every game day, and when you quit by any normal route:
  closing the window, Cmd+Q, or "Save and quit" in the menu.
- Saving never pauses the game or shows a message **(my call)**. If a save fails, an
  alert says "This run isn't being saved", and the game tries again the next day.
- If the game crashes, you lose at most one game day.
- A new run is first saved when its first day passes or you quit.

### Opening the game

The game opens on a small screen over the space view, instead of starting a run:

```
            DEEP YIELD

   [ Continue ]   Day 42, 13:00
   [ New run  ]
```

- "Continue" only appears when there's a saved run. It opens paused.
- "New run" warns first when there's a saved run: "This replaces your run at Day 42."
  The menu's "New run" does the same during a run.
- Every new run gets a random seed **(my call)**. Today the first run after opening the
  game always has the same comets, and with trading it would have the same prices too.

### When a run ends

- A run that's won, collapsed, sold or ended from the menu is over, and its save is
  deleted. "Continue" is gone.
- "End run" asks you to confirm, now that it deletes something **(my call)**.

### When a save can't be read

- The game keeps the previous save as a backup. If the latest one is damaged, it uses the
  backup, which is one save older **(my call)**.
- If neither can be read, the opening screen says so and offers only "New run". The files
  are left alone until a new run replaces them.

### After the game is updated

- A save carries a version number. A run from an older version still opens: anything new
  starts at its new-run value, and the current balance numbers apply **(my call)**.
- A save from a newer version than the game isn't opened, and the screen says why.

## Approaches

1. **Write down the whole run as it stands (picked, my call).** Every part of the
   simulation writes its own values to one file and reads them back. It's a bit of
   work for each part, and trading has to add its own, but updates to the game don't break
   it.
2. **Record the seed and every order, then replay.** The file is tiny, but any change to a
   rule or balance number would make an old run play out differently, and a long run would
   take a while to open.
3. **Let Godot store the objects directly.** The least code, but renaming or moving a class
   can make old saves unreadable.

## For the builder

- The file goes in Godot's user folder for the game. Write to a temporary file, then swap
  it in, so a crash during saving can't damage the last good save.
- Use Godot's binary format (`var_to_bytes`, without objects). Its text formats round
  decimals slightly, which would make a continued run drift from the original.
- Numbers that are whole in the game must come back whole.
- Tests use their own file, never the player's save.
- The simulation doesn't know about files. It hands over its values and takes them back.

## Done looks like

- A run continued from a save plays out hour for hour like one that never stopped. This is
  tested from several points: during setup, with ships out mining, while towing ice, during
  a repair, on battery power, and after the fuel core is empty.
- Each ending deletes the save.
- A damaged save falls back to the backup, and two damaged saves don't stop the game from
  opening.
- An older save with missing values opens.
- By hand: play a few days, quit, open the game, continue, and see the same platform, ships
  and queues.
