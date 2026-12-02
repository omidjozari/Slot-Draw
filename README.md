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

Other buttons: cursor, **Auto** (levels, sessions, gaps, market hours), magnet, alerts, drawings list, undo, hide / show (eye),
delete all, reset chart, inverted chart, settings (gear).

**Hotkeys (Shift + letter):** T trend · H horizontal · Y ray · V vertical · P path · C channel · M ruler · F Fibonacci ·
E Fib extension · G Gann · R rectangle · X text · B brush · L long · S short · U volume profile · W VWAP.
Shift+1…9 template 1–9 · Ctrl+C / Ctrl+V copy and paste (any chart, any symbol) · Ctrl+A select all · Ctrl+Z undo · Delete ·
Esc · Shift+Q reset chart · Shift+I inverted chart.

## Drawing

- Pick a tool, then click-click on the chart (or press, drag, release). Lines, text, positions, rays and VWAP take one click;
  Fib extension takes three (A, B, C); a channel takes two points and then its width.
- **Magnet:** points snap to the open / high / low / close of the candle.
- **Moving** goes candle by candle from where you grab the drawing (no stretch or flip over weekends and gaps).
  Boxes have handles at the corners and in the middle of the left and right sides.
- Boxes, Fibonacci, Gann, channels, positions and profiles are picked up at their **edges** (inside too once selected),
  so clicks inside a box still reach the chart and other programs.
- **Several at once:** Shift + click adds or removes a drawing, Shift + drag selects an area, Ctrl+A selects all.
- Selecting a drawing shows the **quick bar** above it. The **settings card** opens from the quick bar's gear (Esc closes it;
  drag its title to move it), three tabs: *Style* · *Label & alert* · *More* (timeframes it shows on, templates,
  copy to another symbol). Colours: 10 swatches and a picker for any colour.
- The last style you choose for a tool is the style of its next drawing (all symbols). **Named templates** like TradingView,
  up to 50 per tool (below).
- **Drawings list:** every drawing of the symbol, with show / hide, lock, delete; a click selects it and goes to it.

## Quick bar, labels and templates

- **Quick bar** above the selected drawing: template · line colour · fill · text colour · width · line style · alert · lock ·
  delete · gear (settings card). Drag its dots to move it (it stays there for every drawing); double-click the dots to put it
  back above the drawing.
- **Labels** (trend, horizontal, ray, vertical, channel, rectangle): left / centre / right and above / on / below the line
  (rectangle and vertical line: top / middle / bottom); a text colour apart from the line colour, size 8–18, bold;
  the price in the label (optional); text along a sloped line.
- **Named templates:** the grid button in the card's header or on the quick bar → *Save template as…*, *Apply default*, and an
  A–Z list (click = apply, × = delete). A template keeps the style and the label, not the points or the alert. Up to 50 per tool;
  the first 9 show under each tool in its group list. **Shift+1…9** applies template 1–9.
  Export / import: `MQL5\Files\SlotDraw\templates.txt` (to take them to another computer).
- Lines and text always have smooth edges; *Halo* (gear) only switches the glow of the hovered or selected drawing.

## Candle countdown

- Time left until the current candle closes, next to the price like TradingView: `02:41`, `1:02:41` (H1 and up),
  `3d 05:12` (daily and up), updated every second.
- Normal chart: a tag at the Bid height on the right edge, next to MetaTrader's price label (an indicator cannot draw on
  MetaTrader's own price scale). Inverted chart: on Slot Draw's own price scale.
- Bid line colour; it follows the server clock and is hidden outside the symbol's trading hours. While the market is closed
  it turns grey and counts down to the open.
- On / off: gear → *Candle countdown* (on by default).

## Market hours in your time zone

- Auto card (the MKT toolbar button) → **Market** tab.
- **Time zone:** server time (default), this computer, UTC, Tehran, Kabul, Dubai, Istanbul, London, Berlin · Paris, New York,
  Chicago, Los Angeles, Tokyo, Sydney, India, Hong Kong · Singapore. US, European and Australian daylight saving is worked out
  for you. The session panel, the alerts and the lines' labels use this zone; the chart's time axis stays in server time
  (MetaTrader does not let an indicator change it).
- **Market hours** at the top of the session panel: whether this symbol's market is open and the time until it closes or opens
  (from the broker's trading hours, daily breaks and weekends included), today's trading hours, **holidays** today and tomorrow
  from the MetaTrader calendar, and the **exchanges** Sydney, Tokyo, London and New York with their official hours and their own
  daylight saving (London and New York ticked by default; the Tokyo lunch break is not shown).
- **Lines on the chart** (optional): a faint vertical line when each ticked exchange opens and closes, labelled in your time;
  the last 10 days, on H1 and below.
- **Alerts:** 15 / 30 / 60 minutes before this symbol's market closes, and 5 / 15 / 30 minutes before a ticked exchange opens
  (once, even with several charts).
- Limits: early closes on holidays are not in the calendar (a warning only). Server time is converted with the server's current
  offset from UTC, so the Windows clock and time zone must be right; close to the server's daylight-saving change, days on the
  other side of it may be one hour off.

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
- **Every tool works on it:** drawing, selecting, moving, handles, copy / paste, delete, undo, templates and hotkeys.
  The magnet snaps to the inverted highs and lows. Drawings keep their real prices, so they sit right when you go back.
- Back: the same button, **Shift+I**, **Esc**, or a click on the "Inverted chart" badge at the top. The chart's own settings
  (candle colours, price scale, grid, price lines, trade levels) come back exactly; removing the indicator puts them back too.
- **Other programs' objects** (an Expert Advisor's horizontal and trend lines, rectangles, triangles, text, arrows) are hidden
  and Slot Draw draws them inverted, **view only**: go back to the normal chart to move them. Slot Draw only changes their
  *show on timeframes* setting, never their price, time, colour or text; they come back as they were when you go back, remove
  the indicator, or even after MetaTrader closes suddenly (the next time Slot Draw starts). This symbol's positions and pending
  orders are drawn inverted too, view only.
- Indicators on the price chart (a moving average, for example) cannot be inverted; the badge says so.
  The chart stays inverted when you change the timeframe or symbol.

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
- `SlotDraw\settings.txt` — tool styles, templates, toolbar, auto and market settings.
- `SlotDraw\templates.txt` — templates you export (to import on another computer).
- `SlotDraw\alert_history.txt` — the alert history.
- `SlotDraw\inv_hidden.txt` — other programs' objects hidden while a chart is inverted (put back automatically).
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
