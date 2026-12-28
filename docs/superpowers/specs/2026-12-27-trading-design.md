# Trading: design

Approved by the project owner on 2026-12-27.

Linear: MTU-103. Builds on the survival prototype
([its spec](2026-11-07-playable-prototype-design.md)) and the canvas pages
[Economy](../../design/economy.md), [Materials](../../design/materials.md) and
[Gameplay](../../design/gameplay.md).

Rules marked **(my call)** weren't decided by the project owner or written on the
canvas. They're proposals to confirm or change. Every number goes in
`game/data/balance.json`.

## Intent

Once the platform can survive, it needs a purpose. Trading gives every ton you mine
three possible uses: build with it, sell it, or pay off debt. A run becomes a story
about growing a business you don't fully own yet.

## Goals

- You build a trade port, call a freighter when prices look good, and trade by hand.
- Running the platform costs money every hour, so not trading isn't an option.
- You owe the full loan of 150 billion cr. Paying it off is the big milestone of a good run.
- A run ends when you sell the station or the platform collapses.
- Four ships aren't enough to keep up with the loan. You have to grow.

## Non-goals (left for later)

- Pirates, raids and defenses, though the canvas starts raids after the first
  freighter. Until then the freighter shows as a freighter, not an unknown contact.
- Requesting crew, vacations, morale, and choosing food or entertainment.
- Helium-3, and the gases that only matter for trade or upgrades.
- Demand events ("helium-3 surge"). Prices wander, but nothing spikes **(my call)**.
- A second dock or refinery.

## Anti-goals

- A freighter visit that feels like paperwork. A routine visit takes one click.
- A money problem that arrives without warning.
- A mistake in the first 700 hours that quietly makes the loan impossible.

## Constraints

- Saving and continuing a run (MTU-104) is designed and built first. A saved run must
  hold everything this design adds.
- Rules live in `game/sim`, run without graphics, and have tests for the normal case,
  the limits and the refusals.
- The same seed gives the same prices and freighters. Adding prices must not change
  when comets arrive for a given seed.

## Approaches

1. **Two steps (picked by the project owner).** Trading first, still ending with the
   survival win. Then the loan and the new ending. The ending changes twice, but prices
   and earnings can be tuned before debt depends on them.
2. **All at once.** One change of ending, but a longer wait, and it's harder to tell
   whether prices or payments are at fault when a run feels wrong.
3. **Numbers first, visuals later.** The freighter is only a countdown at first. It's
   the quickest way to test a full loan run, but visits feel flat until the ship exists.

## Decided in conversation

- The full loan, not a shorter one.
- A loan of 150 billion cr. The canvas had 150,000, which is far too little for a space
  mining operation.
- You trade by hand on a screen that pauses the game.
- When you can't pay the crew and running costs, The Big Space Corporation pays and adds
  the cost to your loan, plus the same 20% fee.
- Two steps, with saving built before both.

## The size of a credit

Every amount on the canvas is multiplied by 1,000,000, so the loan is 150 billion cr and
nothing about the balance changes.

- Amounts are shown short, with three digits: 150 B, 4.20 B, 392 M.
- `balance.json` holds money in millions, so its numbers match the canvas tables.
- Crew pay does not scale with it. See below.

### What the crew earns

Decided by the project owner: someone who earns 100–200 million cr from this venture
counts as rich, so that's what a crew member makes over a good run, up to paying off the
loan. The split is **(my call)**:

- **Pay:** 5,000 cr an hour each, about 32 M over 6,500 hours.
- **Profit share:** 0.5% of every sale, split among the crew. The loan takes about
  280–330 B of sales to pay off, so that's 115–140 M each for a crew of 12.

In the model runs that comes to about 130–170 M each. A run that goes on long after the
loan pays more.

The rest of what the canvas charged as salaries, food and profit share still has to be
paid, or the balance changes. It goes to other things:

- **Running costs:** upkeep, insurance, transport and company services, counted per crew
  member. Pay and food are a very small part of it.
- **Freighter fee:** 4.5% of every sale.

---

## Step 1: trading

### The trade port

- Assembly builds it: 10 module parts and 4 refined nickel, 50 hours **(my call)**.
- It uses 3 MW and one operator. It gets power and an operator after assembly and
  before the factory **(my call)**.
- It needs the normal 30 m gap to other modules. The freighter holds just above it, so
  it needs no extra room **(my call)**.
- One freighter comes at a time. A second port adds nothing, so only one can be queued
  or built **(my call)**.

### Prices

- Base prices are the canvas table. Each price wanders up to 25% above or below its
  trend, and a full swing takes a few hundred hours. Each material moves on its own.
- The trend rises 5% per 1,000 hours. Supplies rise 6%.
- Metals are sold refined, at 1.5 times the raw price. Raw metal isn't sold, because
  the refinery already takes all of it **(my call)**.
- Hydrogen, helium and nitrogen are sold straight from storage at the base price.
- Argon, ice, module parts and frame pieces can't be sold **(my call)**.
- Prices are always visible in the trade port's panel, each with how far it is above or
  below normal, for example "Platinum 392 M, 9% above normal".

### A limit on refined metal

Today the refinery stores refined metal without limit, so waiting for a better price
costs nothing. The canvas wants waiting to risk full storage. So the platform holds at
most 60 u of each refined metal, and the refinery skips a metal that's at its limit
**(my call)**. Its bin then fills and ships wait, as they do today.

### Amounts to keep

- For each material you set how much to keep. It's a starting suggestion for the trade
  screen, not a lock.
- Starting amounts **(my call)**: iron 40, silicon 25, aluminum 20, magnesium 12,
  nickel 10, platinum 4, palladium 3, helium 0. Hydrogen and nitrogen start at 60, a
  full tank, because the crew and generator need them.

### Calling a freighter

- You call from the trade port's panel. It's refused, with the reason shown, when:
  - the trade port isn't running;
  - a freighter is already on its way or docked;
  - what you have above your keep amounts is worth less than 3 B cr at today's prices.
- It arrives 40–60 hours later, and the alerts count down.
- It still comes if your stock drops after the call. It can't be cancelled
  **(my call)**.
- If the port isn't running when it arrives, it waits up to 48 hours, then leaves
  without trading **(my call)**.

### The visit

The game pauses and the trade screen opens. You can look around the platform, but time
doesn't move until you trade or send the freighter away. The game then goes back to the
speed it was at.

```
FREIGHTER DOCKED                       Cash 4.20 B
SELL            have   keep   sell   price    total
Platinum          14      4     10   360 M   3.60 B
Nickel            40     10     30    33 M    990 M
Helium            60      0     60    14 M    840 M
BUY             aboard              price     buy
Module parts      10                 130 M        2    260 M
Robots             1                 500 M        0        0
Freighter fee (4.5%)                                 - 244 M
Crew share (0.5%)                                     - 27 M
Cash after                                            9.10 B
                              [Trade]  [Send away]
```

- "Sell" starts at what you have above your keep amount. You can set it anywhere from
  0 to all you have, even below the keep amount.
- "Buy" starts at 0.
- Prices are those of the hour it docks, and don't change while it's there.
- The freighter's fee is 4.5% of what you sell, and the crew's share is 0.5%.
- "Trade" is refused, with the reason shown, if you're buying something and cash after
  would be below zero, or if what you're buying won't fit in storage or under the
  refined limit. Selling alone is never refused.
- "Send away" is free. You can call another freighter straight after either choice.

### What it brings

Decided when it docks **(my call for the amounts and prices)**:

- **Module parts:** 5–15, at 130 M cr. Making one is cheaper, at about 100 M of
  metal.
- **Robots:** 0–2, at 500 M cr.
- **Three materials** picked at random from hydrogen, nitrogen, argon, iron, nickel,
  magnesium, silicon and aluminum: 10–20 u of each, at twice the price you'd sell at.
  Argon costs 40 M cr. Metals arrive refined.

This is a rescue when you're short, not a way to skip mining.

### Money

- You start with 12 B cr, and running costs are charged every hour from the start.
- Running costs are 1.5 M cr an hour for each crew member. For 12 crew that's 18 M an
  hour, so the starting cash lasts about 670 hours. A third of the cost is supplies and
  rises with supply prices.
- In this step there's no loan. If cash runs out, the balance goes below zero and you
  can't buy anything until it's back above. Nothing else happens.
- The run still ends with the survival win.

### On screen

- **Top bar:** cash.
- **Trade port panel:** prices, keep amounts, what your spare stock is worth, and the
  call button.
- **Alerts:** freighter arriving in N hours; freighter waiting for the trade port; cash
  runs out in N hours (under 200).
- **Checklist:** "Build a trade port", then "Trade with a freighter".
- **On the platform:** the trade port uses its finished model. The freighter flies in,
  holds above the port, and flies out.

### The freighter model

There isn't one yet. It's a new ship in `design/ships/`, shown to the project owner for
approval before it goes in the game, like the other models. It should read as a hauler
next to the arrival ship and the small mining ships.

---

## Step 2: the loan

### Payments

- You owe 150 B cr from the start: 125 B plus a flat 20% fee, with no interest.
- A payment is due every 250 hours. The first is at hour 750, one period after the
  500-hour grace period **(my call)**.

| Due at hour | Minimum |
|---|---|
| 750–1,500 | 1 B cr |
| 1,750–3,000 | 2 B cr |
| 3,250 on | 4 B cr |

- The minimum is taken automatically. The last payment is only what's left.
- You can pay extra at any time from the loan panel. Extra doesn't count toward the next
  minimum **(my call)**.
- An alert appears 100 hours before a payment you don't have the cash for.

### When you can't pay

- **The loan:** if cash is below the minimum when it's due, nothing is taken and The Big
  Space Corporation takes 3% of the platform. The debt stays the same. Your share can't
  go below 0%.
- **Running costs:** any hour you can't cover, The Big Space Corporation covers the missing
  part and adds it to the loan plus 20%. Cash stays at zero. An alert shows how much has
  been added.

### After the loan

- Paying it off shows a message, and the run carries on.
- If you own less than 100%, the 4 B payments continue and buy your share back at
  the platform's current value: at a value of 100 B, 4 B buys 4%. You can pay
  extra here too. Missing one still costs 3%. The last
  payment is only what's needed to reach 100%.
- At 100% ownership with no debt, payments stop.
- If you can't cover running costs later, the loan opens again for that amount, at 4 B a
  payment **(my call)**. Debt is always paid before shares.

### What the platform is worth

The canvas formula, with values that are **(my call)**:

| Part | Counts as |
|---|---|
| Each module, not counting junctions | 4 B cr |
| Each mining ship | 2 B cr × its condition |
| Each robot | 500 M cr |
| All stock you could sell, ignoring keep amounts | Today's prices |
| Cash | Its amount |
| Recent profit | Sales minus the fee, the crew's share, running costs and purchases over the last 1,000 hours, never below zero; loan payments don't count |

**Sale price** = (value − what you owe) × your share, never below zero.

### How a run ends

- **Sale:** "Sell the station" replaces "End run" in the menu. It shows how the price is
  worked out and asks you to confirm.
- **Collapse:** as today.
- The survival win goes away.
- The end screen shows hours operated and sale price side by side, then your share and
  the hour the loan was paid off, or what was still owed. After a collapse the score is
  hours operated only.
- Runs have no fixed length now, so comets must keep coming. Today they stop after 12.

### On screen

- **Top bar:** what you owe, or your share once the loan is paid. Clicking it opens the
  loan panel.
- **Loan panel:** owed, next payment and when, your share, platform value, sale price
  today, and buttons to pay 1 B, 5 B or everything you can.
- **Checklist:** "Pay off the loan".

---

## Does the loan work?

I ran a rough model on the real simulation. It used a scripted player and prices without
wander, and it bought no supplies. It put 70% of profit above the minimum into the loan.
It started payments at hour 500, a little stricter than this design. It left out the
60 u limit on refined metal and the trade port's own power use.

| Ships | Metal sold as | Loan paid off at |
|---|---|---|
| 4 | Refined | Never (29 missed payments by hour 13,000, one seed) |
| 6 | Refined | 6,500 h (one seed) |
| 8 | Refined | 3,750 h (three seeds) |
| 8 | Raw price | 5,500 h (one seed) |
| 12 | Refined | 3,000 h (two seeds) |

- The loan can be paid off, and growth is what does it.
- The canvas aims for 6,500–7,500 hours. Building ships early beats that by a lot,
  because ships are cheap and platinum pays well.
- **Tuning target (my call):** a steady run with 8 ships pays off the loan at 5,000–7,500
  hours. If the finished rules are still too generous, lower the refined price first,
  then the platinum price.
- With 6 or 8 ships the model traded 40–60 times before payoff.

## What's left to the builder

- How prices wander, as long as they stay in range and repeat for a seed.
- How the new rules are split into classes.
- The freighter's flight path, and whether the trade port's lift moves during a visit.
- The look of the panels, following the existing ones.

## Done looks like

**Step 1**
- From a fresh start, a player can build a trade port, call a freighter, sell, buy and
  see the cash change.
- Every refusal above shows its reason and has a test.
- A scripted run trades several times and still wins the survival goal.

**Step 2**
- A scripted run with 8 ships pays off the loan inside the tuning target.
- A scripted run that never trades misses payments, loses shares and has running costs
  added to its loan, without ending.
- Selling the station gives the price shown before confirming.
- A run saved in the middle of a freighter visit, or with shares lost, continues the same
  way.
- The canvas pages in `docs/design/` match these rules.
