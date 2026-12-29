# Cake Panic

A Roblox cake shop game. Take cakes from the oven, balance the wobbly stack on
your head, sell to customers, buy upgrades, then open bigger branches.

Second test version. It has no sound and no Robux shop yet.

## How it plays

1. Walk up to an oven. Cakes jump onto your head.
2. Carry them to the counter. Sudden turns and stops make the stack wobble. Run
   toward the lean to save it.
3. Customers pay per cake, with a tip for a finished order. Gold customers pay 3x.
4. Stand on a green pad to buy an upgrade: tastier cakes, more ovens, faster
   baking, bigger stacks, steadier hands, faster shoes and helper robots.
5. The purple pad starts a special delivery: an obstacle course that pays much
   more for a taller cake.
6. With enough cash, open a new branch. Upgrades restart, but cakes sell for
   double forever.

## Play it

1. Install [Roblox Studio](https://create.roblox.com/) on a Windows or Mac computer.
2. Download `CakePanic.rbxlx` from this folder and double-click it.
3. Press **Play** (F5). The world looks empty before that, because the code
   builds everything when the game starts.

Progress only saves after you publish the game to Roblox. To save while testing
in Studio too, turn on **Enable Studio Access to API Services** in the
game's security settings. Until then the game says that saving is off.

## Change how it feels

| To change... | Edit |
| --- | --- |
| upgrade prices, cake price, branch cost, tips | `src/shared/Economy.luau` |
| wobble, timers, sounds | `src/shared/Config.luau` |
| shop layout and branch themes | `src/shared/Shop.luau` |
| the delivery course | `src/shared/Course.luau` |

In Studio the same files are under **ReplicatedStorage > Shared**. Changes made
in Studio don't come back to this folder by themselves. Copy the ones you want
to keep into the matching file here.

## Files

- `src/shared`: rules and settings used by both sides
- `src/server`: builds the shops, runs the money, saves progress
- `src/client`: draws cakes, customers, robots and the on-screen text
- `tests/run.luau`: checks the rules and the upgrade pacing with
  [Lune](https://github.com/lune-org/lune): `lune run tests/run.luau`

After editing `src`, rebuild the Studio file with [Rojo](https://rojo.space):

```
rojo build default.project.json -o CakePanic.rbxlx
```

## Before selling anything for Robux

The server controls all cash, but each player's device reports its own splats
and movement. A cheater could move too fast or never drop a cake. Add server
checks for both before launch.
