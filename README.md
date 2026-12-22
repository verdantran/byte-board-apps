# ByteBoard apps

Apps for a 64×32 LED matrix running [ByteBoard](https://github.com/verdantran/ByteBoard). They are
[pixlet](https://github.com/tronbyt/pixlet) apps. None of them uses the internet or needs an account.

| | |
|---|---|
| <img src="apps/event_horizon/screenshot.webp" width="256" alt="Event Horizon"> | **[Event Horizon](apps/event_horizon)**<br>An unbroken 18-second shot into a black hole, down a wormhole and out somewhere new. The light bending is calculated, not drawn, and every showing is different. |
| <img src="apps/one_perfect_day/screenshot.webp" width="256" alt="One Perfect Day"> | **[One Perfect Day](apps/one_perfect_day)**<br>A low flight up a river valley, from sunrise to sunset to the northern lights, in 18 seconds. The land is a new one every time. |
| <img src="apps/desk_terrarium/screenshot.webp" width="256" alt="Desk Terrarium"> | **[Desk Terrarium](apps/desk_terrarium)**<br>A new plant each month that grows a little every day, under a sky that follows the time and the seasons. Now and then something drops by. |
| <img src="apps/aquarium_clock/screenshot.webp" width="256" alt="Aquarium Clock"> | **[Aquarium Clock](apps/aquarium_clock)**<br>A clock in a fish tank. The shoal changes daily, and some dates bring a rare visitor. |
| <img src="apps/life_clock/screenshot.webp" width="256" alt="Life Clock"> | **[Life Clock](apps/life_clock)**<br>The time dissolves by the rules of Conway's Game of Life, then runs backwards until it is the time again. |
| <img src="apps/daily_art/screenshot.webp" width="256" alt="Daily Art"> | **[Daily Art](apps/daily_art)**<br>Plasma, fireworks, a maze, a kaleidoscope, a flow field or an automaton. The date picks the style, the colours and the details. |
| <img src="apps/tiny_dramas/screenshot.webp" width="256" alt="Tiny Dramas"> | **[Tiny Dramas](apps/tiny_dramas)**<br>Five animated stories, picked at random, with a cow, a meteor, a fishing trip, a ghost and a dragon. |
| <img src="apps/departure_board/screenshot.webp" width="256" alt="Departure Board"> | **[Departure Board](apps/departure_board)**<br>Departures for Narnia, Atlantis and other places you can't get to, with reasons for the delay. |

## Install

In the ByteBoard dashboard, open **Add apps**, enter `verdantran/byte-board-apps` and pick the ones you want.

## Try one on your computer

```
pixlet render apps/daily_art/daily_art.star style=maze -o maze.webp
```

The apps that follow the date accept `now=`, to see another day: `now=2027-10-31T21:00:00Z`.

## Add an app

Each app is a folder in `apps/` holding its `.star` file, a `manifest.yaml` and a `screenshot.webp`. ByteBoard shows
the screenshot in its app list without running the app.
