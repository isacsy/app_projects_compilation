# Cake Panic

A Roblox game: balance a wobbly cake on your head and run it through an
obstacle course. Every extra layer pays more and wobbles more.

This is the first test version. It answers one question: do people want
another go? It has one course, extra layers, splats, instant restarts and
coins. There is no shop, sound or saving yet, so coins reset when you leave.

## Play it

1. Install [Roblox Studio](https://create.roblox.com/) on a Windows or Mac computer.
2. Download `CakePanic.rbxlx` from this folder and double-click it.
3. Press **Play** (F5). The world looks empty before that, because the code
   builds the course when the game starts.

Run toward the side the cake is leaning to save it. Jump over the low
obstacles, but landing makes the cake lurch.

To test with two players in Studio, open the **Test** tab, choose a local
server with 2 players and start it.

## Change how it feels

All the numbers are in `src/shared/Config.luau`. In Studio, find the same file
under **ReplicatedStorage > Shared > Config**.

| To make it... | Change |
| --- | --- |
| easier or harder with a tall cake | `TallKick` (lower is easier) |
| wobble for longer | `TallCalm` (lower is longer) |
| faster | `WalkSpeed` |
| pay more | `CoinStep` |

The course is a list of positions in `src/shared/Course.luau`.

Changes made inside Studio don't come back to this folder by themselves. Copy
the ones you want to keep into the matching file here.

## Files

- `src/shared`: settings, cake balance maths, course layout
- `src/server`: builds the course, runs the rounds, pays the coins
- `src/client`: draws the cakes, moves the obstacles, shows the on-screen text
- `tests/run.luau`: checks the maths and course, run with `lune run tests/run.luau`

After editing `src`, rebuild the Studio file with [Rojo](https://rojo.space):

```
rojo build default.project.json -o CakePanic.rbxlx
```

## Before adding a shop

Each player's device reports its own splat, so a cheater could run without
ever dropping the cake. That is harmless while coins buy nothing. The server
should check the wobble too before coins are worth anything.
