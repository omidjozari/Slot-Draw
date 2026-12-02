# Slot Draw

TradingView-style drawing tools for **MetaTrader 5**, as an indicator.

- **No trading code:** it never sends, changes or closes an order.
- **On its own:** it works next to any Expert Advisor and leaves other programs' lines and panels alone.
- **English and Persian** (right-to-left text), dark / light / auto theme, 5 accent colours.

Persian guide: [README.fa.md](README.fa.md)

## Install

1. In MetaTrader 5: **File → Open Data Folder**, then copy this repository's `MQL5/Indicators/SlotDraw` folder into `MQL5/Indicators/`.
2. Open `SlotDraw.mq5` in MetaEditor and press **Compile** (F7).
3. In MetaTrader: **Navigator → Indicators → SlotDraw**, drag **SlotDraw** onto a chart.
4. Phone alerts (optional): install the MetaTrader 5 app, copy its MetaQuotes ID, then on the computer
   **Tools → Options → Notifications**: tick *Enable Push Notifications*, paste the ID, press *Test*.

After compiling a new version, restart MetaTrader (or remove the indicator from **every** chart and attach it again):
MetaTrader keeps running the old copy while any chart still uses it.

## Toolbar

A movable toolbar (drag its dots; double-click them to turn it vertical / horizontal; drag a button to reorder).
Tools come in groups like TradingView: a group button shows the tool used last, its small corner opens the rest.

| Group | Tools |
|---|---|
| Lines | trend line, horizontal line, horizontal ray, vertical line, path, parallel channel, ruler |
| Fibonacci & Gann | Fib retracement, Fib extension, Gann box |
| Shapes | rectangle, text, brush |
| Position | long, short (R:R, risk and lot) |
| Volume | fixed range volume profile, anchored VWAP, session volume profile |

Other buttons: cursor, **Auto** (levels, sessions, gaps), magnet, alerts, drawings list, undo, hide / show (eye), delete all,
reset chart, inverted chart, settings (gear).

**Hotkeys (Shift + letter):** T trend · H horizontal · Y ray · V vertical · P path · C channel · M ruler · F Fibonacci ·
E Fib extension · G Gann · R rectangle · X text · B brush · L long · S short · U volume profile · W VWAP.
Ctrl+C / Ctrl+V copy and paste (any chart, any symbol) · Ctrl+A select all · Ctrl+Z undo · Delete · Esc · Shift+Q reset chart · Shift+I inverted chart.

## Drawing

- Pick a tool, then click-click on the chart (or press, drag, release). Lines, text, positions, rays and VWAP take one click;
  Fib extension takes three (A, B, C); a channel takes two points and then its width.
- **Magnet:** points snap to the open / high / low / close of the candle.
- **Moving** goes candle by candle from where you grab the drawing (no stretch or flip over weekends and gaps).
  Boxes have handles at the corners and in the middle of the left and right sides.
- Boxes, Fibonacci, Gann, channels, positions and profiles are picked up at their **edges** (inside too once selected),
  so clicks inside a box still reach the chart and other programs.
- **Several at once:** Shift + click adds or removes a drawing, Shift + drag selects an area, Ctrl+A selects all.
- **Settings card** (drag its title to move it), three tabs: *Style* · *Label & alert* · *More*
  (timeframes it shows on, templates, copy to another symbol). Colours: 10 swatches and a picker for any colour.
- The last style you choose for a tool is the style of its next drawing (all symbols). Up to 8 **templates** per tool.
- **Drawings list:** every drawing of the symbol, with show / hide, lock, delete; a click selects it and goes to it.

## Tools in detail

- **Ruler:** price change (points, %), candles and time, ATRs and R. It goes with the next click unless you switch on *Keep*.
- **Long / short:** one click puts entry, a stop at k × ATR(14) of M15 and a target at 2R. Shows R:R, risk and lot for the risk %
  input (approximate). A drawing only: it places no order.
- **Fibonacci:** your own levels, coloured bands you can switch off one by one, level and price labels, extend left / right.
- **Gann box:** your own price and time levels, bands on / off, labels. **Rectangle:** 50% line.
- **Volume profile:** up / down colours, rows, value area, POC and value area lines (tick volume of the broker).
- **Anchored VWAP:** from the anchor candle to the last one, with 1 and 2 standard deviation bands.

## Alerts

- Horizontal line, trend line, ray: **cross, up, down, touch**. Rectangle: **goes in, goes out, touch** (an edge from outside).
- Once, or every time (at most once a minute). Touch distance: auto (2 × the spread) or points.
- Each alert: pop-up and sound, the phone (MetaTrader push), and the **alert history** (the bell card: *Waiting* and *History*;
  the last 500 alerts of all symbols; a click shows that moment on the chart).
- Alerts work while MetaTrader is running. With the indicator on several charts of one symbol, only one alerts.

## Auto (toolbar button)

- **Levels:** previous day high / low, today's open, week open, previous week high / low, today's session highs / lows;
  optional alert when the price crosses one (once per level per day).
- **Session boxes:** Asia, London, New York (session times are inputs, server time), 1–10 days, 50% line, extend to the day's end.
- **Session panel** (drag its title, click to fold): the session now and the time left, each session today with its range against
  the 10-day average, the type of move (trend, range, reversal) and the liquidity taken (PDH, PDL, earlier sessions' highs / lows),
  and the **news** of the symbol's currency from the MetaTrader economic calendar (optional alert 15 minutes before high-impact news).
- **Fair value gaps:** minimum size in ATRs, candles back, colours; a gap shrinks as the price fills it and goes when it is full.

## Chart navigation

- **Free move** (on by default, gear menu): the wheel zooms, Shift+wheel scrolls, Ctrl+wheel zooms the price scale,
  dragging an empty part of the chart moves it in every direction. Off: MetaTrader moves the chart as usual.
- **Reset chart** (button, Shift+Q): the last candle, auto price scale, a normal zoom, empty space on the right.
- A "»" button appears when you look back in time; an "A" button when the price scale is manual.
- MetaTrader limits: 6 horizontal zoom steps, moves by whole candles, at most half the chart empty on the right.

## Inverted chart

- The toolbar button next to reset chart, or **Shift+I**: the price scale upside down, highs at the bottom and lows at the top,
  to check your own bias ("would I still buy if I saw it the other way round?").
- Slot Draw draws the candles (or bars, or line), the grid, the bid / ask lines and its own price scale upside down.
  A candle that falls on the inverted chart takes the falling colours, so it reads like any other chart.
  Slot Draw's drawings and auto levels are inverted with it.
- **View only:** no drawing, moving, deleting, pasting or undo while it is on. Moving and zooming the chart still work.
- Back: the same button, **Shift+I**, **Esc**, or a click on the "Inverted chart" badge at the top. The chart's own settings
  (candle colours, price scale, grid, price lines, trade levels) come back exactly; removing the indicator puts them back too.
- **Other programs' lines** (an Expert Advisor's, for example) stay at their real prices and are not inverted; the badge says so.
  MetaTrader's own trade levels are hidden while inverted. The chart stays inverted when you change the timeframe or symbol.

## Inputs

| Input | Default |
|---|---|
| Toolbar at the start | right edge |
| Alerts also to the phone | true |
| Magnet distance (pixels) | 40 |
| Long / short: risk, % of equity | 0.5 |
| Long / short: first stop, × ATR(14) of M15 | 1.5 |
| Session times (server time) | Asia 02:00-11:00, London 10:00-18:30, New York 16:30-21:00 |

## Files (in `MQL5\Files`)

- `SlotDraw\<symbol>.txt` — the drawings of a symbol (they show on every timeframe you choose).
- `SlotDraw\settings.txt` — tool styles, templates, toolbar, auto settings.
- `SlotDraw\alert_history.txt` — the alert history.
- `SlotDraw_<symbol>.png` — a picture of the chart after each change (for support).

## Source

| File | |
|---|---|
| `SlotDraw.mq5` | the indicator: toolbar, cards, mouse, alerts, auto features |
| `SD_Core.mqh` | drawings, their file format, undo, geometry, volume profile, VWAP |
| `SD_Gfx.mqh` | drawing on a see-through canvas with clean edges |
| `SD_Lang.mqh` | Persian text (generated phrase table) |

Static checks: `python tests/test_slot_draw.py` (no trading code, the chart restored, alerts, separation from other programs, …).

## Licence

MIT — see [LICENSE](LICENSE).
