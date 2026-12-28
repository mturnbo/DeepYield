# Trading Step 1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a trade port, call a freighter, sell and buy by hand, and pay running costs every hour. The run still ends with the survival win.

**Architecture:** Three new rule classes in `game/sim`: `Market` (prices), `Freighter` (one visit at a time) and `Trading` (cash, keep amounts, the trade itself). `GameState` owns and steps them. The trade port's panel gets a trading section, a new trade screen opens while a freighter is docked, and a new view flies the finished freighter model.

**Tech Stack:** Godot 4.7, GDScript, GUT 9.7.1 (vendored).

**Spec:** `docs/superpowers/specs/2026-12-27-trading-design.md`, "Step 1: trading". Step 2 (the loan) is MTU-107 and not part of this plan.

## Calls made in this plan

The spec leaves these open, or testing turned them up. The first is a new rule.

1. **"Dump cargo" for a ship that's waiting to unload.** In a throwaway copy with the 60 u limit, the scripted survival run collapsed at hour 2,246. Its ships held cargo that fit nowhere, so they could never leave, not even with a new job, and nobody fetched hydrogen. With dumping, the same run wins. The button only shows on a waiting ship and throws away what's still on board.
2. The refinery's panel shows refined metal against its limit ("Iron 42 / 60").
3. "Trade" with nothing chosen is refused: "Choose something to sell or buy".
4. The trade screen has no close button. "Trade" or "Send away" ends the visit.
5. After continuing a run saved mid-visit, the trade screen opens again, and the game stays paused after it.
6. The freighter faces +X, so the port's crates stay in view. It crosses at 80 m, above every module, and comes straight down to 32 m over the port. The port's lift doesn't move.
7. Prices under 100 M cr show one decimal unless it's zero (14.3 M, 33 M), so small changes are visible.
8. A run saved before this update starts trading with 12 B cr and normal keep amounts. Refined metal above 60 u stays, but no more is made until it drops below.

## Global Constraints

- Godot is at `/opt/homebrew/bin/godot`. Branch `marcus/mtu-106-trading-step-1-trade-port-freighter-visits`. Never push without asking.
- Rules live in `game/sim` and never touch files or nodes. Every number goes in `game/data/balance.json`. Money is a float in millions of cr.
- The same seed gives the same prices and freighters. Nothing here may draw from `GameState.rng`: comets must arrive when they did before.
- A refusal is a returned `String`; `""` means it worked. Existing rules follow this.
- Every new value is saved. A missing one in a loaded save keeps its new-run value.
- Crew pay is part of running costs. It is not charged separately.
- Tests never read or write `user://run.save`.
- Explicit over clever, small functions, no comments on code you didn't change.
- Commit the `.uid` file Godot creates beside every new script. After adding a `class_name`, run `/opt/homebrew/bin/godot --headless --path . --import` before the tests.
- Commits are one line, contain `(MTU-106)`, and end with the trailer `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`.
- Leave `design/brand/Big Space Corporation Logo 01.png.import` out of every commit.

**Running tests:** one file:
`/opt/homebrew/bin/godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= -gtest=res://test/sim/test_market.gd -gexit`
Everything, as two runs in parallel: the same command with `-gdir=res://test/sim -ginclude_subdirs` and `-gdir=res://test/ui -ginclude_subdirs` in place of `-gtest`. 392 tests pass before this plan. Each task ends with everything passing.

## Review Focus

1. A freighter docks partway through a fast-speed frame with several hours to go: the clock stops at the docking hour. (Task 8)
2. Space, 1, 2 or a speed button while the freighter is docked: time doesn't move. (Task 8)
3. Selling and buying the same material in one trade: room is checked after the sale. (Task 6)
4. Typing an amount and clicking "Trade" straight away: the typed amount counts, and Space works again afterward. (Tasks 7, 8)
5. Loading a run saved before this update: it plays on with starting cash and prices. (Task 5)

## File Structure

```
game/data/balance.json          port, recipe, limit, "trade" section        (Tasks 1-6)
game/sim/production.gd          refined limit                               (Task 1)
game/sim/money.gd               amounts as text                             (Task 3)
game/sim/market.gd              prices                                      (Task 3)
game/sim/trading.gd             cash, keep amounts, call, trade             (Tasks 4-6)
game/sim/freighter.gd           one visit: coming, waiting, docked          (Task 5)
game/sim/game_state.gd          owns and steps them; dump_cargo             (Tasks 1-6)
game/sim/advisor.gd             alerts and checklist                        (Tasks 4-6)
game/ui/amount_box.gd           number box that gives the keyboard back     (Task 7)
game/ui/trade_port_rows.gd      prices, keep amounts, call button           (Task 7)
game/ui/trade_screen.gd+.tscn   the visit                                   (Task 8)
game/ui/hud.gd, ship_popup.gd, module_panel.gd   small additions            (Tasks 1, 2, 4, 7)
game/game.gd, main.tscn         pause for a visit, new nodes                (Tasks 8, 9)
game/view/freighter_view.gd     the flight                                  (Task 9)
test/sim/test_market.gd, test_money.gd, test_trading.gd, test_freighter.gd, test_trading_run.gd
test/ui/test_trade_port_panel.gd, test_trade_screen.gd, test_freighter_view.gd
```

---

### Task 1: Refined metal has a limit, and a stuck ship can dump its cargo

**Files:**
- Modify: `balance.json`, `production.gd`, `game_state.gd`, `game/ui/ship_popup.gd`, `game/ui/module_panel.gd`
- Test: `test_production.gd`, `test_fleet.gd`, `test_full_run.gd`, `test_ship_popup.gd`, `test_module_panel.gd`

**Interfaces:**
- Produces: `balance["refinery"]["limit"]` = 60; `GameState.dump_cargo(ship_id: int) -> String`.

- [ ] **Step 1: Write the failing tests**
  - Production: with refined iron at 60 and raw iron 20, raw nickel 5, `refine(1.0, …)` leaves iron at 60 and makes 2 nickel. With refined iron at 59, one call makes exactly 1 iron and takes 1 raw. With iron at 80 (an older save), nothing is refined and nothing is lost. Magnesium stopped at its limit uses no argon.
  - Fleet: a docked ship with `cargo = {"aluminum": 7.0}` and no room can't leave; after `dump_cargo(0) == ""` its cargo is empty, `waiting_for_room` is false, and it departs on its new assignment. `dump_cargo` on a ship that isn't docked and waiting returns "That ship isn't waiting to unload"; on id 99, "No such ship".
  - Ship popup: the "Dump cargo" button is visible only while the ship is docked with `waiting_for_room`; pressing it empties the cargo and hides the button.
  - Module panel: the refinery's iron row reads `Iron  42 / 60` with 42 in stock, and its argon row keeps today's text; the factory's iron row keeps today's text.
- [ ] **Step 2: Run them.** Expected: FAIL (iron passes 60; `dump_cargo` not found).
- [ ] **Step 3: Implement.** `refine` picks the most-stored raw metal among those below the limit, and never makes more than what's left under it.
- [ ] **Step 4: Adjust `test_full_run.gd`** to the new rule: call `state.dump_cargo(…)` for the ship that was just sent for ice or switched to hydrogen, and count `aluminum_wait` only while refined aluminum is below the limit (the test guards against aluminum not being refined at all). It must still win.
- [ ] **Step 5: Run everything.** Expected: PASS.
- [ ] **Step 6: Commit** `Limit refined metal to 60 u and let waiting ships dump cargo (MTU-106)`

### Task 2: The trade port is a module you can build

**Files:**
- Modify: `balance.json`, `game_state.gd`, `game/ui/module_panel.gd`, `game/view/platform_view.gd`, `test/sim/helpers.gd`
- Test: `test_power.gd`, `test_production.gd`, `test_platform_view.gd`, `test_module_panel.gd`

**Interfaces:**
- Produces: module kind `"trade_port"`; `GameState.trade_port_running() -> bool`; test helper `Helpers.trading_state() -> GameState` (starter platform plus a finished, running port, placed with `place(ids["assembly"], 0, 2, "trade_port")` after setting `assembled["trade_port"] = 1`).

Balance:

| Where | Value |
|---|---|
| `modules.trade_port` | `{"power_mw": 3, "crewed": true}` |
| `recipes.assembly.trade_port` | takes `module_part` 10, `nickel` 4; 50 hours |
| `power.operator_priority` | `trade_port` between `assembly` and `factory` |
| `power.shutdown_order` | `trade_port` between `factory` and `assembly` |

- [ ] **Step 1: Write the failing tests**
  - Power: as supply drops, modules go dark in the order command, factory, trade port, assembly. As crew drops, they lose their operators in the order command, factory, trade port, assembly.
  - Production: `queue_item("assembly", "trade_port")` works once. It then returns "You only need one trade port" when one is queued, being made, waiting to be placed, under construction, or built (one assertion each).
  - `trade_port_running()` is false without a port, while it's being built and without an operator, and true for `Helpers.trading_state()`.
  - Platform view: `make_model("trade_port")` uses `res://design/modules/trade_port.gd`.
  - Module panel: opening the port shows "Takes in: Refined metal and gas" and "Puts out: Cash, module parts, robots and supplies"; the assembly's stock list includes nickel.
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement.** Entries in the existing tables (`MODEL_SCRIPTS`, `FLOWS`, `STOCK_KEYS`), and the one-port check in `queue_item`.
- [ ] **Step 4: Run everything.** Expected: PASS.
- [ ] **Step 5: Commit** `Let assembly build one trade port (MTU-106)`

### Task 3: Prices

**Files:**
- Create: `game/sim/money.gd`, `game/sim/market.gd`
- Modify: `balance.json`, `game_state.gd`, `test_saving.gd` (add `Market` to `parts`, and `"Market": ["_trade"]` to `NOT_SAVED`)
- Test: `test/sim/test_money.gd`, `test/sim/test_market.gd`

**Interfaces:**
- Produces:
  - `Money.text(millions: float) -> String` (static).
  - `Market._init(trade_balance: Dictionary, run_seed: int)`, `const SAVED = ["waves"]`, `price(material: String, hour: int) -> float`, `above_normal(material: String, hour: int) -> float` (0.09 means 9% above), `supply_trend(hour: int) -> float`, `materials() -> Array` (everything sellable, in balance order).
  - `GameState.market`, listed in `_plain_parts()`.

New `"trade"` section, first part:

```json
"trade": {
  "prices": {"platinum": 240, "palladium": 200, "nickel": 22, "aluminum": 20, "silicon": 18, "magnesium": 12, "iron": 10, "helium": 14, "nitrogen": 8, "hydrogen": 6},
  "refined_markup": 1.5, "trend": 0.05, "supply_trend": 0.06,
  "wander": 0.25, "wave_hours": [[300, 500], [120, 200]], "wave_shares": [0.7, 0.3]
}
```

The rules:

- `price` = base × 1.5 for metals (`Production.METALS`) × 1.05^(hour / 1000) × (1 + `above_normal`).
- `supply_trend` = 1.06^(hour / 1000).
- `above_normal` = 0.25 × Σ share × sin(TAU × hour / period + phase), over two waves. The shares add up to 1, so it can't leave ±25%.
- Each material's periods (inside `wave_hours`) and phases (0 to TAU) are drawn once, from its own generator seeded with `hash("price:%s:%d" % [material, run_seed])`, and kept in `waves` as `{material: [{"period", "phase"}, …]}`. No other random state exists.

- [ ] **Step 1: Write the failing tests**
  - Money: 150000 → "150 B", 12000 → "12.0 B", 4200 → "4.20 B", 999.6 → "1.00 B", 392 → "392 M", 99.96 → "100 M", 33 → "33 M", 14.3 → "14.3 M", 6.21 → "6.2 M", 0 → "0 M", -244 → "-244 M", -4200 → "-4.20 B".
  - Market, over hours 0–5,000 for every material: `above_normal` stays within ±0.25, goes above 0.15 and below -0.15, and never moves more than 0.01 in an hour.
  - With `waves` phases and periods set so the wander is 0 at hour 0: platinum 360, nickel 33, helium 14.
  - Dividing out `above_normal`, the price at hour 1,000 is 1.05 times the price at hour 0; `supply_trend(1000)` is 1.06.
  - Same seed, same prices; another seed, different prices; platinum and nickel don't move together.
  - `GameState.new(balance, 5).comets.passes` equals the passes of a `Comets` made with a fresh generator seeded 5.
  - `materials()` has no argon, ice, module parts or frame pieces.
- [ ] **Step 2: Run them.** Expected: FAIL (classes missing).
- [ ] **Step 3: Implement both classes.** `Money.text` rounds before it picks the unit.
- [ ] **Step 4: Run everything.** Expected: PASS.
- [ ] **Step 5: Commit** `Add market prices that wander by seed (MTU-106)`

### Task 4: Cash and running costs

**Files:**
- Create: `game/sim/trading.gd`
- Modify: `balance.json`, `game_state.gd`, `advisor.gd`, `game/ui/hud.gd`, `test_saving.gd` (`"Trading": ["_trade"]`)
- Test: `test/sim/test_trading.gd`, `test_advisor.gd`, `test_hud.gd`

**Interfaces:**
- Consumes: `Market.supply_trend`, `Money.text`.
- Produces: `Trading._init(trade_balance: Dictionary)`, `SAVED = ["cash", "keep", "trades"]` with `cash: float`, `keep: Dictionary` (material → int) and `trades: int`; `hourly_cost(crew: int, supply_trend: float) -> float`; `hours_of_cash(state: GameState) -> float`; `GameState.trading`.

Added to `"trade"`: `"starting_cash": 12000, "crew_cost": 1.0, "crew_supplies": 0.5, "keep": {"iron": 40, "silicon": 25, "aluminum": 20, "magnesium": 12, "nickel": 10, "platinum": 4, "palladium": 3, "helium": 0, "hydrogen": 60, "nitrogen": 60}`. Added to `"alerts"`: `"cash_low_hours": 200`.

- [ ] **Step 1: Write the failing tests**
  - `hourly_cost(12, 1.0)` is 18; `hourly_cost(12, 1.06)` is 18.36 (only the supplies third rises).
  - A new run has 12,000. One step takes 18, starting before anything is built. After 700 steps with no trades cash is below zero and `outcome` is still "".
  - Advisor: no cash alert at the start; under 200 hours, id `cash_low`, "Cash runs out in 150 hours"; at zero or below, "Cash has run out".
  - Top bar: the first number reads "Cash 12.0 B", and is gold while the cash alert shows.
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement.** `GameState.step()` charges `hourly_cost` once, right after its first guard, at that hour's `supply_trend`.
- [ ] **Step 4: Run everything.** Expected: PASS.
- [ ] **Step 5: Commit** `Charge running costs and show cash (MTU-106)`

### Task 5: Calling a freighter

**Files:**
- Create: `game/sim/freighter.gd`
- Modify: `balance.json`, `trading.gd`, `game_state.gd`, `advisor.gd`, `test/sim/helpers.gd`, `test_saving.gd` (`"Freighter": ["_trade"]`)
- Test: `test/sim/test_freighter.gd`, `test_trading.gd`, `test_advisor.gd`, `test_saving.gd`

**Interfaces:**
- Consumes: `Helpers.trading_state()`, `GameState.trade_port_running()`, `Market.price`, `Market.supply_trend`.
- Produces:
  - `Freighter._init(trade_balance: Dictionary, seed_of_run: int)`, `SAVED = ["run_seed", "status", "hours_left", "visits", "prices", "cargo"]`. `status` is `""`, `"coming"`, `"waiting"` or `"docked"`. `prices` is `{material: float}`, fixed at docking. `cargo` is `{item: {"amount": int, "price": float}}`.
  - `Freighter.set_out() -> void`, `step(port_running: bool, market: Market, hour: int) -> void`, `leave() -> void`.
  - `Trading.have(state, material: String) -> int` (whole units: metals from `stock`, gases from `storage`), `spare(state, material) -> int`, `spare_value(state) -> float`, `set_keep(material: String, units: int) -> void`, `check_call(state) -> String`, `call_freighter(state) -> String`.
  - `GameState.freighter`; helper `Helpers.dock_freighter(state) -> void` (adds 30 platinum, calls, steps until docked).

Added to `"trade"`:

```json
"call_minimum": 3000, "arrival": [40, 60], "wait_hours": 48,
"cargo": {"module_part": {"amount": [5, 15], "price": 130}, "robot": {"amount": [0, 2], "price": 500},
          "materials": {"choices": ["hydrogen", "nitrogen", "argon", "iron", "nickel", "magnesium", "silicon", "aluminum"],
                        "count": 3, "amount": [10, 20], "markup": 2, "argon_price": 40}}
```

The rules:

- `GameState.step()` does nothing while `status` is `"docked"`. Otherwise, after `hour` goes up and `_check_goal()` leaves `outcome` empty, it calls `freighter.step(...)` with the new hour.
- `coming`: `hours_left` drops by 1 each step. At 0 it docks, or starts waiting with `hours_left` 48 if the port isn't running. `waiting`: it docks as soon as the port runs; otherwise `hours_left` drops, and at 0 it leaves.
- Both draws (arrival hours, cargo) use a generator seeded with `hash("%s:%d:%d" % [purpose, run_seed, visits])`, so freighter number 3 is the same however you played. `visits` goes up when it sets out.
- Module parts, robots and argon cost their price × `supply_trend`. Other materials cost 2 × that hour's `Market.price`.

Refusals from `check_call`, in this order: "The trade port isn't running"; "A freighter is already on its way" (coming) or "A freighter is already here" (waiting or docked); "Your spare stock is worth 1.20 B. A freighter needs 3.00 B" (from `Money.text`).

- [ ] **Step 1: Write the failing tests**
  - Each refusal above, and that a refused call changes nothing. Spare stock worth exactly 3,000 is accepted.
  - `spare` is what's above the keep amount, never below 0; `have` rounds 14.9 down to 14; `set_keep("iron", -5)` keeps 0.
  - A called freighter docks 40–60 steps later, even if the stock is gone by then. Over 50 seeds every arrival is within 40–60 hours, and they aren't all the same.
  - At docking: `prices` equals the market's at that hour; module parts 5–15 at 130 × trend; robots 0–2 at 500 × trend; three different materials from the list, 10–20 each, at twice the selling price; argon at 40 × trend.
  - Same seed and visit, same freighter, even when one run calls 100 hours later. A second visit differs from the first.
  - `step()` while docked leaves `hour` and cash alone.
  - Port not running at arrival: status `waiting`; it docks the step after power returns; after 48 more hours without, it leaves and `trades` is still 0.
  - Winning on the step it would have docked: outcome "won", not docked.
  - Alerts: `freighter_coming` "Freighter arrives in 43 hours"; `freighter_waiting` "Freighter is waiting for the trade port, leaves in 30 hours".
  - Saving: `_assert_plays_out_the_same` with a freighter coming, waiting, and docked (for docked, both copies call `freighter.leave()` before stepping on). A save with `market`, `freighter` and `trading` erased, as from before this update, continues with cash 12,000, no freighter, and plays 100 hours.
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run everything.** Expected: PASS.
- [ ] **Step 5: Commit** `Call a freighter that arrives, waits and docks (MTU-106)`

### Task 6: The trade

**Files:**
- Modify: `balance.json` (`"fee": 0.045, "crew_share": 0.005` in `"trade"`), `trading.gd`, `advisor.gd`
- Test: `test_trading.gd`, `test_advisor.gd`

**Interfaces:**
- Consumes: `Freighter.prices`, `Freighter.cargo`, `Freighter.leave()`, `Helpers.dock_freighter`.
- Produces, with `sells` and `buys` as `{name: int}`:
  - `Trading.totals(state, sells, buys) -> Dictionary` with floats `sales`, `fee`, `crew_share`, `purchases`, `cash_after`.
  - `Trading.check_trade(state, sells, buys) -> String`, `trade(state, sells, buys) -> String`, `send_away(state) -> String`.

Refusals from `check_trade`, in this order: "No freighter is docked"; "Choose something to sell or buy"; "You only have 14 platinum"; "Only 10 module parts aboard"; "No room for 20 nitrogen"; "You can't pay for this: cash after would be -240 M". Names are written with spaces, and "module part" and "robot" take an "s" unless the number is 1.

Room is checked only for things being bought, after the sale: gases against `Storage.capacity`, metals against the refined limit. Argon, module parts and robots always fit.

- [ ] **Step 1: Write the failing tests**
  - Totals: 10 platinum at 360, 30 nickel at 33 and 60 helium at 14, buying 2 module parts at 130, with cash 4,200: sales 5,430, fee 244.35, crew share 27.15, purchases 260, cash after 9,098.5.
  - `trade` moves the stock, storage and cash by exactly those amounts, adds bought robots to `state.robots` and argon and parts to `stock`, sets status `""`, and `trades` becomes 1.
  - Each refusal above, and that a refused trade changes nothing.
  - Selling below the keep amount, down to 0, works. Selling alone works with cash at -500, and when cash after is still below zero. Buying is refused then.
  - With nitrogen storage full, selling 20 and buying 20 nitrogen fits; buying 21 doesn't. With refined iron at 80 from an older save, buying module parts still works, but buying 1 iron doesn't.
  - Cash after of exactly 0 is accepted.
  - `send_away` ends the visit and changes neither cash nor `trades`; without a docked freighter it returns "No freighter is docked". A new call works straight after either choice.
  - Checklist: two items at the end, `trade_port` "Build a trade port" (done once built) and `trade` "Trade with a freighter" (done once `trades` > 0). Update the expected ids in `test_checklist_order_and_done`.
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run everything.** Expected: PASS.
- [ ] **Step 5: Commit** `Sell to and buy from a docked freighter (MTU-106)`

### Task 7: The trade port's panel

**Files:**
- Create: `game/ui/amount_box.gd`, `game/ui/trade_port_rows.gd`
- Modify: `game/ui/module_panel.gd`
- Test: `test/ui/test_trade_port_panel.gd`

**Interfaces:**
- Consumes: `Market`, `Trading.have/keep/set_keep/spare_value/check_call/call_freighter`, `Money.text`.
- Produces:
  - `amount_box.gd` extends `SpinBox`: whole numbers, selects all when clicked into, and gives the keyboard back on Enter, Escape or a click anywhere outside it, keeping what was typed. Used again in Task 8.
  - `trade_port_rows.gd` extends `VBoxContainer`: `setup(game: Node) -> void`, `refresh() -> void`, `static price_text(state: GameState, material: String) -> String`; fields `keep_boxes: Dictionary`, `spare_label`, `call_button`, `reason_label`.

Layout, top to bottom, inside the module panel's scroll area: "Spare stock is worth 5.43 B"; "Call freighter" button; the refusal from `check_call` when there is one (the button is disabled then); for each of `market.materials()`, the price text and under it "Have 14, keep" with an amount box. The box's maximum is the refined limit or the tank capacity, or the current keep amount if that's higher.

`price_text`: "Platinum  392 M, 9% above normal", "… below normal", or "Platinum  360 M, normal" when it rounds to 0%.

- [ ] **Step 1: Write the failing tests**
  - `price_text` for above, below and normal, with `waves` set by hand.
  - Opening the port shows ten materials; opening the refinery shows none of this.
  - Setting a keep box to 0 changes `trading.keep` and the spare value at once.
  - The button is disabled with the reason shown while a call would be refused; pressing it when allowed sets status `coming`, and the reason becomes "A freighter is already on its way".
  - While a keep box is being typed in, `stepped` doesn't overwrite it. After Enter, Escape and a click outside, nothing has focus and the value is kept. With the box unfocused, Space pauses the game.
  - At 1152×648 the panel stays inside the window and scrolls.
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement.** `module_panel.gd` only adds the rows for this kind and forwards `refresh()` from `_update_in_place`.
- [ ] **Step 4: Run everything.** Expected: PASS.
- [ ] **Step 5: Commit** `Show prices and call a freighter from the trade port (MTU-106)`

### Task 8: The visit pauses the game and opens the trade screen

**Files:**
- Create: `game/ui/trade_screen.gd`, `game/ui/trade_screen.tscn`
- Modify: `game/game.gd`, `game/main.tscn` (`UI/TradeScreen`, between `ShipPopup` and `EndScreen`)
- Test: `test/ui/test_trade_screen.gd`

**Interfaces:**
- Consumes: `Trading.totals/check_trade/trade/send_away`, `Freighter.prices/cargo/status`, `amount_box.gd`, `Money.text`.
- Produces: `game.gd`: `finish_visit() -> void`. Trade screen fields `sell_boxes`, `buy_boxes` (name → box), `cash_after_label`, `reason_label`, `trade_button`, `away_button`.

`game.gd`:
- The hour loop in `_process` stops when the freighter docks. If the clock is running then, its speed is remembered and the game pauses.
- `set_speed` ignores anything but "paused" while the freighter is docked.
- `finish_visit()` goes back to the remembered speed. `_start_run` resets it to "paused".

The screen follows the spec's layout, in the panel style of `end_screen.tscn` but without dimming, so the platform stays visible and the camera still moves. It lists materials you have at least 1 of, and cargo with at least 1 aboard. Sell boxes start at `spare`, buy boxes at 0, and their maximums are what you have and what's aboard. Fee, crew share, cash after and the refusal update with every change; "Trade" is disabled while there's a refusal. It opens on `stepped` or `run_started` when the freighter is docked, and closes on "Trade", "Send away", the end of the run or a new run.

- [ ] **Step 1: Write the failing tests**
  - Fast speed and one long frame with the freighter 2 hours away: `hour` stops exactly at docking, the clock is paused, the screen is visible.
  - While docked: Space, 1, 2 and `set_speed("fast")` leave it paused. The camera rig still gets a drag that starts beside the panel.
  - Sell boxes hold the spare amounts; pressing "Trade" sells them, closes the screen and returns to "fast". The same for "Send away", with cash unchanged. If the clock was already paused when the freighter docked, it stays paused after the visit.
  - Changing a buy box updates "Cash after"; a purchase you can't pay for shows the reason and disables "Trade".
  - A typed amount counts when "Trade" is clicked without pressing Enter first.
  - A run saved while docked opens the screen when continued, and stays paused after trading. "New run" and "End run" from the menu close it.
  - At 1152×648 with all ten materials and five kinds of cargo, both buttons are inside the window; the rows scroll.
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run everything.** Expected: PASS.
- [ ] **Step 5: Commit** `Pause for a docked freighter and trade by hand (MTU-106)`

### Task 9: The freighter flies in and out

**Files:**
- Create: `game/view/freighter_view.gd`
- Modify: `game/main.tscn` (`FreighterView`, after `FleetView`)
- Test: `test/ui/test_freighter_view.gd`

**Interfaces:**
- Consumes: `Freighter.status/hours_left`, `game.sub_hour`, `PlatformView.model_of(id)`, `PlatformView.set_transparency(root, value)`, `design/ships/freighter.gd`.
- Produces: static `approach_offset(progress: float) -> Vector3` and `departure_offset(progress: float) -> Vector3`, both from the trade port's position.

Constants: hold height 32, cruise height 80, distance 900, 12 hours each way. It faces +X (`rotation.y = -PI / 2`).

- Approach, over the last 12 hours of `coming`: from (-900, 80, 0), slowing to a stop above the port in the first 75%, then straight down to (0, 32, 0). It fades in over the first 20%.
- `waiting` and `docked`: it holds at (0, 32, 0).
- Departure, 12 hours from when the visit ends: straight up in the first 25%, then away to (900, 80, 0), fading out over the last 20%. After loading a save it's simply gone.

- [ ] **Step 1: Write the failing tests**
  - Both paths' ends and the hold point as above, and no jump of more than 40 m between steps of 0.01.
  - At every step of both paths, whenever the ship is below 80 m it is directly above the port.
  - The model's lowest point at the hold height is above the port model's highest point (measured from both meshes).
  - Hidden with no freighter and at 13 hours left; visible at 6 hours left, waiting and docked; hidden 12 hours after leaving. A new run hides it mid-departure.
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement.** Follow `fleet_view.gd` for progress and fading.
- [ ] **Step 4: Run everything.** Expected: PASS.
- [ ] **Step 5: Commit** `Fly the freighter to the trade port and back (MTU-106)`

### Task 10: A whole run that trades

**Files:**
- Test: `test/sim/test_trading_run.gd`

**Interfaces:**
- Consumes: everything above.

- [ ] **Step 1: Write the test.** Seed 1, based on `test_full_run.gd`, with these differences: ship 1 mines iron and nickel, 32 module parts are queued, and `trade_port` is queued third in assembly and placed with `place(ids["assembly"], 0, 2, "trade_port")`. The player calls whenever `check_call` returns "", and when docked sells every spare amount and buys nothing. Assert: outcome "won", at least 3 trades, and cash higher than the same run's running costs alone would leave. (A rough version in the throwaway copy won at hour 2,314 with 8 trades, first at 565, and ended about 2 B below zero. With four ships that's expected, and allowed in this step.)
- [ ] **Step 2: Run it, then everything.** Expected: PASS. If it fails, find out which rule causes it before changing the test or a number.
- [ ] **Step 3: Look at the real game.** In a scene run with saving off, take pictures at 1152×648 and 1600×900 of: the port's panel, the freighter arriving, the trade screen, and the departure. Check that text fits, nothing overlaps, and the freighter clears the modules. Then check a trade by hand in the window: call, trade, and see the cash change and the speed return.
- [ ] **Step 4: Commit** `Test a whole run that trades (MTU-106)`
