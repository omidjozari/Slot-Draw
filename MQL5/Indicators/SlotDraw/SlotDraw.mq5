//+------------------------------------------------------------------+
//| SlotDraw.mq5 - Slot Draw: TradingView-style drawing tools for     |
//| MetaTrader 5. A program on its own.                               |
//| Copyright 2026, OmidBibak. MIT licence (see LICENSE).             |
//|                                                                   |
//| An indicator: it never sends, changes or closes an order. Three   |
//| layers over the chart: fills behind the candles, the drawings in  |
//| front of them, the toolbar and the cards on top. Drawings are     |
//| kept per symbol in MQL5\Files\SlotDraw\ and show on every         |
//| timeframe you choose; tool styles, templates and the toolbar are  |
//| kept for all symbols in MQL5\Files\SlotDraw\settings.txt.         |
//|                                                                   |
//| 1.00 trend line, horizontal / vertical line, path, rectangle,     |
//|      text, brush, Gann box, fixed range volume profile; alerts.   |
//| 1.10 clean edges, glass look, movable / turnable / reorderable    |
//|      toolbar, movable card, Gann levels and band colours,         |
//|      rectangle 50% line, templates, styles for all symbols.       |
//| 1.20 Fibonacci retracement and extension, parallel channel,       |
//|      long / short position (risk and lot like the Slot Risk       |
//|      Manager; "Send" hands entry, stop and target to its quick    |
//|      place, the order still needs its two confirmations),        |
//|      anchored VWAP, session volume profile; tools in groups;      |
//|      show by timeframe; drawings list; Shift + letter hotkeys,    |
//|      copy / paste (Ctrl+C / Ctrl+V), copy to another symbol;      |
//|      several drawings selected at once (Shift); colour picker.    |
//| 1.30 chart navigation like TradingView: reset button (Shift+Q),   |
//|      "go to the last candle" and "auto price scale" buttons, drag |
//|      the chart in every direction, wheel zoom around the mouse    |
//|      (Shift+wheel scrolls, Ctrl+wheel zooms the price), empty     |
//|      space on the right; the chart's own settings come back when  |
//|      the indicator is removed.                                    |
//| 1.31 on its own: no link to any other program (own theme,         |
//|      accent, language, risk and session settings; no "Send");     |
//|      it leaves other programs' lines and panels alone; boxes and  |
//|      other area drawings react at their edges (inside too once    |
//|      selected); chart moving is MetaTrader's own unless free move |
//|      is turned on in the gear menu.                               |
//| 1.32 halo switch (glow and soft edges, off by default); boxes get |
//|      a middle handle on the left and right; moving a drawing goes |
//|      by candles from the press point (no jumps or flips across    |
//|      gaps, no magnet on the whole drawing); short long / short    |
//|      labels (full ones when selected); free move with MetaTrader's|
//|      relative scrolling, the wheel zooms one step (on by default).|
//| 1.40 horizontal ray, ruler; touch alerts; alert history; auto     |
//|      levels (previous day / week, opens, session highs and lows), |
//|      session boxes and a session panel (now, today's sessions,    |
//|      news from the MetaTrader calendar); fair value gaps.         |
//| 1.50 inverted chart (Shift+I): the price scale upside down, its   |
//|      own candles and price scale, view only; the chart's own      |
//|      settings come back when it ends.                             |
//| 1.60 smooth lines and text (the halo switch is only the glow);    |
//|      label place, text colour / size / bold, price, along a line; |
//|      named templates (menu like TradingView, export / import, in  |
//|      the tool lists, Shift+1..9); a quick bar over the drawing.   |
//| 1.70 the inverted chart takes drawing and editing too; trade      |
//|      levels and other programs' lines, boxes and texts upside     |
//|      down there (hidden meanwhile, put back after); the quick     |
//|      bar moves by its grip; the card opens from the gear.         |
//| 1.71 a candle countdown next to the price, like TradingView       |
//|      (on / off in the toolbar settings).                          |
//| 1.80 market hours: the symbol's trading hours (open / closed,     |
//|      when it changes), the main exchanges' official hours with    |
//|      their own daylight saving, holidays, alerts before close /   |
//|      open, lines on the chart; the session panel in a time zone   |
//|      the user picks (Auto card, Market tab).                      |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, OmidBibak (MIT licence)"
#property link      "https://github.com/omidjozari/Slot-Draw"
#property version   "1.80"
#property description "Slot Draw: TradingView-style drawing tools, Fibonacci, position tool, VWAP, session profile, templates and alerts. No trading code."
#property indicator_chart_window
#property indicator_buffers 0
#property indicator_plots   0

#include "SD_Gfx.mqh"
#include "SD_Lang.mqh"
#include "SD_Core.mqh"

enum SD_SIDE
  {
   SIDE_RIGHT = 0,         // right edge of the chart
   SIDE_LEFT = 1           // left edge of the chart
  };

input SD_SIDE InpSide     = SIDE_RIGHT;   // Toolbar at the start (drag its dots to move it later)
input bool    InpPush     = true;         // Alerts also to the MetaTrader app on the phone
input int     InpMagnetPx = 40;           // Magnet: snap to open / high / low / close within this many pixels
input double  InpRiskPct  = 0.5;          // Long / short: risk, % of equity, for the lot shown
input double  InpAtrK     = 1.5;          // Long / short: first stop = this x ATR(14) of M15
input string  InpAsia     = "02:00-11:00";   // Session profile: Asia (server time)
input string  InpLondon   = "10:00-18:30";   // Session profile: London (server time)
input string  InpNewYork  = "16:30-21:00";   // Session profile: New York (server time)

#define SD "SD_"
#define PW 320                            // card width
#define NIT 16                            // toolbar buttons that can be moved
#define NGR 5                             // tool groups
#define TPAD 5                            // toolbar: padding, grip, gap after the fold button, gap between buttons
#define TGRIP 14
#define TSEP 9
#define TGAP 2
#define LPAGE 9                           // rows per page of the drawings list

CSurf   g_back, g_front, g_ui;
CSurf   g_cdc;                            // 1.71: the candle countdown, a small layer of its own under the toolbar
bool    g_ok = false;
int     g_w = 0, g_h = 0;

// ---------------- drawing state
int     g_tool = 0;                       // 0 cursor, else T_* being placed
CDraw  *g_new = NULL;                     // the drawing being placed
int     g_sel = -1;                       // the selected drawing (others selected with it have ms = true)
int     g_hover = -1, g_hhd = -1;         // drawing and handle under the mouse
string  g_uihover = "";
bool    g_down = false;
bool    g_drag = false, g_moved = false;
int     g_dh = -1;                        // handle dragged (-1 = the whole drawing)
datetime g_t0;
double  g_p0;
datetime g_st[];
double  g_sp[];
int     g_mi[], g_mo[];                   // drawings being moved and where their points start in g_st / g_sp
bool    g_brushing = false;
uint    g_last_press = 0;
int     g_lpx = -100, g_lpy = -100;
bool    g_magnet = false, g_hidden = false, g_fold = false;
int     g_panel = 0;                      // 0 drawing card, 1 alerts, 2 toolbar, 3 drawings list, 4 session profile
int     g_ctab = 0;                       // card tab: 0 style, 1 label & alert, 2 more
int     g_lpage = 0;
bool    g_editing = false;
bool    g_scroll_off = false;
bool    g_fpress = false;                 // the press began on another program's line or panel
uint    g_render_at = 0;
bool    g_need_d = true, g_need_u = true; // drawings / toolbar and cards to draw again
bool    g_save = false, g_set_save = false;
uint    g_save_at = 0, g_set_at = 0;
double  g_rev = 0;                        // version of this symbol's file this chart has (other charts save too)
uint    g_shot_at = 0;
uint    g_trash_at = 0;
uint    g_look_at = 0;
string  g_toast = "";
uint    g_toast_at = 0;
double  g_prev_bid = 0;
double  g_touch = 0;                      // touch alerts: distance in points (0 = 2 x the spread)
int     g_atab = 0, g_hpage = 0;          // alerts card: 0 waiting, 1 history; history page
bool    g_hall = false;                   // history: all symbols (else this one)
uint    g_hclr_at = 0, g_hist_at = 0;
datetime g_hT[];                          // alert history (all symbols, the last 500)
string  g_hS[], g_hW[], g_hC[], g_hP[], g_hL[];

// ---------------- auto (1.40): levels, session boxes, the session panel, fair value gaps
bool    g_lv_pd = true, g_lv_do = false, g_lv_wo = true, g_lv_pw = false, g_lv_sh = false, g_lv_al = false;
bool    g_sb_on = true, g_sb_ext = false;
bool    g_sb_s[3] = {true, true, true};
int     g_sb_days = 1;
bool    g_sp_on = true, g_sp_fold = false, g_sp_na = false;
bool    g_sp_sec[4] = {true, true, true, true}; // the panel's sections open (3: market hours, 1.80)
int     g_spx = -1, g_spy = -1;                 // the panel's place (-1: bottom left)
int     g_sprx = 0, g_spry = 0, g_sprw = 0, g_sprh = 0;
bool    g_fv_on = false, g_fv_keep = false;
double  g_fv_min = 0.1;
int     g_fv_look = 500;
color   g_fv_bull = C'8,153,129', g_fv_bear = C'242,54,69';
int     g_mtab = 0;                             // Auto card tab
uint    g_auto_at = 0, g_news_at = 0;
double  g_lvP[];                                // auto levels: price, from when, name, colour, the largest timeframe they show on
datetime g_lvT[];
string  g_lvN[];
color   g_lvC[];
int     g_lvF[];
string  g_lv_fired[];
datetime g_sbA[], g_sbB[];                      // session boxes
double  g_sbH[], g_sbL[];
int     g_sbS[];
datetime g_fvT[], g_fvE[];                      // fair value gaps: from, filled at (0 = open), top, bottom, up
double  g_fvTop[], g_fvBot[];
bool    g_fvUp[];
string  g_spL[];                                // session panel lines, their section and colour
int     g_spK[];
color   g_spC[];
double  g_ses_avg[3] = {0, 0, 0};
datetime g_ses_avg_day = 0;
datetime g_nwT[];                               // news of today and tomorrow (MetaTrader calendar)
int     g_nwI[];
string  g_nwN[], g_nwA[], g_nwF[];
ulong   g_nwId[];
bool    g_news_ok = false;
ulong   g_nw_said[];
color   SES_C[3] = {C'0,150,136', C'41,98,255', C'255,152,0'};
bool    g_push_fail = false;
int     g_mx = -1, g_my = -1;
int     g_bx0 = 0, g_by0 = 0;             // rubber band start (Shift + drag on the chart)
string  g_look_sig = "";
int     g_atr = INVALID_HANDLE, g_atr_tf = -1;

// ---------------- toolbar, tool groups and card
string  IT_ALL[NIT] = {"T0", "GLINE", "GFIB", "GSHAPE", "GPOS", "GVOL", "MKT", "MAG", "ALR", "LIST", "UNDO", "EYE", "TRASH", "RESET", "INV", "GEAR"};

// chart navigation (1.30)
bool    g_nav = true;                     // free chart move: Slot Draw drags and zooms the chart (off: MetaTrader moves it)
bool    g_halo = false;                   // glow on hover / selection and soft edges of lines and text
double  g_sb[];                           // a drawing being moved: its points as candles (0 = the last, < 0 the future)
double  g_p0raw = 0;                      // the price under the mouse where the move began (no magnet)
bool    g_said_wheel = false, g_said_nav = false;
bool    g_wheelzoom = true;               // the wheel zooms (else it scrolls)
int     g_rspace = 20;                    // empty space after the last candle, % of the chart
bool    g_pan = false, g_pan_v = false;   // dragging the chart; up / down too (manual price scale)
// inverted chart (1.50): Slot Draw hides MetaTrader's candles, price scale, grid and price lines and draws them upside down.
// The chart's own settings are kept in SD_I_<chart>_<k>. 1.70: drawing and editing work on it too.
// 1.60: menus (templates, colours, width, style), the quick bar over the selected drawing, templates by name
#define TPL_MAX 50                        // templates per tool
string  g_menu = "";                      // "TPL" templates, "QCLR" / "QFIL" / "QTXC" colours, "QW" width, "QST" line style
string  g_mby = "";                       // the button that opened it
int     g_mnx = 0, g_mny = 0, g_mnb = 0;  // under that button (left, top), or above it (its top)
int     g_mrx = 0, g_mry = 0, g_mrw = 0, g_mrh = 0;   // the menu this frame
int     g_mscroll = 0;                    // templates menu: the first row shown
bool    g_tsave = false;                  // templates menu: the name field is open
bool    g_mkeep = false;                  // the menu stays open after this click
int     g_tpend = -1;                     // a template for the next drawing (tool lists, Shift+1..9)
CDraw  *g_card_for = NULL;                // 1.70: the card is open for this drawing (closed by default: the quick bar's gear)
// 1.70: other programs' price objects on the inverted chart: hidden while it is on (their OBJPROP_TIMEFRAMES kept here and in
// MQL5/Files/SlotDraw/inv_hidden.txt, put back when it ends) and drawn upside down by Slot Draw
string  g_mh_nm[];
long    g_mh_tf[];
int     g_qbx = -1, g_qby = -1;           // 1.70: the quick bar where its grip left it (-1: above the drawing)
int     g_qbx0 = 0, g_qby0 = 0, g_qbw = 0, g_qbh = 0;   // the quick bar this frame
uint    g_qb_click = 0;                   // the grip's last click (a double click puts the bar back)
bool    g_inv = false;
int     g_psw = 0;                        // width of Slot Draw's own price scale (inverted chart), else 0
bool    g_cd = true;                      // 1.71: the candle countdown is shown (GV SD_CD)
string  g_cd_sig = "";                    // what it shows now: drawn again only when this changes
// 1.80: market hours
#define TZ_N 16
string  TZ_NM[TZ_N] = {"Server time", "This computer", "UTC", "Tehran", "Kabul", "Dubai", "Istanbul", "London", "Berlin · Paris",
                       "New York", "Chicago", "Los Angeles", "Tokyo", "Sydney", "India", "Hong Kong · Singapore"};
int     TZ_B[TZ_N] = {0, 0, 0, 210, 270, 240, 180, 0, 60, -300, -360, -480, 540, 600, 330, 480};   // standard offset, minutes
int     TZ_R[TZ_N] = {0, 0, 0, 0, 0, 0, 0, 2, 2, 1, 1, 1, 0, 3, 0, 0};        // daylight saving: 1 US, 2 Europe, 3 Australia
string  XC_NM[4] = {"Sydney", "Tokyo", "London", "New York"};             // the exchanges (official hours, local time)
int     XC_Z[4] = {13, 12, 7, 9};                                          // their time zone (TZ_*)
int     XC_A[4] = {600, 540, 480, 570}, XC_B[4] = {960, 930, 990, 960};    // open / close, minutes of the local day
color   XC_C[4] = {C'0,150,136', C'0,150,136', C'41,98,255', C'255,152,0'}; // the session colours (Asia, London, New York)
int     g_tz = 0;                         // the session panel's time zone: 0 server, 1 this computer, 2.. TZ_*
int     g_xcs = 12;                       // exchanges shown (bits: 1 Sydney, 2 Tokyo, 4 London, 8 New York)
bool    g_mx_ln = false;                  // their open / close lines on the chart
int     g_mk_cm = 0, g_mk_om = 0;         // alert minutes before the symbol's market closes / a shown exchange opens (0 off)
bool    g_mk_ok = false, g_mk_open = true; // the symbol's trading hours: given by the broker, open now
datetime g_mk_chg = 0, g_mk_at = 0;       // when that changes (server time; 0 = not within ten days), computed at
datetime g_mk_said = 0;                   // the close alerted last
string  g_hol[];                          // today's / tomorrow's holidays, lines for the panel
uint    g_hol_at = 0;
datetime g_xlT[];                         // exchange opens / closes for the chart lines
int     g_xlE[];
bool    g_xlO[];
int     g_fo_lines = 0;                   // other programs' price objects on the chart that are not inverted
double  g_iva = 0, g_ivb = 0;             // inverted chart: y = g_iva + g_ivb * price
ENUM_CHART_PROPERTY_INTEGER IV_P[12] = {CHART_COLOR_CHART_UP, CHART_COLOR_CHART_DOWN, CHART_COLOR_CANDLE_BULL, CHART_COLOR_CANDLE_BEAR,
                                        CHART_COLOR_CHART_LINE, CHART_SHOW_PRICE_SCALE, CHART_SHOW_GRID, CHART_SHOW_BID_LINE,
                                        CHART_SHOW_ASK_LINE, CHART_SHOW_LAST_LINE, CHART_SHOW_TRADE_LEVELS, CHART_FOREGROUND};
long    g_ivo[12];                        // their values before (read back from the global variables)
int     g_panx = 0, g_pany = 0;
long    g_pan_f0 = 0, g_pan_last = 0;
double  g_pan_max = 0, g_pan_min = 0;
int     g_theme = 0, g_acc = 3, g_lang = 0; // own look: auto / dark / light, accent, English / Persian
string  GR_ID[NGR] = {"GLINE", "GFIB", "GSHAPE", "GPOS", "GVOL"};
int     g_gcur[NGR] = {T_TREND, T_FIB, T_BOX, T_LONG, T_VP};   // the tool each group button shows
int     g_fly = -1;                       // the group whose list is open
string  g_items[];                        // the buttons in the user's order
int     g_bs = 34;                        // button size: 28, 34, 40
bool    g_vert = true;
int     g_tbx = 8, g_tby = 34;            // distance from the edges it is anchored to
bool    g_tbr = true, g_tbb = false;      // anchored to the right / bottom edge
int     g_tx = 0, g_ty = 0, g_tw = 0, g_th = 0;
bool    g_glass = true;
bool    g_cfree = false;                  // the card was moved by the user
int     g_cfx = 0, g_cfy = 0;
int     g_cx = 0, g_cy = 0, g_ch = 0;     // the card this frame
string  g_zdown = "";                     // the button or card part pressed
int     g_zpx = 0, g_zpy = 0;
bool    g_zmoved = false;
int     g_mode = 0;                       // 1 move the toolbar, 2 reorder a button, 3 move the card, 4 slider, 5 rubber band, 6-7 colour picker
int     g_offx = 0, g_offy = 0;
int     g_ins = -1;
uint    g_grip_at = 0;
int     g_slx = 0, g_slw = 1;             // the opacity slider this frame

// colour picker
string  g_pick = "";                      // "CLR", "FIL" or "DCL" while it is open
double  g_ph = 0, g_ps = 1, g_pv = 1;
int     g_svx = 0, g_svy = 0, g_svw = 1, g_svh = 1, g_hux = 0, g_huw = 1;
color   g_rc[];                           // recent colours

// tool styles and templates (all symbols)
CDraw  *g_def[T_LAST + 1];
int     g_tpT[];
string  g_tpS[];
bool    g_set_loaded = false;

// session volume profile
bool    g_svp = false;
bool    g_svs[3] = {true, true, true};
int     g_svd = 3, g_svr = 24, g_sva = 70;
bool    g_svpoc = true;
CDraw  *g_sv[];
uint    g_sv_at = 0;

// ---------------- look (its own theme, accent and language: gear menu)
color   U_TXT, U_DIM, U_ON, U_GL1, U_GL2, U_INK, U_FIELD, U_FEDGE;
double  A_CTRL, A_HOV, A_SHD;
bool    g_dark = true;
string  g_font = "Segoe UI", g_fontb = "Segoe UI Semibold";
int     g_fbw = FW_NORMAL;
color   g_pal[10] = {C'41,98,255', C'242,54,69', C'8,153,129', C'255,152,0', C'156,39,176', C'255,235,59', C'0,188,212',
                     C'120,123,134', C'255,255,255', C'19,23,34'};
color   g_gann[8] = {C'242,54,69', C'255,152,0', C'76,175,80', C'0,188,212', C'41,98,255', C'156,39,176', C'233,30,99', C'0,150,136'};

double GV(const string k, const double d) { return GlobalVariableCheck(k) ? GlobalVariableGet(k) : d; }

color Lerp(const color c1, const color c2, const double k)
  {
   uint ua = (uint)c1, ub = (uint)c2;
   double ra = ua & 0xFF, ga = (ua >> 8) & 0xFF, ba = (ua >> 16) & 0xFF;
   double rb = ub & 0xFF, gb = (ub >> 8) & 0xFF, bb = (ub >> 16) & 0xFF;
   int r = (int)MathRound(ra + (rb - ra) * k), g = (int)MathRound(ga + (gb - ga) * k), b = (int)MathRound(ba + (bb - ba) * k);
   return (color)(r | (g << 8) | (b << 16));
  }

double Lum(const color c)
  {
   uint u = (uint)c;
   return 0.299 * (u & 0xFF) + 0.587 * ((u >> 8) & 0xFF) + 0.114 * ((u >> 16) & 0xFF);
  }

// ---------------- colours: hue / saturation / brightness and #RRGGBB
void RgbToHsv(const color c, double &h, double &s, double &v)
  {
   uint u = (uint)c;
   double r = (u & 0xFF) / 255.0, g = ((u >> 8) & 0xFF) / 255.0, b = ((u >> 16) & 0xFF) / 255.0;
   double mx = MathMax(r, MathMax(g, b)), mn = MathMin(r, MathMin(g, b)), d = mx - mn;
   v = mx;
   s = mx > 0 ? d / mx : 0;
   h = 0;
   if(d > 1e-9)
     {
      if(mx == r) h = 60 * MathMod((g - b) / d, 6);
      else if(mx == g) h = 60 * ((b - r) / d + 2);
      else h = 60 * ((r - g) / d + 4);
     }
   if(h < 0) h += 360;
  }

color HsvToRgb(double h, const double s, const double v)
  {
   h = MathMod(h, 360);
   if(h < 0) h += 360;
   double c = v * s, x = c * (1 - MathAbs(MathMod(h / 60, 2) - 1)), m = v - c, r = 0, g = 0, b = 0;
   if(h < 60) { r = c; g = x; }
   else if(h < 120) { r = x; g = c; }
   else if(h < 180) { g = c; b = x; }
   else if(h < 240) { g = x; b = c; }
   else if(h < 300) { r = x; b = c; }
   else { r = c; b = x; }
   int R = (int)MathRound((r + m) * 255), G = (int)MathRound((g + m) * 255), B = (int)MathRound((b + m) * 255);
   return (color)(R | (G << 8) | (B << 16));
  }

string HexOf(const color c)
  {
   uint u = (uint)c;
   return StringFormat("#%02X%02X%02X", u & 0xFF, (u >> 8) & 0xFF, (u >> 16) & 0xFF);
  }

bool ParseHex(string s, color &c)
  {
   StringTrimLeft(s);
   StringTrimRight(s);
   StringReplace(s, "#", "");
   if(StringLen(s) != 6)
      return false;
   int v[6];
   for(int i = 0; i < 6; i++)
     {
      ushort ch = StringGetCharacter(s, i);
      if(ch >= '0' && ch <= '9') v[i] = ch - '0';
      else if(ch >= 'a' && ch <= 'f') v[i] = ch - 'a' + 10;
      else if(ch >= 'A' && ch <= 'F') v[i] = ch - 'A' + 10;
      else return false;
     }
   int r = v[0] * 16 + v[1], g = v[2] * 16 + v[3], b = v[4] * 16 + v[5];
   c = (color)(r | (g << 8) | (b << 16));
   return true;
  }

string LookSig()
  {
   return StringFormat("%d|%d|%d|%d", g_theme, (int)ChartGetInteger(0, CHART_COLOR_BACKGROUND), g_acc, g_lang);
  }

void Look()
  {
   color bg = (color)ChartGetInteger(0, CHART_COLOR_BACKGROUND);
   int th = g_theme;
   g_dark = th == 1 || (th == 0 && Lum(bg) < 128);
   if(g_dark)
     {
      U_GL1 = C'40,45,58'; U_GL2 = C'22,25,33'; U_TXT = C'238,241,246'; U_DIM = C'152,162,180'; U_INK = clrWhite;
      U_FIELD = C'14,17,24'; U_FEDGE = C'62,70,88'; A_CTRL = 0.07; A_HOV = 0.13; A_SHD = 0.42;
     }
   else
     {
      U_GL1 = C'255,255,255'; U_GL2 = C'238,242,248'; U_TXT = C'17,24,39'; U_DIM = C'84,95,113'; U_INK = C'15,23,42';
      U_FIELD = C'255,255,255'; U_FEDGE = C'198,205,217'; A_CTRL = 0.05; A_HOV = 0.09; A_SHD = 0.16;
     }
   color acc[5] = {C'59,130,246', C'20,184,166', C'139,92,246', C'249,115,22', C'202,138,4'};
   U_ON = acc[g_acc >= 0 && g_acc < 5 ? g_acc : 3];
   bool fa = g_lang == 1;
   if(fa != LgOn)
      LgClear();
   LgOn = fa;
   g_font = fa ? "Tahoma" : "Segoe UI";
   g_fontb = fa ? "Tahoma" : "Segoe UI Semibold";
   g_fbw = fa ? FW_BOLD : FW_NORMAL;
  }

// ---------------- text
string Rtl(const string s) { return LgOn && LgHasFa(s) ? ShortToString(0x202B) + s + ShortToString(0x202C) : s; }

int Tx(CSurf &s, const int x, const int y, const string txt, const color c, const int size, const bool bold, const int anchor,
       const bool tr = true, const double alpha = 1.0)
  {
   return s.Write(x, y, tr ? LangTr(txt) : txt, c, bold ? g_fontb : g_font, size, bold ? g_fbw : FW_NORMAL, anchor, alpha);
  }

int TW(const string txt, const int size, const bool bold, const bool tr = true)
  {
   int w = 0, h = 0;
   g_ui.Measure(tr ? LangTr(txt) : txt, bold ? g_fontb : g_font, size, bold ? g_fbw : FW_NORMAL, w, h);
   return w;
  }

// a text cut into lines that fit maxw pixels
int Wrap(const string txt, const int size, const int maxw, string &lines[], const bool tr = true)
  {
   string s = tr ? LangTrPlain(txt) : txt;
   string words[];
   int n = StringSplit(s, ' ', words);
   ArrayResize(lines, 0);
   string cur = "";
   for(int i = 0; i < n; i++)
     {
      if(words[i] == "")
         continue;
      string next = cur == "" ? words[i] : cur + " " + words[i];
      if(cur != "" && TW(Rtl(next), size, false, false) > maxw)
        {
         int k = ArraySize(lines);
         ArrayResize(lines, k + 1);
         lines[k] = cur;
         cur = words[i];
        }
      else
         cur = next;
     }
   if(cur != "")
     {
      int k = ArraySize(lines);
      ArrayResize(lines, k + 1);
      lines[k] = cur;
     }
   return ArraySize(lines);
  }

// ---------------- glass
void Glass(CSurf &s, const int x, const int y, const int w, const int h, const int rad, const bool lifted = false)
  {
   double a = g_glass ? 0.80 : 0.97;
   if(lifted)
      a -= 0.14;
   s.Shadow(x, y, w, h, rad, lifted ? 22 : 14, A_SHD * (lifted ? 1.15 : 1.0), lifted ? 9 : 4);
   s.RRect(x, y, w, h, rad, U_GL1, a + 0.03, U_GL2, a - 0.02);
   s.RRect(x + 1, y + 1, w - 2, MathMax(8.0, h * 0.42), rad - 1, clrWhite, g_dark ? 0.07 : 0.55, clrWhite, 0.0);   // the sheen
   s.RLine(x, y, w, h, rad, clrWhite, g_dark ? 0.26 : 0.95, g_dark ? 0.06 : 0.6, 1.0);                           // bright top edge
   if(!g_dark)
      s.RLine(x - 1, y - 1, w + 2, h + 2, rad + 1, C'15,23,42', 0.10, 0.14, 1.0);
  }

// a button under its icon or text: accent pill when on, glass when the mouse is over it
void BtnBg(CSurf &s, const int x, const int y, const int w, const int h, const bool on, const bool hov, const color acc,
           const int rad = 8, const bool ctrl = false)
  {
   if(on)
     {
      s.Shadow(x, y, w, h, rad, 9, 0.38, 2, acc);
      s.RRect(x, y, w, h, rad, Lerp(acc, clrWhite, 0.20), 1.0, acc, 1.0);
      s.RLine(x, y, w, h, rad, clrWhite, 0.40, 0.08, 1.0);
     }
   else if(hov)
     {
      s.RRect(x, y, w, h, rad, U_INK, A_HOV + 0.03, U_INK, A_HOV - 0.02);
      s.RLine(x, y, w, h, rad, clrWhite, g_dark ? 0.30 : 0.95, g_dark ? 0.05 : 0.5, 1.0);
     }
   else if(ctrl)
      s.RRect(x, y, w, h, rad, U_INK, A_CTRL);
  }

// ---------------- icons (drawn in a box of about 18 x 18 pixels times k)
void IL(CSurf &s, const double cx, const double cy, const double k, const double x1, const double y1, const double x2, const double y2,
        const color c, const double w = 1.7, const double a = 1.0)
  {
   s.Ln(cx + x1 * k, cy + y1 * k, cx + x2 * k, cy + y2 * k, c, w, 0, a);
  }

void IP(CSurf &s, const double cx, const double cy, const double k, const double &v[], const color c, const double w = 1.7, const double a = 1.0)
  {
   int n = ArraySize(v) / 2;
   for(int i = 1; i < n; i++)
      s.Ln(cx + v[2 * i - 2] * k, cy + v[2 * i - 1] * k, cx + v[2 * i] * k, cy + v[2 * i + 1] * k, c, w, 0, a);
  }

void IFill(CSurf &s, const double cx, const double cy, const double k, const double &v[], const color c, const double a = 1.0)
  {
   int n = ArraySize(v) / 2;
   double xs[], ys[];
   ArrayResize(xs, n);
   ArrayResize(ys, n);
   for(int i = 0; i < n; i++)
     {
      xs[i] = cx + v[2 * i] * k;
      ys[i] = cy + v[2 * i + 1] * k;
     }
   s.Poly(xs, ys, n, c, a);
  }

void EyeIcon(CSurf &s, const double cx, const double cy, const color c, const double k, const double a, const bool off)
  {
   double up[26], lo[26];
   for(int j = 0; j <= 12; j++)
     {
      double t = -1 + j / 6.0;
      up[2 * j] = 9 * t; up[2 * j + 1] = -5.4 * (1 - t * t);
      lo[2 * j] = 9 * t; lo[2 * j + 1] = 5.4 * (1 - t * t);
     }
   double al = off ? 0.55 : 1.0;
   IP(s, cx, cy, k, up, c, 1.6, a * al);
   IP(s, cx, cy, k, lo, c, 1.6, a * al);
   s.Ring(cx, cy, 2.7 * k, 1.6, c, a * al);
   s.Disc(cx, cy, 1.1 * k, c, a * al);
   if(off)
      IL(s, cx, cy, k, -7.5, 7.5, 7.5, -7.5, c, 1.8, a);
  }

void Icon(CSurf &s, const string id, const double cx, const double cy, const color c, const double k = 1.0, const double a = 1.0)
  {
   if(id == "T0")                     // cursor
     {
      double v[] = {-4.5, -8, -4.5, 6.5, -1.2, 3.3, 1.4, 8.6, 3.6, 7.6, 1.0, 2.4, 5.6, 2.4};
      IFill(s, cx, cy, k, v, c, a);
     }
   else if(id == "T1")                // trend line
     {
      IL(s, cx, cy, k, -5.3, 4.6, 5.3, -4.6, c, 1.7, a);
      s.Ring(cx - 7 * k, cy + 6 * k, 2.2 * k, 1.5, c, a);
      s.Ring(cx + 7 * k, cy - 6 * k, 2.2 * k, 1.5, c, a);
     }
   else if(id == "T2")                // horizontal line
     {
      IL(s, cx, cy, k, -9, 0, -2.8, 0, c, 1.7, a);
      IL(s, cx, cy, k, 2.8, 0, 9, 0, c, 1.7, a);
      s.Ring(cx, cy, 2.3 * k, 1.5, c, a);
     }
   else if(id == "T3")                // vertical line
     {
      IL(s, cx, cy, k, 0, -9, 0, -2.8, c, 1.7, a);
      IL(s, cx, cy, k, 0, 2.8, 0, 9, c, 1.7, a);
      s.Ring(cx, cy, 2.3 * k, 1.5, c, a);
     }
   else if(id == "T4")                // path
     {
      double v[] = {-8, 5, -3, -5, 2, 4, 8, -6};
      IP(s, cx, cy, k, v, c, 1.6, a);
      for(int i = 0; i < 4; i++)
         s.Disc(cx + v[2 * i] * k, cy + v[2 * i + 1] * k, 1.9 * k, c, a);
     }
   else if(id == "T5")                // rectangle
     {
      s.RRect(cx - 8 * k, cy - 6 * k, 16 * k + 1, 12 * k + 1, 2, c, 0.18 * a);
      s.RLine(cx - 8 * k, cy - 6 * k, 16 * k + 1, 12 * k + 1, 2, c, a, a, 1.6);
      s.Disc(cx - 8 * k + 0.5, cy - 6 * k + 0.5, 1.9 * k, c, a);
      s.Disc(cx + 8 * k + 0.5, cy + 6 * k + 0.5, 1.9 * k, c, a);
     }
   else if(id == "T6")                // text
     {
      IL(s, cx, cy, k, -6.5, -7, 6.5, -7, c, 2.0, a);
      IL(s, cx, cy, k, 0, -7, 0, 7.5, c, 2.0, a);
      IL(s, cx, cy, k, -2.8, 7.5, 2.8, 7.5, c, 1.6, a);
     }
   else if(id == "T7")                // brush: a marker and its stroke
     {
      double wv[14];
      for(int i = 0; i < 7; i++)
        {
         double x = -9 + i * 1.6;
         wv[2 * i] = x;
         wv[2 * i + 1] = 5.6 - 2.4 * MathSin((x + 9) / 9.6 * 2 * M_PI);
        }
      IP(s, cx, cy, k, wv, c, 1.6, a * 0.9);
      IL(s, cx, cy, k, 2.8, -0.8, 7.6, -5.6, c, 4.2, a);
      double tip[] = {0.2, 2.4, 1.2, -1.4, 4.0, 1.4};
      IFill(s, cx, cy, k, tip, c, a);
     }
   else if(id == "T8")                // Gann box
     {
      s.RLine(cx - 8 * k, cy - 8 * k, 16 * k + 1, 16 * k + 1, 1.5, c, a, a, 1.5);
      for(int i = 1; i < 3; i++)
        {
         double f = -8 + i * 16.0 / 3;
         IL(s, cx, cy, k, f, -8, f, 8, c, 1.0, a * 0.6);
         IL(s, cx, cy, k, -8, f, 8, f, c, 1.0, a * 0.6);
        }
      IL(s, cx, cy, k, -8, 8, 8, -8, c, 1.5, a);
     }
   else if(id == "T9")                // volume profile
     {
      IL(s, cx, cy, k, -8.5, -8.5, -8.5, 8.5, c, 1.5, a);
      double len[4] = {7, 15, 10, 4};
      double yy[4] = {-6, -2, 2, 6};
      for(int i = 0; i < 4; i++)
         s.RRect(cx - 6.5 * k, cy + (yy[i] - 1.4) * k, len[i] * k, 2.8 * k + 1, 1.2, c, a * (i == 1 ? 1.0 : 0.75));
     }
   else if(id == "T10")               // Fibonacci retracement
     {
      double yy[4] = {-7, -2.5, 2, 7};
      for(int i = 0; i < 4; i++)
         IL(s, cx, cy, k, -8.5, yy[i], 8.5, yy[i], c, 1.5, a * (i == 0 || i == 3 ? 1.0 : 0.7));
      IL(s, cx, cy, k, -6, 7, 6, -7, c, 1.1, a * 0.8);
      s.Disc(cx - 6 * k, cy + 7 * k, 1.8 * k, c, a);
      s.Disc(cx + 6 * k, cy - 7 * k, 1.8 * k, c, a);
     }
   else if(id == "T11")               // Fibonacci extension: A - B - C and levels
     {
      double v[] = {-9, 7, -5, -4, -2, 2};
      IP(s, cx, cy, k, v, c, 1.4, a * 0.85);
      for(int i = 0; i < 3; i++)
         s.Disc(cx + v[2 * i] * k, cy + v[2 * i + 1] * k, 1.7 * k, c, a);
      double yy[3] = {-7, -2, 3};
      for(int i = 0; i < 3; i++)
         IL(s, cx, cy, k, 1.5, yy[i], 9, yy[i], c, 1.5, a * (i == 0 ? 1.0 : 0.75));
     }
   else if(id == "T12")               // parallel channel
     {
      IL(s, cx, cy, k, -8.5, 3, 5.5, -7, c, 1.6, a);
      IL(s, cx, cy, k, -5.5, 7, 8.5, -3, c, 1.6, a);
      s.Ln(cx - 7 * k, cy + 5 * k, cx + 7 * k, cy - 5 * k, c, 1.0, 1, a * 0.7);
     }
   else if(id == "T13" || id == "T14")   // long / short position
     {
      bool lg = id == "T13";
      s.RRect(cx - 7.5 * k, cy + (lg ? -8 : 0) * k, 15 * k + 1, 8 * k, 1.5, c, a * 0.45);
      s.RLine(cx - 7.5 * k, cy - 8 * k, 15 * k + 1, 16 * k + 1, 1.5, c, a, a, 1.4);
      IL(s, cx, cy, k, -7.5, 0, 7.5, 0, c, 1.6, a);
      double ar[6];
      ar[0] = -2.6; ar[2] = 2.6; ar[4] = 0;
      ar[1] = lg ? -3.2 : 3.2; ar[3] = ar[1]; ar[5] = lg ? -6.6 : 6.6;
      IFill(s, cx, cy, k, ar, c, a);
     }
   else if(id == "MKT")               // auto: a session box and levels
     {
      s.RRect(cx - 8.5 * k, cy - 2 * k, 9 * k, 9 * k, 1.5, c, 0.3 * a);
      s.RLine(cx - 8.5 * k, cy - 2 * k, 9 * k, 9 * k, 1.5, c, a, a, 1.3);
      s.Ln(cx - 9 * k, cy - 7 * k, cx + 9 * k, cy - 7 * k, c, 1.4, 1, a);
      IL(s, cx, cy, k, 2.5, 2.5, 9, 2.5, c, 1.5, a);
      IL(s, cx, cy, k, 2.5, 7, 9, 7, c, 1.5, a * 0.7);
     }
   else if(id == "T16")               // horizontal ray: from a point to the right
     {
      s.Disc(cx - 7 * k, cy, 2.3 * k, c, a);
      IL(s, cx, cy, k, -7, 0, 9, 0, c, 1.7, a);
      IL(s, cx, cy, k, 5.5, -3, 9, 0, c, 1.5, a);
      IL(s, cx, cy, k, 5.5, 3, 9, 0, c, 1.5, a);
     }
   else if(id == "T17")               // ruler
     {
      double v[] = {-9, 3, 3, -9, 9, -3, -3, 9, -9, 3};
      IP(s, cx, cy, k, v, c, 1.5, a);
      for(int i = 1; i <= 4; i++)
        {
         double fx = -9 + i * 2.4, fy = 3 - i * 2.4;
         IL(s, cx, cy, k, fx, fy, fx + (i % 2 == 0 ? 2.6 : 1.6), fy + (i % 2 == 0 ? 2.6 : 1.6), c, 1.2, a);
        }
     }
   else if(id == "T15")               // anchored VWAP: an anchor and its curve
     {
      double v[18];
      for(int i = 0; i < 9; i++)
        {
         double x = -7 + i * 2.0;
         v[2 * i] = x;
         v[2 * i + 1] = 5 - 7.5 * (1 - MathExp(-(x + 7) / 5.0)) + 1.6 * MathSin(i * 1.3);
        }
      IP(s, cx, cy, k, v, c, 1.7, a);
      IL(s, cx, cy, k, -7, -8, -7, 8, c, 1.2, a * 0.6);
      s.Disc(cx - 7 * k, cy + 5 * k, 2.2 * k, c, a);
     }
   else if(id == "SVP")               // session volume profile: two small profiles
     {
      double l1[3] = {5, 8, 3}, l2[3] = {3, 7, 5};
      for(int i = 0; i < 3; i++)
        {
         s.RRect(cx - 8.5 * k, cy + (-6 + i * 4.5) * k, l1[i] * k, 2.6 * k + 1, 1, c, a);
         s.RRect(cx + 0.5 * k, cy + (-3 + i * 4.5) * k, l2[i] * k, 2.6 * k + 1, 1, c, a * 0.8);
        }
      IL(s, cx, cy, k, 0, -8.5, 0, 8.5, c, 1.0, a * 0.5);
     }
   else if(id == "LIST")              // drawings list
     {
      for(int i = 0; i < 3; i++)
        {
         s.Disc(cx - 6.5 * k, cy + (-5.5 + i * 5.5) * k, 1.5 * k, c, a);
         IL(s, cx, cy, k, -3, -5.5 + i * 5.5, 8, -5.5 + i * 5.5, c, 1.6, a);
        }
     }
   else if(id == "MAG")               // magnet
     {
      double v[26];
      v[0] = -6; v[1] = -7.5;
      for(int j = 0; j <= 10; j++)
        {
         double an = M_PI * j / 10.0;
         v[2 + 2 * j] = -6 * MathCos(an);
         v[3 + 2 * j] = 1 + 6 * MathSin(an);
        }
      v[24] = 6; v[25] = -7.5;
      IP(s, cx, cy, k, v, c, 3.0, a);
     }
   else if(id == "ALR")               // bell
     {
      double v[] = {-7, 4.5, -5.4, 2.6, -5.4, -1.4, -4.6, -4.3, -2.6, -6.3, 0, -7, 2.6, -6.3, 4.6, -4.3, 5.4, -1.4, 5.4, 2.6, 7, 4.5, -7, 4.5};
      IP(s, cx, cy, k, v, c, 1.6, a);
      IL(s, cx, cy, k, -1.8, 7.2, 1.8, 7.2, c, 1.8, a);
      s.Disc(cx, cy - 8 * k, 1.2 * k, c, a);
     }
   else if(id == "UNDO")              // arrow back
     {
      double v[26];
      v[0] = -7; v[1] = -3.5;
      for(int j = 0; j <= 10; j++)
        {
         double an = -M_PI / 2 + M_PI * j / 10.0;
         v[2 + 2 * j] = 2 + 4.75 * MathCos(an);
         v[3 + 2 * j] = 1.25 + 4.75 * MathSin(an);
        }
      v[24] = -3; v[25] = 6;
      IP(s, cx, cy, k, v, c, 1.7, a);
      IL(s, cx, cy, k, -7, -3.5, -3.4, -7.1, c, 1.7, a);
      IL(s, cx, cy, k, -7, -3.5, -3.4, 0.1, c, 1.7, a);
     }
   else if(id == "EYE")               // eye; struck through when the drawings are hidden
      EyeIcon(s, cx, cy, c, k, a, g_hidden);
   else if(id == "EYE1" || id == "EYE0")
      EyeIcon(s, cx, cy, c, k, a, id == "EYE0");
   else if(id == "TRASH")             // bin
     {
      IL(s, cx, cy, k, -7.5, -5, 7.5, -5, c, 1.7, a);
      double hd[] = {-2.6, -5, -2.2, -7.6, 2.2, -7.6, 2.6, -5};
      IP(s, cx, cy, k, hd, c, 1.5, a);
      double cn[] = {-5.6, -2.6, -4.7, 8, 4.7, 8, 5.6, -2.6};
      IP(s, cx, cy, k, cn, c, 1.7, a);
      IL(s, cx, cy, k, -1.7, -0.6, -1.5, 5.6, c, 1.3, a);
      IL(s, cx, cy, k, 1.7, -0.6, 1.5, 5.6, c, 1.3, a);
     }
   else if(id == "GEAR")              // settings
     {
      s.Ring(cx, cy, 5.2 * k, 1.9, c, a);
      s.Ring(cx, cy, 1.9 * k, 1.5, c, a);
      for(int i = 0; i < 8; i++)
        {
         double an = i * M_PI / 4;
         IL(s, cx, cy, k, 6.4 * MathCos(an), 6.4 * MathSin(an), 8.3 * MathCos(an), 8.3 * MathSin(an), c, 2.6, a);
        }
     }
   else if(id == "FOLD")              // chevron
     {
      double d = g_fold ? 1 : -1;
      if(g_vert)
        {
         IL(s, cx, cy, k, -5, -2.5 * d, 0, 2.5 * d, c, 1.8, a);
         IL(s, cx, cy, k, 0, 2.5 * d, 5, -2.5 * d, c, 1.8, a);
        }
      else
        {
         IL(s, cx, cy, k, -2.5 * d, -5, 2.5 * d, 0, c, 1.8, a);
         IL(s, cx, cy, k, 2.5 * d, 0, -2.5 * d, 5, c, 1.8, a);
        }
     }
   else if(id == "GRIP")              // six dots
     {
      for(int i = -1; i <= 1; i++)
         for(int j = 0; j < 2; j++)
           {
            double gx = g_vert ? i * 5.0 : (j - 0.5) * 5.0, gy = g_vert ? (j - 0.5) * 5.0 : i * 5.0;
            s.Disc(cx + gx, cy + gy, 1.4, c, a);
           }
     }
   else if(id == "LOCK" || id == "UNLOCK")
     {
      s.RRect(cx - 5.5 * k, cy - 0.5 * k, 11 * k + 1, 8 * k + 1, 2, c, a);
      double v[22];
      double lift = id == "UNLOCK" ? 2.5 : 0;
      for(int j = 0; j <= 10; j++)
        {
         double an = M_PI + M_PI * j / 10.0;
         v[2 * j] = 3.4 * MathCos(an);
         v[2 * j + 1] = -3.2 - lift + 3.4 * MathSin(an);
        }
      IP(s, cx, cy, k, v, c, 1.6, a);
      IL(s, cx, cy, k, -3.4, -3.2 - lift, -3.4, -0.5 - lift, c, 1.6, a);
      IL(s, cx, cy, k, 3.4, -3.2 - lift, 3.4, -0.5, c, 1.6, a);
     }
   else if(id == "COPY")
     {
      s.RLine(cx - 6.5 * k, cy - 6.5 * k, 9 * k + 1, 9 * k + 1, 2, c, a * 0.7, a * 0.7, 1.5);
      s.RLine(cx - 2.5 * k, cy - 2.5 * k, 9 * k + 1, 9 * k + 1, 2, c, a, a, 1.5);
     }
   else if(id == "RESET")
     {
      double v[34];
      for(int j = 0; j <= 16; j++)
        {
         double an = (-60 + 290.0 * j / 16) * M_PI / 180;
         v[2 * j] = 6.5 * MathCos(an);
         v[2 * j + 1] = 6.5 * MathSin(an);
        }
      IP(s, cx, cy, k, v, c, 1.7, a);
      double hx = v[0], hy = v[1];
      double ar[] = {0, 0, 0, 0, 0, 0};
      ar[0] = hx + 3.6; ar[1] = hy - 1.2; ar[2] = hx - 1.6; ar[3] = hy - 3.8; ar[4] = hx - 0.4; ar[5] = hy + 2.4;
      IFill(s, cx, cy, k, ar, c, a);
      s.Disc(cx, cy, 1.6 * k, c, a);
     }
   else if(id == "TPLI")                                   // templates: three tiles and a plus
     {
      s.RLine(cx - 6.5 * k, cy - 6.5 * k, 5 * k + 1, 5 * k + 1, 1.5, c, a, a, 1.4);
      s.RLine(cx + 1.5 * k, cy - 6.5 * k, 5 * k + 1, 5 * k + 1, 1.5, c, a, a, 1.4);
      s.RLine(cx - 6.5 * k, cy + 1.5 * k, 5 * k + 1, 5 * k + 1, 1.5, c, a, a, 1.4);
      IL(s, cx, cy, k, 4.2, 1.5, 4.2, 6.9, c, 1.5, a);
      IL(s, cx, cy, k, 1.5, 4.2, 6.9, 4.2, c, 1.5, a);
     }
   else if(id == "PEN")                                    // line colour
     {
      IL(s, cx, cy, k, -5.0, 4.0, 3.5, -4.5, c, 2.6, a);
      IL(s, cx, cy, k, -5.8, 4.8, -6.4, 6.0, c, 1.4, a);
     }
   else if(id == "BKT")                                    // fill colour
     {
      s.RRect(cx - 5.5 * k, cy - 5.5 * k, 11 * k, 11 * k, 2.5 * k, c, a * 0.35);
      s.RLine(cx - 5.5 * k, cy - 5.5 * k, 11 * k, 11 * k, 2.5 * k, c, a, a, 1.4);
     }
   else if(id == "INV")
     {
      IL(s, cx, cy, k, -7, 0, 7, 0, c, 1.4, a * 0.55);
      double up[] = {-5.8, -1.8, -0.6, -1.8, -3.2, -6.8};
      IFill(s, cx, cy, k, up, c, a);
      IL(s, cx, cy, k, 0.6, 1.8, 5.8, 1.8, c, 1.6, a);
      IL(s, cx, cy, k, 5.8, 1.8, 3.2, 6.8, c, 1.6, a);
      IL(s, cx, cy, k, 3.2, 6.8, 0.6, 1.8, c, 1.6, a);
     }
   else if(id == "NOW")
     {
      IL(s, cx, cy, k, -5.5, -5, -0.5, 0, c, 1.8, a);
      IL(s, cx, cy, k, -0.5, 0, -5.5, 5, c, 1.8, a);
      IL(s, cx, cy, k, 0.5, -5, 5.5, 0, c, 1.8, a);
      IL(s, cx, cy, k, 5.5, 0, 0.5, 5, c, 1.8, a);
     }
   else if(id == "CLOSE")
     {
      IL(s, cx, cy, k, -4.5, -4.5, 4.5, 4.5, c, 1.7, a);
      IL(s, cx, cy, k, -4.5, 4.5, 4.5, -4.5, c, 1.7, a);
     }
  }

// ---------------- canvas helpers (a time right of the last bar is placed by the bar width)
int ChartH() { return g_h > 0 ? g_h : (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0); }

// width of the chart without Slot Draw's own price scale (inverted chart)
int PlotW() { return g_w - g_psw; }

// where MetaTrader puts a time and price (other programs' objects are there, inverted chart or not)
bool XYRaw(const datetime t, const double p, int &x, int &y)
  {
   datetime last = iTime(_Symbol, _Period, 0);
   if(last <= 0 || t <= last)
      return ChartTimePriceToXY(0, 0, t, p, x, y);
   if(!ChartTimePriceToXY(0, 0, last, p, x, y))
      return false;
   int bw = 1 << (int)ChartGetInteger(0, CHART_SCALE);
   x += (int)MathRound((double)(t - last) / MathMax(1, PeriodSeconds()) * bw);
   return true;
  }

// where Slot Draw draws a time and price: upside down on the inverted chart
bool XY(const datetime t, const double p, int &x, int &y)
  {
   if(!XYRaw(t, p, x, y))
      return false;
   if(g_inv)
      y = ChartH() - 1 - y;
   return true;
  }

bool TP(const int x, const int y0, datetime &t, double &p)
  {
   int sub = 0, y = g_inv ? ChartH() - 1 - y0 : y0;
   bool ok = ChartXYToTimePrice(0, x, y, sub, t, p);
   if(ok && sub != 0)
      return false;
   if(!ok)
     {
      double mx = ChartGetDouble(0, CHART_PRICE_MAX, 0), mn = ChartGetDouble(0, CHART_PRICE_MIN, 0);
      int h = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
      if(h <= 0 || mx <= mn || y < 0 || y > h)
         return false;
      p = mx - (mx - mn) * y / h;
     }
   datetime last = iTime(_Symbol, _Period, 0);
   int lx, ly;
   if(last > 0 && ChartTimePriceToXY(0, 0, last, p, lx, ly) && x > lx)
     {
      int bw = 1 << (int)ChartGetInteger(0, CHART_SCALE);
      t = last + (datetime)(MathRound((double)(x - lx) / bw) * PeriodSeconds());
     }
   else if(!ok)
      return false;
   return true;
  }

datetime BarTime(const datetime t)
  {
   datetime last = iTime(_Symbol, _Period, 0);
   if(t >= last)
      return last;
   int sh = iBarShift(_Symbol, _Period, t, false);
   return sh < 0 ? t : iTime(_Symbol, _Period, sh);
  }

// ---------------- click zones of the toolbar and the cards
string ZId[], ZTip[];
int    ZX[], ZY[], ZW[], ZH[];
int    ZN = 0;

void ZAdd(const string id, const int x, const int y, const int w, const int h, const string tip)
  {
   if(ZN >= ArraySize(ZId))
     {
      int n = ZN + 32;
      ArrayResize(ZId, n); ArrayResize(ZTip, n); ArrayResize(ZX, n); ArrayResize(ZY, n); ArrayResize(ZW, n); ArrayResize(ZH, n);
     }
   ZId[ZN] = id; ZTip[ZN] = tip; ZX[ZN] = x; ZY[ZN] = y; ZW[ZN] = w; ZH[ZN] = h;
   ZN++;
  }

int ZIndex(const int mx, const int my)
  {
   for(int i = ZN - 1; i >= 0; i--)
      if(mx >= ZX[i] && mx < ZX[i] + ZW[i] && my >= ZY[i] && my < ZY[i] + ZH[i])
         return i;
   return -1;
  }

// ---------------- other programs' objects on the chart (lines you can drag, panels, buttons, fields): Slot Draw
// leaves the mouse to them, so their lines move alone and their panels get their clicks. Kept in a list, read again
// every 300 ms and when objects change.
int      FoK[];                                   // 0 horizontal line, 1 vertical line, 2 segment, 3 rectangle, 4 panel
double   FoP1[], FoP2[];
datetime FoT1[], FoT2[];
int      FoX[], FoY[], FoW[], FoH[];
int      FoN = 0;
uint     g_fo_at = 0;

void FoAdd(const int k, const double p1, const datetime t1, const double p2, const datetime t2, const int x, const int y, const int w, const int h)
  {
   if(FoN >= ArraySize(FoK))
     {
      int n = FoN + 32;
      ArrayResize(FoK, n); ArrayResize(FoP1, n); ArrayResize(FoP2, n); ArrayResize(FoT1, n); ArrayResize(FoT2, n);
      ArrayResize(FoX, n); ArrayResize(FoY, n); ArrayResize(FoW, n); ArrayResize(FoH, n);
     }
   FoK[FoN] = k; FoP1[FoN] = p1; FoT1[FoN] = t1; FoP2[FoN] = p2; FoT2[FoN] = t2;
   FoX[FoN] = x; FoY[FoN] = y; FoW[FoN] = w; FoH[FoN] = h;
   FoN++;
  }

void FoScan()
  {
   if(g_inv)
      MirHide();                                            // 1.70: drawn upside down by Slot Draw instead
   FoN = 0;
   g_fo_lines = 0;
   g_fo_at = GetTickCount();
   int n = ObjectsTotal(0, 0, -1);
   for(int i = 0; i < n; i++)
     {
      string nm = ObjectName(0, i, 0, -1);
      if(StringFind(nm, SD) == 0)
         continue;                                          // Slot Draw's own
      if(ObjectGetInteger(0, nm, OBJPROP_TIMEFRAMES) == OBJ_NO_PERIODS)
         continue;                                          // hidden
      ENUM_OBJECT ty = (ENUM_OBJECT)ObjectGetInteger(0, nm, OBJPROP_TYPE);
      if(ty == OBJ_BITMAP_LABEL || ty == OBJ_RECTANGLE_LABEL || ty == OBJ_BUTTON || ty == OBJ_EDIT)
        {
         int xd = (int)ObjectGetInteger(0, nm, OBJPROP_XDISTANCE), yd = (int)ObjectGetInteger(0, nm, OBJPROP_YDISTANCE);
         int w = (int)ObjectGetInteger(0, nm, OBJPROP_XSIZE), h = (int)ObjectGetInteger(0, nm, OBJPROP_YSIZE);
         long cr = ObjectGetInteger(0, nm, OBJPROP_CORNER);
         int x = (cr == CORNER_RIGHT_UPPER || cr == CORNER_RIGHT_LOWER) ? g_w - xd : xd;
         int y = (cr == CORNER_LEFT_LOWER || cr == CORNER_RIGHT_LOWER) ? g_h - yd : yd;
         int in = 0;
         if(ty == OBJ_BITMAP_LABEL)
           {
            long an = ObjectGetInteger(0, nm, OBJPROP_ANCHOR);
            if(an == ANCHOR_RIGHT_UPPER || an == ANCHOR_RIGHT || an == ANCHOR_RIGHT_LOWER) x -= w;
            else if(an == ANCHOR_UPPER || an == ANCHOR_CENTER || an == ANCHOR_LOWER) x -= w / 2;
            if(an == ANCHOR_LEFT_LOWER || an == ANCHOR_LOWER || an == ANCHOR_RIGHT_LOWER) y -= h;
            else if(an == ANCHOR_LEFT || an == ANCHOR_CENTER || an == ANCHOR_RIGHT) y -= h / 2;
            in = 10;                                        // a panel's soft shadow is not the panel
           }
         if(w - 2 * in > 0 && h - 2 * in > 0)
            FoAdd(4, 0, 0, 0, 0, x + in, y + in, w - 2 * in, h - 2 * in);
         continue;
        }
      if(ty != OBJ_LABEL && ty != OBJ_VLINE && ty != OBJ_EVENT && ty != OBJ_CHART)
         g_fo_lines++;                                      // at its real price: not upside down on the inverted chart
      if(ObjectGetInteger(0, nm, OBJPROP_SELECTABLE) == 0)
         continue;                                          // a line nobody can drag is no trouble
      double p1 = ObjectGetDouble(0, nm, OBJPROP_PRICE, 0), p2 = ObjectGetDouble(0, nm, OBJPROP_PRICE, 1);
      datetime t1 = (datetime)ObjectGetInteger(0, nm, OBJPROP_TIME, 0), t2 = (datetime)ObjectGetInteger(0, nm, OBJPROP_TIME, 1);
      if(ty == OBJ_HLINE)
         FoAdd(0, p1, 0, 0, 0, 0, 0, 0, 0);
      else if(ty == OBJ_VLINE)
         FoAdd(1, 0, t1, 0, 0, 0, 0, 0, 0);
      else if(ty == OBJ_TREND || ty == OBJ_ARROWED_LINE || ty == OBJ_TRENDBYANGLE)
         FoAdd(2, p1, t1, p2, t2, 0, 0, 0, 0);
      else if(ty == OBJ_RECTANGLE)
         FoAdd(3, p1, t1, p2, t2, 0, 0, 0, 0);
     }
  }

bool ForeignAt(const int mx, const int my)
  {
   datetime last = iTime(_Symbol, _Period, 0);
   for(int i = 0; i < FoN; i++)
     {
      int x1, y1, x2, y2;
      int k = FoK[i];
      if(k == 4)
        {
         if(mx >= FoX[i] && mx < FoX[i] + FoW[i] && my >= FoY[i] && my < FoY[i] + FoH[i])
            return true;
        }
      else if(k == 0)
        {
         if(XYRaw(last, FoP1[i], x1, y1) && MathAbs(my - y1) <= 6)
            return true;
        }
      else if(k == 1)
        {
         if(XYRaw(FoT1[i], 0, x1, y1) && MathAbs(mx - x1) <= 6)
            return true;
        }
      else if(XYRaw(FoT1[i], FoP1[i], x1, y1) && XYRaw(FoT2[i], FoP2[i], x2, y2))
        {
         if(k == 2 && SegDist(mx, my, x1, y1, x2, y2) <= 6)
            return true;
         if(k == 3 && (SegDist(mx, my, x1, y1, x2, y1) <= 6 || SegDist(mx, my, x2, y1, x2, y2) <= 6 ||
                       SegDist(mx, my, x2, y2, x1, y2) <= 6 || SegDist(mx, my, x1, y2, x1, y1) <= 6))
            return true;
        }
     }
   return false;
  }

void Need()
  {
   g_need_d = true;
   g_need_u = true;
  }

void FieldsReset() { ObjectsDeleteAll(0, SD + "ED_"); }

// ---------------- the layers: fills behind the candles, the drawings, the toolbar and cards on top
bool Layers()
  {
   int w = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS), h = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   if(w <= 0 || h <= 0)
      return false;
   if(!g_ok || ObjectFind(0, SD + "BACK") < 0 || ObjectFind(0, SD + "FRONT") < 0 || ObjectFind(0, SD + "UI") < 0 ||
      ObjectFind(0, SD + "CD") < 0)
     {
      g_back.Destroy();
      g_front.Destroy();
      g_cdc.Destroy();
      g_ui.Destroy();
      if(!g_back.CreateBitmapLabel(0, 0, SD + "BACK", 0, 0, w, h, COLOR_FORMAT_ARGB_NORMALIZE))
         return false;
      if(!g_front.CreateBitmapLabel(0, 0, SD + "FRONT", 0, 0, w, h, COLOR_FORMAT_ARGB_NORMALIZE))
         return false;
      if(!g_cdc.CreateBitmapLabel(0, 0, SD + "CD", 0, 0, 40, 18, COLOR_FORMAT_ARGB_NORMALIZE))   // 1.71: over the drawings, under the toolbar
         return false;
      if(!g_ui.CreateBitmapLabel(0, 0, SD + "UI", 0, 0, w, h, COLOR_FORMAT_ARGB_NORMALIZE))
         return false;
      ObjectSetInteger(0, SD + "BACK", OBJPROP_BACK, true);          // fills behind the candles
      ObjectSetInteger(0, SD + "FRONT", OBJPROP_BACK, false);
      ObjectSetInteger(0, SD + "CD", OBJPROP_BACK, false);
      ObjectSetInteger(0, SD + "UI", OBJPROP_BACK, false);
      string nm[4] = {"BACK", "FRONT", "CD", "UI"};
      for(int i = 0; i < 4; i++)
        {
         ObjectSetInteger(0, SD + nm[i], OBJPROP_SELECTABLE, false);
         ObjectSetInteger(0, SD + nm[i], OBJPROP_ZORDER, -1);  // other programs' objects first for clicks
         ObjectSetInteger(0, SD + nm[i], OBJPROP_HIDDEN, true);
         ObjectSetString(0, SD + nm[i], OBJPROP_TOOLTIP, "\n");
        }
      g_ok = true;
      g_w = w;
      g_h = h;
      g_cd_sig = "";
      FieldsReset();                                                 // the text fields go on top again
      Need();
     }
   else if(w != g_w || h != g_h)
     {
      g_back.Resize(w, h);
      g_front.Resize(w, h);
      g_ui.Resize(w, h);
      g_w = w;
      g_h = h;
      Need();
     }
   return true;
  }

// ---------------- selection (the primary drawing g_sel plus others marked ms)
int SelCount()
  {
   int c = 0;
   for(int i = 0; i < DCount(); i++)
      if(g_d[i].ms || i == g_sel)
         c++;
   return c;
  }

bool HasSel() { return g_sel >= 0 && g_sel < DCount(); }

bool IsTarget(const int i) { return g_d[i].ms || i == g_sel; }

// ---------------- the long / short tool: risk (an input, % of equity) and the lot it means
double RiskMoney() { return AccountInfoDouble(ACCOUNT_EQUITY) * MathMax(0.0, InpRiskPct) / 100.0; }

double LotFor(const double dist, const double money)
  {
   double tv = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE_LOSS), ts = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tv <= 0)
      tv = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   if(tv <= 0 || ts <= 0 || dist <= 0 || money <= 0)
      return 0;
   double lot = money / (dist / ts * tv);
   double st = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP), mn = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN), mx = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   if(st > 0)
      lot = MathFloor(lot / st + 1e-9) * st;
   if(mx > 0)
      lot = MathMin(lot, mx);
   return lot < mn ? 0 : lot;
  }

// the stop distance a new long / short starts with: k x ATR(14) of M15 (inputs)
double PosDist(const double price)
  {
   double k = InpAtrK > 0 ? InpAtrK : 1.5;
   if(g_atr == INVALID_HANDLE)
     {
      g_atr = iATR(_Symbol, PERIOD_M15, 14);
      g_atr_tf = 1;
     }
   double b[];
   double d = 0;
   if(g_atr != INVALID_HANDLE && CopyBuffer(g_atr, 0, 1, 1, b) == 1 && b[0] > 0)
      d = k * b[0];
   return d > 0 ? d : price * 0.002;
  }

string Money(const double v) { return DoubleToString(v, 2) + " " + AccountInfoString(ACCOUNT_CURRENCY); }

// a time span: "45m", "6h 15m", "3d 4h"
string Span(const long sec)
  {
   long m = sec / 60, h = m / 60, d = h / 24;
   if(d > 0)
      return StringFormat("%dd %dh", d, h % 24);
   if(h > 0)
      return StringFormat("%dh %02dm", h, m % 60);
   return StringFormat("%dm", m);
  }

string PosInfo(CDraw *d)
  {
   double risk = MathAbs(d.p[0] - d.p[1]), rr = risk > 0 ? MathAbs(d.p[2] - d.p[0]) / risk : 0;
   double money = RiskMoney(), lot = LotFor(risk, money);
   return "R:R " + DoubleToString(rr, 2) + "  ·  Risk " + DoubleToString(InpRiskPct, 2) + "% = " + Money(money) + "  ·  " +
          (lot > 0 ? DoubleToString(lot, 2) + " lot" : "below the minimum lot");
  }

// ---------------- the drawings
int Handles(CDraw *d, int &hx[], int &hy[])
  {
   int n = 0;
   ArrayResize(hx, 0);
   ArrayResize(hy, 0);
   if(d.type == T_BRUSH || d.type == T_TEXT)
      return 0;
   if(d.type == T_BOX || d.type == T_GANN)
     {
      int x0, y0, x1, y1;
      if(!XY(d.t[0], d.p[0], x0, y0) || !XY(d.t[1], d.p[1], x1, y1))
         return 0;
      int nh = d.type == T_BOX ? 6 : 4;                     // a box: also the middle of its left and right sides
      ArrayResize(hx, nh); ArrayResize(hy, nh);
      hx[0] = x0; hy[0] = y0; hx[1] = x1; hy[1] = y1; hx[2] = x0; hy[2] = y1; hx[3] = x1; hy[3] = y0;
      if(nh == 6)
        {
         hx[4] = x0; hy[4] = (y0 + y1) / 2;
         hx[5] = x1; hy[5] = (y0 + y1) / 2;
        }
      return nh;
     }
   if((d.type == T_LONG || d.type == T_SHORT) && d.N() >= 3)
     {
      int xl, ye, xr, ys, yt, k;
      if(!XY(d.t[0], d.p[0], xl, ye) || !XY(d.t[1], d.p[1], xr, ys) || !XY(d.t[1], d.p[2], k, yt))
         return 0;
      ArrayResize(hx, 4); ArrayResize(hy, 4);
      hx[0] = xl; hy[0] = ye; hx[1] = xl; hy[1] = ys; hx[2] = xl; hy[2] = yt; hx[3] = xr; hy[3] = ye;
      return 4;
     }
   for(int i = 0; i < d.N(); i++)
     {
      int x, y;
      if(!XY(d.t[i], d.p[i], x, y))
         continue;
      if(d.type == T_HLINE) x = g_w / 2;
      if(d.type == T_VLINE) y = g_h / 2;
      ArrayResize(hx, n + 1); ArrayResize(hy, n + 1);
      hx[n] = x; hy[n] = y;
      n++;
     }
   return n;
  }

// the two ends of a line through (ax, ay) and (bx, by), extended to the chart's edges when asked
void Extend(double &x1, double &y1, double &x2, double &y2, const bool el, const bool er)
  {
   if(x1 > x2 || (x1 == x2 && y1 > y2)) { double k = x1; x1 = x2; x2 = k; k = y1; y1 = y2; y2 = k; }
   double dx = x2 - x1, dy = y2 - y1, len = MathSqrt(dx * dx + dy * dy);
   if(len < 1e-6)
      return;
   double far = 4.0 * (g_w + g_h) / len, ax = x1, ay = y1, bx = x2, by = y2;
   if(el) { x1 = ax - dx * far; y1 = ay - dy * far; }
   if(er) { x2 = bx + dx * far; y2 = by + dy * far; }
  }

bool TrendEnds(CDraw *d, double &x1, double &y1, double &x2, double &y2)
  {
   int ax, ay, bx, by;
   if(!XY(d.t[0], d.p[0], ax, ay) || !XY(d.t[1], d.p[1], bx, by))
      return false;
   x1 = ax; y1 = ay; x2 = bx; y2 = by;
   Extend(x1, y1, x2, y2, d.extl, d.extr);
   return true;
  }

// a parallel channel: the base line A-B, the parallel line through C (its pixel offset), both maybe extended
bool ChanLines(CDraw *d, double &ax, double &ay, double &bx, double &by, double &off)
  {
   if(d.N() < 3)
      return false;
   int x0, y0, x1, y1, x2, y2;
   if(!XY(d.t[0], d.p[0], x0, y0) || !XY(d.t[1], d.p[1], x1, y1) || !XY(d.t[2], d.p[2], x2, y2))
      return false;
   double yab = x1 != x0 ? y0 + (double)(y1 - y0) * (x2 - x0) / (x1 - x0) : y0;
   off = y2 - yab;
   ax = x0; ay = y0; bx = x1; by = y1;
   Extend(ax, ay, bx, by, d.extl, d.extr);
   return true;
  }

// a price / time tag: a pill in the drawing's colour
void Tag(CSurf &s, const int x, const int y, const string txt, const color bg, const int anchor, const int size = 9)
  {
   int tw = 0, th = 0;
   s.Measure(txt, g_fontb, size, g_fbw, tw, th);
   int w = tw + (size < 9 ? 10 : 14), h = size < 9 ? 16 : 20, lx = x, ly = y, hz = anchor & 3, vt = anchor & 12;
   if(hz == AX_R) lx = x - w;
   else if(hz == AX_C) lx = x - w / 2;
   if(vt == AY_M) ly = y - h / 2;
   else if(vt == AY_B) ly = y - h;
   s.RRect(lx, ly, w, h, 6, Lerp(bg, clrWhite, 0.12), 1.0, bg, 1.0);
   s.Write(lx + w / 2, ly + h / 2, txt, Lum(bg) > 150 ? C'15,20,30' : clrWhite, g_fontb, size, g_fbw, AX_C | AY_M);
  }

// a price tag at the right edge, or left of the toolbar where the toolbar covers it
int TagX(const int y)
  {
   if(g_vert && g_tx + g_tw / 2 > PlotW() / 2 && y >= g_ty - 12 && y <= g_ty + g_th + 12)
      return g_tx - 6;
   return PlotW() - 4;
  }

string LvStr(const double v)
  {
   string s = DoubleToString(v, 3);
   while(StringLen(s) > 1 && StringFind(s, ".") >= 0 && (StringSubstr(s, StringLen(s) - 1) == "0" || StringSubstr(s, StringLen(s) - 1) == "."))
     {
      bool dot = StringSubstr(s, StringLen(s) - 1) == ".";
      s = StringSubstr(s, 0, StringLen(s) - 1);
      if(dot)
         break;
     }
   return s;
  }

void Edges(CDraw *d, const double x0, const double y0, const double x1, const double y1, const double w, const int st, const double a,
           const color c = clrNONE)
  {
   color k = c == clrNONE ? d.clr : c;
   g_front.Ln(x0, y0, x1, y0, k, w, st, a);
   g_front.Ln(x1, y0, x1, y1, k, w, st, a);
   g_front.Ln(x1, y1, x0, y1, k, w, st, a);
   g_front.Ln(x0, y1, x0, y0, k, w, st, a);
  }

// level lines of a Fibonacci drawing between x1 and x2: levels L, y of level 0 at yz, of level 1 at yo
void FibLevels(CDraw *d, const double &L[], const int n, const double x1, const double x2, const double yz, const double yo, const double w,
               const double glow, const double pz, const double po)
  {
   double fa = d.op / 100.0;
   int fx0 = (int)MathRound(MathMin(x1, x2)), fx1 = (int)MathRound(MathMax(x1, x2));
   if(d.gcol)
      for(int i = 0; i < n - 1; i++)
        {
         if((d.gmask & (1 << i)) != 0)
            continue;
         int ra = (int)MathRound(yz + (yo - yz) * L[i]), rb = (int)MathRound(yz + (yo - yz) * L[i + 1]);
         g_back.Box(fx0, MathMin(ra, rb), fx1, MathMax(ra, rb) - 1, g_gann[i % 8], fa);
        }
   if(glow > 0)
      Edges(d, x1, yz + (yo - yz) * L[0], x2, yz + (yo - yz) * L[n - 1], w + 6, 0, glow);
   double last = -1e9;
   for(int i = 0; i < n; i++)
     {
      double gy = yz + (yo - yz) * L[i];
      color lc = d.gcol ? g_gann[MathMin(i, n - 2) % 8] : d.clr;
      g_front.Ln(x1, gy, x2, gy, lc, w, d.style, 1.0);
      if(!d.glab || MathAbs(gy - last) < 13)
         continue;
      Tx(g_front, fx0 - 6, (int)MathRound(gy), LvStr(L[i]) + " (" + DoubleToString(pz + (po - pz) * L[i], _Digits) + ")", lc, 9, false, AX_R | AY_M, false);
      last = gy;
     }
  }

// the bars of a volume profile (a drawing, or one session of the session profile)
void VpBars(CDraw *d, const bool session, const double glow)
  {
   datetime ta = MathMin(d.t[0], d.t[1]), tb = MathMax(d.t[0], d.t[1]);
   int xa, ya, xb, yb;
   if(!XY(ta, d.vpok ? d.vplo : d.p[0], xa, ya) || !XY(tb, d.vpok ? d.vphi : d.p[1], xb, yb))
      return;
   if(xb < -20 || xa > g_w + 20)
      return;
   if(!session)
     {
      double ea = glow > 0 ? 0.85 : 0.45;
      g_front.Ln(xa, 0, xa, g_h - 1, U_DIM, 1, 1, ea);
      g_front.Ln(xb, 0, xb, g_h - 1, U_DIM, 1, 1, ea);
      if(!d.vpok)
        {
         Tx(g_front, xa + 6, 30, "Volume profile: loading history…", U_DIM, 9, false, AX_L | AY_T);
         return;
        }
     }
   if(!d.vpok)
      return;
   int rows = ArraySize(d.vpu);
   double mx = 0;
   for(int k = 0; k < rows; k++)
      mx = MathMax(mx, d.vpu[k] + d.vpd[k]);
   if(mx <= 0)
      return;
   double fa = d.op / 100.0;
   double maxw = session ? MathMax(20.0, (xb - xa) * 0.5) : MathMax(60.0, (xb - xa) * 0.35), step = (d.vphi - d.vplo) / rows;
   double a_in = MathMax(0.12, fa), a_out = MathMax(0.06, fa / 2);
   for(int k = 0; k < rows; k++)
     {
      int yt, yb2, xx;
      if(!XY(ta, d.vplo + (k + 1) * step, xx, yt) || !XY(ta, d.vplo + k * step, xx, yb2))
         continue;
      double vk = d.vpu[k] + d.vpd[k];
      int wv = (int)MathRound(maxw * vk / mx), wu = vk > 0 ? (int)MathRound(wv * d.vpu[k] / vk) : 0;
      double al = k >= d.vpvl && k <= d.vpvh ? a_in : a_out;
      if(wu > 0)
         g_back.Box(xa, yt + 1, xa + wu - 1, yb2 - 1, d.clr, al);
      if(wv > wu)
         g_back.Box(xa + wu, yt + 1, xa + wv - 1, yb2 - 1, d.dclr, al);
     }
   int xx, yp, yh, yl;
   if(d.vav && XY(ta, d.vplo + (d.vpvh + 1) * step, xx, yh))
      g_front.Ln(xa, yh, xb, yh, d.clr, 1, 2, session ? 0.7 : 1.0);
   if(d.vav && XY(ta, d.vplo + d.vpvl * step, xx, yl))
      g_front.Ln(xa, yl, xb, yl, d.clr, 1, 2, session ? 0.7 : 1.0);
   if(d.poc && XY(ta, d.vplo + (d.vppoc + 0.5) * step, xx, yp))
     {
      g_front.Ln(xa, yp, xb, yp, C'242,54,69', session ? 1.5 : 2.0, 0);
      if(!session)
         Tag(g_front, xb + 4, yp, "POC " + DoubleToString(d.vplo + (d.vppoc + 0.5) * step, _Digits), C'242,54,69', AX_L | AY_M);
     }
   if(session && d.text != "")
     {
      int yy;
      if(XY(ta, d.vphi, xx, yy))
         Tx(g_front, xa + 3, yy - 3, d.text, U_DIM, 8, true, AX_L | AY_B);
     }
  }

// ---------------- labels of lines and boxes (1.60): their place, colour, size, the price, along a slanted line
bool LabelPos(const int t) { return t == T_TREND || t == T_HLINE || t == T_VLINE || t == T_BOX || t == T_CHAN || t == T_RAY; }

color LabelClr(CDraw *d) { return d.tclr == clrNONE ? d.clr : d.tclr; }

string LabelStr(CDraw *d, const string price)
  {
   if(!d.lpx || price == "")
      return d.text;
   return d.text == "" ? price : d.text + "  " + price;
  }

// a label that sits on its line: the line stops under it (a patch of the chart's background, turned with the text)
void LabelGap(const double x, const double y, const int anchor, const int tw, const int th, const double ang)
  {
   int hz = anchor & 3, vt = anchor & 12;
   double ax = hz == AX_C ? tw / 2.0 : (hz == AX_R ? (double)tw : 0), ay = vt == AY_M ? th / 2.0 : (vt == AY_B ? (double)th : 0);
   double cs = MathCos(ang), sn = MathSin(ang), xs[4], ys[4], uu[4], vv[4];
   uu[0] = -ax - 4; uu[1] = tw - ax + 4; uu[2] = tw - ax + 4; uu[3] = -ax - 4;
   vv[0] = -ay; vv[1] = -ay; vv[2] = th - ay; vv[3] = th - ay;
   for(int i = 0; i < 4; i++)
     {
      xs[i] = x + uu[i] * cs - vv[i] * sn;
      ys[i] = y + uu[i] * sn + vv[i] * cs;
     }
   g_front.Poly(xs, ys, 4, (color)ChartGetInteger(0, CHART_COLOR_BACKGROUND), 1.0);
  }

// the label of a segment A-B on the screen: at its start, middle or end; above, on or below it; turned with it when asked.
// price: the text for "price" (a horizontal line), or "" to read the price where the label sits (a slanted line)
void LineLabel(CDraw *d, double ax, double ay, double bx, double by, string price, const bool turn)
  {
   if(bx < ax || (bx == ax && by < ay))
     {
      double k = ax; ax = bx; bx = k;
      k = ay; ay = by; by = k;
     }
   double dx = bx - ax, dy = by - ay, len = MathSqrt(dx * dx + dy * dy);
   if(len < 1)
     {
      dx = 1; dy = 0; len = 1;
     }
   double ux = dx / len, uy = dy / len, pad = 8;
   double at = d.lh == 0 ? pad : (d.lh == 1 ? len / 2 : len - pad);
   if(len < 2 * pad) at = len / 2;
   double px = ax + ux * at, py = ay + uy * at;
   if(d.lpx && price == "")
     {
      datetime t;
      double p;
      if(TP((int)MathRound(px), (int)MathRound(py), t, p))
         price = DoubleToString(p, _Digits);
     }
   string txt = LabelStr(d, price);
   if(txt == "")
      return;
   bool rot = turn && d.lrot == 1 && MathAbs(uy) > 0.01;
   double nx = rot ? uy : 0, ny = rot ? -ux : -1, gap = 4 + d.width / 2.0;   // (nx, ny): up from the line
   int hz = d.lh == 0 ? AX_L : (d.lh == 1 ? AX_C : AX_R), vt = AY_M;
   if(d.lv == 0) { px += nx * gap; py += ny * gap; vt = AY_B; }
   else if(d.lv == 2) { px -= nx * gap; py -= ny * gap; vt = AY_T; }
   double ang = rot ? MathArctan2(uy, ux) : 0;
   string f = d.lb ? g_fontb : g_font;
   int wg = d.lb ? g_fbw : FW_NORMAL;
   if(d.lv == 1)
     {
      int tw = 0, th = 0;
      g_front.Measure(txt, f, d.lfs, wg, tw, th);
      LabelGap(px, py, hz | vt, tw, th, ang);
     }
   g_front.WriteRot(px, py, txt, LabelClr(d), f, d.lfs, wg, ang, hz | vt);
  }

// the label of a vertical line: left of it, on it or right of it; at the top, middle or bottom
void VLabel(CDraw *d, const int x)
  {
   string txt = LabelStr(d, TimeToString(d.t[0], TIME_DATE | TIME_MINUTES));
   if(txt == "")
      return;
   int hz = d.lh == 0 ? AX_R : (d.lh == 1 ? AX_C : AX_L), vt = d.lv == 0 ? AY_T : (d.lv == 1 ? AY_M : AY_B);
   int px = d.lh == 0 ? x - 6 : (d.lh == 1 ? x : x + 6), py = d.lv == 0 ? 12 : (d.lv == 1 ? g_h / 2 : g_h - 32);
   string f = d.lb ? g_fontb : g_font;
   int wg = d.lb ? g_fbw : FW_NORMAL;
   if(d.lh == 1)
     {
      int tw = 0, th = 0;
      g_front.Measure(txt, f, d.lfs, wg, tw, th);
      LabelGap(px, py, hz | vt, tw, th, 0);
     }
   g_front.Write(px, py, txt, LabelClr(d), f, d.lfs, wg, hz | vt);
  }

// the label of a box: left, centre or right; top, middle or bottom, inside it (the price of that edge)
void BoxLabel(CDraw *d, const int x0, const int y0, const int x1, const int y1)
  {
   int xa = MathMin(x0, x1), xb = MathMax(x0, x1), ya = MathMin(y0, y1), yb = MathMax(y0, y1);
   double ptop = y0 <= y1 ? d.p[0] : d.p[1], pbot = y0 <= y1 ? d.p[1] : d.p[0];
   double pr = d.lv == 0 ? ptop : (d.lv == 2 ? pbot : (ptop + pbot) / 2);
   string txt = LabelStr(d, DoubleToString(pr, _Digits));
   if(txt == "")
      return;
   int hz = d.lh == 0 ? AX_L : (d.lh == 1 ? AX_C : AX_R), vt = d.lv == 0 ? AY_T : (d.lv == 1 ? AY_M : AY_B);
   int px = d.lh == 0 ? xa + 7 : (d.lh == 1 ? (xa + xb) / 2 : xb - 7), py = d.lv == 0 ? ya + 5 : (d.lv == 1 ? (ya + yb) / 2 : yb - 5);
   if(d.al != AL_OFF && d.lh == 2 && d.lv == 0)
      px -= 20;                                             // clear of the bell
   g_front.Write(px, py, txt, LabelClr(d), d.lb ? g_fontb : g_font, d.lfs, d.lb ? g_fbw : FW_NORMAL, hz | vt);
  }

void DrawOne(CDraw *d, const bool sel, const bool hov)
  {
   int n = d.N();
   double w = d.width, fa = d.op / 100.0;
   double glow = !g_halo ? 0.0 : (hov ? 0.20 : (sel ? 0.12 : 0.0));
   if(d.type == T_HLINE)
     {
      int x, y;
      if(!XY(d.t[0], d.p[0], x, y))
         return;
      if(glow > 0)
         g_front.Ln(0, y, g_w - 1, y, d.clr, w + 6, 0, glow);
      g_front.Ln(0, y, g_w - 1, y, d.clr, w, d.style);
      int tx = TagX(y);
      string ps = DoubleToString(d.p[0], _Digits);
      Tag(g_front, tx, y, ps, d.clr, AX_R | AY_M);
        {
         int pw = 0, ph = 0;
         g_front.Measure(ps, g_fontb, 9, g_fbw, pw, ph);
         LineLabel(d, 0, y, tx - pw - 22 - (d.al != AL_OFF ? 26 : 0), y, ps, false);
        }
      if(d.al != AL_OFF)
        {
         int tw = 0, th = 0;
         g_front.Measure(ps, g_fontb, 9, g_fbw, tw, th);
         Icon(g_front, "ALR", tx - tw - 28, y, d.armed ? d.clr : U_DIM, 0.75);
        }
     }
   else if(d.type == T_VLINE)
     {
      int x, y;
      if(!XY(d.t[0], d.p[0], x, y))
         return;
      if(glow > 0)
         g_front.Ln(x, 0, x, g_h - 1, d.clr, w + 6, 0, glow);
      g_front.Ln(x, 0, x, g_h - 1, d.clr, w, d.style);
      Tag(g_front, x, g_h - 4, TimeToString(d.t[0], TIME_DATE | TIME_MINUTES), d.clr, AX_C | AY_B);
      VLabel(d, x);
     }
   else if(d.type == T_TREND)
     {
      double x1, y1, x2, y2;
      if(!TrendEnds(d, x1, y1, x2, y2))
         return;
      if(glow > 0)
         g_front.Ln(x1, y1, x2, y2, d.clr, w + 6, 0, glow);
      g_front.Ln(x1, y1, x2, y2, d.clr, w, d.style);
      int ax, ay, bx, by;
      if((d.text != "" || d.lpx) && XY(d.t[0], d.p[0], ax, ay) && XY(d.t[1], d.p[1], bx, by))
         LineLabel(d, ax, ay, bx, by, "", true);
      if(d.al != AL_OFF && XY(d.t[1], d.p[1], bx, by))
         Icon(g_front, "ALR", bx + 13, by - 13, d.armed ? d.clr : U_DIM, 0.75);
     }
   else if(d.type == T_PATH || d.type == T_BRUSH)
     {
      double xs[], ys[];
      int m = 0;
      ArrayResize(xs, n);
      ArrayResize(ys, n);
      for(int i = 0; i < n; i++)
        {
         int x, y;
         if(!XY(d.t[i], d.p[i], x, y))
            continue;
         xs[m] = x;
         ys[m] = y;
         m++;
        }
      if(glow > 0)
         for(int i = 1; i < m; i++)
            g_front.Ln(xs[i - 1], ys[i - 1], xs[i], ys[i], d.clr, w + 6, 0, glow);
      for(int i = 1; i < m; i++)
         g_front.Ln(xs[i - 1], ys[i - 1], xs[i], ys[i], d.clr, w, d.type == T_BRUSH ? 0 : d.style);
     }
   else if(d.type == T_BOX)
     {
      int x0, y0, x1, y1;
      if(!XY(d.t[0], d.p[0], x0, y0) || !XY(d.t[1], d.p[1], x1, y1))
         return;
      g_back.Box(x0, y0, x1, y1, d.fill, fa);
      if(glow > 0)
         Edges(d, x0, y0, x1, y1, w + 6, 0, glow);
      Edges(d, x0, y0, x1, y1, w, d.style, 1.0);
      if(d.mid)
        {
         double ym = (y0 + y1) / 2.0;
         g_front.Ln(x0, ym, x1, ym, d.clr, MathMax(1.0, w - 1), 1, 0.9);
        }
      BoxLabel(d, x0, y0, x1, y1);
      if(d.al != AL_OFF)
         Icon(g_front, "ALR", MathMax(x0, x1) - 12, MathMin(y0, y1) + 12, d.armed ? d.clr : U_DIM, 0.75);
     }
   else if(d.type == T_TEXT)
     {
      int x, y;
      if(!XY(d.t[0], d.p[0], x, y))
         return;
      string s = d.text == "" ? "Text" : d.text;
      int tw = 0, th = 0;
      g_front.Measure(s, g_fontb, d.fs, g_fbw, tw, th);
      if(glow > 0)
         g_front.RRect(x - 9, y - th / 2 - 6, tw + 18, th + 12, 8, d.clr, glow * 0.6);
      if(fa > 0)
         g_front.RRect(x - 7, y - th / 2 - 4, tw + 14, th + 8, 6, d.fill, fa);
      g_front.Write(x, y, s, d.clr, g_fontb, d.fs, g_fbw, AX_L | AY_M);
     }
   else if(d.type == T_GANN)
     {
      int x0, y0, x1, y1;
      if(!XY(d.t[0], d.p[0], x0, y0) || !XY(d.t[1], d.p[1], x1, y1))
         return;
      double LP[], LT[];
      int np = GLevels(d.glp, LP), nt = GLevels(d.glt, LT);
      double xa = x0 + LT[0] * (x1 - x0), xb = x0 + LT[nt - 1] * (x1 - x0);
      double ya = y0 + LP[0] * (y1 - y0), yb = y0 + LP[np - 1] * (y1 - y0);
      int fx0 = (int)MathRound(MathMin(xa, xb)), fx1 = (int)MathRound(MathMax(xa, xb));
      if(d.gcol)
         for(int i = 0; i < np - 1; i++)
           {
            if((d.gmask & (1 << i)) != 0)
               continue;
            int ra = (int)MathRound(y0 + LP[i] * (y1 - y0)), rb = (int)MathRound(y0 + LP[i + 1] * (y1 - y0));
            g_back.Box(fx0, MathMin(ra, rb), fx1 - 1, MathMax(ra, rb) - 1, g_gann[i % 8], fa);
           }
      if(glow > 0)
         Edges(d, xa, ya, xb, yb, w + 6, 0, glow);
      for(int i = 0; i < nt; i++)
        {
         double gx = x0 + LT[i] * (x1 - x0);
         bool edge = MathAbs(LT[i]) < 1e-9 || MathAbs(LT[i] - 1) < 1e-9;
         g_front.Ln(gx, ya, gx, yb, d.clr, edge ? w : 1, edge ? 0 : d.style, edge ? 1.0 : 0.85);
        }
      for(int i = 0; i < np; i++)
        {
         double gy = y0 + LP[i] * (y1 - y0);
         bool edge = MathAbs(LP[i]) < 1e-9 || MathAbs(LP[i] - 1) < 1e-9;
         g_front.Ln(xa, gy, xb, gy, d.clr, edge ? w : 1, edge ? 0 : d.style, edge ? 1.0 : 0.85);
        }
      if(d.glab)
        {
         double last = -1e9;
         for(int i = 0; i < np; i++)
           {
            double gy = y0 + LP[i] * (y1 - y0);
            if(MathAbs(gy - last) < 13)
               continue;
            Tx(g_front, (int)MathMin(xa, xb) - 6, (int)MathRound(gy), LvStr(LP[i]), d.clr, 9, false, AX_R | AY_M, false);
            last = gy;
           }
         double lx = -1e9, lw = 0;
         int ly = (int)MathMax(ya, yb) + 5;
         for(int i = 0; i < nt; i++)
           {
            double gx = x0 + LT[i] * (x1 - x0);
            string s = LvStr(LT[i]);
            int tw = 0, th = 0;
            g_front.Measure(s, g_font, 9, FW_NORMAL, tw, th);
            if(MathAbs(gx - lx) < (tw + lw) / 2.0 + 5)
               continue;
            Tx(g_front, (int)MathRound(gx), ly, s, d.clr, 9, false, AX_C | AY_T, false);
            lx = gx;
            lw = tw;
           }
        }
     }
   else if(d.type == T_FIB)
     {
      int x0, y0, x1, y1;
      if(!XY(d.t[0], d.p[0], x0, y0) || !XY(d.t[1], d.p[1], x1, y1))
         return;
      double L[];
      int nl = GLevels(d.glp, L, FIB_DEF);
      double xa = MathMin(x0, x1), xb = MathMax(x0, x1);
      if(d.extl) xa = 0;
      if(d.extr) xb = g_w - 1;
      g_front.Ln(x0, y0, x1, y1, d.clr, 1, 1, 0.6);
      FibLevels(d, L, nl, xa, xb, y1, y0, w, glow, d.p[1], d.p[0]);   // level 0 at the second point, 1 at the first
     }
   else if(d.type == T_FIBX)
     {
      if(n < 3)
        {
         int ax, ay, bx, by;
         if(XY(d.t[0], d.p[0], ax, ay) && XY(d.t[1], d.p[1], bx, by))
            g_front.Ln(ax, ay, bx, by, d.clr, 1, 1, 0.7);
         return;
        }
      int ax, ay, bx, by, cx, cy;
      if(!XY(d.t[0], d.p[0], ax, ay) || !XY(d.t[1], d.p[1], bx, by) || !XY(d.t[2], d.p[2], cx, cy))
         return;
      g_front.Ln(ax, ay, bx, by, d.clr, 1, 1, 0.7);
      g_front.Ln(bx, by, cx, cy, d.clr, 1, 1, 0.7);
      double L[];
      int nl = GLevels(d.glp, L, FIBX_DEF);
      double xa = cx, xb = cx + MathMax(60.0, MathAbs(bx - ax));
      if(d.extr) xb = g_w - 1;
      FibLevels(d, L, nl, xa, xb, cy, cy + (by - ay), w, glow, d.p[2], d.p[2] + d.p[1] - d.p[0]);   // level L at C + (B - A) x L
     }
   else if(d.type == T_CHAN)
     {
      if(n < 3)
        {
         int ax, ay, bx, by;
         if(XY(d.t[0], d.p[0], ax, ay) && XY(d.t[1], d.p[1], bx, by))
            g_front.Ln(ax, ay, bx, by, d.clr, w, d.style);
         return;
        }
      double ax, ay, bx, by, off;
      if(!ChanLines(d, ax, ay, bx, by, off))
         return;
      if(fa > 0 && MathAbs(bx - ax) > 0.5)                  // the fill between the two lines, column by column
        {
         int c0 = (int)MathMax(0.0, MathCeil(ax)), c1 = (int)MathMin(g_w - 1.0, MathFloor(bx));
         for(int c = c0; c <= c1; c++)
           {
            double yy = ay + (by - ay) * (c - ax) / (bx - ax);
            int ya = (int)MathRound(MathMin(yy, yy + off)), yb = (int)MathRound(MathMax(yy, yy + off));
            g_back.Box(c, ya, c, yb, d.fill, fa);
           }
        }
      if(glow > 0)
        {
         g_front.Ln(ax, ay, bx, by, d.clr, w + 6, 0, glow);
         g_front.Ln(ax, ay + off, bx, by + off, d.clr, w + 6, 0, glow);
        }
      g_front.Ln(ax, ay, bx, by, d.clr, w, d.style);
      g_front.Ln(ax, ay + off, bx, by + off, d.clr, w, d.style);
      if(d.mid)
         g_front.Ln(ax, ay + off / 2, bx, by + off / 2, d.clr, MathMax(1.0, w - 1), 1, 0.85);
      int px, py, qx, qy;
      if((d.text != "" || d.lpx) && XY(d.t[0], d.p[0], px, py) && XY(d.t[1], d.p[1], qx, qy))
         LineLabel(d, px, py, qx, qy, "", true);
     }
   else if(d.type == T_LONG || d.type == T_SHORT)
     {
      if(n < 3)
         return;
      int xl, ye, xr, ys, yt, k;
      if(!XY(d.t[0], d.p[0], xl, ye) || !XY(d.t[1], d.p[1], xr, ys) || !XY(d.t[1], d.p[2], k, yt))
         return;
      int xa = MathMin(xl, xr), xb = MathMax(xl, xr);
      g_back.Box(xa, MathMin(ye, yt), xb, MathMax(ye, yt), d.fill, MathMax(0.08, fa));
      g_back.Box(xa, MathMin(ye, ys), xb, MathMax(ye, ys), d.dclr, MathMax(0.08, fa));
      if(glow > 0)
         Edges(d, xa, MathMin(ys, yt), xb, MathMax(ys, yt), 6, 0, glow);
      Edges(d, xa, ye, xb, yt, 1, 0, 0.55, d.fill);
      Edges(d, xa, ye, xb, ys, 1, 0, 0.55, d.dclr);
      g_front.Ln(xa, ye, xb, ye, d.clr, 1.5, 0);
      double e = d.p[0], risk = MathAbs(e - d.p[1]), gain = MathAbs(d.p[2] - e);
      int cx = (xa + xb) / 2;
      bool lg = d.type == T_LONG;
      string tg = LangTr("Target") + " " + DoubleToString(d.p[2], _Digits) + "  ·  " + DoubleToString(gain, _Digits) +
                  " (" + DoubleToString(e > 0 ? gain / e * 100 : 0, 2) + "%)  ·  " + DoubleToString(risk > 0 ? gain / risk : 0, 2) + "R";
      string sl = LangTr("Stop") + " " + DoubleToString(d.p[1], _Digits) + "  ·  " + DoubleToString(risk, _Digits) +
                  " (" + DoubleToString(e > 0 ? risk / e * 100 : 0, 2) + "%)";
      color gc = g_dark ? C'58,64,80' : C'92,100,116';
      if(sel || hov)
        {
         Tag(g_front, cx, lg ? yt - 4 : yt + 4, tg, d.fill, AX_C | (lg ? AY_B : AY_T));
         Tag(g_front, cx, lg ? ys + 4 : ys - 4, sl, d.dclr, AX_C | (lg ? AY_T : AY_B));
         Tag(g_front, cx, ye, LangTr(lg ? "Long" : "Short") + "  ·  " + LangTr(PosInfo(d)), gc, AX_C | AY_M);
        }
      else if(d.glab)
        {
         Tag(g_front, cx, lg ? yt - 3 : yt + 3, DoubleToString(d.p[2], _Digits), d.fill, AX_C | (lg ? AY_B : AY_T), 8);
         Tag(g_front, cx, lg ? ys + 3 : ys - 3, DoubleToString(d.p[1], _Digits), d.dclr, AX_C | (lg ? AY_T : AY_B), 8);
         Tag(g_front, cx, ye, "R:R " + DoubleToString(risk > 0 ? gain / risk : 0, 2), gc, AX_C | AY_M, 8);
        }
     }
   else if(d.type == T_RAY)
     {
      int x, y;
      if(!XY(d.t[0], d.p[0], x, y))
         return;
      if(glow > 0)
         g_front.Ln(x, y, g_w - 1, y, d.clr, w + 6, 0, glow);
      g_front.Ln(x, y, g_w - 1, y, d.clr, w, d.style);
      int tx = TagX(y);
      string ps = DoubleToString(d.p[0], _Digits);
      Tag(g_front, tx, y, ps, d.clr, AX_R | AY_M);
        {
         int pw = 0, ph = 0;
         g_front.Measure(ps, g_fontb, 9, g_fbw, pw, ph);
         LineLabel(d, x, y, MathMax(x + 40, tx - pw - 22 - (d.al != AL_OFF ? 26 : 0)), y, ps, false);
        }
      if(d.al != AL_OFF)
        {
         int tw = 0, th = 0;
         g_front.Measure(ps, g_fontb, 9, g_fbw, tw, th);
         Icon(g_front, "ALR", tx - tw - 28, y, d.armed ? d.clr : U_DIM, 0.75);
        }
     }
   else if(d.type == T_RULER)
     {
      int xa, ya, xb, yb;
      if(n < 2 || !XY(d.t[0], d.p[0], xa, ya) || !XY(d.t[1], d.p[1], xb, yb))
         return;
      bool up = d.p[1] >= d.p[0];
      color c = up ? d.clr : d.dclr;
      g_back.Box(xa, ya, xb, yb, c, 0.14);
      int mxp = (xa + xb) / 2, myp = (ya + yb) / 2;
      g_front.Ln(xa, myp, xb, myp, c, 1, 0, 0.9);
      g_front.Ln(mxp, ya, mxp, yb, c, 1, 0, 0.9);
      Icon(g_front, "NOW", xb + (xb >= xa ? -5 : 5), myp, c, 0.45);
      double diff = d.p[1] - d.p[0], pct = d.p[0] > 0 ? diff / d.p[0] * 100 : 0, atr = PosDist(d.p[0]) / MathMax(0.1, InpAtrK);
      double bars = MathAbs(BarIdx(d.t[1]) - BarIdx(d.t[0]));
      string l1 = (diff >= 0 ? "+" : "") + DoubleToString(diff, _Digits) + " (" + DoubleToString(pct, 2) + "%)  ·  " +
                  DoubleToString(MathAbs(diff) / _Point, 0) + " pts";
      string l2 = DoubleToString(bars, 0) + " " + LangTrPlain("bars") + "  ·  " + Span(MathAbs((long)d.t[1] - (long)d.t[0]));
      string l3 = DoubleToString(atr > 0 ? MathAbs(diff) / atr : 0, 2) + " ATR  ·  " + DoubleToString(atr > 0 ? MathAbs(diff) / (atr * InpAtrK) : 0, 2) + "R";
      int w1, w2, w3, th;
      g_front.Measure(l1, g_fontb, 9, g_fbw, w1, th);
      g_front.Measure(l2, g_font, 9, FW_NORMAL, w2, th);
      g_front.Measure(l3, g_font, 9, FW_NORMAL, w3, th);
      int bw = MathMax(w1, MathMax(w2, w3)) + 18, bh = 58;
      int bx = mxp - bw / 2, by = MathMax(ya, yb) + 8;
      if(by + bh > g_h - 4)
         by = MathMin(ya, yb) - 8 - bh;
      bx = MathMax(4, MathMin(g_w - bw - 4, bx));
      g_front.RRect(bx, by, bw, bh, 8, Lerp(c, clrWhite, 0.10), 0.95, c, 0.95);
      g_front.Write(bx + bw / 2, by + 11, l1, clrWhite, g_fontb, 9, g_fbw, AX_C | AY_M);
      g_front.Write(bx + bw / 2, by + 29, l2, clrWhite, g_font, 9, FW_NORMAL, AX_C | AY_M);
      g_front.Write(bx + bw / 2, by + 47, l3, clrWhite, g_font, 9, FW_NORMAL, AX_C | AY_M);
      if(d.pin)
         Icon(g_front, "LOCK", bx + bw - 10, by + 10, clrWhite, 0.5);
     }
   else if(d.type == T_AVWAP)
     {
      if(!d.avok)
         VwCompute(d);
      int m = ArraySize(d.avw);
      if(!d.avok || m == 0)
         return;
      d.p[0] = d.avw[0];                                   // the handle sits on the line
      long first = ChartGetInteger(0, CHART_FIRST_VISIBLE_BAR);
      datetime tv = iTime(_Symbol, _Period, (int)MathMax(0, first));
      int i0 = 0;
      while(i0 < m - 1 && d.avt[i0 + 1] < tv)
         i0++;
      int px = 0, py = 0, pu1 = 0, pd1 = 0, pu2 = 0, pd2 = 0;
      bool have = false;
      for(int i = i0; i < m; i++)
        {
         int x, y, y1u = 0, y1d = 0, y2u = 0, y2d = 0, xx;
         if(!XY(d.avt[i], d.avw[i], x, y))
            continue;
         if(d.bnd >= 1)
           {
            XY(d.avt[i], d.avw[i] + d.avs[i], xx, y1u);
            XY(d.avt[i], d.avw[i] - d.avs[i], xx, y1d);
           }
         if(d.bnd >= 2)
           {
            XY(d.avt[i], d.avw[i] + 2 * d.avs[i], xx, y2u);
            XY(d.avt[i], d.avw[i] - 2 * d.avs[i], xx, y2d);
           }
         if(have)
           {
            if(d.bnd >= 1)
              {
               if(fa > 0)
                  for(int c = px; c < x; c++)
                    {
                     double kk = x > px ? (double)(c - px) / (x - px) : 0;
                     g_back.Box(c, (int)MathRound(pu1 + (y1u - pu1) * kk), c, (int)MathRound(pd1 + (y1d - pd1) * kk), d.clr, fa * 0.6);
                    }
               g_front.Ln(px, pu1, x, y1u, d.clr, 1, 0, 0.6);
               g_front.Ln(px, pd1, x, y1d, d.clr, 1, 0, 0.6);
              }
            if(d.bnd >= 2)
              {
               g_front.Ln(px, pu2, x, y2u, d.clr, 1, 1, 0.5);
               g_front.Ln(px, pd2, x, y2d, d.clr, 1, 1, 0.5);
              }
            if(glow > 0)
               g_front.Ln(px, py, x, y, d.clr, w + 6, 0, glow);
            g_front.Ln(px, py, x, y, d.clr, w, d.style);
           }
         px = x; py = y; pu1 = y1u; pd1 = y1d; pu2 = y2u; pd2 = y2d;
         have = true;
         if(x > g_w + 20)
            break;
        }
      if(have && px <= g_w)
         Tag(g_front, MathMin(px + 6, TagX(py)), py, (d.text != "" ? d.text + "  " : "VWAP ") + DoubleToString(d.avw[m - 1], _Digits), d.clr,
             (px + 6 > TagX(py) ? AX_R : AX_L) | AY_M);
     }
   else if(d.type == T_VP)
     {
      if(!d.vpok || d.vpa != MathMin(d.t[0], d.t[1]) || d.vpb != MathMax(d.t[0], d.t[1]))
         VpCompute(d);
      VpBars(d, false, glow);
     }
   if(sel)
     {
      int hx[], hy[];
      int hn = Handles(d, hx, hy);
      bool prim = d == g_new || (HasSel() && d == g_d[g_sel]);
      for(int i = 0; i < hn; i++)
        {
         double r = prim && g_hover == g_sel && g_hhd == i ? 7.0 : (prim ? 5.5 : 4.0);
         g_front.Shadow(hx[i] - r, hy[i] - r, 2 * r, 2 * r, r, 5, 0.25, 1);
         g_front.Disc(hx[i], hy[i], r, clrWhite, 1.0);
         g_front.Ring(hx[i], hy[i], r - 0.8, 2.0, d.clr, 1.0);
        }
      if(d.type == T_BRUSH || d.type == T_TEXT)
        {
         int x, y;
         if(XY(d.t[0], d.p[0], x, y))
            g_front.Ring(x, y, 7, 1.6, d.clr, 1.0);
        }
     }
  }

// a glass tag with the price / time while a drawing is moved
void DragTip()
  {
   if(!g_drag || !g_moved || g_sel < 0 || g_sel >= DCount())
      return;
   CDraw *d = g_d[g_sel];
   string s = "";
   datetime t;
   double p;
   bool pos = d.type == T_LONG || d.type == T_SHORT;
   if(d.type == T_HLINE)
      s = DoubleToString(d.p[0], _Digits);
   else if(d.type == T_VLINE)
      s = TimeToString(d.t[0], TIME_DATE | TIME_MINUTES);
   else if(pos && g_dh >= 0)
     {
      double risk = MathAbs(d.p[0] - d.p[1]);
      s = (g_dh == 3 ? TimeToString(d.t[1], TIME_DATE | TIME_MINUTES) : DoubleToString(d.p[g_dh], _Digits)) +
          "  ·  R:R " + DoubleToString(risk > 0 ? MathAbs(d.p[2] - d.p[0]) / risk : 0, 2);
     }
   else if(g_dh >= 0 && g_dh < d.N() && d.type != T_BOX && d.type != T_GANN)
      s = DoubleToString(d.p[g_dh], _Digits) + "  ·  " + TimeToString(d.t[g_dh], TIME_DATE | TIME_MINUTES);
   else if(TP(g_mx, g_my, t, p))
      s = DoubleToString(p, _Digits) + "  ·  " + TimeToString(t, TIME_DATE | TIME_MINUTES);
   if(s == "")
      return;
   int tw = 0, th = 0;
   g_front.Measure(s, g_font, 9, FW_NORMAL, tw, th);
   int w = tw + 24, h = 28, x = g_mx + 18, y = g_my + 18;
   if(x + w > g_w - 4) x = g_mx - 18 - w;
   if(y + h > g_h - 4) y = g_my - 18 - h;
   Glass(g_front, x, y, w, h, 14, true);
   g_front.Write(x + w / 2, y + h / 2, s, U_TXT, g_font, 9, FW_NORMAL, AX_C | AY_M);
  }

// ---------------- hit testing: the drawing under the mouse (top first) and the handle (-1 = the body)
bool NearPoly(CDraw *d, const int mx, const int my, const double tol)
  {
   int px = 0, py = 0;
   bool have = false;
   for(int k = 0; k < d.N(); k++)
     {
      int x, y;
      if(!XY(d.t[k], d.p[k], x, y))
         continue;
      if(have && SegDist(mx, my, px, py, x, y) <= tol)
         return true;
      px = x; py = y; have = true;
     }
   return false;
  }

bool InRect(const int mx, const int my, const int x0, const int y0, const int x1, const int y1)
  {
   return mx >= MathMin(x0, x1) && mx <= MathMax(x0, x1) && my >= MathMin(y0, y1) && my <= MathMax(y0, y1);
  }

bool NearRect(const int mx, const int my, const int x0, const int y0, const int x1, const int y1)
  {
   return SegDist(mx, my, x0, y0, x1, y0) <= 5 || SegDist(mx, my, x1, y0, x1, y1) <= 5 ||
          SegDist(mx, my, x1, y1, x0, y1) <= 5 || SegDist(mx, my, x0, y1, x0, y0) <= 5;
  }

int HitTest(const int mx, const int my, int &handle)
  {
   handle = -1;
   if(g_hidden)
      return -1;
   if(g_sel >= 0 && g_sel < DCount() && Visible(g_d[g_sel]))
     {
      int hx[], hy[];
      int hn = Handles(g_d[g_sel], hx, hy);
      for(int i = 0; i < hn; i++)
         if(MathAbs(mx - hx[i]) <= 8 && MathAbs(my - hy[i]) <= 8)
           {
            handle = i;
            return g_sel;
           }
     }
   for(int i = DCount() - 1; i >= 0; i--)
     {
      CDraw *d = g_d[i];
      if(!Visible(d))
         continue;
      int x, y, x1, y1;
      bool hit = false, inside_ok = IsTarget(i);           // the inside of a box holds it only once it is selected
      if(d.type == T_HLINE)
         hit = XY(d.t[0], d.p[0], x, y) && MathAbs(my - y) <= 5;
      else if(d.type == T_VLINE)
         hit = XY(d.t[0], d.p[0], x, y) && MathAbs(mx - x) <= 5;
      else if(d.type == T_TREND)
        {
         double ax, ay, bx, by;
         hit = TrendEnds(d, ax, ay, bx, by) && SegDist(mx, my, ax, ay, bx, by) <= 5;
        }
      else if(d.type == T_PATH || d.type == T_BRUSH)
         hit = NearPoly(d, mx, my, 5 + d.width / 2);
      else if(d.type == T_BOX || d.type == T_GANN)
        {
         if(XY(d.t[0], d.p[0], x, y) && XY(d.t[1], d.p[1], x1, y1))
            hit = NearRect(mx, my, x, y, x1, y1) || (inside_ok && InRect(mx, my, x, y, x1, y1));
        }
      else if(d.type == T_FIB)
        {
         if(XY(d.t[0], d.p[0], x, y) && XY(d.t[1], d.p[1], x1, y1))
           {
            double L[];
            int nl = GLevels(d.glp, L, FIB_DEF);
            double xa = d.extl ? 0 : MathMin(x, x1), xb = d.extr ? g_w - 1 : MathMax(x, x1);
            hit = SegDist(mx, my, x, y, x1, y1) <= 5;
            for(int k = 0; k < nl && !hit; k++)
              {
               double gy = y1 + (y - y1) * L[k];
               hit = MathAbs(my - gy) <= 5 && mx >= xa - 4 && mx <= xb + 4;
              }
            if(!hit && inside_ok)
               hit = mx >= xa && mx <= xb && my >= MathMin(y1 + (y - y1) * L[0], y1 + (y - y1) * L[nl - 1]) &&
                     my <= MathMax(y1 + (y - y1) * L[0], y1 + (y - y1) * L[nl - 1]);
           }
        }
      else if(d.type == T_FIBX)
        {
         hit = NearPoly(d, mx, my, 5);
         int cx, cy, ax, ay, bx, by;
         if(!hit && d.N() >= 3 && XY(d.t[0], d.p[0], ax, ay) && XY(d.t[1], d.p[1], bx, by) && XY(d.t[2], d.p[2], cx, cy))
           {
            double L[];
            int nl = GLevels(d.glp, L, FIBX_DEF);
            double xe = d.extr ? g_w - 1 : cx + MathMax(60.0, MathAbs(bx - ax));
            for(int k = 0; k < nl && !hit; k++)
              {
               double gy = cy + (by - ay) * L[k];
               hit = MathAbs(my - gy) <= 5 && mx >= cx - 4 && mx <= xe + 4;
              }
            double ya = cy + (by - ay) * L[0], yb = cy + (by - ay) * L[nl - 1];
            if(!hit && inside_ok)
               hit = mx >= cx && mx <= xe && my >= MathMin(ya, yb) && my <= MathMax(ya, yb);
           }
        }
      else if(d.type == T_CHAN)
        {
         double ax, ay, bx, by, off;
         if(ChanLines(d, ax, ay, bx, by, off))
           {
            hit = SegDist(mx, my, ax, ay, bx, by) <= 5 || SegDist(mx, my, ax, ay + off, bx, by + off) <= 5;
            if(!hit && inside_ok && mx >= MathMin(ax, bx) && mx <= MathMax(ax, bx) && MathAbs(bx - ax) > 0.5)
              {
               double yy = ay + (by - ay) * (mx - ax) / (bx - ax);
               hit = my >= MathMin(yy, yy + off) && my <= MathMax(yy, yy + off);
              }
           }
        }
      else if(d.type == T_LONG || d.type == T_SHORT)
        {
         int xl, ye, xr, ys, yt, k;
         if(d.N() >= 3 && XY(d.t[0], d.p[0], xl, ye) && XY(d.t[1], d.p[1], xr, ys) && XY(d.t[1], d.p[2], k, yt))
            hit = NearRect(mx, my, xl, ys, xr, yt) || (MathAbs(my - ye) <= 5 && mx >= MathMin(xl, xr) && mx <= MathMax(xl, xr)) ||
                  (inside_ok && InRect(mx, my, xl, ys, xr, yt));
        }
      else if(d.type == T_AVWAP)
        {
         int m = ArraySize(d.avw), px = 0, py = 0;
         bool have = false;
         for(int k = 0; k < m && d.avok; k++)
           {
            if(!XY(d.avt[k], d.avw[k], x, y))
               continue;
            if(x < mx - 60)
              {
               px = x; py = y; have = true;
               continue;
              }
            if(have && SegDist(mx, my, px, py, x, y) <= 5)
              {
               hit = true;
               break;
              }
            px = x; py = y; have = true;
            if(x > mx + 60)
               break;
           }
        }
      else if(d.type == T_RAY)
         hit = XY(d.t[0], d.p[0], x, y) && MathAbs(my - y) <= 5 && mx >= x - 5;
      else if(d.type == T_RULER)
        {
         if(d.N() >= 2 && XY(d.t[0], d.p[0], x, y) && XY(d.t[1], d.p[1], x1, y1))
            hit = InRect(mx, my, x, y, x1, y1) || NearRect(mx, my, x, y, x1, y1);
        }
      else if(d.type == T_TEXT)
        {
         if(XY(d.t[0], d.p[0], x, y))
           {
            int tw = 0, th = 0;
            g_front.Measure(d.text == "" ? "Text" : d.text, g_fontb, d.fs, g_fbw, tw, th);
            hit = mx >= x - 7 && mx <= x + tw + 7 && my >= y - th / 2 - 4 && my <= y + th / 2 + 4;
           }
        }
      else if(d.type == T_VP)
        {
         if(XY(MathMin(d.t[0], d.t[1]), d.vpok ? d.vphi : d.p[0], x, y) && XY(MathMax(d.t[0], d.t[1]), d.vpok ? d.vplo : d.p[1], x1, y1))
           {
            double bars = MathMax(60.0, MathAbs(x1 - x) * 0.35);           // the profile's bars start at the left edge
            hit = (mx >= MathMin(x, x1) - 4 && mx <= MathMin(x, x1) + bars && my >= MathMin(y, y1) && my <= MathMax(y, y1)) ||
                  (inside_ok && InRect(mx, my, x, y, x1, y1));
           }
        }
      if(hit)
        {
         if(i == g_sel)
           {
            int hx[], hy[];
            int hn = Handles(d, hx, hy);
            for(int k = 0; k < hn; k++)
               if(MathAbs(mx - hx[k]) <= 8 && MathAbs(my - hy[k]) <= 8)
                  handle = k;
           }
         return i;
        }
     }
   return -1;
  }

// ---------------- tools and their groups
int ToolOf(const string id)
  {
   int n = StringLen(id);
   if(n < 2 || n > 3 || StringGetCharacter(id, 0) != 'T')
      return -1;
   for(int i = 1; i < n; i++)
     {
      ushort c = StringGetCharacter(id, i);
      if(c < '0' || c > '9')
         return -1;
     }
   return (int)StringToInteger(StringSubstr(id, 1));
  }

int GrTools(const int g, int &t[])
  {
   ArrayResize(t, 0);
   if(g == 0) { int a[7] = {T_TREND, T_HLINE, T_RAY, T_VLINE, T_PATH, T_CHAN, T_RULER}; ArrayCopy(t, a); }
   else if(g == 1) { int a[3] = {T_FIB, T_FIBX, T_GANN}; ArrayCopy(t, a); }
   else if(g == 2) { int a[3] = {T_BOX, T_TEXT, T_BRUSH}; ArrayCopy(t, a); }
   else if(g == 3) { int a[2] = {T_LONG, T_SHORT}; ArrayCopy(t, a); }
   else if(g == 4) { int a[2] = {T_VP, T_AVWAP}; ArrayCopy(t, a); }
   return ArraySize(t);
  }

int ToolGroup(const int tool)
  {
   for(int g = 0; g < NGR; g++)
     {
      int t[];
      int n = GrTools(g, t);
      for(int i = 0; i < n; i++)
         if(t[i] == tool)
            return g;
     }
   return -1;
  }

int GroupOf(const string id)
  {
   for(int g = 0; g < NGR; g++)
      if(GR_ID[g] == id)
         return g;
   return -1;
  }

// Shift + letter
int HotTool(const int k)
  {
   switch(k)
     {
      case 'T': return T_TREND;
      case 'H': return T_HLINE;
      case 'V': return T_VLINE;
      case 'P': return T_PATH;
      case 'C': return T_CHAN;
      case 'F': return T_FIB;
      case 'E': return T_FIBX;
      case 'G': return T_GANN;
      case 'R': return T_BOX;
      case 'X': return T_TEXT;
      case 'B': return T_BRUSH;
      case 'L': return T_LONG;
      case 'S': return T_SHORT;
      case 'U': return T_VP;
      case 'W': return T_AVWAP;
      case 'Y': return T_RAY;
      case 'M': return T_RULER;
     }
   return 0;
  }

string HotName(const int tool)
  {
   string ks = "THVPCFEGRXBLSUWYM";
   for(int i = 0; i < StringLen(ks); i++)
      if(HotTool(StringGetCharacter(ks, i)) == tool)
         return "Shift+" + StringSubstr(ks, i, 1);
   return "";
  }

string ToolHint(const int t)
  {
   if(t == T_PATH) return ": click the points, double-click to finish";
   if(t == T_BRUSH) return ": hold the mouse and draw";
   if(t == T_FIBX) return ": click A, B, then C";
   if(t == T_CHAN) return ": click two points, then the width";
   if(t == T_RULER) return ": drag from one point to another";
   return ": click on the chart";
  }

// ---------------- toolbar
string TbId[];
int    TbX[], TbY[], TbW[], TbH[];
int    TbN = 0;

void TbAdd(const string id, const int x, const int y, const int w, const int h)
  {
   if(TbN >= ArraySize(TbId))
     {
      int n = TbN + 8;
      ArrayResize(TbId, n); ArrayResize(TbX, n); ArrayResize(TbY, n); ArrayResize(TbW, n); ArrayResize(TbH, n);
     }
   TbId[TbN] = id; TbX[TbN] = x; TbY[TbN] = y; TbW[TbN] = w; TbH[TbN] = h;
   TbN++;
  }

int TbLen()
  {
   int n = g_fold ? 0 : ArraySize(g_items);
   return TPAD + TGRIP + g_bs + (n > 0 ? TSEP + n * g_bs + (n - 1) * TGAP : 0) + TPAD;
  }

int TbStart() { return TPAD + TGRIP + g_bs + TSEP; }

int ItemIndex(const string id)
  {
   for(int i = 0; i < ArraySize(g_items); i++)
      if(g_items[i] == id)
         return i;
   return -1;
  }

void TbLayout()
  {
   int n = g_fold ? 0 : ArraySize(g_items);
   int thick = g_bs + 2 * TPAD, len = TbLen();
   g_tw = g_vert ? thick : len;
   g_th = g_vert ? len : thick;
   int x = g_tbr ? PlotW() - g_tbx - g_tw : g_tbx;
   int y = g_tbb ? g_h - g_tby - g_th : g_tby;
   g_tx = MathMax(2, MathMin(PlotW() - g_tw - 2, x));
   g_ty = MathMax(2, MathMin(g_h - g_th - 2, y));
   TbN = 0;
   int px = g_tx + TPAD, py = g_ty + TPAD;
   TbAdd("GRIP", px, py, g_vert ? g_bs : TGRIP, g_vert ? TGRIP : g_bs);
   int along = TPAD + TGRIP;
   TbAdd("FOLD", g_vert ? px : g_tx + along, g_vert ? g_ty + along : py, g_bs, g_bs);
   along += g_bs + TSEP;
   // the buttons; one being dragged leaves a gap where it will go
   string list[];
   ArrayResize(list, n + 1);
   int m = 0;
   for(int i = 0; i < n; i++)
     {
      if(g_mode == 2 && g_items[i] == g_zdown)
         continue;
      list[m] = g_items[i];
      m++;
     }
   if(g_mode == 2 && n > 0)
     {
      int at = MathMax(0, MathMin(m, g_ins));
      for(int i = m; i > at; i--)
         list[i] = list[i - 1];
      list[at] = "";
      m++;
     }
   for(int i = 0; i < m; i++)
     {
      TbAdd(list[i], g_vert ? px : g_tx + along, g_vert ? g_ty + along : py, g_bs, g_bs);
      along += g_bs + TGAP;
     }
  }

int InsertAt(const int mx, const int my)
  {
   int n = ArraySize(g_items);
   double a = (g_vert ? my - g_ty : mx - g_tx) - TbStart();
   int i = (int)MathFloor((a + TGAP / 2.0) / (g_bs + TGAP));
   return MathMax(0, MathMin(n - 1, i));
  }

void MoveItem(const string id, const int at)
  {
   int k = ItemIndex(id), n = ArraySize(g_items);
   if(k < 0)
      return;
   for(int i = k; i < n - 1; i++)
      g_items[i] = g_items[i + 1];
   int p = MathMax(0, MathMin(n - 1, at));
   for(int i = n - 1; i > p; i--)
      g_items[i] = g_items[i - 1];
   g_items[p] = id;
  }

// keep the toolbar where it was put, measured from the nearest edges (so it stays there when the chart is resized)
void TbSetPos(int x, int y)
  {
   x = MathMax(2, MathMin(PlotW() - g_tw - 2, x));
   y = MathMax(2, MathMin(g_h - g_th - 2, y));
   g_tbr = x + g_tw / 2 > PlotW() / 2;
   g_tbx = g_tbr ? PlotW() - x - g_tw : x;
   g_tbb = y + g_th / 2 > g_h / 2;
   g_tby = g_tbb ? g_h - y - g_th : y;
  }

void TbPlace(const int i)
  {
   if(i == 0 || i == 1)
     {
      g_vert = true;
      g_tbr = i == 0;
      g_tbx = 8;
      g_tbb = false;
      g_tby = 34;
     }
   else
     {
      g_vert = false;
      g_tbr = false;
      g_tbx = MathMax(8, (g_w - TbLen()) / 2);
      g_tbb = i == 3;
      g_tby = 8;
     }
  }

void TbSave()
  {
   GlobalVariableSet("SD_VERT", g_vert ? 1 : 0);
   GlobalVariableSet("SD_BS", g_bs);
   GlobalVariableSet("SD_TBX", g_tbx);
   GlobalVariableSet("SD_TBY", g_tby);
   GlobalVariableSet("SD_TBR", g_tbr ? 1 : 0);
   GlobalVariableSet("SD_TBB", g_tbb ? 1 : 0);
   GlobalVariableSet("SD_GLASS", g_glass ? 1 : 0);
  }

void CardSave()
  {
   GlobalVariableSet("SD_CFREE", g_cfree ? 1 : 0);
   GlobalVariableSet("SD_CFX", g_cfx);
   GlobalVariableSet("SD_CFY", g_cfy);
  }

void TbLoad()
  {
   g_vert = GV("SD_VERT", 1) != 0;
   g_bs = (int)GV("SD_BS", 34);
   if(g_bs != 28 && g_bs != 34 && g_bs != 40)
      g_bs = 34;
   g_tbr = GV("SD_TBR", InpSide == SIDE_RIGHT ? 1 : 0) != 0;
   g_tbx = (int)GV("SD_TBX", 8);
   g_tby = (int)GV("SD_TBY", 34);
   g_tbb = GV("SD_TBB", 0) != 0;
   g_glass = GV("SD_GLASS", 1) != 0;
   g_cfree = GV("SD_CFREE", 0) != 0;
   g_cfx = (int)GV("SD_CFX", 0);
   g_cfy = (int)GV("SD_CFY", 0);
  }

string ItemTip(const string id)
  {
   int g = GroupOf(id);
   if(g >= 0)
      return TypeName(g_gcur[g]) + " (" + HotName(g_gcur[g]) + ")";
   if(id == "FOLD") return "Fold the toolbar";
   if(id == "T0") return "Cursor (Esc)";
   if(id == "MAG") return "Magnet: snap to open / high / low / close";
   if(id == "ALR") return "Alerts";
   if(id == "LIST") return "Drawings list";
   if(id == "MKT") return "Auto: levels, session boxes and panel, fair value gaps";
   if(id == "UNDO") return "Undo (Ctrl+Z)";
   if(id == "RESET") return "Reset chart: last candle, auto price scale, normal zoom (Shift+Q)";
   if(id == "INV") return "Invert chart: the price scale upside down, to check your bias (Shift+I)";
   if(id == "EYE") return "Hide / show drawings";
   if(id == "TRASH") return "Delete all drawings (click twice)";
   if(id == "GEAR") return "Toolbar settings";
   return "";
  }

bool ItemOn(const string id)
  {
   int g = GroupOf(id);
   if(g >= 0)
      return g_tool != 0 && ToolGroup(g_tool) == g;
   if(id == "T0") return g_tool == 0;
   if(id == "MAG") return g_magnet;
   if(id == "ALR") return g_panel == 1;
   if(id == "GEAR") return g_panel == 2;
   if(id == "LIST") return g_panel == 3;
   if(id == "MKT") return g_panel == 5;
   if(id == "EYE") return g_hidden;
   if(id == "INV") return g_inv;
   if(id == "TRASH") return GetTickCount() - g_trash_at < 3000;
   return false;
  }

void Toolbar()
  {
   TbLayout();
   Glass(g_ui, g_tx, g_ty, g_tw, g_th, 13, g_mode == 1);
   double k = g_bs / 34.0;
   for(int i = 0; i < TbN; i++)
     {
      string id = TbId[i];
      int x = TbX[i], y = TbY[i], w = TbW[i], h = TbH[i];
      if(id == "")
        {
         g_ui.RRect(x + 2, y + 2, w - 4, h - 4, 8, U_ON, 0.16);                // where the dragged button will go
         g_ui.RLine(x + 2, y + 2, w - 4, h - 4, 8, U_ON, 0.85, 0.85, 1.5);
         continue;
        }
      bool hov = g_uihover == id && g_mode == 0;
      if(id == "GRIP")
        {
         Icon(g_ui, "GRIP", x + (w - 1) / 2.0, y + (h - 1) / 2.0, hov || g_mode == 1 ? U_TXT : U_DIM, 1.0, 0.9);
         ZAdd(id, x, y, w, h, "Drag to move the toolbar · double-click to turn it");
         continue;
        }
      bool on = ItemOn(id);
      int g = GroupOf(id);
      color acc = id == "TRASH" ? C'242,54,69' : U_ON;
      bool chov = g >= 0 && g_uihover == "CHV" + IntegerToString(g);
      BtnBg(g_ui, x, y, w, h, on || (g >= 0 && g_fly == g), hov || chov, acc, 9);
      color ic = on ? clrWhite : (hov || chov ? U_TXT : U_DIM);
      Icon(g_ui, g >= 0 ? "T" + IntegerToString(g_gcur[g]) : id, x + (w - 1) / 2.0, y + (h - 1) / 2.0, ic, k);
      ZAdd(id, x, y, w, h, ItemTip(id));
      if(g >= 0)
        {
         // the corner opens the group's list
         double cxs[3], cys[3];
         cxs[0] = x + w - 4; cys[0] = y + h - 9;
         cxs[1] = x + w - 4; cys[1] = y + h - 4;
         cxs[2] = x + w - 9; cys[2] = y + h - 4;
         g_ui.Poly(cxs, cys, 3, chov ? U_ON : ic, chov ? 1.0 : 0.75);
         ZAdd("CHV" + IntegerToString(g), x + w - 13, y + h - 13, 13, 13, "More tools");
         if(g == 4 && g_svp)
            g_ui.Disc(x + w - 6, y + 6, 2.6, U_ON, 1.0);          // the session profile is on
        }
     }
   if(!g_fold)                                                               // a hairline after the fold button
     {
      int s = TPAD + TGRIP + g_bs + TSEP / 2;
      if(g_vert)
         g_ui.Ln(g_tx + 10, g_ty + s, g_tx + g_tw - 11, g_ty + s, U_INK, 1, 0, g_dark ? 0.14 : 0.12);
      else
         g_ui.Ln(g_tx + s, g_ty + 10, g_tx + s, g_ty + g_th - 11, U_INK, 1, 0, g_dark ? 0.14 : 0.12);
     }
   if(g_mode == 2)                                                           // the dragged button: a lifted glass tile
     {
      int gx = g_mx - g_bs / 2, gy = g_my - g_bs / 2;
      int g = GroupOf(g_zdown);
      Glass(g_ui, gx - 4, gy - 4, g_bs + 8, g_bs + 8, 12, true);
      BtnBg(g_ui, gx, gy, g_bs, g_bs, false, true, U_ON, 9);
      Icon(g_ui, g >= 0 ? "T" + IntegerToString(g_gcur[g]) : g_zdown, gx + (g_bs - 1) / 2.0, gy + (g_bs - 1) / 2.0, U_TXT, k);
     }
  }

// the list of a tool group, beside its button
void Flyout()
  {
   if(g_fly < 0)
      return;
   int bi = -1;
   for(int i = 0; i < TbN; i++)
      if(TbId[i] == GR_ID[g_fly])
         bi = i;
   if(bi < 0)
     {
      g_fly = -1;
      return;
     }
   int t[];
   int n = GrTools(g_fly, t);
   // the rows: each tool, then its templates (1.60), then the session profile switch
   int rk[], rv[], rows = 0, h = 12;
   for(int i = 0; i <= n; i++)
     {
      if(i == n && g_fly != 4)
         break;
      ArrayResize(rk, rows + 1); ArrayResize(rv, rows + 1);
      rk[rows] = i == n ? 2 : 0; rv[rows] = i == n ? 0 : t[i];
      rows++;
      h += 34;
      if(i == n)
         break;
      int idx[];
      int c = MathMin(9, TplList(t[i], idx));               // the first nine (Shift+1..9); all of them in the templates menu
      for(int j = 0; j < c; j++)
        {
         ArrayResize(rk, rows + 1); ArrayResize(rv, rows + 1);
         rk[rows] = 1; rv[rows] = idx[j];
         rows++;
         h += 26;
        }
     }
   int w = 250, rh = 34, x, y;
   if(g_vert)
     {
      x = g_tx + g_tw / 2 > g_w / 2 ? g_tx - 8 - w : g_tx + g_tw + 8;
      y = TbY[bi] - 6;
     }
   else
     {
      x = TbX[bi] - 6;
      y = g_ty + g_th / 2 < g_h / 2 ? g_ty + g_th + 8 : g_ty - 8 - h;
     }
   x = MathMax(4, MathMin(g_w - w - 4, x));
   y = MathMax(4, MathMin(g_h - h - 4, y));
   Glass(g_ui, x, y, w, h, 14);
   ZAdd("FLYBG", x, y, w, h, "");
   int ry = y + 6;
   for(int i = 0; i < rows; i++)
     {
      if(rk[i] == 1)                                        // a template: pick the tool with this look
        {
         int k = rv[i];
         string tid = "FLYP" + IntegerToString(k);
         bool ton = g_tool == g_tpT[k] && g_tpend == k, thov = g_uihover == tid;
         BtnBg(g_ui, x + 18, ry, w - 24, 24, ton, thov, U_ON, 7);
         g_ui.Disc(x + 32, ry + 11.5, 4.5, StyleClr(g_tpS[k]), 1.0);
         g_ui.Ring(x + 32, ry + 11.5, 4.5, 1.0, U_INK, 0.2);
         Tx(g_ui, x + 46, ry + 12, TplName(k), ton ? clrWhite : (thov ? U_TXT : U_DIM), 9, false, AX_L | AY_M, false);
         ZAdd(tid, x + 18, ry, w - 24, 24, "Draw it with this template");
         ry += 26;
         continue;
        }
      bool svp = rk[i] == 2;
      int tt = rv[i];
      string id = svp ? "FLYSVP" : "FLYT" + IntegerToString(tt);
      bool on = svp ? g_svp : g_tool == tt && g_tpend < 0;
      bool hov = g_uihover == id;
      BtnBg(g_ui, x + 6, ry, w - 12, rh - 2, on && !svp, hov, U_ON, 8);
      color c = on && !svp ? clrWhite : (hov ? U_TXT : U_DIM);
      Icon(g_ui, svp ? "SVP" : "T" + IntegerToString(tt), x + 26, ry + (rh - 3) / 2.0, c, 0.9);
      Tx(g_ui, x + 46, ry + rh / 2 - 1, svp ? "Session volume profile" : TypeName(tt), on && !svp ? clrWhite : U_TXT, 9, false, AX_L | AY_M);
      if(svp)
        {
         Tx(g_ui, x + w - 16, ry + rh / 2 - 1, g_svp ? "On" : "Off", g_svp ? U_ON : U_DIM, 9, true, AX_R | AY_M);
         ZAdd(id, x + 6, ry, w - 12, rh - 2, "Profiles of the Asia, London and New York sessions");
        }
      else
        {
         Tx(g_ui, x + w - 16, ry + rh / 2 - 1, HotName(tt), on ? clrWhite : U_DIM, 8, false, AX_R | AY_M, false);
         ZAdd(id, x + 6, ry, w - 12, rh - 2, "");
        }
      ry += rh;
     }
  }

void Toast(const string s)
  {
   g_toast = s;
   g_toast_at = GetTickCount();
   g_need_u = true;
  }

void ToastDraw()
  {
   if(g_toast == "" || GetTickCount() - g_toast_at >= 3500)
      return;
   int tw = TW(g_toast, 9, false) + 26, th = 30, x, y;
   if(g_vert)
     {
      bool right = g_tx + g_tw / 2 > g_w / 2;
      x = right ? g_tx - 10 - tw : g_tx + g_tw + 10;
      y = g_ch > 0 && !g_cfree ? g_cy + g_ch + 10 : g_ty;
     }
   else
     {
      bool below = g_ty + g_th / 2 < g_h / 2;
      x = g_tx + g_tw - tw;
      y = below ? g_ty + g_th + 10 : g_ty - 10 - th;
      if(g_ch > 0 && !g_cfree)
         y = below ? g_cy + g_ch + 10 : g_cy - 10 - th;
     }
   x = MathMax(4, MathMin(g_w - tw - 4, x));
   y = MathMax(4, MathMin(g_h - th - 4, y));
   Glass(g_ui, x, y, tw, th, 15);
   Tx(g_ui, x + 13, y + th / 2, g_toast, U_TXT, 9, false, AX_L | AY_M);
  }

// ---------------- the cards: measured first (g_pass 1 labels, 2 height), then drawn (g_pass 0)
int    g_pass = 0;
int    g_lw = 60;                                 // width of the label column
string g_eds[];                                   // text fields shown this frame

void CBtn(const string id, const int x, const int y, const int w, const int h, const string label, const bool on, const string tip,
          const color acc = clrNONE, const bool tr = true)
  {
   if(g_pass > 0)
      return;
   bool hov = g_uihover == id;
   BtnBg(g_ui, x, y, w, h, on, hov, acc == clrNONE ? U_ON : acc, 7, true);
   Tx(g_ui, x + w / 2, y + h / 2, label, on ? clrWhite : U_TXT, 9, on, AX_C | AY_M, tr);
   ZAdd(id, x, y, w, h, tip);
  }

void IBtn(const string id, const string icon, const int x, const int y, const int sz, const bool on, const string tip, const color warn = clrNONE)
  {
   if(g_pass > 0)
      return;
   bool hov = g_uihover == id;
   if(hov && warn != clrNONE && !on)
      g_ui.RRect(x, y, sz, sz, 7, warn, 0.18);
   else
      BtnBg(g_ui, x, y, sz, sz, on, hov, U_ON, 7);
   Icon(g_ui, icon, x + (sz - 1) / 2.0, y + (sz - 1) / 2.0, on ? clrWhite : (hov ? (warn != clrNONE ? warn : U_TXT) : U_DIM), sz < 24 ? 0.65 : 0.8);
   ZAdd(id, x, y, sz, sz, tip);
  }

void StyleBtn(const string id, const int x, const int y, const int w, const int h, const int st, const bool on)
  {
   if(g_pass > 0)
      return;
   bool hov = g_uihover == id;
   BtnBg(g_ui, x, y, w, h, on, hov, U_ON, 7, true);
   g_ui.Ln(x + 6, y + (h - 1) / 2.0, x + w - 7, y + (h - 1) / 2.0, on ? clrWhite : U_TXT, 1.6, st, 1.0);
   string tips[3] = {"Solid", "Dashed", "Dotted"};
   ZAdd(id, x, y, w, h, tips[st]);
  }

bool InPal(const color c)
  {
   for(int i = 0; i < 10; i++)
      if(g_pal[i] == c)
         return true;
   return false;
  }

// 10 colours and a rainbow button for any colour (the picker opens under the row)
void Swatches(const string pre, const int x, const int y, const int r, const color sel)
  {
   if(g_pass > 0)
      return;
   double step = (r - x) / 11.0, rad = MathMin(8.0, step / 2.0 - 2.5);
   for(int i = 0; i < 11; i++)
     {
      string id = pre + (i < 10 ? IntegerToString(i) : "X");
      double cx = x + step * i + step / 2.0, cy = y + 11;
      bool hov = g_uihover == id;
      if(i < 10)
        {
         bool on = sel == g_pal[i];
         if(on)
            g_ui.Ring(cx, cy, rad + 2.8, 1.6, U_TXT, 0.95);
         else if(hov)
            g_ui.Ring(cx, cy, rad + 2.8, 1.6, U_DIM, 0.6);
         g_ui.Disc(cx, cy, rad, g_pal[i], 1.0);
         g_ui.Ring(cx, cy, rad, 1.0, U_INK, 0.16);                          // white and black show on any card
         ZAdd(id, (int)(cx - step / 2), y, (int)step, 22, "");
        }
      else
        {
         bool open = g_pick == pre, custom = !InPal(sel);
         if(open || custom)
            g_ui.Ring(cx, cy, rad + 2.8, 1.6, U_TXT, open ? 0.95 : 0.6);
         else if(hov)
            g_ui.Ring(cx, cy, rad + 2.8, 1.6, U_DIM, 0.6);
         int X0 = (int)MathFloor(cx - rad - 1), X1 = (int)MathCeil(cx + rad + 1);
         for(int py = (int)MathFloor(cy - rad - 1); py <= (int)MathCeil(cy + rad + 1); py++)
            for(int px = X0; px <= X1; px++)
              {
               double dx = px - cx, dy = py - cy, dd = MathSqrt(dx * dx + dy * dy);
               double cov = MathMin(1.0, rad + 0.5 - dd);
               if(cov <= 0 || dd < rad - 3.4)
                  continue;
               g_ui.MixC(px, py, HsvToRgb(MathArctan2(dy, dx) * 180 / M_PI + 180, 0.85, 1.0), cov);
              }
         if(custom)
            g_ui.Disc(cx, cy, rad - 4, sel, 1.0);
         else
           {
            g_ui.Ln(cx - 2.5, cy, cx + 2.5, cy, U_TXT, 1.4);
            g_ui.Ln(cx, cy - 2.5, cx, cy + 2.5, U_TXT, 1.4);
           }
         ZAdd(id, (int)(cx - step / 2), y, (int)step, 22, "Any colour");
        }
     }
  }

// the colour picker: brightness / saturation square, hue bar, #RRGGBB and recent colours; returns its height
int Picker(const int x, const int y, const int r, const color cur)
  {
   int w = r - x, h = 84, y2 = y + h + 9, y3 = y2 + 12 + 10;
   if(g_pass == 0)
     {
      g_svx = x; g_svy = y; g_svw = w; g_svh = h;
      double cx = x + (w - 1) / 2.0, cy = y + (h - 1) / 2.0;
      for(int py = y; py < y + h; py++)
         for(int px = x; px < x + w; px++)
           {
            double cov = MathMin(1.0, 0.5 - g_ui.RSd(px, py, cx, cy, w / 2.0, h / 2.0, 7));
            if(cov <= 0)
               continue;
            g_ui.MixC(px, py, HsvToRgb(g_ph, (double)(px - x) / (w - 1), 1.0 - (double)(py - y) / (h - 1)), cov);
           }
      double kx = x + g_ps * (w - 1), ky = y + (1 - g_pv) * (h - 1);
      g_ui.Ring(kx, ky, 6, 2.2, clrWhite, 1.0);
      g_ui.Ring(kx, ky, 7.6, 1.0, C'15,23,42', 0.35);
      ZAdd("PK_SV", x, y, w, h, "");
      g_hux = x;
      g_huw = w;
      double hy = y2 + 5.5;
      for(int py = y2; py < y2 + 12; py++)
         for(int px = x; px < x + w; px++)
           {
            double cov = MathMin(1.0, 0.5 - g_ui.RSd(px, py, x + (w - 1) / 2.0, hy, w / 2.0, 6, 6));
            if(cov > 0)
               g_ui.MixC(px, py, HsvToRgb(360.0 * (px - x) / (w - 1), 1, 1), cov);
           }
      double hx = x + g_ph / 360.0 * (w - 1);
      g_ui.Shadow(hx - 7, hy - 7, 14, 14, 7, 5, 0.3, 1);
      g_ui.Disc(hx, hy, 7, clrWhite, 1.0);
      g_ui.Disc(hx, hy, 4, HsvToRgb(g_ph, 1, 1), 1.0);
      ZAdd("PK_H", x - 4, y2 - 5, w + 8, 22, "");
     }
   Field("HEX", x, y3, 92, 26, HexOf(cur), "Colour as #RRGGBB, then Enter", true);
   if(g_pass == 0)
      for(int i = 0; i < ArraySize(g_rc) && x + 108 + i * 24 + 10 <= r; i++)
        {
         string id = "RC" + IntegerToString(i);
         double cx = x + 112 + i * 24, cy = y3 + 13;
         if(g_uihover == id)
            g_ui.Ring(cx, cy, 10.5, 1.4, U_DIM, 0.7);
         g_ui.Disc(cx, cy, 8, g_rc[i], 1.0);
         g_ui.Ring(cx, cy, 8, 1.0, U_INK, 0.16);
         ZAdd(id, (int)cx - 11, (int)cy - 11, 22, 22, "Recent colour");
        }
   return y3 + 26 + 8 - y;
  }

void Slider(const string id, const int x, const int y, const int r, const int value)
  {
   if(g_pass > 0)
      return;
   int tx = x + 8, tw = MathMax(20, r - x - 58);
   g_slx = tx;
   g_slw = tw;
   double cy = y + 10.5;
   g_ui.RRect(tx, cy - 2, tw, 4, 2, U_INK, g_dark ? 0.16 : 0.12);
   int fw = (int)MathRound(tw * value / 100.0);
   if(fw > 0)
      g_ui.RRect(tx, cy - 2, fw, 4, 2, U_ON, 1.0);
   double kx = tx + tw * value / 100.0;
   bool hov = g_uihover == id || g_mode == 4;
   double kr = hov ? 8.5 : 8.0;
   g_ui.Shadow(kx - kr, cy - kr, 2 * kr, 2 * kr, kr, 6, 0.30, 1.5);
   g_ui.Disc(kx, cy, kr, clrWhite, 1.0);
   g_ui.Ring(kx, cy, kr, 1.0, C'15,23,42', 0.12);
   if(hov)
      g_ui.Disc(kx, cy, 3, U_ON, 1.0);
   Tx(g_ui, r, y + 11, IntegerToString(value) + "%", U_TXT, 9, true, AX_R | AY_M, false);
   ZAdd(id, tx - 10, y - 2, tw + 20, 26, "Drag to set the opacity");
  }

void Toggle(const string id, const int x, const int y, const bool on, const string tip)
  {
   if(g_pass > 0)
      return;
   int w = 36, h = 20;
   bool hov = g_uihover == id;
   if(on)
      g_ui.RRect(x, y + 1, w, h, h / 2.0, Lerp(U_ON, clrWhite, 0.15), 1.0, U_ON, 1.0);
   else
      g_ui.RRect(x, y + 1, w, h, h / 2.0, U_INK, hov ? A_HOV + 0.08 : A_HOV + 0.04);
   double kx = on ? x + w - h / 2.0 - 0.5 : x + h / 2.0 - 0.5, ky = y + 1 + (h - 1) / 2.0;
   g_ui.Shadow(kx - 8, ky - 8, 16, 16, 8, 5, 0.28, 1);
   g_ui.Disc(kx, ky, 8, clrWhite, 1.0);
   ZAdd(id, x - 2, y - 1, w + 4, h + 4, tip);
  }

// a text field (an edit box on top of the card); live: shows the value again unless you are typing in it
void Field(const string key, const int x, const int y, const int w, const int h, const string value, const string tip, const bool live = false)
  {
   if(g_pass > 0)
      return;
   string n = SD + "ED_" + key;
   g_ui.RRect(x, y, w, h, 7, U_FIELD, 1.0);
   g_ui.RLine(x, y, w, h, 7, U_FEDGE, 1.0, 1.0, 1.0);
   if(ObjectFind(0, n) < 0)
     {
      ObjectCreate(0, n, OBJ_EDIT, 0, 0, 0);
      ObjectSetString(0, n, OBJPROP_TEXT, value);
     }
   else if(live && !g_editing && ObjectGetString(0, n, OBJPROP_TEXT) != value)
      ObjectSetString(0, n, OBJPROP_TEXT, value);
   ObjectSetInteger(0, n, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, n, OBJPROP_XDISTANCE, x + 7);
   ObjectSetInteger(0, n, OBJPROP_YDISTANCE, y + 4);
   ObjectSetInteger(0, n, OBJPROP_XSIZE, w - 14);
   ObjectSetInteger(0, n, OBJPROP_YSIZE, h - 8);
   ObjectSetString(0, n, OBJPROP_FONT, g_font);
   ObjectSetInteger(0, n, OBJPROP_FONTSIZE, 9);
   ObjectSetInteger(0, n, OBJPROP_COLOR, U_TXT);
   ObjectSetInteger(0, n, OBJPROP_BGCOLOR, U_FIELD);
   ObjectSetInteger(0, n, OBJPROP_BORDER_COLOR, U_FIELD);
   ObjectSetInteger(0, n, OBJPROP_ALIGN, LgOn ? ALIGN_RIGHT : ALIGN_LEFT);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
   ObjectSetString(0, n, OBJPROP_TOOLTIP, LangTrPlain(tip));
   int k = ArraySize(g_eds);
   ArrayResize(g_eds, k + 1);
   g_eds[k] = n;
  }

// fields not shown this frame go away
void FieldSweep()
  {
   for(int i = ObjectsTotal(0, 0, OBJ_EDIT) - 1; i >= 0; i--)
     {
      string n = ObjectName(0, i, 0, OBJ_EDIT);
      if(StringFind(n, SD + "ED_") != 0)
         continue;
      bool keep = false;
      for(int k = 0; k < ArraySize(g_eds); k++)
         if(g_eds[k] == n) { keep = true; break; }
      if(!keep)
         ObjectDelete(0, n);
     }
  }

void Lbl(const int x, const int y, const string s)
  {
   if(g_pass == 1)
      g_lw = MathMax(g_lw, TW(s, 9, false));
   if(g_pass > 0)
      return;
   Tx(g_ui, x, y + 11, s, U_DIM, 9, false, AX_L | AY_M);
  }

// a note cut to the card's width; returns its height
int Note(const int x, const int y, const int r, const string s, const color c, const bool tr = true)
  {
   string ln[];
   int n = Wrap(s, 9, r - x, ln, tr);
   if(g_pass == 0)
      for(int i = 0; i < n; i++)
         Tx(g_ui, LgOn ? r : x, y + 9 + i * 17, Rtl(ln[i]), c, 9, false, (LgOn ? AX_R : AX_L) | AY_M, false);
   return n * 17;
  }

void Hairline(const int x, const int y, const int r)
  {
   if(g_pass == 0)
      g_ui.Ln(x, y, r, y, U_INK, 1, 0, g_dark ? 0.12 : 0.10);
  }

// the header of a card: drag it to move the card
void Head(const int x0, const int y0, const int x, const int y, const string title, const bool tr = true, const int maxw = 0)
  {
   if(g_pass > 0)
      return;
   ZAdd("CHEAD", x0, y0, PW, 44, "Drag to move this card");
   int fs = 11;
   while(maxw > 0 && fs > 8 && TW(title, fs, true, tr) > maxw)
      fs--;                                                 // a long name: smaller, clear of the buttons
   Tx(g_ui, x, y + 13, title, U_TXT, fs, true, AX_L | AY_M, tr);
  }

// tabs of the drawing card: a segmented control
void Tabs(const int x, const int y, const int r, const string &names[], const int &ids[], const int n, const int cur, const string pre = "CT")
  {
   if(g_pass > 0)
      return;
   g_ui.RRect(x, y, r - x, 26, 9, U_INK, A_CTRL + 0.03);
   int sw = (r - x - 4) / n;
   for(int i = 0; i < n; i++)
     {
      string id = pre + IntegerToString(ids[i]);
      int sx = x + 2 + i * sw;
      bool on = ids[i] == cur, hov = g_uihover == id;
      if(on)
        {
         g_ui.Shadow(sx, y + 2, sw, 22, 7, 5, 0.18, 1);
         g_ui.RRect(sx, y + 2, sw, 22, 7, g_dark ? C'70,78,96' : clrWhite, 1.0);
        }
      else if(hov)
         g_ui.RRect(sx, y + 2, sw, 22, 7, U_INK, A_HOV);
      Tx(g_ui, sx + sw / 2, y + 13, names[i], on ? U_TXT : U_DIM, 9, on, AX_C | AY_M);
      ZAdd(id, sx, y + 2, sw, 22, "");
     }
  }

// timeframes a drawing shows on
int TfChips(const int x, const int y, const int r, const int mask)
  {
   string tn[9] = {"M1", "M5", "M15", "M30", "H1", "H4", "D1", "W1", "MN"};
   int bw = (r - x - 16) / 5;
   for(int i = 0; i < 9; i++)
     {
      int row = i / 5, col = i % 5;
      bool cur = i == TfBucket();
      CBtn("TF" + IntegerToString(i), x + col * (bw + 4), y + row * 28, bw, 22, tn[i] + (cur ? " •" : ""), (mask & (1 << i)) != 0,
           "Show on this timeframe", clrNONE, false);
     }
   int bw2 = (r - x - 4) / 2;
   CBtn("TFA", x, y + 56, bw2, 22, "All", mask == TF_ALL, "Every timeframe");
   CBtn("TFH", x + bw2 + 4, y + 56, bw2, 22, "Only this one", mask == (1 << TfBucket()), "Only the timeframe of this chart");
   return 86;
  }

int TplCount(const int t)
  {
   int c = 0;
   for(int k = 0; k < ArraySize(g_tpT); k++)
      if(g_tpT[k] == t)
         c++;
   return c;
  }

color StyleClr(const string s)
  {
   int a = StringFind(s, "clr=");
   if(a < 0)
      return clrGray;
   int b = StringFind(s, "|", a);
   return (color)StringToInteger(b < 0 ? StringSubstr(s, a + 4) : StringSubstr(s, a + 4, b - a - 4));
  }

void TplChip(const int k, const int j, const int x, const int y, const int w)
  {
   if(g_pass > 0)
      return;
   string id = "TPL" + IntegerToString(k), xid = "TPX" + IntegerToString(k);
   bool hov = g_uihover == id || g_uihover == xid;
   color c = StyleClr(g_tpS[k]);
   BtnBg(g_ui, x, y, w, w, false, hov, U_ON, 8, true);
   g_ui.Disc(x + (w - 1) / 2.0, y + (w - 1) / 2.0, 7.5, c, 1.0);
   g_ui.Ring(x + (w - 1) / 2.0, y + (w - 1) / 2.0, 7.5, 1.0, U_INK, 0.16);
   Tx(g_ui, x + w / 2, y + w / 2, IntegerToString(j + 1), Lum(c) > 150 ? C'15,20,30' : clrWhite, 8, true, AX_C | AY_M, false);
   ZAdd(id, x, y, w, w, "Apply template");
   if(hov)
     {
      double cx = x + w - 2, cy = y + 2;
      g_ui.Disc(cx, cy, 6.5, C'242,54,69', 1.0);
      g_ui.Ln(cx - 2.5, cy - 2.5, cx + 2.5, cy + 2.5, clrWhite, 1.4);
      g_ui.Ln(cx - 2.5, cy + 2.5, cx + 2.5, cy - 2.5, clrWhite, 1.4);
      ZAdd(xid, (int)cx - 7, (int)cy - 7, 14, 14, "Delete this template");
     }
  }

void BandChip(const int i, const int x, const int y, const int w, const bool on)
  {
   if(g_pass > 0)
      return;
   string id = "GB" + IntegerToString(i);
   bool hov = g_uihover == id;
   color c = g_gann[i % 8];
   if(on)
     {
      g_ui.RRect(x, y, w, w, 6, Lerp(c, clrWhite, 0.25), 1.0, c, 1.0);
      g_ui.RLine(x, y, w, w, 6, clrWhite, 0.45, 0.1, 1.0);
     }
   else
     {
      g_ui.RLine(x, y, w, w, 6, c, 0.9, 0.9, 1.5);
      g_ui.Ln(x + 5, y + w - 6, x + w - 6, y + 5, c, 1.4, 0, 0.9);
     }
   if(hov)
      g_ui.RLine(x - 3, y - 3, w + 6, w + 6, 8, U_TXT, 0.5, 0.5, 1.0);
   ZAdd(id, x, y, w, w, "Click: colour on / off");
  }

// the levels, colour and label switches and the bands of a Gann box or Fibonacci drawing
int LevelsRows(CDraw *d, const int x, const int lx, const int r, int y)
  {
   int y0 = y;
   if(d.type == T_GANN)
     {
      Lbl(x, y, "Price levels");
      Field("GLP", lx, y - 2, r - lx, 26, d.glp, "Price levels, separated by commas, then Enter");
      y += 32;
      Lbl(x, y, "Time levels");
      Field("GLT", lx, y - 2, r - lx, 26, d.glt, "Time levels, separated by commas, then Enter");
      y += 32;
     }
   else
     {
      Lbl(x, y, "Levels");
      Field("GLP", lx, y - 2, r - lx, 26, d.glp, "Levels, separated by commas, then Enter");
      y += 32;
     }
   Lbl(x, y, "Colours");
   Toggle("GCOL", lx, y, d.gcol, "Coloured bands on / off");
   if(g_pass == 0)
      Tx(g_ui, r - 46, y + 11, "Labels", U_DIM, 9, false, AX_R | AY_M);
   Toggle("GLAB", r - 36, y, d.glab, "Level labels on / off");
   y += 30;
   if(d.gcol)
     {
      double L[];
      int nb = GLevels(d.glp, L, DefLevels(d.type)) - 1, cw = 20, gap = 5;
      int per = MathMax(1, (r - lx + gap) / (cw + gap));
      Lbl(x, y, "Bands");
      for(int i = 0; i < nb; i++)
         BandChip(i, lx + (i % per) * (cw + gap), y + 1 + (i / per) * (cw + gap), cw, (d.gmask & (1 << i)) == 0);
      y += ((nb + per - 1) / per) * (cw + gap) + 4;
      y += Note(x, y, r, "Click a band to switch its colour on or off", U_DIM) + 4;
     }
   return y - y0;
  }

// the colour rows (with the picker when it is open)
int ColourRow(const string label, const string pre, const color c, const int x, const int lx, const int r, int y)
  {
   int y0 = y;
   Lbl(x, y, label);
   Swatches(pre, lx, y, r, c);
   y += 30;
   if(g_pick == pre)
      y += Picker(lx, y, r, c);
   return y - y0;
  }

int LineRow(CDraw *d, const int x, const int lx, const int r, int y, const bool styles)
  {
   Lbl(x, y, "Line");
   int nb = styles ? 7 : 4;
   int bw = MathMin(30, (r - lx - (nb - 1) * 4 - (nb == 7 ? 8 : 0)) / nb);
   for(int i = 1; i <= 4; i++)
      CBtn("W" + IntegerToString(i), lx + (i - 1) * (bw + 4), y, bw, 22, IntegerToString(i), d.width == i, "Width", clrNONE, false);
   if(styles)
      for(int i = 0; i < 3; i++)
         StyleBtn("ST" + IntegerToString(i), r - (3 - i) * (bw + 4) + 4, y, bw, 22, i, d.style == i);
   return 30;
  }

int ExtendRow(CDraw *d, const int x, const int lx, const int r, const int y)
  {
   Lbl(x, y, "Extend");
   int bw = (r - lx - 4) / 2;
   CBtn("EXL", lx, y, bw, 22, "Left", d.extl, "Extend to the left");
   CBtn("EXR", lx + bw + 4, y, bw, 22, "Right", d.extr, "Extend to the right");
   return 30;
  }

// tab "Style"
int StyleTab(CDraw *d, const int x, const int lx, const int r, int y)
  {
   int t = d.type;
   bool pos = t == T_LONG || t == T_SHORT;
   if(pos)
     {
      y += ColourRow("Target", "FIL", d.fill, x, lx, r, y);
      y += ColourRow("Stop", "DCL", d.dclr, x, lx, r, y);
      Lbl(x, y, "Opacity");
      Slider("SL_OP", lx, y, r, d.op);
      y += 30;
      Lbl(x, y, "Labels");
      Toggle("GLAB", lx, y, d.glab, "Short price labels when it is not selected (full ones when selected)");
      y += 30;
      Lbl(x, y, "Side");
      int bw = (r - lx - 4) / 2;
      CBtn("PSL", lx, y, bw, 22, "Long", t == T_LONG, "Buy: the stop below the entry", C'8,153,129');
      CBtn("PSS", lx + bw + 4, y, bw, 22, "Short", t == T_SHORT, "Sell: the stop above the entry", C'242,54,69');
      y += 30;
      string nm[3] = {"Entry", "Stop", "Target"}, key[3] = {"PE", "PS", "PT"};
      for(int i = 0; i < 3; i++)
        {
         Lbl(x, y, nm[i]);
         Field(key[i], lx, y - 2, r - lx, 26, DoubleToString(d.p[i], _Digits), "A price, then Enter", true);
         y += 32;
        }
      Lbl(x, y, "R:R");
      string rr[4] = {"1", "1.5", "2", "3"}, rid[4] = {"RR1", "RR15", "RR2", "RR3"};
      bw = (r - lx - 12) / 4;
      double risk = MathAbs(d.p[0] - d.p[1]), cur = risk > 0 ? MathAbs(d.p[2] - d.p[0]) / risk : 0;
      double rv[4] = {1, 1.5, 2, 3};
      for(int i = 0; i < 4; i++)
         CBtn(rid[i], lx + i * (bw + 4), y, bw, 22, rr[i], MathAbs(cur - rv[i]) < 0.01, "Target at this many times the risk", clrNONE, false);
      y += 30;
      y += Note(x, y, r, PosInfo(d), U_TXT) + 6;
      y += Note(x, y, r, "A drawing only: it places no order. Risk % and the first stop are the indicator's inputs.", U_DIM) + 4;
      return y;
     }
   y += ColourRow(t == T_VP ? "Up volume" : "Colour", "CLR", d.clr, x, lx, r, y);
   if(t == T_VP)
      y += ColourRow("Down volume", "DCL", d.dclr, x, lx, r, y);
   if(t != T_TEXT && t != T_VP)
      y += LineRow(d, x, lx, r, y, t != T_BRUSH);
   if(t == T_BOX || t == T_TEXT || t == T_CHAN)
      y += ColourRow(t == T_TEXT ? "Background" : "Fill", "FIL", d.fill, x, lx, r, y);
   if(t == T_BOX || t == T_GANN || t == T_TEXT || t == T_VP || t == T_FIB || t == T_FIBX || t == T_CHAN || t == T_AVWAP)
     {
      Lbl(x, y, "Opacity");
      Slider("SL_OP", lx, y, r, d.op);
      y += 30;
     }
   if(t == T_TREND || t == T_CHAN || t == T_FIB)
      y += ExtendRow(d, x, lx, r, y);
   if(t == T_FIBX)
     {
      Lbl(x, y, "Extend");
      CBtn("EXR", lx, y, (r - lx - 4) / 2, 22, "Right", d.extr, "Extend to the right");
      y += 30;
     }
   if(t == T_BOX || t == T_CHAN)
     {
      Lbl(x, y, "Middle line");
      Toggle("MID", lx, y, d.mid, t == T_BOX ? "The 50% line of the box" : "The middle line of the channel");
      y += 30;
     }
   if(t == T_TEXT)
     {
      Lbl(x, y, "Size");
      int fsz[6] = {10, 12, 14, 18, 24, 32};
      int bw = (r - lx - 5 * 4) / 6;
      for(int i = 0; i < 6; i++)
         CBtn("FS" + IntegerToString(fsz[i]), lx + i * (bw + 4), y, bw, 22, IntegerToString(fsz[i]), d.fs == fsz[i], "Font size", clrNONE, false);
      y += 30;
      Lbl(x, y, "Text");
      Field("TXT", lx, y - 2, r - lx, 26, d.text, "Type the text, then Enter");
      y += 32;
     }
   if(t == T_GANN || t == T_FIB || t == T_FIBX)
      y += LevelsRows(d, x, lx, r, y);
   if(t == T_RULER)
     {
      Lbl(x, y, "Keep");
      Toggle("PIN", lx, y, d.pin, "Keep this ruler on the chart");
      y += 30;
      y += Note(x, y, r, "Without Keep, the next click on the chart removes the ruler.", U_DIM) + 4;
     }
   if(t == T_AVWAP)
     {
      Lbl(x, y, "Bands");
      int bw = (r - lx - 8) / 3;
      string bn[3] = {"Off", "1σ", "1σ + 2σ"};
      for(int i = 0; i < 3; i++)
         CBtn("BND" + IntegerToString(i), lx + i * (bw + 4), y, bw, 22, bn[i], d.bnd == i, "Standard deviation bands", clrNONE, i == 0);
      y += 30;
     }
   if(t == T_VP)
     {
      Lbl(x, y, "Rows");
      Field("ROWS", lx, y - 2, 60, 26, IntegerToString(d.rows), "Number of price rows (4-200), then Enter");
      if(g_pass == 0)
         Tx(g_ui, r - 64, y + 11, "Value area %", U_DIM, 9, false, AX_R | AY_M);
      Field("VA", r - 56, y - 2, 56, 26, IntegerToString(d.va), "Value area, % of the volume, then Enter");
      y += 32;
      Lbl(x, y, "POC line");
      Toggle("POC", lx, y, d.poc, "The price with the most volume");
      if(g_pass == 0)
         Tx(g_ui, r - 46, y + 11, "Value area lines", U_DIM, 9, false, AX_R | AY_M);
      Toggle("VAV", r - 36, y, d.vav, "The edges of the value area");
      y += 32;
      if(d.vpok)
        {
         double st = (d.vphi - d.vplo) / ArraySize(d.vpu);
         y += Note(x, y, r, "POC " + DoubleToString(d.vplo + (d.vppoc + 0.5) * st, _Digits) + "   ·   Bars: " + IntegerToString(d.vpn), U_TXT);
         y += Note(x, y, r, "Value area " + DoubleToString(d.vplo + d.vpvl * st, _Digits) + " – " + DoubleToString(d.vplo + (d.vpvh + 1) * st, _Digits), U_TXT);
         y += 4;
        }
      y += Note(x, y, r, "Tick volume of the broker's bars (CFDs have no exchange volume)", U_DIM) + 6;
     }
   return y;
  }

// tab "Label & alert"
int LabelTab(CDraw *d, const int x, const int lx, const int r, int y)
  {
   int t = d.type;
   Lbl(x, y, "Label");
   Field("TXT", lx, y - 2, r - lx, 26, d.text, "A label on the drawing (optional), then Enter");
   y += 34;
   if(LabelPos(t))                                          // 1.60: where it sits, its text
     {
      bool vl = t == T_VLINE, bx = t == T_BOX;
      string hn[3], vn[3];
      hn[0] = "Left"; hn[1] = vl ? "On line" : "Center"; hn[2] = "Right";
      vn[0] = bx || vl ? "Top" : "Above"; vn[1] = bx || vl ? "Middle" : "On line"; vn[2] = bx || vl ? "Bottom" : "Below";
      int bw = (r - lx - 8) / 3;
      Lbl(x, y, "Place");
      for(int i = 0; i < 3; i++)
         CBtn("LBH" + IntegerToString(i), lx + i * (bw + 4), y, bw, 22, hn[i], d.lh == i, vl ? "Left of the line, on it or right of it" : "Where the label sits along it");
      y += 26;
      for(int i = 0; i < 3; i++)
         CBtn("LBV" + IntegerToString(i), lx + i * (bw + 4), y, bw, 22, vn[i], d.lv == i, bx ? "Where the label sits in the box" : (vl ? "Top, middle or bottom of the chart" : "Above the line, on it or below it"));
      y += 30;
      Lbl(x, y, "Text");
      int fsz[5] = {8, 10, 12, 14, 18};
      int sw = (r - lx - 20) / 6;
      for(int i = 0; i < 5; i++)
         CBtn("LBF" + IntegerToString(fsz[i]), lx + i * (sw + 4), y, sw, 22, IntegerToString(fsz[i]), d.lfs == fsz[i], "Text size", clrNONE, false);
      CBtn("LBB", lx + 5 * (sw + 4), y, r - lx - 5 * (sw + 4), 22, "B", d.lb, "Bold", clrNONE, false);
      y += 30;
      y += ColourRow("Text colour", "TXC", LabelClr(d), x, lx, r, y);
      Lbl(x, y, "Show");
      bool along = t == T_TREND || t == T_CHAN;
      int nb = along ? 3 : 2, ow = (r - lx - 4 * (nb - 1)) / nb;
      CBtn("LBP", lx, y, ow, 22, vl ? "Time" : "Price", d.lpx, vl ? "The time after the text (on / off)" : "The price after the text (on / off)");
      CBtn("LBA", lx + ow + 4, y, ow, 22, "Line colour", d.tclr == clrNONE, "The text in the line's colour");
      if(along)
         CBtn("LBR", lx + 2 * (ow + 4), y, ow, 22, "Along", d.lrot == 1, "The text along the slanted line");
      y += 30;
     }
   if(t != T_TREND && t != T_HLINE && t != T_BOX && t != T_RAY)
      return y;
   Lbl(x, y, "Alert");
   if(t == T_BOX)
     {
      string al[4] = {"Off", "Goes in", "Goes out", "Touch"};
      int av[4] = {AL_OFF, AL_ENTER, AL_EXIT, AL_TOUCH};
      string at[4] = {"No alert", "When the price enters the box", "When the price leaves the box", "When the price reaches an edge from outside"};
      int bw = (r - lx - 12) / 4;
      for(int i = 0; i < 4; i++)
         CBtn("AL" + IntegerToString(av[i]), lx + i * (bw + 4), y, bw, 22, al[i], d.al == av[i], at[i], C'255,152,0');
     }
   else
     {
      string al[5] = {"Off", "Cross", "Up", "Down", "Touch"};
      int av[5] = {AL_OFF, AL_CROSS, AL_UP, AL_DOWN, AL_TOUCH};
      string at[5] = {"No alert", "When the price crosses the line", "When the price crosses it upwards", "When the price crosses it downwards",
                      "When the price comes near the line (touch distance: alerts card)"};
      int bw = (r - lx - 16) / 5;
      for(int i = 0; i < 5; i++)
         CBtn("AL" + IntegerToString(av[i]), lx + i * (bw + 4), y, bw, 22, al[i], d.al == av[i], at[i], C'255,152,0');
     }
   y += 30;
   if(d.al != AL_OFF)
     {
      int bw = (r - lx - 4) / 2;
      CBtn("RP0", lx, y, bw, 22, "Once", !d.rep, "Alert once, then it switches off", C'255,152,0');
      CBtn("RP1", lx + bw + 4, y, bw, 22, "Every time", d.rep, "Alert every time (at most once a minute)", C'255,152,0');
      y += 30;
      string st = d.armed ? "Armed: waiting for the price" :
                  (d.fired > 0 ? "Triggered " + TimeToString(d.fired, TIME_DATE | TIME_MINUTES) + " · press Once / Every time to arm again" : "Not armed");
      y += Note(x, y, r, st, d.armed ? C'8,153,129' : U_DIM) + 4;
     }
   return y;
  }

// tab "More": timeframes, templates, copy to another symbol
int MoreTab(CDraw *d, const int x, const int lx, const int r, int y, const bool multi)
  {
   Lbl(x, y, "Visible on");
   y += 26;
   y += TfChips(x, y, r, d.tfm);
   if(!multi)
     {
      Hairline(x, y + 2, r);
      y += 12;
      Lbl(x, y, "Template");
      CBtn("TMENU2", lx, y, r - lx, 22, "Templates…", g_menu == "TPL" && g_mby == "TMENU2", "Save the look under a name, or apply a saved one");
      y += 30;
     }
   Hairline(x, y + 2, r);
   y += 12;
   Lbl(x, y, "Copy to");
   Field("CPY", lx, y - 2, r - lx, 26, "", "Symbol name, then Enter: a copy goes to that symbol (Ctrl+C / Ctrl+V also work)");
   y += 34;
   return y;
  }

// the settings of the selected drawing; returns the bottom
int CardBody(CDraw *d, const int x0, const int y0)
  {
   int x = x0 + 16, r = x0 + PW - 16, y = y0 + 14, lx = x + g_lw + 14, t = d.type;
   bool label = t == T_TREND || t == T_HLINE || t == T_VLINE || t == T_BOX || t == T_CHAN || t == T_AVWAP || t == T_RAY;
   int tab = g_ctab;
   if(tab == 1 && !label)
      tab = 0;
   Head(x0, y0, x, y, TypeName(t), true, r - 150 - x);
   IBtn("CLOSE", "CLOSE", r - 26, y, 26, false, "Close");
   IBtn("DEL", "TRASH", r - 56, y, 26, false, "Delete (Delete key)", C'242,54,69');
   IBtn("CLONE", "COPY", r - 86, y, 26, false, "Clone");
   IBtn("LOCK", d.lock ? "LOCK" : "UNLOCK", r - 116, y, 26, d.lock, d.lock ? "Locked: click to unlock" : "Lock: it cannot be moved");
   IBtn("TMENU", "TPLI", r - 146, y, 26, g_menu == "TPL" && g_mby == "TMENU", "Templates");
   y += 40;
   string nm[3];
   int ids[3], n = 0;
   nm[n] = "Style"; ids[n] = 0; n++;
   if(label) { nm[n] = t == T_TREND || t == T_HLINE || t == T_BOX || t == T_RAY ? "Label & alert" : "Label"; ids[n] = 1; n++; }
   nm[n] = "More"; ids[n] = 2; n++;
   Tabs(x, y, r, nm, ids, n, tab);
   y += 36;
   if(tab == 0)
      y = StyleTab(d, x, lx, r, y);
   else if(tab == 1)
      y = LabelTab(d, x, lx, r, y);
   else
      y = MoreTab(d, x, lx, r, y, false);
   return y + 2;
  }

// several drawings selected: what they share
int MultiBody(CDraw *d, const int x0, const int y0)
  {
   int x = x0 + 16, r = x0 + PW - 16, y = y0 + 14, lx = x + g_lw + 14;
   Head(x0, y0, x, y, LangTr("Drawings") + ": " + IntegerToString(SelCount()), false);
   IBtn("CLOSE", "CLOSE", r - 26, y, 26, false, "Let go of the selection");
   IBtn("DEL", "TRASH", r - 56, y, 26, false, "Delete them (Delete key)", C'242,54,69');
   IBtn("MCOPY", "COPY", r - 86, y, 26, false, "Copy them (Ctrl+C), then Ctrl+V on any chart");
   IBtn("LOCK", d.lock ? "LOCK" : "UNLOCK", r - 116, y, 26, d.lock, "Lock / unlock them");
   y += 40;
   y += ColourRow("Colour", "CLR", d.clr, x, lx, r, y);
   y += LineRow(d, x, lx, r, y, true);
   Lbl(x, y, "Opacity");
   Slider("SL_OP", lx, y, r, d.op);
   y += 32;
   Hairline(x, y + 2, r);
   y += 12;
   y = MoreTab(d, x, lx, r, y, true);
   y += Note(x, y, r, "Shift + click adds or removes a drawing; Shift + drag on the chart selects an area; Ctrl+A selects all.", U_DIM);
   return y + 8;
  }

// the alert list
int AlertBody(const int x0, const int y0)
  {
   int x = x0 + 16, r = x0 + PW - 16, y = y0 + 14;
   Head(x0, y0, x, y, "Alerts");
   IBtn("CLOSE", "CLOSE", r - 26, y, 26, false, "Close");
   y += 40;
   string tn[2] = {"Waiting", "History"};
   int ti[2] = {0, 1};
   Tabs(x, y, r, tn, ti, 2, g_atab, "AT");
   y += 36;
   if(g_atab == 1)
      return HistBody(x, r, y);
   int n = 0;
   for(int i = 0; i < DCount(); i++)
      if(g_d[i].al != AL_OFF)
         n++;
   if(n == 0)
      y += Note(x, y, r, "No alert yet: select a line or a box and choose Alert", U_DIM) + 8;
   for(int i = 0; i < DCount(); i++)
     {
      CDraw *d = g_d[i];
      if(d.al == AL_OFF)
         continue;
      if(g_pass == 0)
        {
         string cond = d.al == AL_CROSS ? "Cross" : (d.al == AL_UP ? "Up" : (d.al == AL_DOWN ? "Down" :
                       (d.al == AL_ENTER ? "Goes in" : (d.al == AL_TOUCH ? "Touch" : "Goes out"))));
         double lv = 0;
         string px = d.type == T_BOX ? DoubleToString(MathMin(d.p[0], d.p[1]), _Digits) + " – " + DoubleToString(MathMax(d.p[0], d.p[1]), _Digits)
                     : (LevelNow(d, lv) ? DoubleToString(lv, _Digits) : "-");
         string id = "AS" + IntegerToString(i);
         BtnBg(g_ui, x - 6, y - 2, r - x - 24, 28, false, g_uihover == id, U_ON, 8);
         g_ui.Disc(x + 4, y + 12, 4, d.armed ? C'8,153,129' : U_DIM, 1.0);
         Tx(g_ui, x + 16, y + 12, TypeName(d.type), U_TXT, 9, true, AX_L | AY_M);
         Tx(g_ui, r - 34, y + 12, LangTr(cond) + "  ·  " + px, U_DIM, 9, false, AX_R | AY_M, false);
         ZAdd(id, x - 6, y - 2, r - x - 24, 28, "Show this drawing");
        }
      IBtn("AX" + IntegerToString(i), "CLOSE", r - 24, y + 1, 24, false, "Remove this alert", C'242,54,69');
      y += 32;
     }
   Hairline(x, y + 2, r);
   y += 12;
   int lx = x + g_lw + 14;
   Lbl(x, y, "Touch distance");
   Field("TCH", lx, y - 2, r - lx, 26, g_touch > 0 ? DoubleToString(g_touch, 1) : "auto",
         "Touch alerts: points from the line; auto = 2 x the spread. Then Enter");
   y += 34;
   if(g_push_fail)
      y += Note(x, y, r, "Phone: set your MetaQuotes ID (Tools > Options > Notifications)", C'255,152,0') + 4;
   return y + 8;
  }

// the history tab: newest first, this symbol or all, a page at a time; a click shows that moment on the chart
int HistBody(const int x, const int r, int y)
  {
   int bw = (r - x - 4) / 2;
   CBtn("HFS", x, y, bw, 22, "This symbol", !g_hall, "");
   CBtn("HFA", x + bw + 4, y, bw, 22, "All symbols", g_hall, "");
   y += 30;
   int idx[];
   for(int i = ArraySize(g_hT) - 1; i >= 0; i--)
      if(g_hall || g_hS[i] == _Symbol)
        {
         int m = ArraySize(idx);
         ArrayResize(idx, m + 1);
         idx[m] = i;
        }
   int n = ArraySize(idx), per = 8, pages = MathMax(1, (n + per - 1) / per);
   g_hpage = MathMax(0, MathMin(pages - 1, g_hpage));
   if(n == 0)
      y += Note(x, y, r, "No alert has fired yet", U_DIM) + 8;
   for(int k = g_hpage * per; k < MathMin(n, (g_hpage + 1) * per); k++)
     {
      int i = idx[k];
      if(g_pass == 0)
        {
         string id = "HR" + IntegerToString(i);
         BtnBg(g_ui, x - 6, y - 2, r - x + 12, 36, false, g_uihover == id, U_ON, 8);
         Tx(g_ui, x, y + 8, TimeToString(g_hT[i], TIME_DATE | TIME_MINUTES) + (g_hall || g_hS[i] != _Symbol ? "  ·  " + g_hS[i] : ""),
            U_TXT, 9, true, AX_L | AY_M, false);
         Tx(g_ui, r, y + 8, g_hP[i], U_DIM, 9, false, AX_R | AY_M, false);
         string sub = LangTr(g_hW[i]) + "  ·  " + LangTr(g_hC[i]) + (g_hL[i] != "" ? "  ·  " + g_hL[i] : "");
         Tx(g_ui, x, y + 25, sub, U_DIM, 8, false, AX_L | AY_M, false);
         ZAdd(id, x - 6, y - 2, r - x + 12, 36, g_hS[i] == _Symbol ? "Show this moment on the chart" : "");
        }
      y += 40;
     }
   if(pages > 1)
     {
      CBtn("HPGP", x, y, 36, 24, "‹", false, "", clrNONE, false);
      if(g_pass == 0)
         Tx(g_ui, x + 60, y + 12, IntegerToString(g_hpage + 1) + " / " + IntegerToString(pages), U_DIM, 9, false, AX_C | AY_M, false);
      CBtn("HPGN", x + 84, y, 36, 24, "›", false, "", clrNONE, false);
     }
   bool armed = GetTickCount() - g_hclr_at < 3000;
   CBtn("HCLR", r - 110, y, 110, 24, armed ? "Click again" : "Clear history", armed, "All symbols' history, after a second click", C'242,54,69');
   return y + 34;
  }

// the drawings of this symbol, newest first, a page at a time
string DrawName(CDraw *d)
  {
   if(d.text != "")
      return d.text;
   return LangTr(TypeName(d.type));
  }

int ListBody(const int x0, const int y0)
  {
   int x = x0 + 16, r = x0 + PW - 16, y = y0 + 14, n = DCount();
   Head(x0, y0, x, y, "Drawings");
   IBtn("CLOSE", "CLOSE", r - 26, y, 26, false, "Close");
   y += 40;
   if(n == 0)
      return y + Note(x, y, r, "No drawings on this symbol yet", U_DIM) + 10;
   int pages = (n + LPAGE - 1) / LPAGE;
   g_lpage = MathMax(0, MathMin(pages - 1, g_lpage));
   for(int k = g_lpage * LPAGE; k < MathMin(n, (g_lpage + 1) * LPAGE); k++)
     {
      int i = n - 1 - k;
      CDraw *d = g_d[i];
      if(g_pass == 0)
        {
         string id = "LR" + IntegerToString(i);
         bool on = IsTarget(i), vis = Visible(d);
         BtnBg(g_ui, x - 6, y - 2, r - x - 68, 28, false, g_uihover == id || on, U_ON, 8);
         if(on)
            g_ui.RLine(x - 6, y - 2, r - x - 68, 28, 8, U_ON, 0.9, 0.9, 1.2);
         Icon(g_ui, "T" + IntegerToString(d.type), x + 6, y + 12, d.clr, 0.62, vis ? 1.0 : 0.45);
         string nm = DrawName(d);
         string sub = d.type == T_HLINE ? DoubleToString(d.p[0], _Digits) : TimeToString(d.t[0], TIME_DATE | TIME_MINUTES);
         int maxw = r - x - 100;
         while(StringLen(nm) > 3 && TW(nm, 9, on, false) > maxw - 70)
            nm = StringSubstr(nm, 0, StringLen(nm) - 2);
         Tx(g_ui, x + 20, y + 12, nm, vis ? U_TXT : U_DIM, 9, on, AX_L | AY_M, false, vis ? 1.0 : 0.7);
         Tx(g_ui, r - 76, y + 12, sub, U_DIM, 8, false, AX_R | AY_M, false);
         ZAdd(id, x - 6, y - 2, r - x - 68, 28, vis ? "Select it" : "Select it (hidden or not on this timeframe)");
        }
      IBtn("LH" + IntegerToString(i), d.hid ? "EYE0" : "EYE1", r - 62, y + 1, 22, false, d.hid ? "Show it" : "Hide it");
      IBtn("LK" + IntegerToString(i), d.lock ? "LOCK" : "UNLOCK", r - 40, y + 1, 22, d.lock, d.lock ? "Unlock" : "Lock");
      IBtn("LD" + IntegerToString(i), "TRASH", r - 18, y + 1, 22, false, "Delete", C'242,54,69');
      y += 32;
     }
   y += 4;
   if(pages > 1)
     {
      CBtn("LPGP", x, y, 36, 24, "‹", false, "", clrNONE, false);
      if(g_pass == 0)
         Tx(g_ui, x + 60, y + 12, IntegerToString(g_lpage + 1) + " / " + IntegerToString(pages), U_DIM, 9, false, AX_C | AY_M, false);
      CBtn("LPGN", x + 84, y, 36, 24, "›", false, "", clrNONE, false);
     }
   CBtn("LSA", r - 100, y, 100, 24, "Show all", false, "Every drawing visible again");
   y += 34;
   return y + 4;
  }

// the toolbar settings
int TbSetBody(const int x0, const int y0)
  {
   int x = x0 + 16, r = x0 + PW - 16, y = y0 + 14, lx = x + g_lw + 14;
   Head(x0, y0, x, y, "Toolbar");
   IBtn("CLOSE", "CLOSE", r - 26, y, 26, false, "Close");
   y += 40;
   Lbl(x, y, "Direction");
   int bw = (r - lx - 4) / 2;
   CBtn("DIR0", lx, y, bw, 22, "Vertical", g_vert, "");
   CBtn("DIR1", lx + bw + 4, y, bw, 22, "Horizontal", !g_vert, "");
   y += 30;
   Lbl(x, y, "Size");
   bw = (r - lx - 8) / 3;
   string sz[3] = {"S", "M", "L"};
   int sv[3] = {28, 34, 40};
   for(int i = 0; i < 3; i++)
      CBtn("SZ" + IntegerToString(i), lx + i * (bw + 4), y, bw, 22, sz[i], g_bs == sv[i], "", clrNONE, false);
   y += 30;
   Lbl(x, y, "Edge");
   bw = (r - lx - 12) / 4;
   string pl[4] = {"Right", "Left", "Top", "Bottom"};
   for(int i = 0; i < 4; i++)
      CBtn("PL" + IntegerToString(i), lx + i * (bw + 4), y, bw, 22, pl[i], false, "Move the toolbar to this edge");
   y += 30;
   Lbl(x, y, "Look");
   bw = (r - lx - 4) / 2;
   CBtn("LOOK0", lx, y, bw, 22, "Glass", g_glass, "See-through, like glass");
   CBtn("LOOK1", lx + bw + 4, y, bw, 22, "Opaque", !g_glass, "Solid background");
   y += 30;
   Lbl(x, y, "Free move");
   Toggle("NAV", lx, y, g_nav, "Drag the chart in every direction; the wheel zooms (off: MetaTrader's own scrolling)");
   y += 30;
   Lbl(x, y, "Halo");
   Toggle("HALO", lx, y, g_halo, "A glow on the drawing under the mouse or selected");
   y += 30;
   Lbl(x, y, "Candle countdown");
   Toggle("CDN", lx, y, g_cd, "Time left until this candle closes, next to the price (like TradingView)");
   y += 30;
   Lbl(x, y, "Theme");
   bw = (r - lx - 8) / 3;
   string th[3] = {"Auto", "Dark", "Light"};
   for(int i = 0; i < 3; i++)
      CBtn("THM" + IntegerToString(i), lx + i * (bw + 4), y, bw, 22, th[i], g_theme == i, "");
   y += 30;
   Lbl(x, y, "Accent");
   if(g_pass == 0)
     {
      color acc[5] = {C'59,130,246', C'20,184,166', C'139,92,246', C'249,115,22', C'202,138,4'};
      for(int i = 0; i < 5; i++)
        {
         string id = "ACC" + IntegerToString(i);
         double cx = lx + 11 + i * 28, cy = y + 11;
         if(g_acc == i)
            g_ui.Ring(cx, cy, 10.5, 1.6, U_TXT, 0.95);
         else if(g_uihover == id)
            g_ui.Ring(cx, cy, 10.5, 1.6, U_DIM, 0.6);
         g_ui.Disc(cx, cy, 7.5, acc[i], 1.0);
         ZAdd(id, (int)cx - 13, y - 1, 26, 24, "");
        }
     }
   y += 30;
   Lbl(x, y, "Language");
   bw = (r - lx - 4) / 2;
   CBtn("LNG0", lx, y, bw, 22, "English", g_lang == 0, "", clrNONE, false);
   CBtn("LNG1", lx + bw + 4, y, bw, 22, "فارسی", g_lang == 1, "", clrNONE, false);
   y += 30;
   if(g_nav)
     {
      Lbl(x, y, "Wheel");
      bw = (r - lx - 4) / 2;
      CBtn("WZ1", lx, y, bw, 22, "Zoom", g_wheelzoom, "Wheel: zoom · Shift+wheel: scroll · Ctrl+wheel: price zoom");
      CBtn("WZ0", lx + bw + 4, y, bw, 22, "Scroll", !g_wheelzoom, "Wheel: scroll · Shift+wheel: zoom · Ctrl+wheel: price zoom");
      y += 30;
     }
   Lbl(x, y, "Right space");
   int rs[4] = {10, 20, 30, 50};
   bw = (r - lx - 12) / 4;
   for(int i = 0; i < 4; i++)
      CBtn("RSP" + IntegerToString(rs[i]), lx + i * (bw + 4), y, bw, 22, IntegerToString(rs[i]) + "%", g_rspace == rs[i],
           "Empty space after the last candle", clrNONE, false);
   y += 34;
   bw = (r - x - 4) / 2;
   CBtn("ORDR", x, y, bw, 24, "Reset order", false, "The buttons in their first order");
   CBtn("CDOCK", x + bw + 4, y, bw, 24, "Dock the card", false, "The settings card goes back next to the toolbar");
   y += 34;
   y += Note(x, y, r, "Drag the dots to move the toolbar. Drag a button to change the order. Double-click the dots to turn the toolbar.", U_DIM) + 6;
   Hairline(x, y + 2, r);
   y += 12;
   if(g_pass == 0)
      Tx(g_ui, x, y + 9, "Hotkeys", U_DIM, 9, true, AX_L | AY_M);
   y += 22;
   y += Note(x, y, r, "Shift + T trend · H horizontal · V vertical · P path · C channel · F Fibonacci · E Fib extension · G Gann · " +
             "R rectangle · X text · B brush · L long · S short · U volume profile · W VWAP · Y ray · M ruler", U_TXT, true);
   y += Note(x, y, r, "Ctrl+C copy · Ctrl+V paste · Ctrl+A select all · Ctrl+Z undo · Delete · Esc · Shift+Q reset chart · Shift+I invert · Shift+1..9 templates", U_TXT, true);
   return y + 10;
  }

// the session volume profile
string Hhmm(const int m) { return StringFormat("%02d:%02d", (m / 60) % 24, m % 60); }

int Minutes(string v)
  {
   StringTrimLeft(v);
   StringTrimRight(v);
   string hm[];
   if(StringSplit(v, ':', hm) != 2)
      return -1;
   int h = (int)StringToInteger(hm[0]), m = (int)StringToInteger(hm[1]);
   return h < 0 || h > 24 || m < 0 || m > 59 ? -1 : h * 60 + m;
  }

// "HH:MM-HH:MM" of the inputs (server time)
void SesTimes(const int s, int &a, int &b)
  {
   int da[3] = {120, 600, 990}, db[3] = {660, 1110, 1260};
   string in = s == 0 ? InpAsia : (s == 1 ? InpLondon : InpNewYork);
   string ab[];
   a = da[s];
   b = db[s];
   if(StringSplit(in, '-', ab) == 2)
     {
      int x = Minutes(ab[0]), y = Minutes(ab[1]);
      if(x >= 0 && y >= 0) { a = x; b = y; }
     }
  }

int SvpBody(const int x0, const int y0)
  {
   int x = x0 + 16, r = x0 + PW - 16, y = y0 + 14, lx = x + g_lw + 14;
   Head(x0, y0, x, y, "Session volume profile");
   IBtn("CLOSE", "CLOSE", r - 26, y, 26, false, "Close");
   y += 40;
   Lbl(x, y, "Show");
   Toggle("SVON", lx, y, g_svp, "Session profiles on / off");
   y += 30;
   Lbl(x, y, "Sessions");
   string sn[3] = {"Asia", "London", "New York"};
   int bw = (r - lx - 8) / 3;
   for(int i = 0; i < 3; i++)
      CBtn("SVS" + IntegerToString(i), lx + i * (bw + 4), y, bw, 22, sn[i], g_svs[i], "This session on / off");
   y += 30;
   Lbl(x, y, "Days");
   int dv[5] = {1, 2, 3, 5, 10};
   bw = (r - lx - 16) / 5;
   for(int i = 0; i < 5; i++)
      CBtn("SVD" + IntegerToString(dv[i]), lx + i * (bw + 4), y, bw, 22, IntegerToString(dv[i]), g_svd == dv[i], "Trading days back", clrNONE, false);
   y += 30;
   Lbl(x, y, "Rows");
   Field("SVR", lx, y - 2, 60, 26, IntegerToString(g_svr), "Number of price rows (4-200), then Enter");
   if(g_pass == 0)
      Tx(g_ui, r - 64, y + 11, "Value area %", U_DIM, 9, false, AX_R | AY_M);
   Field("SVA", r - 56, y - 2, 56, 26, IntegerToString(g_sva), "Value area, % of the volume, then Enter");
   y += 32;
   Lbl(x, y, "POC line");
   Toggle("SVPOC", lx, y, g_svpoc, "The price with the most volume");
   y += 32;
   string tl = "";
   for(int s = 0; s < 3; s++)
     {
      int a, b;
      SesTimes(s, a, b);
      tl += (s > 0 ? " · " : "") + LangTrPlain(sn[s]) + " " + Hhmm(a) + "–" + Hhmm(b);
     }
   y += Note(x, y, r, tl, U_TXT, false);
   y += Note(x, y, r, "Server time, from the indicator's inputs. Colours and opacity: the volume profile tool's style.", U_DIM) + 6;
   return y + 4;
  }

int SwRow(const int x, const int r, const int y, const string id, const string label, const bool on, const string tip = "")
  {
   if(g_pass == 0)
      Tx(g_ui, x, y + 11, label, U_TXT, 9, false, AX_L | AY_M);
   Toggle(id, r - 36, y, on, tip);
   return 30;
  }

void Dots(const string pre, const int x, const int y, const color sel)
  {
   if(g_pass > 0)
      return;
   for(int i = 0; i < 10; i++)
     {
      string id = pre + IntegerToString(i);
      double cx = x + 10 + i * 21, cy = y + 11;
      if(sel == g_pal[i])
         g_ui.Ring(cx, cy, 9.5, 1.5, U_TXT, 0.95);
      else if(g_uihover == id)
         g_ui.Ring(cx, cy, 9.5, 1.5, U_DIM, 0.6);
      g_ui.Disc(cx, cy, 6.5, g_pal[i], 1.0);
      g_ui.Ring(cx, cy, 6.5, 1.0, U_INK, 0.16);
      ZAdd(id, (int)cx - 10, y, 21, 22, "");
     }
  }

int AutoBody(const int x0, const int y0)
  {
   int x = x0 + 16, r = x0 + PW - 16, y = y0 + 14, lx = x + g_lw + 14;
   Head(x0, y0, x, y, "Auto");
   IBtn("CLOSE", "CLOSE", r - 26, y, 26, false, "Close");
   y += 40;
   string tn[4] = {"Levels", "Sessions", "Gaps", "Market"};
   int ti[4] = {0, 1, 2, 3};
   Tabs(x, y, r, tn, ti, 4, g_mtab, "MT");
   y += 36;
   if(g_mtab == 0)
     {
      y += SwRow(x, r, y, "LV_PD", "Previous day high / low", g_lv_pd);
      y += SwRow(x, r, y, "LV_DO", "Today's open", g_lv_do);
      y += SwRow(x, r, y, "LV_WO", "Week open", g_lv_wo);
      y += SwRow(x, r, y, "LV_PW", "Previous week high / low", g_lv_pw);
      y += SwRow(x, r, y, "LV_SH", "Session highs / lows today", g_lv_sh);
      Hairline(x, y + 2, r);
      y += 12;
      y += SwRow(x, r, y, "LV_AL", "Alert when the price crosses a level", g_lv_al);
      y += Note(x, y, r, "Once per level per day: pop-up, sound, phone and the alert history. Day and week by the broker's server time.", U_DIM) + 4;
     }
   else if(g_mtab == 1)
     {
      y += SwRow(x, r, y, "SB_ON", "Session boxes", g_sb_on);
      if(g_sb_on)
        {
         Lbl(x, y, "Sessions");
         string sn[3] = {"Asia", "London", "New York"};
         int bw = (r - lx - 8) / 3;
         for(int i = 0; i < 3; i++)
            CBtn("SB_S" + IntegerToString(i), lx + i * (bw + 4), y, bw, 22, sn[i], g_sb_s[i], "");
         y += 30;
         Lbl(x, y, "Days");
         int dv[5] = {1, 2, 3, 5, 10};
         bw = (r - lx - 16) / 5;
         for(int i = 0; i < 5; i++)
            CBtn("SB_D" + IntegerToString(dv[i]), lx + i * (bw + 4), y, bw, 22, IntegerToString(dv[i]), g_sb_days == dv[i], "", clrNONE, false);
         y += 30;
         y += SwRow(x, r, y, "SB_EXT", "Extend the high / low to the day's end", g_sb_ext);
        }
      Hairline(x, y + 2, r);
      y += 12;
      y += SwRow(x, r, y, "SP_ON", "Session panel", g_sp_on);
      y += SwRow(x, r, y, "SP_NA", "Alert 15 min before high-impact news", g_sp_na);
      y += Note(x, y, r, "Session times: the indicator's inputs (server time). Boxes show on H1 and below.", U_DIM) + 4;
     }
   else if(g_mtab == 2)
     {
      y += SwRow(x, r, y, "FV_ON", "Fair value gaps", g_fv_on);
      Lbl(x, y, "Minimum");
      int mv[4] = {5, 10, 20, 30};
      int bw = (r - lx - 12) / 4;
      for(int i = 0; i < 4; i++)
         CBtn("FV_M" + IntegerToString(mv[i]), lx + i * (bw + 4), y, bw, 22, DoubleToString(mv[i] / 100.0, 2), MathAbs(g_fv_min * 100 - mv[i]) < 0.5,
              "Smallest gap, in ATR(14) of this chart", clrNONE, false);
      y += 30;
      Lbl(x, y, "Candles back");
      int lv[3] = {200, 500, 1000};
      bw = (r - lx - 8) / 3;
      for(int i = 0; i < 3; i++)
         CBtn("FV_L" + IntegerToString(lv[i]), lx + i * (bw + 4), y, bw, 22, IntegerToString(lv[i]), g_fv_look == lv[i], "", clrNONE, false);
      y += 30;
      y += SwRow(x, r, y, "FV_KF", "Keep filled gaps (faded)", g_fv_keep);
      Lbl(x, y, "Bullish");
      Dots("FV_B", lx, y, g_fv_bull);
      y += 28;
      Lbl(x, y, "Bearish");
      Dots("FV_S", lx, y, g_fv_bear);
      y += 30;
      y += Note(x, y, r, "A gap shrinks as the price fills it and goes when it is full.", U_DIM) + 4;
     }
   else                                                    // 1.80: market hours
     {
      if(g_pass == 0)
         Tx(g_ui, x, y + 11, "Time zone", U_DIM, 9, false, AX_L | AY_M);
      y += 24;
      CBtn("TZP", x, y, 28, 24, "‹", false, "Previous time zone", clrNONE, false);
      if(g_pass == 0)
         Tx(g_ui, (x + r) / 2, y + 12, TzLabel(), U_TXT, 9, true, AX_C | AY_M, false);
      CBtn("TZN", r - 28, y, 28, 24, "›", false, "Next time zone", clrNONE, false);
      y += 32;
      y += Note(x, y, r, "The session panel, the alerts and the lines' labels use this time zone; the chart's time axis stays in server time.", U_DIM) + 6;
      Hairline(x, y + 2, r);
      y += 12;
      if(g_pass == 0)
         Tx(g_ui, x, y + 11, "Exchanges", U_DIM, 9, false, AX_L | AY_M);
      y += 24;
      int bw = (r - x - 12) / 4;
      for(int i = 0; i < 4; i++)
         CBtn("MX_S" + IntegerToString(i), x + i * (bw + 4), y, bw, 22, XC_NM[i], (g_xcs & (1 << i)) != 0, "Show this exchange's hours (panel, lines, alert)");
      y += 30;
      y += SwRow(x, r, y, "MX_LN", "Open / close lines on the chart", g_mx_ln);
      Hairline(x, y + 2, r);
      y += 12;
      Lbl(x, y, "Alert before close");
      int cv[4] = {0, 15, 30, 60};
      bw = (r - lx - 12) / 4;
      for(int i = 0; i < 4; i++)
         CBtn("MK_C" + IntegerToString(cv[i]), lx + i * (bw + 4), y, bw, 22, cv[i] == 0 ? "Off" : IntegerToString(cv[i]), g_mk_cm == cv[i],
              "Minutes before this symbol's market closes", clrNONE, cv[i] == 0);
      y += 30;
      Lbl(x, y, "Alert before open");
      int ov[4] = {0, 5, 15, 30};
      for(int i = 0; i < 4; i++)
         CBtn("MK_O" + IntegerToString(ov[i]), lx + i * (bw + 4), y, bw, 22, ov[i] == 0 ? "Off" : IntegerToString(ov[i]), g_mk_om == ov[i],
              "Minutes before a ticked exchange opens", clrNONE, ov[i] == 0);
      y += 30;
      y += Note(x, y, r, "Close: this symbol's trading hours from the broker. Open: the exchanges ticked above (official hours, each with its own daylight saving). Holidays: MetaTrader's calendar.", U_DIM) + 4;
     }
   return y + 4;
  }

// the session panel: the header folds it (a drag moves it); each section folds too
int SpBody(const int x0, const int y0, const int w)
  {
   int x = x0 + 14, r = x0 + w - 14, y = y0 + 10;
   if(g_pass == 0)
     {
      ZAdd("PNH", x0, y0, w - 34, 32, g_sp_fold ? "Click: open · drag: move" : "Click: fold · drag: move");
      Tx(g_ui, x, y + 9, "Sessions", U_TXT, 10, true, AX_L | AY_M);
      string now = "";
      color nc = U_DIM;
      for(int i = 0; i < ArraySize(g_spL); i++)
         if(g_spK[i] == 0 && g_spC[i] != U_DIM)
           {
            now = g_spL[i];
            nc = g_spC[i];
            break;
           }
      if(now != "")
         Tx(g_ui, x + 76, y + 9, now, nc, 9, true, AX_L | AY_M, false);
      double cx = r - 34, cy = y + 9, d = g_sp_fold ? 1 : -1;
      g_ui.Ln(cx - 4, cy - 2 * d, cx, cy + 2 * d, U_DIM, 1.6);
      g_ui.Ln(cx, cy + 2 * d, cx + 4, cy - 2 * d, U_DIM, 1.6);
     }
   IBtn("PNC", "CLOSE", r - 20, y - 2, 22, false, "Hide the panel (Auto card)");
   y += 26;
   if(g_sp_fold)
      return y + 2;
   string sec[4] = {"Now", "Sessions today", "News", "Market hours"};
   int ord[4] = {3, 0, 1, 2};                             // 1.80: market hours first
   for(int q = 0; q < 4; q++)
     {
      int k = ord[q];
      if(g_pass == 0)
        {
         string id = "PNS" + IntegerToString(k);
         Hairline(x, y + 1, r);
         Tx(g_ui, x, y + 13, sec[k], g_uihover == id ? U_TXT : U_DIM, 9, true, AX_L | AY_M);
         double cx = r - 4, cy = y + 13, d = g_sp_sec[k] ? -1 : 1;
         g_ui.Ln(cx - 4, cy - 2 * d, cx, cy + 2 * d, U_DIM, 1.4);
         g_ui.Ln(cx, cy + 2 * d, cx + 4, cy - 2 * d, U_DIM, 1.4);
         ZAdd(id, x0, y + 2, w, 22, "");
        }
      y += 26;
      if(!g_sp_sec[k])
         continue;
      for(int i = 0; i < ArraySize(g_spL); i++)
         if(g_spK[i] == k)
            y += Note(x, y, r, g_spL[i], g_spC[i], false);
      y += 4;
     }
   return y + 6;
  }

void SessionPanel()
  {
   g_sprw = 0;
   if(!g_sp_on)
      return;
   int w = 320;
   g_pass = 2;
   int hgt = SpBody(0, 0, w);
   g_pass = 0;
   int x = g_spx >= 0 ? g_spx : 12, y = g_spy >= 0 ? g_spy : g_h - hgt - 12;
   x = MathMax(4, MathMin(g_w - w - 4, x));
   y = MathMax(4, MathMin(g_h - hgt - 4, y));
   g_sprx = x;
   g_spry = y;
   g_sprw = w;
   g_sprh = hgt;
   Glass(g_ui, x, y, w, hgt, 14, g_mode == 8);
   ZAdd("PNBG", x, y, w, hgt, "");
   SpBody(x, y, w);
  }

void AutoClick(const string id)
  {
   if(id == "LV_PD") g_lv_pd = !g_lv_pd;
   else if(id == "LV_DO") g_lv_do = !g_lv_do;
   else if(id == "LV_WO") g_lv_wo = !g_lv_wo;
   else if(id == "LV_PW") g_lv_pw = !g_lv_pw;
   else if(id == "LV_SH") g_lv_sh = !g_lv_sh;
   else if(id == "LV_AL") g_lv_al = !g_lv_al;
   else if(id == "SB_ON") g_sb_on = !g_sb_on;
   else if(id == "SB_EXT") g_sb_ext = !g_sb_ext;
   else if(StringFind(id, "SB_S") == 0) { int i = (int)StringToInteger(StringSubstr(id, 4)); if(i >= 0 && i < 3) g_sb_s[i] = !g_sb_s[i]; }
   else if(StringFind(id, "SB_D") == 0) g_sb_days = MathMax(1, MathMin(10, (int)StringToInteger(StringSubstr(id, 4))));
   else if(id == "SP_ON") g_sp_on = !g_sp_on;
   else if(id == "SP_NA") g_sp_na = !g_sp_na;
   else if(id == "FV_ON") g_fv_on = !g_fv_on;
   else if(id == "FV_KF") g_fv_keep = !g_fv_keep;
   else if(StringFind(id, "FV_M") == 0) g_fv_min = (int)StringToInteger(StringSubstr(id, 4)) / 100.0;
   else if(StringFind(id, "FV_L") == 0) g_fv_look = MathMax(50, MathMin(5000, (int)StringToInteger(StringSubstr(id, 4))));
   else if(StringFind(id, "FV_B") == 0) g_fv_bull = g_pal[(int)StringToInteger(StringSubstr(id, 4))];
   else if(StringFind(id, "FV_S") == 0) g_fv_bear = g_pal[(int)StringToInteger(StringSubstr(id, 4))];
   else if(id == "TZP") g_tz = (g_tz + TZ_N - 1) % TZ_N;              // 1.80: market hours
   else if(id == "TZN") g_tz = (g_tz + 1) % TZ_N;
   else if(StringFind(id, "MX_S") == 0) { int i = (int)StringToInteger(StringSubstr(id, 4)); if(i >= 0 && i < 4) g_xcs ^= 1 << i; g_hol_at = 0; }
   else if(id == "MX_LN") g_mx_ln = !g_mx_ln;
   else if(StringFind(id, "MK_C") == 0) g_mk_cm = MathMax(0, MathMin(240, (int)StringToInteger(StringSubstr(id, 4))));
   else if(StringFind(id, "MK_O") == 0) g_mk_om = MathMax(0, MathMin(240, (int)StringToInteger(StringSubstr(id, 4))));
   SetSave();
   AutoBuild();
  }

int Body(CDraw *d, const int x0, const int y0)
  {
   if(g_panel == 5)
      return AutoBody(x0, y0);
   if(g_panel == 1)
      return AlertBody(x0, y0);
   if(g_panel == 2)
      return TbSetBody(x0, y0);
   if(g_panel == 3)
      return ListBody(x0, y0);
   if(g_panel == 4)
      return SvpBody(x0, y0);
   if(SelCount() >= 2)
      return MultiBody(d, x0, y0);
   return CardBody(d, x0, y0);
  }

// next to the toolbar, or where the user put it
void CardPos(const int h, int &x, int &y)
  {
   if(g_cfree)
     {
      x = g_cfx;
      y = g_cfy;
     }
   else if(g_vert)
     {
      bool right = g_tx + g_tw / 2 > g_w / 2;
      x = right ? g_tx - 10 - PW : g_tx + g_tw + 10;
      y = g_ty;
     }
   else
     {
      bool below = g_ty + g_th / 2 < g_h / 2;
      x = g_tx + g_tw - PW;
      y = below ? g_ty + g_th + 10 : g_ty - 10 - h;
     }
   x = MathMax(4, MathMin(g_w - PW - 4, x));
   y = MathMax(4, MathMin(g_h - h - 4, y));
  }

void Card()
  {
   g_ch = 0;
   CDraw *d = NULL;
   if(g_panel == 0)
     {
      if(!HasSel() || g_hidden || !CardOn())
         return;
      d = g_d[g_sel];
     }
   g_pass = 1;
   g_lw = 0;
   Body(d, 0, 0);
   g_lw = MathMax(56, MathMin(110, g_lw));
   g_pass = 2;
   int hgt = Body(d, 0, 0);
   g_pass = 0;
   int x0, y0;
   CardPos(hgt, x0, y0);
   g_cx = x0;
   g_cy = y0;
   g_ch = hgt;
   Glass(g_ui, x0, y0, PW, hgt, 16, g_mode == 3);
   ZAdd("CARD", x0, y0, PW, hgt, "");
   Body(d, x0, y0);
  }

// ---------------- menus (1.60): templates, colours, width, style; under the button that opened them
bool InMenu(const int mx, const int my) { return g_menu != "" && g_mrw > 0 && mx >= g_mrx && mx < g_mrx + g_mrw && my >= g_mry && my < g_mry + g_mrh; }

void MenuClose()
  {
   if(g_menu == "")
      return;
   g_menu = "";
   g_mby = "";
   g_tsave = false;
   g_mrw = 0;
   FieldsReset();
  }

void MenuOpen(const string m, const string by)
  {
   if(g_menu == m && g_mby == by)
     {
      MenuClose();                                          // its button again: closed
      return;
     }
   MenuClose();
   for(int i = ZN - 1; i >= 0; i--)
      if(ZId[i] == by)
        {
         g_mnx = ZX[i];
         g_mny = ZY[i] + ZH[i] + 4;
         g_mnb = ZY[i] - 4;
         break;
        }
   g_menu = m;
   g_mby = by;
   g_mscroll = 0;
   g_pick = "";
  }

// one row of a menu: text on the left, a note on the right
void MenuRow(const string id, const int x, const int y, const int w, const int h, const string txt, const bool on, const string note = "",
             const bool tr = true, const string tip = "")
  {
   bool hov = g_uihover == id;
   BtnBg(g_ui, x, y, w, h, on, hov, U_ON, 7);
   Tx(g_ui, x + 12, y + h / 2, txt, on ? clrWhite : U_TXT, 9, false, AX_L | AY_M, tr);
   if(note != "")
      Tx(g_ui, x + w - 10, y + h / 2, note, on ? clrWhite : U_DIM, 8, false, AX_R | AY_M, false);
   ZAdd(id, x, y, w, h, tip);
  }

void Menu()
  {
   g_mrw = 0;
   if(g_menu == "")
      return;
   if(!HasSel() || g_hidden)
     {
      MenuClose();
      return;
     }
   CDraw *d = g_d[g_sel];
   int w = g_menu == "TPL" ? 270 : (g_menu == "QW" || g_menu == "QST" ? 160 : 260), rh = 30, h = 12;
   int idx[];
   int nt = 0, vis = 0, maxv = 0;
   if(g_menu == "TPL")
     {
      nt = TplList(d.type, idx);
      int fixed = 12 + 2 * rh + (g_tsave ? 36 : 0) + 9 + 9 + rh;   // save, default, name field, two dividers, export / import
      maxv = MathMax(3, (g_h - 16 - fixed - rh) / 28);
      g_mscroll = MathMax(0, MathMin(MathMax(0, nt - maxv), g_mscroll));
      vis = MathMin(nt, maxv);
      h = fixed + MathMax(1, vis) * 28 + (nt > vis ? rh : 0);
     }
   else if(g_menu == "QW")
      h = 12 + 4 * rh;
   else if(g_menu == "QST")
      h = 12 + 3 * rh;
   else
      h = 16 + 22 + (g_menu == "QTXC" ? rh + 4 : 0);
   int x = MathMax(4, MathMin(PlotW() - w - 4, g_mnx)), y = g_mny;
   if(y + h > g_h - 4)
      y = g_mnb - h;
   y = MathMax(4, MathMin(g_h - h - 4, y));
   g_mrx = x; g_mry = y; g_mrw = w; g_mrh = h;
   Glass(g_ui, x, y, w, h, 12, true);
   ZAdd("MNBG", x, y, w, h, "");
   int rx = x + 6, rw = w - 12, ry = y + 6;
   if(g_menu == "TPL")
     {
      MenuRow("MNSAVE", rx, ry, rw, rh - 2, "Save template as…", g_tsave);
      ry += rh;
      if(g_tsave)
        {
         string sug = d.text != "" ? d.text : TypeName(d.type) + " " + IntegerToString(TplCount(d.type) + 1);
         Field("TPN", rx + 4, ry + 2, rw - 8, 28, sug, "Template name, then Enter (the same name replaces it)");
         ry += 36;
        }
      MenuRow("MNDEF", rx, ry, rw, rh - 2, "Apply default template", false, "", true, "Back to the factory style");
      ry += rh;
      g_ui.Ln(rx + 4, ry + 4, rx + rw - 4, ry + 4, U_INK, 1, 0, g_dark ? 0.14 : 0.12);
      ry += 9;
      if(nt == 0)
        {
         Tx(g_ui, rx + 12, ry + 14, "No templates yet", U_DIM, 9, false, AX_L | AY_M);
         ry += 28;
        }
      for(int j = g_mscroll; j < g_mscroll + vis; j++)
        {
         int k = idx[j];
         string id = "MNT" + IntegerToString(k), xid = "MNX" + IntegerToString(k);
         bool hov = g_uihover == id || g_uihover == xid;
         BtnBg(g_ui, rx, ry, rw, 26, false, hov, U_ON, 7);
         g_ui.Disc(rx + 14, ry + 12.5, 4.5, StyleClr(g_tpS[k]), 1.0);
         g_ui.Ring(rx + 14, ry + 12.5, 4.5, 1.0, U_INK, 0.2);
         Tx(g_ui, rx + 26, ry + 13, TplName(k), U_TXT, 9, false, AX_L | AY_M, false);
         ZAdd(id, rx, ry, rw, 26, "Apply this template");
         if(hov)
           {
            double cx = rx + rw - 14, cy = ry + 13;
            bool xh = g_uihover == xid;
            g_ui.Disc(cx, cy, 8, C'242,54,69', xh ? 1.0 : 0.75);
            g_ui.Ln(cx - 3, cy - 3, cx + 3, cy + 3, clrWhite, 1.4);
            g_ui.Ln(cx - 3, cy + 3, cx + 3, cy - 3, clrWhite, 1.4);
            ZAdd(xid, (int)cx - 10, ry, 20, 26, "Delete this template");
           }
         else if(j < 9)
            Tx(g_ui, rx + rw - 10, ry + 13, "Shift+" + IntegerToString(j + 1), U_DIM, 8, false, AX_R | AY_M, false);
         ry += 28;
        }
      if(nt > vis)
        {
         int hw = (rw - 4) / 2;
         MenuRow("MNUP", rx, ry, hw, rh - 4, "▲", false, "", false, "Up");
         MenuRow("MNDN", rx + hw + 4, ry, hw, rh - 4, "▼", false, IntegerToString(g_mscroll + 1) + "-" + IntegerToString(g_mscroll + vis) + " / " + IntegerToString(nt),
                 false, "Down");
         ry += rh;
        }
      g_ui.Ln(rx + 4, ry + 4, rx + rw - 4, ry + 4, U_INK, 1, 0, g_dark ? 0.14 : 0.12);
      ry += 9;
      int hw = (rw - 4) / 2;
      MenuRow("MNEXP", rx, ry, hw, rh - 2, "Export", false, "", true, "All templates to MQL5/Files/SlotDraw/templates.txt");
      MenuRow("MNIMP", rx + hw + 4, ry, hw, rh - 2, "Import", false, "", true, "From MQL5/Files/SlotDraw/templates.txt (the same name is replaced)");
     }
   else if(g_menu == "QW")
     {
      for(int i = 1; i <= 4; i++)
        {
         string id = "W" + IntegerToString(i);
         bool on = d.width == i, hov = g_uihover == id;
         BtnBg(g_ui, rx, ry, rw, rh - 2, on, hov, U_ON, 7);
         g_ui.Ln(rx + 14, ry + 14, rx + 70, ry + 14, on ? clrWhite : U_TXT, i);
         Tx(g_ui, rx + rw - 12, ry + 14, IntegerToString(i) + "px", on ? clrWhite : U_DIM, 9, false, AX_R | AY_M, false);
         ZAdd(id, rx, ry, rw, rh - 2, "Line width");
         ry += rh;
        }
     }
   else if(g_menu == "QST")
     {
      string sn[3] = {"Solid", "Dashed", "Dotted"};
      for(int i = 0; i < 3; i++)
        {
         string id = "ST" + IntegerToString(i);
         bool on = d.style == i, hov = g_uihover == id;
         BtnBg(g_ui, rx, ry, rw, rh - 2, on, hov, U_ON, 7);
         g_ui.Ln(rx + 14, ry + 14, rx + 64, ry + 14, on ? clrWhite : U_TXT, 2, i);
         Tx(g_ui, rx + rw - 12, ry + 14, sn[i], on ? clrWhite : U_DIM, 9, false, AX_R | AY_M);
         ZAdd(id, rx, ry, rw, rh - 2, "Line style");
         ry += rh;
        }
     }
   else
     {
      string pre = g_menu == "QCLR" ? "CLR" : (g_menu == "QFIL" ? "FIL" : "TXC");
      color cur = pre == "CLR" ? d.clr : (pre == "FIL" ? d.fill : LabelClr(d));
      Swatches(pre, rx + 2, ry + 2, rx + rw - 2, cur);
      ry += 30;
      if(pre == "TXC")
         MenuRow("LBA", rx, ry, rw, rh - 2, "Line colour", d.tclr == clrNONE, "", true, "The text in the line's colour");
     }
  }

// the box around a drawing on the screen (handles, or its points)
bool DrawBox(CDraw *d, int &x0, int &y0, int &x1, int &y1)
  {
   int hx[], hy[];
   int n = Handles(d, hx, hy);
   if(n == 0)
     {
      ArrayResize(hx, d.N());
      ArrayResize(hy, d.N());
      for(int i = 0; i < d.N(); i++)
         if(XY(d.t[i], d.p[i], hx[n], hy[n]))
            n++;
     }
   if(n == 0)
      return false;
   x0 = x1 = hx[0];
   y0 = y1 = hy[0];
   for(int i = 1; i < n; i++)
     {
      x0 = MathMin(x0, hx[i]); x1 = MathMax(x1, hx[i]);
      y0 = MathMin(y0, hy[i]); y1 = MathMax(y1, hy[i]);
     }
   return true;
  }

// one button of the quick bar; bar: the colour under it (clrNONE: none)
void QbBtn(const string id, const int x, const int y, const int w, const string icon, const color bar, const string tip, const bool on = false)
  {
   bool hov = g_uihover == id, open = g_menu != "" && g_mby == id;
   if(hov && id == "QBDEL")
      g_ui.RRect(x, y, w, 30, 8, C'242,54,69', 0.18);
   else
      BtnBg(g_ui, x, y, w, 30, on || open, hov, U_ON, 8);
   color ic = on || open ? clrWhite : (hov ? (id == "QBDEL" ? C'242,54,69' : U_TXT) : U_DIM);
   double cy = bar != clrNONE ? y + 13.5 : y + 14.5;
   if(icon == "TXT")
      Tx(g_ui, x + w / 2, (int)cy, "T", ic, 11, true, AX_C | AY_M, false);
   else if(icon != "")
      Icon(g_ui, icon, x + (w - 1) / 2.0, cy, ic, 0.72);
   if(bar != clrNONE)
     {
      g_ui.RRect(x + 8, y + 23, w - 16, 3.5, 1.5, bar, 1.0);
      g_ui.RLine(x + 8, y + 23, w - 16, 3.5, 1.5, U_INK, 0.25, 0.25, 1);
     }
   ZAdd(id, x, y, w, 30, tip);
  }

// the quick bar over the selected drawing, like TradingView: templates, colours, width, style, alert, lock, delete, the card
void QuickBar()
  {
   if(g_panel != 0 || !HasSel() || g_hidden || g_drag || g_new != NULL || g_tool != 0 || g_mode == 5)
      return;
   CDraw *d = g_d[g_sel];
   int t = d.type;
   if(t == T_RULER)
      return;
   bool fil = t == T_BOX || t == T_CHAN || t == T_GANN || t == T_FIB || t == T_FIBX || t == T_TEXT;
   bool txt = LabelPos(t);
   bool wid = t != T_LONG && t != T_SHORT && t != T_VP && t != T_TEXT;
   bool sty = wid && t != T_BRUSH;
   bool alr = t == T_TREND || t == T_HLINE || t == T_BOX || t == T_RAY;
   string ids[10];
   int ws[10], n = 0;
   ids[n] = "QBTPL"; ws[n++] = 32;
   ids[n] = "QBCLR"; ws[n++] = 32;
   if(fil) { ids[n] = "QBFIL"; ws[n++] = 32; }
   if(txt) { ids[n] = "QBTXC"; ws[n++] = 32; }
   if(wid) { ids[n] = "QBW"; ws[n++] = 52; }
   if(sty) { ids[n] = "QBST"; ws[n++] = 40; }
   if(alr) { ids[n] = "QBALR"; ws[n++] = 32; }
   ids[n] = "QBLCK"; ws[n++] = 32;
   ids[n] = "QBDEL"; ws[n++] = 32;
   ids[n] = "QBSET"; ws[n++] = 32;
   int bw = 8 + 16, bh = 38;                                 // 1.70: 16 px for the grip
   for(int i = 0; i < n; i++)
      bw += ws[i] + (i > 0 ? 2 : 0);
   int x0, y0, x1, y1;
   if(!DrawBox(d, x0, y0, x1, y1))
      return;
   int x = (x0 + x1) / 2 - bw / 2, y = y0 - 18 - bh;
   if(y < 4)
      y = y1 + 18;
   x = MathMax(4, MathMin(PlotW() - bw - 4, x));
   y = MathMax(4, MathMin(g_h - bh - 4, y));
   if(g_ch > 0 && x < g_cx + PW + 8 && x + bw > g_cx - 8 && y < g_cy + g_ch + 8 && y + bh > g_cy - 8)
     {
      x = g_cx + PW / 2 > PlotW() / 2 ? g_cx - bw - 10 : g_cx + PW + 10;   // clear of the card
      x = MathMax(4, MathMin(PlotW() - bw - 4, x));
     }
   if(g_qbx >= 0 && g_qby >= 0)                             // 1.70: where its grip left it
     {
      x = MathMax(4, MathMin(PlotW() - bw - 4, g_qbx));
      y = MathMax(4, MathMin(g_h - bh - 4, g_qby));
     }
   g_qbx0 = x;
   g_qby0 = y;
   g_qbw = bw;
   g_qbh = bh;
   Glass(g_ui, x, y, bw, bh, 12, true);
   ZAdd("QBBG", x, y, bw, bh, "");
   bool gh = g_uihover == "QBGRIP" || g_mode == 9;
   for(int i = -1; i <= 1; i++)
      for(int j = 0; j < 2; j++)
         g_ui.Disc(x + 9 + j * 5, y + bh / 2.0 + i * 5, 1.4, gh ? U_TXT : U_DIM, 0.9);
   ZAdd("QBGRIP", x, y, 18, bh, "Drag: move the bar · double click: back above the drawing");
   int bx = x + 4 + 16, by = y + 4;
   for(int i = 0; i < n; i++)
     {
      string id = ids[i];
      if(id == "QBTPL") QbBtn(id, bx, by, ws[i], "TPLI", clrNONE, "Templates");
      else if(id == "QBCLR") QbBtn(id, bx, by, ws[i], "PEN", d.clr, "Line colour");
      else if(id == "QBFIL") QbBtn(id, bx, by, ws[i], "BKT", d.fill, "Fill colour");
      else if(id == "QBTXC") QbBtn(id, bx, by, ws[i], "TXT", LabelClr(d), "Text colour");
      else if(id == "QBW")
        {
         QbBtn(id, bx, by, ws[i], "", clrNONE, "Line width");
         bool hv = g_uihover == id || g_mby == id;
         color c = g_menu != "" && g_mby == id ? clrWhite : (hv ? U_TXT : U_DIM);
         g_ui.Ln(bx + 8, by + 15, bx + 18, by + 15, c, MathMin(3, d.width));
         Tx(g_ui, bx + ws[i] - 7, by + 15, IntegerToString(d.width) + "px", c, 8, false, AX_R | AY_M, false);
        }
      else if(id == "QBST")
        {
         QbBtn(id, bx, by, ws[i], "", clrNONE, "Line style");
         color c = g_menu != "" && g_mby == id ? clrWhite : (g_uihover == id ? U_TXT : U_DIM);
         g_ui.Ln(bx + 8, by + 15, bx + ws[i] - 8, by + 15, c, 2, d.style);
        }
      else if(id == "QBALR") QbBtn(id, bx, by, ws[i], "ALR", clrNONE, d.al != AL_OFF ? "Alert (on): open its settings" : "Alert: open its settings", d.al != AL_OFF);
      else if(id == "QBLCK") QbBtn(id, bx, by, ws[i], d.lock ? "LOCK" : "UNLOCK", clrNONE, d.lock ? "Locked: click to unlock" : "Lock: it cannot be moved", d.lock);
      else if(id == "QBDEL") QbBtn(id, bx, by, ws[i], "TRASH", clrNONE, "Delete (Delete key)");
      else QbBtn(id, bx, by, ws[i], "GEAR", clrNONE, CardOn() ? "Hide the settings card" : "Show the settings card", CardOn());
      bx += ws[i] + 2;
     }
  }

// ---------------- render
void RenderDraw()
  {
   g_back.Erase(0);
   g_front.Erase(0);
   g_front.m_crisp = false;                                 // 1.60: always smooth; the halo switch is only the glow
   if(g_inv)
     {
      InvChart();
      MirDraw();                                            // 1.70: other programs' lines, boxes, texts
      InvTrades();                                          // 1.70: positions and pending orders of this symbol
     }
   if(!g_hidden)
     {
      AutoDraw();
      for(int i = 0; i < ArraySize(g_sv); i++)
         VpBars(g_sv[i], true, 0);
      for(int i = 0; i < DCount(); i++)
         if(Visible(g_d[i]))
            DrawOne(g_d[i], IsTarget(i), i == g_hover && g_tool == 0 && !g_drag);
      if(g_new != NULL)
         DrawOne(g_new, true, false);
      DragTip();
     }
   if(g_mode == 5)                                       // the rubber band of Shift + drag
     {
      int x = MathMin(g_bx0, g_mx), y = MathMin(g_by0, g_my), w = MathAbs(g_mx - g_bx0) + 1, h = MathAbs(g_my - g_by0) + 1;
      g_front.RRect(x, y, w, h, 4, U_ON, 0.10);
      g_front.RLine(x, y, w, h, 4, U_ON, 0.9, 0.9, 1.2);
     }
   if(g_inv)
      InvScale();
   g_back.Update(false);
   g_front.Update(false);
   g_need_d = false;
  }

void RenderUi()
  {
   g_ui.Erase(0);
   ZN = 0;
   ArrayResize(g_eds, 0);
   InvBadge();
   Toolbar();
   NavButtons();
   SessionPanel();
   Card();
   QuickBar();
   Flyout();
   Menu();
   FieldSweep();                                            // text fields not shown this frame go
   ToastDraw();
   g_ui.Update(false);
   string tip = "\n";
   int zi = ZIndex(g_mx, g_my);
   if(zi >= 0 && ZTip[zi] != "" && g_mode == 0)
      tip = LangTr(ZTip[zi]);
   ObjectSetString(0, SD + "UI", OBJPROP_TOOLTIP, tip);
   g_need_u = false;
  }

void Render()
  {
   if(!Layers())
      return;
   Look();
   int psw = g_inv ? InvScaleW() : 0;
   if(psw != g_psw)
     {
      g_psw = psw;
      Need();
     }
   if(g_need_u)
      TbLayout();                                       // the price tags keep clear of the toolbar
   if(g_need_d)
      RenderDraw();
   if(g_need_u)
      RenderUi();
   CdRun(false);                                         // 1.71: the candle countdown follows the price
   ChartRedraw();
   g_render_at = GetTickCount();
  }

void Changed()
  {
   g_save = true;
   g_save_at = GetTickCount();
   g_shot_at = GetTickCount() + 2500;
   Need();
  }

// ---------------- files: the drawings of a symbol; styles, templates and the toolbar of all symbols
string FileOf(const string sym)
  {
   string s = sym;
   string bad = "\\/:*?\"<>|";
   for(int i = 0; i < StringLen(bad); i++)
      StringReplace(s, StringSubstr(bad, i, 1), "_");
   return "SlotDraw\\" + s + ".txt";
  }

string FileName() { return FileOf(_Symbol); }

string RevKey(const string sym) { return "SD_REV_" + sym; }

void SaveFile()
  {
   FolderCreate("SlotDraw");
   int h = FileOpen(FileName(), FILE_WRITE | FILE_TXT | FILE_UNICODE);
   if(h == INVALID_HANDLE)
      return;
   for(int i = 0; i < DCount(); i++)
      if(g_d[i].type != T_RULER || g_d[i].pin)              // a passing ruler is not kept
         FileWriteString(h, DLine(g_d[i]) + "\r\n");
   FileClose(h);
   g_save = false;
   g_rev = GV(RevKey(_Symbol), 0) + 1;                // other charts of this symbol load it again
   GlobalVariableSet(RevKey(_Symbol), g_rev);
  }

void LoadFile()
  {
   DClear();
   int h = FileOpen(FileName(), FILE_READ | FILE_TXT | FILE_UNICODE);
   if(h == INVALID_HANDLE)
      return;
   while(!FileIsEnding(h))
     {
      string ln = FileReadString(h);
      StringTrimRight(ln);
      if(ln == "")
         continue;
      if(StringFind(ln, "#def") == 0)                   // 1.00 kept the tool styles here: used once, when there are none yet
        {
         if(g_set_loaded)
            continue;
         string parts[];
         int n = StringSplit(ln, '|', parts);
         for(int i = 1; i < n; i++)
           {
            string v[];
            if(StringSplit(parts[i], ',', v) != 6)
               continue;
            int t = (int)StringToInteger(v[0]);
            if(t < 1 || t > 9)
               continue;
            g_def[t].clr = (color)StringToInteger(v[1]); g_def[t].width = (int)StringToInteger(v[2]); g_def[t].style = (int)StringToInteger(v[3]);
            g_def[t].fill = (color)StringToInteger(v[4]); g_def[t].op = (int)StringToInteger(v[5]);
            DFix(g_def[t]);
           }
         continue;
        }
      CDraw *d = DParse(ln);
      if(d != NULL)
         DAdd(d);
     }
   FileClose(h);
  }

string SetFile() { return "SlotDraw\\settings.txt"; }

void SetSave()
  {
   g_set_save = true;
   g_set_at = GetTickCount();
  }

void SaveSettings()
  {
   FolderCreate("SlotDraw");
   int h = FileOpen(SetFile(), FILE_WRITE | FILE_TXT | FILE_UNICODE);
   if(h == INVALID_HANDLE)
      return;
   string o = "order2:";
   for(int i = 0; i < ArraySize(g_items); i++)
      o += (i > 0 ? "," : "") + g_items[i];
   FileWriteString(h, o + "\r\n");
   string gr = "grp:";
   for(int g = 0; g < NGR; g++)
      gr += (g > 0 ? "," : "") + IntegerToString(g_gcur[g]);
   FileWriteString(h, gr + "\r\n");
   FileWriteString(h, StringFormat("svp:%d,%d,%d,%d,%d,%d,%d,%d\r\n", (int)g_svp, (int)g_svs[0], (int)g_svs[1], (int)g_svs[2], g_svd, g_svr, g_sva,
                                   (int)g_svpoc));
   FileWriteString(h, StringFormat("auto:%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d\r\n",
                                   (int)g_lv_pd, (int)g_lv_do, (int)g_lv_wo, (int)g_lv_pw, (int)g_lv_sh, (int)g_lv_al,
                                   (int)g_sb_on, (int)g_sb_s[0], (int)g_sb_s[1], (int)g_sb_s[2], g_sb_days, (int)g_sb_ext,
                                   (int)g_sp_on, (int)g_sp_fold, (int)g_sp_sec[0], (int)g_sp_sec[1], (int)g_sp_sec[2], (int)g_sp_na,
                                   (int)g_fv_on, (int)g_fv_keep, (int)MathRound(g_fv_min * 100), g_fv_look, (int)g_fv_bull, (int)g_fv_bear));
   FileWriteString(h, StringFormat("mkt:%d,%d,%d,%d,%d,%d\r\n", g_tz, g_xcs, (int)g_mx_ln, g_mk_cm, g_mk_om, (int)g_sp_sec[3]));   // 1.80
   FileWriteString(h, "tch:" + DoubleToString(g_touch, 2) + "\r\n");
   string rc = "rc:";
   for(int i = 0; i < ArraySize(g_rc); i++)
      rc += (i > 0 ? "," : "") + IntegerToString((int)g_rc[i]);
   FileWriteString(h, rc + "\r\n");
   for(int t = 1; t <= T_LAST; t++)
      FileWriteString(h, "def:" + IntegerToString(t) + ":" + DStyle(g_def[t]) + "\r\n");
   for(int k = 0; k < ArraySize(g_tpT); k++)
      FileWriteString(h, "tpl:" + IntegerToString(g_tpT[k]) + ":" + g_tpS[k] + "\r\n");
   FileClose(h);
   g_set_save = false;
  }

void ItemsDefault()
  {
   ArrayResize(g_items, NIT);
   for(int i = 0; i < NIT; i++)
      g_items[i] = IT_ALL[i];
  }

// the toolbar order from the file: known buttons once each, missing ones at the end
void ItemsFrom(const string s)
  {
   string parts[];
   int n = StringSplit(s, ',', parts);
   ArrayResize(g_items, 0);
   for(int i = 0; i < n; i++)
     {
      bool known = false;
      for(int k = 0; k < NIT; k++)
         if(IT_ALL[k] == parts[i]) { known = true; break; }
      if(!known || ItemIndex(parts[i]) >= 0)
         continue;
      int m = ArraySize(g_items);
      ArrayResize(g_items, m + 1);
      g_items[m] = parts[i];
     }
   for(int k = 0; k < NIT; k++)
      if(ItemIndex(IT_ALL[k]) < 0)
        {
         int m = ArraySize(g_items), at = m;
         if(IT_ALL[k] == "INV" && ItemIndex("RESET") >= 0)
            at = ItemIndex("RESET") + 1;                    // a new button goes beside its neighbour
         ArrayResize(g_items, m + 1);
         for(int i = m; i > at; i--)
            g_items[i] = g_items[i - 1];
         g_items[at] = IT_ALL[k];
        }
  }

// one key of a "k=v|k=v" string
string KeyVal(const string s, const string k)
  {
   string kv[];
   int n = StringSplit(s, '|', kv);
   for(int i = 0; i < n; i++)
      if(StringFind(kv[i], k + "=") == 0)
         return StringSubstr(kv[i], StringLen(k) + 1);
   return "";
  }

string TplName(const int k) { return k >= 0 && k < ArraySize(g_tpS) ? KeyVal(g_tpS[k], "nm") : ""; }

// a tool's templates, A to Z (the menu, the tool lists and Shift+1..9 use this order)
int TplList(const int t, int &idx[])
  {
   ArrayResize(idx, 0);
   int n = 0;
   for(int k = 0; k < ArraySize(g_tpT); k++)
      if(g_tpT[k] == t)
        {
         ArrayResize(idx, n + 1);
         idx[n++] = k;
        }
   for(int i = 1; i < n; i++)
      for(int j = i; j > 0 && StringCompare(TplName(idx[j - 1]), TplName(idx[j]), false) > 0; j--)
        {
         int q = idx[j]; idx[j] = idx[j - 1]; idx[j - 1] = q;
        }
   return n;
  }

int TplFind(const int t, const string nm)
  {
   for(int k = 0; k < ArraySize(g_tpT); k++)
      if(g_tpT[k] == t && StringCompare(TplName(k), nm, false) == 0)
         return k;
   return -1;
  }

// the look, the label text and the name
string TplOf(CDraw *d, const string nm) { return DStyle(d) + "|txt=" + Clean(d.text) + "|nm=" + Clean(nm); }

void TplApplyTo(CDraw *d, const int k)
  {
   if(k < 0 || k >= ArraySize(g_tpS))
      return;
   DStyleApply(d, g_tpS[k]);
   string tx = KeyVal(g_tpS[k], "txt");
   if(tx != "")
      d.text = tx;                                          // a template with a label brings it; one without keeps yours
  }

// save under a name (the same name of the same tool: replaced, like TradingView)
bool TplSaveAs(CDraw *d, string nm)
  {
   StringTrimLeft(nm);
   StringTrimRight(nm);
   nm = Clean(nm);
   if(nm == "")
      return false;
   int k = TplFind(d.type, nm);
   if(k >= 0)
      g_tpS[k] = TplOf(d, nm);
   else
     {
      if(TplCount(d.type) >= TPL_MAX)
        {
         Toast("Up to 50 templates per tool");
         return false;
        }
      TplAdd(d.type, TplOf(d, nm));
     }
   SetSave();
   Toast("Template saved");
   return true;
  }

// the templates of the selected drawings' tool onto them
void TplUse(const int k)
  {
   if(!HasSel() || k < 0 || k >= ArraySize(g_tpT))
      return;
   Snap();
   for(int i = 0; i < DCount(); i++)
      if(IsTarget(i) && g_d[i].type == g_tpT[k])
         TplApplyTo(g_d[i], k);
   if(SelCount() == 1)
      Remember(g_d[g_sel]);
   FieldsReset();
   Changed();
  }

// Shift+1..9: a template of the selected drawing's tool (or of the tool being drawn with)
void TplHot(const int n)
  {
   bool next = g_tool > 0 && g_new == NULL;                 // a tool picked: its next drawing; else the selected drawing
   int t = next ? g_tool : (HasSel() && g_new == NULL ? g_d[g_sel].type : 0);
   if(t <= 0)
     {
      Toast("Select a drawing or pick a tool first");
      return;
     }
   int idx[];
   if(n >= TplList(t, idx))
     {
      Toast("No template with that number for this tool");
      return;
     }
   if(next)
      g_tpend = idx[n];
   else
      TplUse(idx[n]);
   Toast(TypeName(t) + " · " + TplName(idx[n]));
  }

// all templates to a file (another computer: copy it there and import)
string TplFile() { return "SlotDraw\\templates.txt"; }

void TplExport()
  {
   FolderCreate("SlotDraw");
   int h = FileOpen(TplFile(), FILE_WRITE | FILE_TXT | FILE_UNICODE);
   if(h == INVALID_HANDLE)
     {
      Toast("The file could not be written");
      return;
     }
   for(int k = 0; k < ArraySize(g_tpT); k++)
      FileWriteString(h, "tpl:" + IntegerToString(g_tpT[k]) + ":" + g_tpS[k] + "\r\n");
   FileClose(h);
   Toast("Templates saved: MQL5/Files/SlotDraw/templates.txt");
  }

void TplImport()
  {
   int h = FileOpen(TplFile(), FILE_READ | FILE_TXT | FILE_UNICODE);
   if(h == INVALID_HANDLE)
     {
      Toast("Put templates.txt in MQL5/Files/SlotDraw first");
      return;
     }
   int c = 0;
   while(!FileIsEnding(h))
     {
      string ln = FileReadString(h);
      StringTrimRight(ln);
      if(StringFind(ln, "tpl:") != 0)
         continue;
      int a = StringFind(ln, ":", 4);
      if(a < 0)
         continue;
      int t = (int)StringToInteger(StringSubstr(ln, 4, a - 4));
      string st = StringSubstr(ln, a + 1), nm = KeyVal(st, "nm");
      if(t < 1 || t > T_LAST || nm == "")
         continue;
      int k = TplFind(t, nm);
      if(k >= 0)
         g_tpS[k] = st;
      else if(TplCount(t) < TPL_MAX)
         TplAdd(t, st);
      else
         continue;
      c++;
     }
   FileClose(h);
   SetSave();
   Toast("Templates imported: " + IntegerToString(c));
  }

void TplAdd(const int t, const string s)
  {
   int n = ArraySize(g_tpT);
   ArrayResize(g_tpT, n + 1);
   ArrayResize(g_tpS, n + 1);
   g_tpT[n] = t;
   g_tpS[n] = s;
  }

void TplDel(const int k)
  {
   int n = ArraySize(g_tpT);
   if(k < 0 || k >= n)
      return;
   for(int i = k; i < n - 1; i++)
     {
      g_tpT[i] = g_tpT[i + 1];
      g_tpS[i] = g_tpS[i + 1];
     }
   ArrayResize(g_tpT, n - 1);
   ArrayResize(g_tpS, n - 1);
  }

void RecentAdd(const color c)
  {
   int n = ArraySize(g_rc), k = -1;
   for(int i = 0; i < n; i++)
      if(g_rc[i] == c)
         k = i;
   if(k < 0)
     {
      ArrayResize(g_rc, MathMin(8, n + 1));
      k = ArraySize(g_rc) - 1;
     }
   for(int i = k; i > 0; i--)
      g_rc[i] = g_rc[i - 1];
   g_rc[0] = c;
   SetSave();
  }

bool LoadSettings()
  {
   int h = FileOpen(SetFile(), FILE_READ | FILE_TXT | FILE_UNICODE);
   if(h == INVALID_HANDLE)
      return false;
   ArrayResize(g_tpT, 0);
   ArrayResize(g_tpS, 0);
   while(!FileIsEnding(h))
     {
      string ln = FileReadString(h);
      StringTrimRight(ln);
      string v[];
      if(StringFind(ln, "order2:") == 0)                // 1.10 had one button per tool: that order is not kept
         ItemsFrom(StringSubstr(ln, 7));
      else if(StringFind(ln, "grp:") == 0)
        {
         int n = StringSplit(StringSubstr(ln, 4), ',', v);
         for(int g = 0; g < MathMin(n, NGR); g++)
           {
            int t = (int)StringToInteger(v[g]);
            if(ToolGroup(t) == g)
               g_gcur[g] = t;
           }
        }
      else if(StringFind(ln, "svp:") == 0 && StringSplit(StringSubstr(ln, 4), ',', v) == 8)
        {
         g_svp = v[0] == "1"; g_svs[0] = v[1] == "1"; g_svs[1] = v[2] == "1"; g_svs[2] = v[3] == "1";
         g_svd = MathMax(1, MathMin(10, (int)StringToInteger(v[4])));
         g_svr = MathMax(4, MathMin(200, (int)StringToInteger(v[5])));
         g_sva = MathMax(10, MathMin(100, (int)StringToInteger(v[6])));
         g_svpoc = v[7] == "1";
        }
      else if(StringFind(ln, "auto:") == 0 && StringSplit(StringSubstr(ln, 5), ',', v) >= 24)
        {
         g_lv_pd = v[0] == "1"; g_lv_do = v[1] == "1"; g_lv_wo = v[2] == "1"; g_lv_pw = v[3] == "1"; g_lv_sh = v[4] == "1"; g_lv_al = v[5] == "1";
         g_sb_on = v[6] == "1"; g_sb_s[0] = v[7] == "1"; g_sb_s[1] = v[8] == "1"; g_sb_s[2] = v[9] == "1";
         g_sb_days = MathMax(1, MathMin(10, (int)StringToInteger(v[10]))); g_sb_ext = v[11] == "1";
         g_sp_on = v[12] == "1"; g_sp_fold = v[13] == "1"; g_sp_sec[0] = v[14] == "1"; g_sp_sec[1] = v[15] == "1"; g_sp_sec[2] = v[16] == "1";
         g_sp_na = v[17] == "1"; g_fv_on = v[18] == "1"; g_fv_keep = v[19] == "1";
         g_fv_min = MathMax(1, (int)StringToInteger(v[20])) / 100.0; g_fv_look = MathMax(50, MathMin(5000, (int)StringToInteger(v[21])));
         g_fv_bull = (color)StringToInteger(v[22]); g_fv_bear = (color)StringToInteger(v[23]);
        }
      else if(StringFind(ln, "mkt:") == 0 && StringSplit(StringSubstr(ln, 4), ',', v) >= 6)
        {
         g_tz = MathMax(0, MathMin(TZ_N - 1, (int)StringToInteger(v[0]))); g_xcs = (int)StringToInteger(v[1]) & 15; g_mx_ln = v[2] == "1";
         g_mk_cm = MathMax(0, MathMin(240, (int)StringToInteger(v[3]))); g_mk_om = MathMax(0, MathMin(240, (int)StringToInteger(v[4])));
         g_sp_sec[3] = v[5] == "1";
        }
      else if(StringFind(ln, "tch:") == 0)
         g_touch = MathMax(0.0, StringToDouble(StringSubstr(ln, 4)));
      else if(StringFind(ln, "rc:") == 0)
        {
         int n = StringSplit(StringSubstr(ln, 3), ',', v);
         ArrayResize(g_rc, 0);
         for(int i = 0; i < MathMin(n, 8); i++)
           {
            if(v[i] == "")
               continue;
            int m = ArraySize(g_rc);
            ArrayResize(g_rc, m + 1);
            g_rc[m] = (color)StringToInteger(v[i]);
           }
        }
      else if(StringFind(ln, "def:") == 0 || StringFind(ln, "tpl:") == 0)
        {
         int a = StringFind(ln, ":", 4);
         if(a < 0)
            continue;
         int t = (int)StringToInteger(StringSubstr(ln, 4, a - 4));
         if(t < 1 || t > T_LAST)
            continue;
         string st = StringSubstr(ln, a + 1);
         if(StringFind(ln, "def:") == 0)
            DStyleApply(g_def[t], st);
         else
            TplAdd(t, st);
        }
     }
   FileClose(h);
   for(int k = 0; k < ArraySize(g_tpT); k++)              // templates from before 1.60: "Template 1", "Template 2" ...
      if(KeyVal(g_tpS[k], "nm") == "")
        {
         int c = 0;
         for(int j = 0; j <= k; j++)
            if(g_tpT[j] == g_tpT[k])
               c++;
         g_tpS[k] += "|nm=Template " + IntegerToString(c);
        }
   return true;
  }

// the style each tool starts with
CDraw *Factory(const int t)
  {
   CDraw *f = FactoryRaw(t);
   DFix(f);
   return f;
  }

CDraw *FactoryRaw(const int t)
  {
   CDraw *d = new CDraw();
   d.type = t;
   if(t == T_HLINE) d.clr = C'255,152,0';
   if(t == T_VLINE) { d.clr = C'120,123,134'; d.width = 1; d.style = 1; }
   if(t == T_BOX) { d.width = 1; d.op = 15; }
   if(t == T_TEXT) { d.clr = C'255,255,255'; d.op = 0; }
   if(t == T_BRUSH) { d.clr = C'242,54,69'; d.width = 3; }
   if(t == T_GANN) { d.clr = C'120,123,134'; d.width = 1; d.style = 1; d.op = 12; }
   if(t == T_VP) { d.clr = C'41,98,255'; d.op = 50; }
   if(t == T_FIB) { d.clr = C'120,123,134'; d.width = 1; d.op = 10; d.glp = FIB_DEF; }
   if(t == T_FIBX) { d.clr = C'120,123,134'; d.width = 1; d.op = 10; d.glp = FIBX_DEF; }
   if(t == T_CHAN) { d.width = 2; d.op = 10; d.mid = true; }
   if(t == T_LONG || t == T_SHORT) { d.clr = C'120,123,134'; d.fill = C'8,153,129'; d.dclr = C'242,54,69'; d.op = 20; }
   if(t == T_AVWAP) { d.clr = C'156,39,176'; d.width = 2; d.op = 8; d.bnd = 1; }
   if(t == T_RAY) { d.clr = C'255,152,0'; d.width = 1; }
   if(t == T_RULER) { d.clr = C'41,98,255'; d.dclr = C'242,54,69'; }
   return d;
  }

CDraw *NewDraw(const int type)
  {
   CDraw *d = new CDraw();
   d.type = type;
   DStyleApply(d, DStyle(g_def[type]));
   if(type == T_TEXT && !g_dark && d.clr == C'255,255,255')
      d.clr = C'19,23,34';
   if(type == T_TEXT)
      d.text = LangTrPlain("Text");
   if(g_tpend >= 0 && g_tpend < ArraySize(g_tpT) && g_tpT[g_tpend] == type)
      TplApplyTo(d, g_tpend);                               // picked from the tool list or with Shift+1..9
   return d;
  }

// the style of the selected drawing becomes the style its tool starts with (all symbols)
void Remember(CDraw *d)
  {
   if(d.type < 1 || d.type > T_LAST)
      return;
   DStyleApply(g_def[d.type], DStyle(d));
   SetSave();
  }

// ---------------- magnet: the open, high, low or close of the bar under the mouse
void Magnet(const int y, datetime &t, double &p)
  {
   if(!g_magnet)
      return;
   datetime last = iTime(_Symbol, _Period, 0);
   if(t > last)
      return;
   int sh = iBarShift(_Symbol, _Period, t, false);
   if(sh < 0)
      return;
   datetime bt = iTime(_Symbol, _Period, sh);
   double v[4];
   v[0] = iOpen(_Symbol, _Period, sh); v[1] = iHigh(_Symbol, _Period, sh); v[2] = iLow(_Symbol, _Period, sh); v[3] = iClose(_Symbol, _Period, sh);
   int best = -1, bd = MathMax(4, InpMagnetPx);
   for(int k = 0; k < 4; k++)
     {
      int xx, yy;
      if(XY(bt, v[k], xx, yy) && MathAbs(yy - y) < bd)
        {
         bd = MathAbs(yy - y);
         best = k;
        }
     }
   if(best >= 0)
     {
      p = v[best];
      t = bt;
     }
  }

bool MouseTP(const int x, const int y, datetime &t, double &p)
  {
   if(!TP(x, y, t, p))
      return false;
   Magnet(y, t, p);
   return true;
  }

// ---------------- placing a drawing
int NeedPts(const int t)
  {
   if(t == T_HLINE || t == T_VLINE || t == T_TEXT || t == T_LONG || t == T_SHORT || t == T_AVWAP || t == T_RAY)
      return 1;
   if(t == T_FIBX || t == T_CHAN)
      return 3;
   if(t == T_PATH || t == T_BRUSH)
      return 0;
   return 2;
  }

void SelectOnly(const int i, const bool from_list = false)
  {
   for(int k = 0; k < DCount(); k++)
      g_d[k].ms = false;
   g_sel = i >= 0 && i < DCount() ? i : -1;
   if(g_sel >= 0)
      g_d[g_sel].ms = true;
   g_pick = "";
   FieldsReset();
   if(g_sel >= 0 && !from_list && g_panel != 2)
      g_panel = 0;
   Need();
  }

void Finish()
  {
   if(g_new == NULL)
      return;
   CDraw *d = g_new;
   g_new = NULL;
   if(d.type == T_PATH && d.N() > 2)
     {
      ArrayResize(d.t, d.N() - 1);                          // the point that followed the mouse
      ArrayResize(d.p, ArraySize(d.t));
     }
   int need = NeedPts(d.type);
   bool ok = d.N() >= 1;
   if(need == 2)
      ok = d.N() >= 2 && (d.t[0] != d.t[1] || d.p[0] != d.p[1]);
   if(need == 3)
      ok = d.N() >= 3;
   if(d.type == T_LONG || d.type == T_SHORT)
      ok = d.N() >= 3;
   if(need == 0)
      ok = d.N() >= 2;
   if(!ok)
     {
      delete d;
      g_tool = 0;
      g_tpend = -1;
      Need();
      return;
     }
   Snap();
   DAdd(d);
   g_tool = 0;
   g_tpend = -1;                                            // a template from the tool list is for one drawing
   if(d.type == T_RULER)
     {
      Need();                                               // a measure: no card (click it to keep it)
      return;
     }
   SelectOnly(DCount() - 1);
   if(d.type == T_TEXT)
      CardOpen();                                           // 1.70: its text is typed on the card
   Changed();
  }

void Cancel()
  {
   if(g_new != NULL)
     {
      if(g_new.type == T_PATH && g_new.N() > 2)
        {
         Finish();
         return;
        }
      delete g_new;
      g_new = NULL;
     }
   g_tool = 0;
   g_tpend = -1;
   g_brushing = false;
   Need();
  }

// one click: a line, a text, an anchored VWAP or a long / short with k x ATR as the stop and 2R
void PlaceOne(CDraw *d, datetime t, const double p)
  {
   if(d.type == T_LONG || d.type == T_SHORT)
     {
      double dist = PosDist(p);
      bool lg = d.type == T_LONG;
      datetime tr = t + 25 * PeriodSeconds();
      d.Add(t, p);
      d.Add(tr, NormalizeDouble(lg ? p - dist : p + dist, _Digits));
      d.Add(tr, NormalizeDouble(lg ? p + 2 * dist : p - 2 * dist, _Digits));
      d.p[0] = NormalizeDouble(p, _Digits);
      return;
     }
   if(d.type == T_AVWAP)
      t = BarTime(t);
   d.Add(t, p);
  }

void Place(const datetime t, const double p, const bool dbl)
  {
   int need = NeedPts(g_tool);
   if(g_tool == T_BRUSH)
     {
      g_new = NewDraw(T_BRUSH);
      g_new.Add(t, p);
      g_brushing = true;
     }
   else if(g_new == NULL)
     {
      g_new = NewDraw(g_tool);
      if(need == 1)
        {
         PlaceOne(g_new, t, p);
         Finish();
        }
      else
        {
         g_new.Add(t, p);
         g_new.Add(t, p);                                   // the next point follows the mouse
        }
     }
   else if(g_new.type == T_PATH)
     {
      if(dbl)
         Finish();
      else
         g_new.Add(t, p);
     }
   else
     {
      int n = g_new.N();
      g_new.t[n - 1] = t;
      g_new.p[n - 1] = p;
      if(n < need)
         g_new.Add(t, p);
      else
         Finish();
     }
   Need();
  }

// ---------------- sliders and the colour picker
void SliderSet(const int mx)
  {
   if(!HasSel())
      return;
   int v = (int)MathRound((mx - g_slx) * 100.0 / MathMax(1, g_slw) / 5.0) * 5;
   v = MathMax(0, MathMin(100, v));
   bool ch = false;
   for(int i = 0; i < DCount(); i++)
      if(IsTarget(i) && g_d[i].op != v)
        {
         g_d[i].op = v;
         ch = true;
        }
   if(ch)
      Need();
  }

color PickCur()
  {
   if(!HasSel())
      return clrWhite;
   CDraw *d = g_d[g_sel];
   return g_pick == "FIL" ? d.fill : (g_pick == "DCL" ? d.dclr : (g_pick == "TXC" ? LabelClr(d) : d.clr));
  }

void PickApply(const color c)
  {
   for(int i = 0; i < DCount(); i++)
     {
      if(!IsTarget(i))
         continue;
      if(g_pick == "FIL") { g_d[i].fill = c; if(g_d[i].op == 0) g_d[i].op = 20; }
      else if(g_pick == "DCL") g_d[i].dclr = c;
      else if(g_pick == "TXC") g_d[i].tclr = c;
      else g_d[i].clr = c;
     }
   Need();
  }

void PickSV(const int mx, const int my)
  {
   g_ps = MathMax(0.0, MathMin(1.0, (double)(mx - g_svx) / MathMax(1, g_svw - 1)));
   g_pv = MathMax(0.0, MathMin(1.0, 1.0 - (double)(my - g_svy) / MathMax(1, g_svh - 1)));
   PickApply(HsvToRgb(g_ph, g_ps, g_pv));
  }

void PickH(const int mx)
  {
   g_ph = MathMax(0.0, MathMin(359.9, 360.0 * (mx - g_hux) / MathMax(1, g_huw - 1)));
   if(g_ps < 0.05 || g_pv < 0.05)
     {
      g_ps = MathMax(g_ps, 0.8);
      g_pv = MathMax(g_pv, 0.8);
     }
   PickApply(HsvToRgb(g_ph, g_ps, g_pv));
  }

void PickOpen(const string pre)
  {
   if(g_pick == pre)
     {
      g_pick = "";
      FieldsReset();
      return;
     }
   g_pick = pre;
   FieldsReset();
   RgbToHsv(PickCur(), g_ph, g_ps, g_pv);
  }

// ---------------- mouse
void StartMove(const int hit, const int hd, const datetime t, const double p)
  {
   g_drag = true;
   g_moved = false;
   g_dh = hd;
   g_t0 = t;
   g_p0 = p;
   ArrayResize(g_mi, 0);
   ArrayResize(g_mo, 0);
   ArrayResize(g_st, 0);
   ArrayResize(g_sp, 0);
   for(int i = 0; i < DCount(); i++)
     {
      if(hd >= 0 ? i != hit : !IsTarget(i))
         continue;
      CDraw *d = g_d[i];
      if(d.lock)
         continue;
      int m = ArraySize(g_mi), o = ArraySize(g_st);
      ArrayResize(g_mi, m + 1);
      ArrayResize(g_mo, m + 1);
      g_mi[m] = i;
      g_mo[m] = o;
      ArrayResize(g_st, o + d.N());
      ArrayResize(g_sp, o + d.N());
      ArrayResize(g_sb, o + d.N());
      for(int k = 0; k < d.N(); k++)
        {
         g_st[o + k] = d.t[k];
         g_sp[o + k] = d.p[k];
         g_sb[o + k] = BarIdx(d.t[k]);
        }
     }
   datetime tt;
   if(!TP(g_lpx, g_lpy, tt, g_p0raw))
      g_p0raw = p;
   Snap();
  }

// a candle position (0 = the last candle, negative = the future) back to a time
datetime IdxTime(const double idx)
  {
   datetime last = iTime(_Symbol, _Period, 0);
   if(idx <= 0)
      return last + (datetime)(MathRound(-idx) * PeriodSeconds());
   int n = Bars(_Symbol, _Period), k = (int)MathRound(idx);
   if(n > 0 && k >= n)
      k = n - 1;
   return iTime(_Symbol, _Period, k);
  }

void Press(const int mx, const int my)
  {
   bool dbl = GetTickCount() - g_last_press < 350 && MathAbs(mx - g_lpx) <= 6 && MathAbs(my - g_lpy) <= 6;
   bool shift = TerminalInfoInteger(TERMINAL_KEYSTATE_SHIFT) < 0;
   g_last_press = GetTickCount();
   g_lpx = mx;
   g_lpy = my;
   int zi = ZIndex(mx, my);
   string zid = zi >= 0 ? ZId[zi] : "";
   if(g_menu != "" && !InMenu(mx, my) && zid != g_mby)
     {
      MenuClose();                                          // a press anywhere else closes a menu
      g_need_u = true;
     }
   if(g_fly >= 0 && StringFind(zid, "FLY") != 0 && StringFind(zid, "CHV") != 0)
     {
      g_fly = -1;                                           // a press anywhere else closes a tool group's list
      g_need_u = true;
     }
   // toolbar and cards: a click acts when the mouse is let go; a drag moves the toolbar, the card or a button
   if(zi >= 0)
     {
      if(HasSel() && (zid == "SL_OP" || zid == "PK_SV" || zid == "PK_H"))
        {
         Snap();
         if(zid == "SL_OP") { g_mode = 4; SliderSet(mx); }
         else if(zid == "PK_SV") { g_mode = 6; PickSV(mx, my); }
         else { g_mode = 7; PickH(mx); }
         return;
        }
      g_zdown = zid;
      g_zpx = mx;
      g_zpy = my;
      g_zmoved = false;
      g_mode = 0;
      return;
     }
   datetime t;
   double p;
   if(!MouseTP(mx, my, t, p))
      return;
   int hd0 = -1, h0 = g_tool == 0 ? HitTest(mx, my, hd0) : -1;
   if(!(h0 >= 0 && g_d[h0].type == T_RULER && !g_d[h0].pin))
      DropRulers();                                         // a click elsewhere: a ruler not kept goes
   if(g_tool != 0)
     {
      Place(t, p, dbl);
      return;
     }
   int hd = -1;
   int hit = HitTest(mx, my, hd);
   if(hit < 0)
     {
      if(shift)
        {
         g_mode = 5;                                        // Shift + drag: select an area
         g_bx0 = mx;
         g_by0 = my;
         g_need_d = true;
         return;
        }
      if(SelCount() > 0)
         SelectOnly(-1);
      if(g_nav)
         PanStart(mx, my);
      return;
     }
   if(shift)                                                // Shift + click: in or out of the selection
     {
      CDraw *h = g_d[hit];
      if(IsTarget(hit))
        {
         h.ms = false;
         if(g_sel == hit)
           {
            g_sel = -1;
            for(int i = 0; i < DCount(); i++)
               if(g_d[i].ms)
                  g_sel = i;
           }
        }
      else
        {
         h.ms = true;
         if(g_sel < 0)
            g_sel = hit;
        }
      g_pick = "";
      FieldsReset();
      Need();
      return;
     }
   if(!IsTarget(hit))
      SelectOnly(hit);
   else if(g_sel != hit)
     {
      g_sel = hit;                                          // the clicked one leads; the others stay selected
      g_pick = "";
      FieldsReset();
      Need();
     }
   g_need_d = true;
   if(g_d[hit].lock)
      return;
   StartMove(hit, hd, t, p);
  }

void Drag(const int mx, const int my)
  {
   if(g_pan)
     {
      PanMove(mx, my);
      return;
     }
   if(g_mode == 4) { SliderSet(mx); return; }
   if(g_mode == 6) { PickSV(mx, my); return; }
   if(g_mode == 7) { PickH(mx); return; }
   if(g_mode == 5) { g_need_d = true; return; }
   if(g_zdown != "")
     {
      if(!g_zmoved && MathAbs(mx - g_zpx) + MathAbs(my - g_zpy) > 6)
        {
         g_zmoved = true;
         if(g_zdown == "GRIP")
           {
            g_mode = 1;
            g_offx = g_zpx - g_tx;
            g_offy = g_zpy - g_ty;
           }
         else if(g_zdown == "CHEAD")
           {
            g_mode = 3;
            g_offx = g_zpx - g_cx;
            g_offy = g_zpy - g_cy;
           }
         else if(g_zdown == "PNH")
           {
            g_mode = 8;
            g_offx = g_zpx - g_sprx;
            g_offy = g_zpy - g_spry;
           }
         else if(g_zdown == "QBGRIP")                       // 1.70: the quick bar
           {
            g_mode = 9;
            g_offx = g_zpx - g_qbx0;
            g_offy = g_zpy - g_qby0;
           }
         else if(ItemIndex(g_zdown) >= 0)
           {
            g_mode = 2;
            g_fly = -1;
            g_ins = ItemIndex(g_zdown);
           }
        }
      if(g_mode == 1)
        {
         TbSetPos(mx - g_offx, my - g_offy);
         g_need_u = true;
        }
      else if(g_mode == 3)
        {
         g_cfree = true;
         g_cfx = MathMax(4, MathMin(g_w - PW - 4, mx - g_offx));
         g_cfy = MathMax(4, MathMin(g_h - 40, my - g_offy));
         g_need_u = true;
        }
      else if(g_mode == 2)
        {
         g_ins = InsertAt(mx, my);
         g_need_u = true;
        }
      else if(g_mode == 8)
        {
         g_spx = mx - g_offx;
         g_spy = my - g_offy;
         g_need_u = true;
        }
      else if(g_mode == 9)
        {
         g_qbx = MathMax(4, MathMin(PlotW() - g_qbw - 4, mx - g_offx));
         g_qby = MathMax(4, MathMin(g_h - g_qbh - 4, my - g_offy));
         g_need_u = true;
        }
      return;
     }
   datetime t;
   double p;
   if(!MouseTP(mx, my, t, p))
      return;
   if(g_new != NULL && !g_brushing)                         // placing: the last point follows the mouse
     {
      int n = g_new.N();
      g_new.t[n - 1] = t;
      g_new.p[n - 1] = p;
      g_need_d = true;
      return;
     }
   if(g_brushing && g_new != NULL)
     {
      int lx, ly;
      int n = g_new.N();
      if(n > 0 && XY(g_new.t[n - 1], g_new.p[n - 1], lx, ly) && MathAbs(lx - mx) + MathAbs(ly - my) < 3)
         return;
      TP(mx, my, t, p);                                     // a brush follows the mouse exactly
      g_new.Add(t, p);
      g_need_d = true;
      return;
     }
   if(!g_drag || !HasSel() || ArraySize(g_mi) == 0)
      return;
   g_moved = true;
   if(g_dh >= 0)
     {
      CDraw *d = g_d[g_mi[0]];
      if(d.type == T_BOX || d.type == T_GANN)
        {
         if(g_dh == 0) { d.t[0] = t; d.p[0] = p; }
         else if(g_dh == 1) { d.t[1] = t; d.p[1] = p; }
         else if(g_dh == 2) { d.t[0] = t; d.p[1] = p; }
         else if(g_dh == 3) { d.t[1] = t; d.p[0] = p; }
         else if(g_dh == 4) d.t[0] = t;                     // the middle of a side: only that side moves
         else d.t[1] = t;
        }
      else if(d.type == T_LONG || d.type == T_SHORT)
        {
         if(g_dh == 0) { d.t[0] = t; d.p[0] = NormalizeDouble(p, _Digits); }
         else if(g_dh == 1) d.p[1] = NormalizeDouble(p, _Digits);
         else if(g_dh == 2) d.p[2] = NormalizeDouble(p, _Digits);
         else { d.t[1] = t; d.t[2] = t; }
        }
      else if(d.type == T_AVWAP)
        {
         d.t[0] = BarTime(t);
         d.avok = false;
        }
      else if(g_dh < d.N())
        {
         if(d.type != T_HLINE) d.t[g_dh] = t;
         if(d.type != T_VLINE) d.p[g_dh] = p;
        }
      if(d.type == T_VP)
         d.vpok = false;
     }
   else
     {
      // the whole drawing: whole candles as the mouse moved and the price under it, no magnet; every point keeps its
      // place among the candles (a move over a weekend or another gap neither stretches nor flips it)
      int bw = 1 << (int)ChartGetInteger(0, CHART_SCALE);
      double db = MathRound((double)(g_mx - g_lpx) / bw);
      datetime tr;
      double pr = 0, dp = 0;
      if(TP(g_mx, g_my, tr, pr))
         dp = pr - g_p0raw;
      for(int m = 0; m < ArraySize(g_mi); m++)
        {
         CDraw *d = g_d[g_mi[m]];
         int o = g_mo[m];
         for(int i = 0; i < d.N() && o + i < ArraySize(g_st); i++)
           {
            if(d.type != T_HLINE) d.t[i] = IdxTime(g_sb[o + i] - db);
            if(d.type != T_VLINE) d.p[i] = g_sp[o + i] + dp;
           }
         if(d.type == T_VP)
            d.vpok = false;
         if(d.type == T_AVWAP)
           {
            d.t[0] = BarTime(d.t[0]);
            d.avok = false;
           }
        }
     }
   g_need_d = true;
  }

// Shift + drag on the chart: every visible drawing with a point in the area joins the selection
void BandSelect(const int mx, const int my)
  {
   int x0 = MathMin(g_bx0, mx), x1 = MathMax(g_bx0, mx), y0 = MathMin(g_by0, my), y1 = MathMax(g_by0, my);
   for(int i = 0; i < DCount(); i++)
     {
      CDraw *d = g_d[i];
      if(!Visible(d))
         continue;
      bool in = false;
      for(int k = 0; k < d.N() && !in; k++)
        {
         int x, y;
         if(!XY(d.t[k], d.p[k], x, y))
            continue;
         bool xin = x >= x0 && x <= x1, yin = y >= y0 && y <= y1;
         in = d.type == T_HLINE ? yin : (d.type == T_VLINE ? xin : xin && yin);
        }
      if(in)
        {
         d.ms = true;
         if(g_sel < 0)
            g_sel = i;
        }
     }
   g_pick = "";
   FieldsReset();
   if(g_panel != 2 && g_panel != 3)
      g_panel = 0;
   Need();
  }

void Release(const int mx, const int my)
  {
   if(g_pan)
     {
      g_pan = false;
      Need();
      return;
     }
   if(g_mode == 4 || g_mode == 6 || g_mode == 7)
     {
      if((g_mode == 6 || g_mode == 7) && HasSel())
         RecentAdd(PickCur());
      g_mode = 0;
      if(HasSel() && SelCount() == 1)
         Remember(g_d[g_sel]);
      FieldsReset();
      Changed();
      return;
     }
   if(g_mode == 5)
     {
      g_mode = 0;
      BandSelect(mx, my);
      return;
     }
   if(g_zdown != "")
     {
      string id = g_zdown;
      int mode = g_mode;
      g_zdown = "";
      g_mode = 0;
      if(mode == 1)
         TbSave();
      else if(mode == 3)
         CardSave();
      else if(mode == 8)
        {
         g_spx = MathMax(4, MathMin(g_w - g_sprw - 4, g_spx));
         g_spy = MathMax(4, MathMin(g_h - g_sprh - 4, g_spy));
         GlobalVariableSet("SD_SPX", g_spx);
         GlobalVariableSet("SD_SPY", g_spy);
        }
      else if(mode == 9)
        {
         GlobalVariableSet("SD_QBX", g_qbx);                 // the quick bar stays there (every drawing, next start too)
         GlobalVariableSet("SD_QBY", g_qby);
        }
      else if(mode == 2)
        {
         MoveItem(id, g_ins);
         SetSave();
        }
      else
        {
         int zi = ZIndex(mx, my);
         if(zi >= 0 && ZId[zi] == id)
           {
            bool inm = InMenu(mx, my);
            g_mkeep = false;
            Ui(id);
            if(inm && !g_mkeep)
               MenuClose();                                 // a menu row did its work
           }
        }
      Need();
      return;
     }
   if(g_brushing)
     {
      g_brushing = false;
      Finish();
      return;
     }
   if(g_new != NULL && g_new.type != T_PATH && g_new.N() == 2)
     {
      // press, drag, release: the second point is where the mouse is let go
      int ax, ay;
      if(XY(g_new.t[0], g_new.p[0], ax, ay) && MathAbs(ax - mx) + MathAbs(ay - my) > 10)
        {
         datetime t;
         double p;
         if(MouseTP(mx, my, t, p)) { g_new.t[1] = t; g_new.p[1] = p; }
         if(NeedPts(g_new.type) == 3)
            g_new.Add(g_new.t[1], g_new.p[1]);              // then a click for the third point
         else
            Finish();
         Need();
         return;
        }
     }
   if(g_drag)
     {
      g_drag = false;
      if(g_moved)
         Changed();
      else
         SnapDrop();
      g_need_d = true;
     }
  }

void Hover(const int mx, const int my)
  {
   string zh = "";
   int zi = ZIndex(mx, my);
   if(zi >= 0)
      zh = ZId[zi];
   int hd = -1;
   int hv = zi >= 0 ? -1 : HitTest(mx, my, hd);
   if(zh != g_uihover)
     {
      g_uihover = zh;
      g_need_u = true;
     }
   if(hv != g_hover || hd != g_hhd)
     {
      g_hover = hv;
      g_hhd = hd;
      g_need_d = true;
     }
   if(g_new != NULL && !g_brushing)
     {
      datetime t;
      double p;
      if(MouseTP(mx, my, t, p))
        {
         int n = g_new.N();
         g_new.t[n - 1] = t;
         g_new.p[n - 1] = p;
         g_need_d = true;
        }
     }
  }

// the chart does not scroll while drawing, dragging, with Shift held, or over a drawing / the toolbar
void ScrollGuard(const int mx, const int my)
  {
   bool shift = TerminalInfoInteger(TERMINAL_KEYSTATE_SHIFT) < 0;
   bool off = g_nav || g_tool != 0 || g_drag || g_brushing || g_uihover != "" || g_hover >= 0 || g_zdown != "" || g_mode != 0 || shift || g_pan;
   if(g_nav && ChartGetInteger(0, CHART_MOUSE_SCROLL) != 0)
      g_scroll_off = false;
   if(off != g_scroll_off)
     {
      g_scroll_off = off;
      ChartSetInteger(0, CHART_MOUSE_SCROLL, off ? 0 : 1);
     }
  }

// ---------------- copy, paste, copy to a symbol, go to a drawing
string ClipFile() { return "SlotDraw\\clipboard.txt"; }

int CopySel()
  {
   FolderCreate("SlotDraw");
   int h = FileOpen(ClipFile(), FILE_WRITE | FILE_TXT | FILE_UNICODE);
   if(h == INVALID_HANDLE)
      return 0;
   FileWriteString(h, "sym:" + _Symbol + "\r\n");
   int n = 0;
   for(int i = 0; i < DCount(); i++)
      if(IsTarget(i))
        {
         FileWriteString(h, DLine(g_d[i]) + "\r\n");
         n++;
        }
   FileClose(h);
   if(n > 0)
      Toast(LangTr("Copied") + ": " + IntegerToString(n) + "  ·  Ctrl+V");
   return n;
  }

void Paste()
  {
   int h = FileOpen(ClipFile(), FILE_READ | FILE_TXT | FILE_UNICODE);
   if(h == INVALID_HANDLE)
     {
      Toast("Nothing copied yet (Ctrl+C)");
      return;
     }
   bool same = false, first = true;
   int n = 0;
   Snap();
   SelectOnly(-1);
   while(!FileIsEnding(h))
     {
      string ln = FileReadString(h);
      StringTrimRight(ln);
      if(ln == "")
         continue;
      if(StringFind(ln, "sym:") == 0)
        {
         same = StringSubstr(ln, 4) == _Symbol;
         continue;
        }
      CDraw *d = DParse(ln);
      if(d == NULL)
         continue;
      if(same)                                          // on the same symbol the copy sits 5 bars to the right
         for(int k = 0; k < d.N(); k++)
            if(d.type != T_HLINE)
               d.t[k] += 5 * PeriodSeconds();
      d.al = AL_OFF;
      d.armed = false;
      d.lock = false;
      d.hid = false;
      d.ms = true;
      DAdd(d);
      if(first)
        {
         g_sel = DCount() - 1;
         first = false;
        }
      n++;
     }
   FileClose(h);
   if(n == 0)
     {
      SnapDrop();
      Toast("Nothing copied yet (Ctrl+C)");
      return;
     }
   Changed();
   Toast(LangTr("Pasted") + ": " + IntegerToString(n));
  }

void CopyToSymbol(string sym)
  {
   StringTrimLeft(sym);
   StringTrimRight(sym);
   if(sym == "")
      return;
   bool custom = false;
   if(!SymbolExist(sym, custom))
     {
      Toast("No symbol with that name in this terminal");
      return;
     }
   if(sym == _Symbol)
     {
      Toast("That is this chart's symbol: use Copy or Ctrl+C / Ctrl+V");
      return;
     }
   FolderCreate("SlotDraw");
   int h = FileOpen(FileOf(sym), FILE_READ | FILE_WRITE | FILE_TXT | FILE_UNICODE);
   if(h == INVALID_HANDLE)
      return;
   FileSeek(h, 0, SEEK_END);
   int n = 0;
   for(int i = 0; i < DCount(); i++)
      if(IsTarget(i))
        {
         CDraw *c = DClone(g_d[i]);
         FileWriteString(h, DLine(c) + "\r\n");
         delete c;
         n++;
        }
   FileClose(h);
   GlobalVariableSet(RevKey(sym), GV(RevKey(sym), 0) + 1);   // a chart of that symbol loads it again
   Toast(LangTr("Copied to") + " " + sym + ": " + IntegerToString(n));
  }

void GoTo(CDraw *d)
  {
   if(d.type == T_HLINE)
      return;
   GoToTime(d.t[0]);
  }

void GoToTime(const datetime t)
  {
   int sh = iBarShift(_Symbol, _Period, t, false);
   long first = ChartGetInteger(0, CHART_FIRST_VISIBLE_BAR), vis = ChartGetInteger(0, CHART_VISIBLE_BARS);
   if(sh < 0 || (sh <= first && sh >= first - vis + 1))
      return;
   ChartSetInteger(0, CHART_AUTOSCROLL, false);
   ChartNavigate(0, CHART_END, -(int)(sh - vis / 2));
  }

// ---------------- chart navigation (1.30): MT5 zooms in 6 steps (1 to 32 px a candle) and moves a whole candle at a time
// a manual price scale from what the chart shows now (up / down moving and price zoom need it)
bool ScaleFixOn()
  {
   if(ChartGetInteger(0, CHART_SCALEFIX) != 0)
      return true;
   double mx = ChartGetDouble(0, CHART_PRICE_MAX, 0), mn = ChartGetDouble(0, CHART_PRICE_MIN, 0);
   if(mx <= mn)
      return false;
   ChartSetDouble(0, CHART_FIXED_MAX, mx);
   ChartSetDouble(0, CHART_FIXED_MIN, mn);
   ChartSetInteger(0, CHART_SCALEFIX, true);
   return true;
  }

// MetaTrader moves the chart; the first failure goes to the Experts log (for support)
void Navigate(const ENUM_CHART_POSITION pos, const int shift)
  {
   ResetLastError();
   if(!ChartNavigate(0, pos, shift) && !g_said_nav)
     {
      g_said_nav = true;
      PrintFormat("Slot Draw: the chart did not move (error %d)", GetLastError());
     }
  }

void PanStart(const int mx, const int my)
  {
   g_pan = true;
   g_panx = mx;
   g_pany = my;
   g_pan_last = 0;                                          // candles moved so far
   g_pan_v = ChartGetInteger(0, CHART_SCALEFIX) != 0;
   if(g_pan_v)
     {
      g_pan_max = ChartGetDouble(0, CHART_FIXED_MAX);
      g_pan_min = ChartGetDouble(0, CHART_FIXED_MIN);
     }
  }

// drag on an empty part of the chart: left / right by candles, up / down by price (the first clear up / down move makes the scale manual)
void PanMove(const int mx, const int my)
  {
   int dx = mx - g_panx, dy = g_inv ? g_pany - my : my - g_pany;
   int bw = 1 << (int)ChartGetInteger(0, CHART_SCALE);
   long bars = (long)MathRound((double)dx / bw);            // to the right = back in time
   if(bars != g_pan_last)
     {
      ChartSetInteger(0, CHART_AUTOSCROLL, false);
      Navigate(CHART_CURRENT_POS, (int)-(bars - g_pan_last));
      g_pan_last = bars;
     }
   if(!g_pan_v && MathAbs(dy) > 12 && MathAbs(dy) * 2 > MathAbs(dx) && ScaleFixOn())
     {
      g_pan_v = true;
      g_pan_max = ChartGetDouble(0, CHART_FIXED_MAX);
      g_pan_min = ChartGetDouble(0, CHART_FIXED_MIN);
      g_pany = my;
      dy = 0;
     }
   if(g_pan_v && g_h > 0)
     {
      double dp = (double)dy * (g_pan_max - g_pan_min) / g_h;
      ChartSetDouble(0, CHART_FIXED_MAX, g_pan_max + dp);
      ChartSetDouble(0, CHART_FIXED_MIN, g_pan_min + dp);
     }
   ChartRedraw();
  }

// the wheel: zoom one step and keep the candle under the mouse where it is
void WheelZoom(const int mx, const int dir)
  {
   int sc = (int)ChartGetInteger(0, CHART_SCALE), ns = MathMax(0, MathMin(5, sc + dir));
   if(ns == sc)
      return;
   ChartSetInteger(0, CHART_SCALE, ns);                     // MetaTrader's 6 steps: 1 to 32 pixels a candle
   ChartRedraw();
  }

void WheelScroll(const int dir)
  {
   int bw = 1 << (int)ChartGetInteger(0, CHART_SCALE);
   int step = (int)MathMax(1, g_w / bw / 10);
   ChartSetInteger(0, CHART_AUTOSCROLL, false);
   Navigate(CHART_CURRENT_POS, dir > 0 ? -step : step);        // the wheel up goes back in time
   ChartRedraw();
  }

// Ctrl + wheel: the price scale only, around the price under the mouse
void PriceZoom(const int my, const int dir)
  {
   if(g_h <= 0 || !ScaleFixOn())
      return;
   double mx = ChartGetDouble(0, CHART_FIXED_MAX), mn = ChartGetDouble(0, CHART_FIXED_MIN);
   double p = mx - (mx - mn) * (g_inv ? g_h - 1 - my : my) / g_h, k = dir > 0 ? 0.85 : 1 / 0.85;
   ChartSetDouble(0, CHART_FIXED_MAX, p + (mx - p) * k);
   ChartSetDouble(0, CHART_FIXED_MIN, p - (p - mn) * k);
   ChartRedraw();
  }

void GoNow()
  {
   ChartSetInteger(0, CHART_AUTOSCROLL, true);
   Navigate(CHART_END, 0);
   ChartRedraw();
  }

void RightSpace()
  {
   ChartSetInteger(0, CHART_SHIFT, true);
   ChartSetDouble(0, CHART_SHIFT_SIZE, g_rspace);
  }

// like TradingView's reset: the last candle, auto price scale, a normal zoom, the empty space on the right
void ResetChart()
  {
   ChartSetInteger(0, CHART_SCALEFIX, false);
   ChartSetInteger(0, CHART_SCALE, 3);
   RightSpace();
   GoNow();
   Toast("Chart reset");
  }

// the chart's own settings, kept once per chart and put back when the indicator is removed
string OrigKey(const string k) { return "SD_O_" + IntegerToString(ChartID()) + "_" + k; }

void OrigSave()
  {
   if(GlobalVariableCheck(OrigKey("sc")))
      return;                                               // kept already (a timeframe change, a restart)
   GlobalVariableSet(OrigKey("fix"), (double)ChartGetInteger(0, CHART_SCALEFIX));
   GlobalVariableSet(OrigKey("fmax"), ChartGetDouble(0, CHART_FIXED_MAX));
   GlobalVariableSet(OrigKey("fmin"), ChartGetDouble(0, CHART_FIXED_MIN));
   GlobalVariableSet(OrigKey("as"), (double)ChartGetInteger(0, CHART_AUTOSCROLL));
   GlobalVariableSet(OrigKey("sh"), (double)ChartGetInteger(0, CHART_SHIFT));
   GlobalVariableSet(OrigKey("shs"), ChartGetDouble(0, CHART_SHIFT_SIZE));
   GlobalVariableSet(OrigKey("sc"), (double)ChartGetInteger(0, CHART_SCALE));   // last: the set is complete
  }

void OrigRestore()
  {
   if(GlobalVariableCheck(OrigKey("sc")))
     {
      ChartSetDouble(0, CHART_FIXED_MAX, GV(OrigKey("fmax"), 0));
      ChartSetDouble(0, CHART_FIXED_MIN, GV(OrigKey("fmin"), 0));
      ChartSetInteger(0, CHART_SCALEFIX, GV(OrigKey("fix"), 0) != 0);
      ChartSetInteger(0, CHART_SHIFT, GV(OrigKey("sh"), 0) != 0);
      ChartSetDouble(0, CHART_SHIFT_SIZE, GV(OrigKey("shs"), 10));
      ChartSetInteger(0, CHART_SCALE, (long)GV(OrigKey("sc"), 2));
      ChartSetInteger(0, CHART_AUTOSCROLL, GV(OrigKey("as"), 1) != 0);
     }
   GlobalVariablesDeleteAll("SD_O_" + IntegerToString(ChartID()) + "_");
  }

// "go to the last candle" when the chart looks back, "A" when the price scale is manual: bottom right, clear of the toolbar
void NavButtons()
  {
   long f = ChartGetInteger(0, CHART_FIRST_VISIBLE_BAR), v = ChartGetInteger(0, CHART_VISIBLE_BARS);
   bool back = f - v + 1 > 0, fixd = ChartGetInteger(0, CHART_SCALEFIX) != 0;
   if(!back && !fixd)
      return;
   int sz = 34, x = PlotW() - sz - 12, y = g_h - sz - 12;
   if(x + sz > g_tx - 6 && x < g_tx + g_tw + 6 && y + sz > g_ty - 6 && y < g_ty + g_th + 6)
     {
      if(g_vert) x = g_tx - sz - 10;
      else y = g_ty - sz - 10;
     }
   if(back)
     {
      bool hov = g_uihover == "GONOW";
      Glass(g_ui, x, y, sz, sz, sz / 2);
      if(hov)
         BtnBg(g_ui, x + 2, y + 2, sz - 4, sz - 4, false, true, U_ON, (sz - 4) / 2);
      Icon(g_ui, "NOW", x + (sz - 1) / 2.0, y + (sz - 1) / 2.0, hov ? U_TXT : U_DIM, 0.85);
      ZAdd("GONOW", x, y, sz, sz, "Go to the last candle");
      y -= sz + 8;
     }
   if(fixd)
     {
      bool hov = g_uihover == "AUTO";
      Glass(g_ui, x, y, sz, sz, sz / 2);
      if(hov)
         BtnBg(g_ui, x + 2, y + 2, sz - 4, sz - 4, false, true, U_ON, (sz - 4) / 2);
      Tx(g_ui, x + sz / 2, y + sz / 2, "A", hov ? U_ON : U_TXT, 11, true, AX_C | AY_M, false);
      ZAdd("AUTO", x, y, sz, sz, "Auto price scale (now manual)");
     }
  }

// ---------------- inverted chart (1.50)
string InvKey(const string k) { return "SD_I_" + IntegerToString(ChartID()) + "_" + k; }

// the chart's own settings, kept once (a timeframe change keeps the inverted chart and these)
void InvSave()
  {
   if(GlobalVariableCheck(InvKey("11")))
      return;
   for(int k = 0; k < 12; k++)
      GlobalVariableSet(InvKey(IntegerToString(k)), (double)ChartGetInteger(0, IV_P[k]));
  }

// hide MetaTrader's candles, price scale, grid, price lines and trade levels: Slot Draw draws them upside down
void InvApply()
  {
   for(int k = 0; k < 12; k++)
      g_ivo[k] = (long)GV(InvKey(IntegerToString(k)), (double)ChartGetInteger(0, IV_P[k]));
   for(int k = 0; k < 12; k++)
      ChartSetInteger(0, IV_P[k], k < 5 ? (long)clrNONE : 0);
   ChartRedraw();
  }

void InvRestore()
  {
   for(int k = 0; k < 12; k++)
      if(GlobalVariableCheck(InvKey(IntegerToString(k))))
         ChartSetInteger(0, IV_P[k], (long)GlobalVariableGet(InvKey(IntegerToString(k))));
   ChartRedraw();
  }

void InvForget() { GlobalVariablesDeleteAll("SD_I_" + IntegerToString(ChartID()) + "_"); }

// a chart left without candles and price scale (MetaTrader stopped while it was inverted, kept under another chart number)
void InvRescue()
  {
   if(ChartGetInteger(0, CHART_SHOW_PRICE_SCALE) != 0)
      return;
   for(int k = 0; k < 4; k++)
      if((color)ChartGetInteger(0, IV_P[k]) != clrNONE)
         return;
   ChartSetInteger(0, CHART_COLOR_CHART_UP, C'8,153,129');
   ChartSetInteger(0, CHART_COLOR_CANDLE_BULL, C'8,153,129');
   ChartSetInteger(0, CHART_COLOR_CHART_DOWN, C'242,54,69');
   ChartSetInteger(0, CHART_COLOR_CANDLE_BEAR, C'242,54,69');
   if((color)ChartGetInteger(0, CHART_COLOR_CHART_LINE) == clrNONE)
      ChartSetInteger(0, CHART_COLOR_CHART_LINE, clrSilver);
   ChartSetInteger(0, CHART_SHOW_PRICE_SCALE, true);
   Print("Slot Draw: the candles and the price scale of this chart were hidden (an inverted chart left behind); shown again");
  }

void InvSet(const bool on)
  {
   if(on == g_inv)
      return;
   if(on)
     {
      Cancel();
      g_fly = -1;
      if(g_panel == 0)
         FieldsReset();
      InvSave();
      GlobalVariableSet(InvKey("on"), 1);
      g_inv = true;
      InvApply();
      Toast("Inverted chart · Shift+I or Esc to go back");
     }
   else
     {
      g_inv = false;
      InvRestore();
      InvForget();
      MirShow();                                            // 1.70: other programs' objects as they were
      Toast("Chart back to normal");
     }
   FoScan();
   Need();
  }

color InvClr(const int k, const color d)
  {
   color c = (color)g_ivo[k];
   return c == clrNONE ? d : c;
  }

// a round step for the price scale: 1, 2, 2.5 or 5 x 10^n
double NiceStep(const double raw)
  {
   if(raw <= 0)
      return 0;
   double e = MathPow(10, MathFloor(MathLog10(raw))), f = raw / e;
   return (f <= 1 ? 1 : (f <= 2 ? 2 : (f <= 2.5 ? 2.5 : (f <= 5 ? 5 : 10)))) * e;
  }

int InvY(const double p) { return (int)MathRound(g_iva + g_ivb * p); }

// the map from price to y, the width of the own price scale
bool InvMap()
  {
   double mx = ChartGetDouble(0, CHART_PRICE_MAX, 0), mn = ChartGetDouble(0, CHART_PRICE_MIN, 0);
   datetime last = iTime(_Symbol, _Period, 0);
   int x, ya, yb;
   if(mx <= mn || last <= 0 || !XY(last, mx, x, ya) || !XY(last, mn, x, yb))
      return false;
   g_ivb = (double)(yb - ya) / (mn - mx);
   g_iva = ya - g_ivb * mx;
   return true;
  }

// the candles (or bars, or line) upside down; the grid behind them
void InvChart()
  {
   if(!InvMap())
      return;
   long first = ChartGetInteger(0, CHART_FIRST_VISIBLE_BAR), vis = ChartGetInteger(0, CHART_VISIBLE_BARS);
   if(vis <= 0)
      return;
   int lo = (int)MathMax(0, first - vis), cnt = (int)(first - lo + 2);
   MqlRates r[];
   ArraySetAsSeries(r, true);                               // r[0] is bar lo, r[j] is bar lo + j
   int n = CopyRates(_Symbol, _Period, lo, cnt, r);
   if(n <= 0)
      return;
   int sc = (int)ChartGetInteger(0, CHART_SCALE), bw = 1 << sc, x0, y0;
   if(!XYRaw(r[0].time, r[0].close, x0, y0))
      return;
   int pw = PlotW();
   // the grid: horizontal lines at the price scale's steps
   if(g_ivo[6] != 0)
     {
      double mx = ChartGetDouble(0, CHART_PRICE_MAX, 0), mn = ChartGetDouble(0, CHART_PRICE_MIN, 0);
      double st = NiceStep((mx - mn) * 44.0 / MathMax(1, g_h));
      color gc = (color)ChartGetInteger(0, CHART_COLOR_GRID);
      if(st > 0)
         for(double p = MathCeil(mn / st) * st; p <= mx; p += st)
            g_back.Ln(0, InvY(p), pw, InvY(p), gc, 1, 2, 0.9);
     }
   int mode = (int)ChartGetInteger(0, CHART_MODE);
   // upside down a rising candle falls: it takes the falling colours, so the chart reads like any other
   color up = InvClr(0, C'8,153,129'), dn = InvClr(1, C'242,54,69'), bu = InvClr(2, up), be = InvClr(3, dn), ln = InvClr(4, clrSilver);
   int bodyw = sc <= 1 ? 1 : (sc == 2 ? 3 : (sc == 3 ? 5 : (sc == 4 ? 11 : 23))), hb = bodyw / 2;
   if(mode == CHART_LINE)
     {
      double xs[], ys[];
      ArrayResize(xs, n);
      ArrayResize(ys, n);
      for(int j = 0; j < n; j++)
        {
         xs[n - 1 - j] = x0 - j * bw;
         ys[n - 1 - j] = InvY(r[j].close);
        }
      g_front.Lns(xs, ys, n, ln, 1);
      return;
     }
   for(int j = 0; j < n; j++)
     {
      int x = x0 - j * bw;
      if(x < -bw || x > g_w + bw)
         continue;
      bool fall = r[j].close > r[j].open;                   // upside down
      color wc = fall ? dn : up, bc = fall ? be : bu;
      int yh = InvY(r[j].high), yl = InvY(r[j].low), yo = InvY(r[j].open), yc = InvY(r[j].close);
      if(mode == CHART_BARS)
        {
         int tk = MathMax(1, bw / 2 - 1);
         g_front.Box(x, yh, x, yl, wc, 1);
         g_front.Box(x - tk, yo, x - 1, yo, wc, 1);
         g_front.Box(x + 1, yc, x + tk, yc, wc, 1);
         continue;
        }
      g_front.Box(x, yh, x, yl, wc, 1);
      if(bodyw > 1)
        {
         int t = MathMin(yo, yc), b = MathMax(yo, yc);
         g_front.Box(x - hb, t, x + hb, b, bc, 1);
         if(bc != wc)
           {
            g_front.Box(x - hb, t, x + hb, t, wc, 1);
            g_front.Box(x - hb, b, x + hb, b, wc, 1);
            g_front.Box(x - hb, t, x - hb, b, wc, 1);
            g_front.Box(x + hb, t, x + hb, b, wc, 1);
           }
        }
     }
  }

int InvScaleW()
  {
   double mx = ChartGetDouble(0, CHART_PRICE_MAX, 0);
   return TW(DoubleToString(MathMax(mx, 0), _Digits), 8, false, false) + 18;
  }

// a price line across the chart and its tag on the own price scale
void InvPriceLine(const double p, const color c)
  {
   if(p <= 0)
      return;
   int y = InvY(p), x0 = PlotW();
   if(y < 0 || y >= g_h)
      return;
   g_front.Box(0, y, x0 - 1, y, c, 0.9);
   g_front.Box(x0, y - 8, g_w - 1, y + 8, c, 1);
   Tx(g_front, x0 + 5, y, DoubleToString(p, _Digits), Lum(c) > 150 ? C'15,20,30' : clrWhite, 8, false, AX_L | AY_M, false);
  }

// Slot Draw's own price scale: the prices upside down, at the right edge like MetaTrader's
void InvScale()
  {
   int x0 = PlotW();
   color bg = (color)ChartGetInteger(0, CHART_COLOR_BACKGROUND), fg = (color)ChartGetInteger(0, CHART_COLOR_FOREGROUND);
   g_front.Box(x0, 0, g_w - 1, g_h - 1, bg, 1);
   g_front.Box(x0, 0, x0, g_h - 1, fg, 0.5);
   double mx = ChartGetDouble(0, CHART_PRICE_MAX, 0), mn = ChartGetDouble(0, CHART_PRICE_MIN, 0);
   double st = NiceStep((mx - mn) * 44.0 / MathMax(1, g_h));
   if(st > 0)
     {
      int dg = (int)MathMax(0, MathMin(_Digits, MathCeil(-MathLog10(st) - 1e-9)));
      for(double p = MathCeil(mn / st) * st; p <= mx; p += st)
        {
         int y = InvY(p);
         if(y < 6 || y > g_h - 6)
            continue;
         g_front.Box(x0, y, x0 + 3, y, fg, 0.8);
         Tx(g_front, x0 + 6, y, DoubleToString(p, dg), fg, 8, false, AX_L | AY_M, false);
        }
     }
   if(g_ivo[8] != 0)
      InvPriceLine(SymbolInfoDouble(_Symbol, SYMBOL_ASK), (color)ChartGetInteger(0, CHART_COLOR_ASK));
   if(g_ivo[7] != 0)
      InvPriceLine(SymbolInfoDouble(_Symbol, SYMBOL_BID), (color)ChartGetInteger(0, CHART_COLOR_BID));
  }

bool TradesHere()
  {
   for(int i = PositionsTotal() - 1; i >= 0; i--)
      if(PositionGetSymbol(i) == _Symbol)
         return true;
   for(int i = OrdersTotal() - 1; i >= 0; i--)
      if(OrderGetTicket(i) > 0 && OrderGetString(ORDER_SYMBOL) == _Symbol)
         return true;
   return false;
  }

// "Inverted chart" at the top: a click ends it; notes on what is not upside down (1.70)
void InvBadge()
  {
   if(!g_inv)
      return;
   string t = "Inverted chart";
   string notes[];
   int nn = 0;
   if(ArraySize(g_mh_nm) > 0)
     {
      ArrayResize(notes, nn + 1);
      notes[nn++] = "Other programs' lines: upside down, view only";
     }
   if(g_fo_lines > 0)
     {
      ArrayResize(notes, nn + 1);
      notes[nn++] = "Some objects of other programs are not inverted";
     }
   if(ChartIndicatorsTotal(0, 0) > 1)
     {
      ArrayResize(notes, nn + 1);
      notes[nn++] = "Indicators on the price chart are not inverted";
     }
   if(g_ivo[10] != 0 && TradesHere())
     {
      ArrayResize(notes, nn + 1);
      notes[nn++] = "Trade levels: upside down, view only";
     }
   int w = TW(t, 9, true) + 44;
   for(int i = 0; i < nn; i++)
      w = MathMax(w, TW(notes[i], 8, false) + 28);
   int h = 30 + nn * 17, x = MathMax(4, (PlotW() - w) / 2), y = 6;
   bool hov = g_uihover == "INVX";
   Glass(g_ui, x, y, w, h, 12);
   if(hov)
      BtnBg(g_ui, x + 2, y + 2, w - 4, h - 4, false, true, U_ON, 10);
   Icon(g_ui, "INV", x + 17, y + 15, U_ON, 0.8);
   Tx(g_ui, x + 32, y + 15, t, U_TXT, 9, true, AX_L | AY_M);
   for(int i = 0; i < nn; i++)
      Tx(g_ui, x + 14, y + 33 + i * 17, notes[i], C'255,152,0', 8, false, AX_L | AY_M);
   ZAdd("INVX", x, y, w, h, "Back to the normal chart (Shift+I / Esc)");
  }

// ---------------- 1.71: the candle countdown, like TradingView: the time left until this candle closes, next to the price.
// It is display only and has a small layer of its own, drawn again only when its text or place changes (once a second).
// when this candle closes: the next bar's open time (a month: the first day of the next month)
datetime CdClose()
  {
   datetime t0 = iTime(_Symbol, _Period, 0);
   if(t0 <= 0)
      return 0;
   if(_Period != PERIOD_MN1)
      return t0 + PeriodSeconds();
   MqlDateTime m;
   TimeToStruct(t0, m);
   m.day = 1;
   m.hour = 0;
   m.min = 0;
   m.sec = 0;
   m.mon++;
   if(m.mon > 12)
     {
      m.mon = 1;
      m.year++;
     }
   return StructToTime(m);
  }

// the market is open now by the symbol's trading hours (a symbol without any counts as always open)
bool CdOpen(const datetime now)
  {
   MkCache(now);
   return !g_mk_ok || g_mk_open;
  }

// 02:41 · 1:02:41 · 3d 05:12
string CdText(const int r)
  {
   if(r >= 86400)
      return StringFormat("%dd %02d:%02d", r / 86400, (r % 86400) / 3600, (r % 3600) / 60);
   if(r >= 3600)
      return StringFormat("%d:%02d:%02d", r / 3600, (r % 3600) / 60, r % 60);
   return StringFormat("%02d:%02d", r / 60, r % 60);
  }

// normal chart: a tag at the Bid's height at the right edge, next to MetaTrader's own price label (an indicator cannot
// draw on MetaTrader's price scale). Inverted chart: on Slot Draw's own price scale, under its price label (above it
// when the Ask line is shown). Hidden when switched off, outside the trading sessions, or when no new candle came.
void CdRun(const bool redraw = true)
  {
   string nm = SD + "CD";
   if(!g_ok || ObjectFind(0, nm) < 0)
      return;
   string txt = "";
   int x = 0, y = 0, w = 0, h = 16;
   bool inv = g_inv && g_psw > 20;
   color bg = (color)ChartGetInteger(0, CHART_COLOR_BID);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   string num = "";
   if(g_cd && bid > 0)
     {
      datetime now = TimeTradeServer(), t0 = iTime(_Symbol, _Period, 0), tc = CdClose();
      long r = (long)(tc - now);
      if(!CdOpen(now))
        {
         if(g_mk_chg > now)                                 // 1.80: the market is closed: the time until it opens, in grey
           {
            num = CdText((int)(g_mk_chg - now));
            txt = LangTrPlain("Market closed") + "  " + num;
            bg = C'120,123,134';
           }
        }
      else if(t0 > 0 && tc > t0 && r > 0)
         txt = CdText((int)MathMin(r, (long)(tc - t0)));
     }
   if(txt != "" && inv)
     {
      int tw0 = 0, th0 = 0;
      g_cdc.Measure(txt, g_font, 8, FW_NORMAL, tw0, th0);
      if(num != "" && tw0 + 10 > g_psw)
         txt = num;                                         // the price scale is narrow: the time only
      int by = InvY(bid);
      w = g_psw;
      x = PlotW();
      y = g_ivo[7] == 0 ? by - h / 2 : (g_ivo[8] != 0 ? by - 9 - h : by + 9);
     }
   else if(txt != "")
     {
      int xx = 0, yy = 0, tw = 0, th = 0;
      if(!ChartTimePriceToXY(0, 0, iTime(_Symbol, _Period, 0), bid, xx, yy))
         txt = "";
      g_cdc.Measure(txt, g_fontb, 8, g_fbw, tw, th);
      w = tw + 12;                                          // the tag (text + 10) and a pixel around it
      h = 18;
      yy = MathMax(9, MathMin(g_h - 9, yy));
      x = TagX(yy) - w + 1;
      y = yy - h / 2;
     }
   if(txt != "")
     {
      x = MathMax(0, x);
      y = MathMax(0, MathMin(g_h - h, y));
     }
   string sig = txt + "|" + IntegerToString(x) + "|" + IntegerToString(y) + "|" + IntegerToString(w) + "|" +
                IntegerToString(h) + "|" + IntegerToString(bg) + "|" + (inv ? "i" : "n") + "|" + g_fontb;
   if(sig == g_cd_sig)
      return;
   g_cd_sig = sig;
   g_cdc.Erase(0);
   if(txt != "")
     {
      if(w != g_cdc.Width() || h != g_cdc.Height())
        {
         g_cdc.Resize(w, h);
         g_cdc.Erase(0);
        }
      ObjectSetInteger(0, nm, OBJPROP_XDISTANCE, x);
      ObjectSetInteger(0, nm, OBJPROP_YDISTANCE, y);
      if(inv)
        {
         g_cdc.Box(0, 0, w - 1, h - 1, bg, 1);
         Tx(g_cdc, 5, h / 2, txt, Lum(bg) > 150 ? C'15,20,30' : clrWhite, 8, false, AX_L | AY_M, false);
        }
      else
         Tag(g_cdc, 1, 1, txt, bg, AX_L | AY_T, 8);
     }
   g_cdc.Update(false);
   if(redraw)
      ChartRedraw();
  }

// ---------------- 1.80: market hours. The symbol's trading hours (the broker's), the main exchanges' official hours with
// their own daylight saving, holidays from MetaTrader's calendar; shown in the time zone the user picks (Auto card, Market).
// Display and alerts only.
datetime Ymd(const int y, const int mo, const int d)
  {
   MqlDateTime m;
   ZeroMemory(m);
   m.year = y;
   m.mon = mo;
   m.day = d;
   return StructToTime(m);
  }

// the day of the n-th Sunday of a month (n = -1: the last one)
int SunDay(const int y, const int mo, const int n)
  {
   MqlDateTime q;
   TimeToStruct(Ymd(y, mo, 1), q);
   int d = 1 + (7 - q.day_of_week) % 7;
   if(n > 0)
      return d + 7 * (n - 1);
   int dim = (int)((Ymd(mo == 12 ? y + 1 : y, mo == 12 ? 1 : mo + 1, 1) - Ymd(y, mo, 1)) / 86400);
   while(d + 7 <= dim)
      d += 7;
   return d;
  }

// daylight saving at this UTC moment: rule 1 US, 2 Europe, 3 Australia; b = the zone's standard offset in minutes
bool DstOn(const int rule, const int b, const datetime u)
  {
   if(rule == 0)
      return false;
   MqlDateTime m;
   TimeToStruct(u, m);
   int y = m.year;
   long t = (long)u;
   if(rule == 1)                                           // 2nd Sunday of March 02:00 to 1st Sunday of November 02:00, local
      return t >= (long)Ymd(y, 3, SunDay(y, 3, 2)) + (120 - b) * 60 && t < (long)Ymd(y, 11, SunDay(y, 11, 1)) + (60 - b) * 60;
   if(rule == 2)                                           // last Sunday of March to last Sunday of October, 01:00 UTC
      return t >= (long)Ymd(y, 3, SunDay(y, 3, -1)) + 3600 && t < (long)Ymd(y, 10, SunDay(y, 10, -1)) + 3600;
   // the south: from the 1st Sunday of October 02:00 to the 1st Sunday of April 03:00 (summer time), local
   return t < (long)Ymd(y, 4, SunDay(y, 4, 1)) + (120 - b) * 60 || t >= (long)Ymd(y, 10, SunDay(y, 10, 1)) + (120 - b) * 60;
  }

// a zone's offset from UTC in seconds at this UTC moment
long TzOff(const int z, const datetime u) { return (long)(TZ_B[z] + (DstOn(TZ_R[z], TZ_B[z], u) ? 60 : 0)) * 60; }

// the broker's server time minus UTC, in seconds (rounded to 15 minutes)
long SrvOff() { return (long)MathRound((double)((long)TimeTradeServer() - (long)TimeGMT()) / 900.0) * 900; }

// a server time in the chosen time zone
datetime ShowT(const datetime srv)
  {
   if(g_tz <= 0 || g_tz >= TZ_N)
      return srv;
   long u = (long)srv - SrvOff();
   if(g_tz == 1)
      return (datetime)(u - (long)TimeGMTOffset());       // this computer's clock (TimeGMTOffset = GMT - local)
   return (datetime)(u + TzOff(g_tz, (datetime)u));
  }

string ShowHm(const datetime srv) { return TimeToString(ShowT(srv), TIME_MINUTES); }

// minutes of the server day (the session inputs) in the chosen time zone
string SesHm(const datetime day0, const int m) { return g_tz == 0 ? Hhmm(m) : ShowHm(day0 + m * 60); }

string OffStr(const long sec)
  {
   long a = sec < 0 ? -sec : sec, m = a / 60;
   string t = (sec < 0 ? "-" : "+") + IntegerToString(m / 60);
   if(m % 60 != 0)
      t += ":" + StringFormat("%02d", (int)(m % 60));
   return t;
  }

// "Tehran (UTC+3:30)"
string TzLabel()
  {
   string nm = LangTrPlain(TZ_NM[g_tz]);
   if(g_tz == 2)
      return nm;
   long o = g_tz == 0 ? SrvOff() : (g_tz == 1 ? -(long)TimeGMTOffset() : TzOff(g_tz, TimeGMT()));
   return nm + " (UTC" + OffStr(o) + ")";
  }

// "23:00" today, "tomorrow 01:05", else "Monday 01:05" (days of the chosen time zone)
string WhenStr(const datetime srv, const datetime now)
  {
   string dn[7] = {"Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"};
   datetime a = ShowT(srv), b = ShowT(now);
   long da = (long)a / 86400, db = (long)b / 86400;
   if(da == db)
      return TimeToString(a, TIME_MINUTES);
   if(da == db + 1)
      return LangTrPlain("tomorrow") + " " + TimeToString(a, TIME_MINUTES);
   MqlDateTime m;
   TimeToStruct(a, m);
   return LangTrPlain(dn[m.day_of_week]) + " " + TimeToString(a, TIME_MINUTES);
  }

// the symbol's trading hours from the broker, merged over ten days: open now, and when that changes (0: not within them).
// Computed again after a minute or when the change is reached.
void MkCache(const datetime now)
  {
   if(g_mk_at > 0 && now >= g_mk_at && now - g_mk_at < 60 && (g_mk_chg == 0 || now < g_mk_chg))
      return;
   g_mk_at = now;
   g_mk_ok = false;
   g_mk_open = true;
   g_mk_chg = 0;
   datetime A[], B[];
   int n = 0;
   long day0 = (long)now - (long)now % 86400;
   for(int k = -1; k <= 8; k++)
     {
      long d0 = day0 + k * 86400;
      MqlDateTime m;
      TimeToStruct((datetime)d0, m);
      datetime a = 0, b = 0;
      for(uint i = 0; i < 16; i++)
        {
         if(!SymbolInfoSessionTrade(_Symbol, (ENUM_DAY_OF_WEEK)m.day_of_week, i, a, b))
            break;
         long f = (long)a % 86400, t = (long)b;
         if(t <= f)
            t += 86400;
         datetime s0 = (datetime)(d0 + f), e0 = (datetime)(d0 + t);
         if(n > 0 && (long)s0 <= (long)B[n - 1] + 120)      // a minute between two days is no break
           {
            if(e0 > B[n - 1])
               B[n - 1] = e0;
            continue;
           }
         ArrayResize(A, n + 1);
         ArrayResize(B, n + 1);
         A[n] = s0;
         B[n] = e0;
         n++;
        }
     }
   if(n == 0)
      return;                                              // the broker gives no trading hours: always open
   g_mk_ok = true;
   long end = day0 + 9 * 86400 - 120;
   for(int i = 0; i < n; i++)
     {
      if(now >= A[i] && now < B[i])
        {
         g_mk_chg = (long)B[i] >= end ? 0 : B[i];
         return;
        }
      if(A[i] > now)
        {
         g_mk_open = false;
         g_mk_chg = A[i];
         return;
        }
     }
   g_mk_open = false;
  }

// a local time of an exchange's zone as server time
datetime XcSrv(const int z, const long loc, const long so)
  {
   long u = loc - TZ_B[z] * 60;
   u = loc - TzOff(z, (datetime)u);
   return (datetime)(u + so);
  }

// one exchange's trading days (Monday to Friday, official hours) as server times, from 'back' days before to 'fwd' after
void XcList(const int e, const datetime now, const int back, const int fwd, datetime &A[], datetime &B[])
  {
   ArrayResize(A, 0);
   ArrayResize(B, 0);
   int z = XC_Z[e];
   long so = SrvOff(), u0 = (long)now - so, l0 = u0 + TzOff(z, (datetime)u0), d0 = l0 - l0 % 86400;
   for(int k = -back; k <= fwd; k++)
     {
      long d = d0 + k * 86400;
      MqlDateTime m;
      TimeToStruct((datetime)d, m);
      if(m.day_of_week == 0 || m.day_of_week == 6)
         continue;
      int n = ArraySize(A);
      ArrayResize(A, n + 1);
      ArrayResize(B, n + 1);
      A[n] = XcSrv(z, d + XC_A[e] * 60, so);
      B[n] = XcSrv(z, d + XC_B[e] * 60, so);
     }
  }

// the exchange's session now or next: open a, close b; true = open now
bool XcNow(const int e, const datetime now, datetime &a, datetime &b)
  {
   datetime A[], B[];
   XcList(e, now, 1, 8, A, B);
   a = 0;
   b = 0;
   for(int i = 0; i < ArraySize(A); i++)
     {
      if(now >= A[i] && now < B[i]) { a = A[i]; b = B[i]; return true; }
      if(A[i] > now) { a = A[i]; b = B[i]; return false; }
     }
   return false;
  }

// holidays today and tomorrow (server days) in MetaTrader's calendar: the shown exchanges' countries and the symbol's currency
void HolBuild()
  {
   g_hol_at = GetTickCount();
   ArrayResize(g_hol, 0);
   string cur = SymbolInfoString(_Symbol, SYMBOL_CURRENCY_PROFIT), cc[4] = {"AU", "JP", "GB", "US"};
   datetime now = TimeTradeServer(), day0 = now - now % 86400;
   MqlCalendarValue v[];
   if(!CalendarValueHistory(v, day0, day0 + 2 * 86400 - 1))
      return;
   for(int i = 0; i < ArraySize(v); i++)
     {
      MqlCalendarEvent ev;
      if(!CalendarEventById(v[i].event_id, ev) || ev.type != CALENDAR_TYPE_HOLIDAY)
         continue;
      MqlCalendarCountry c;
      if(!CalendarCountryById(ev.country_id, c))
         continue;
      bool want = c.currency == cur;
      for(int e = 0; e < 4 && !want; e++)
         want = (g_xcs & (1 << e)) != 0 && c.code == cc[e];
      if(!want)
         continue;
      string ln = LangTrPlain(v[i].time < day0 + 86400 ? "Holiday today" : "Holiday tomorrow") + ": " + c.code + "  ·  " + ev.name;
      bool dup = false;
      for(int k = 0; k < ArraySize(g_hol) && !dup; k++)
         dup = g_hol[k] == ln;
      if(dup)
         continue;
      int n = ArraySize(g_hol);
      ArrayResize(g_hol, n + 1);
      g_hol[n] = ln;
     }
  }

// the session panel's market section: this symbol, today's trading hours, holidays, the shown exchanges
void MkLines()
  {
   datetime now = TimeTradeServer();
   MkCache(now);
   if(!g_mk_ok)
      SpLine(3, _Symbol + "  ·  " + LangTrPlain("Trading hours: not given by the broker"), U_DIM);
   else if(g_mk_open)
      SpLine(3, _Symbol + "  ·  " + LangTrPlain("Market open") +
             (g_mk_chg > 0 ? "  ·  " + LangTrPlain("closes at") + " " + WhenStr(g_mk_chg, now) + " (" + Span(g_mk_chg - now) + ")" : ""),
             C'38,166,154');
   else
      SpLine(3, _Symbol + "  ·  " + LangTrPlain("Market closed") +
             (g_mk_chg > 0 ? "  ·  " + LangTrPlain("opens in") + " " + Span(g_mk_chg - now) + " (" + WhenStr(g_mk_chg, now) + ")" : ""),
             C'242,54,69');
   if(g_mk_ok)
     {
      long day0 = (long)now - (long)now % 86400;
      MqlDateTime m;
      TimeToStruct(now, m);
      string hrs = "";
      datetime a = 0, b = 0;
      for(uint i = 0; i < 16; i++)
        {
         if(!SymbolInfoSessionTrade(_Symbol, (ENUM_DAY_OF_WEEK)m.day_of_week, i, a, b))
            break;
         long f = (long)a % 86400, t = (long)b;
         if(t <= f)
            t += 86400;
         hrs += (hrs != "" ? ", " : "") + ShowHm((datetime)(day0 + f)) + "–" + ShowHm((datetime)(day0 + t));
        }
      SpLine(3, LangTrPlain("Trading hours today") + ": " + (hrs != "" ? hrs : LangTrPlain("none")), U_DIM);
     }
   for(int i = 0; i < ArraySize(g_hol); i++)
      SpLine(3, g_hol[i], C'255,152,0');
   for(int e = 0; e < 4; e++)
     {
      if((g_xcs & (1 << e)) == 0)
         continue;
      datetime a, b;
      bool on = XcNow(e, now, a, b);
      if(a == 0)
         continue;
      string ln = LangTrPlain(XC_NM[e]) + " ";
      if(on)
         ln += ShowHm(a) + "–" + ShowHm(b) + "  ·  " + LangTrPlain("is open") + "  ·  " + LangTrPlain("closes in") + " " + Span(b - now);
      else
         ln += WhenStr(a, now) + "–" + ShowHm(b) + "  ·  " + LangTrPlain("opens in") + " " + Span(a - now);
      SpLine(3, ln, on ? XC_C[e] : U_DIM);
     }
  }

// the exchanges' opens and closes of the last ten days for the chart lines
void XlBuild()
  {
   ArrayResize(g_xlT, 0);
   ArrayResize(g_xlE, 0);
   ArrayResize(g_xlO, 0);
   if(!g_mx_ln)
      return;
   datetime now = TimeTradeServer();
   for(int e = 0; e < 4; e++)
     {
      if((g_xcs & (1 << e)) == 0)
         continue;
      datetime A[], B[];
      XcList(e, now, 10, 1, A, B);
      for(int i = 0; i < ArraySize(A); i++)
         for(int o = 0; o < 2; o++)
           {
            int n = ArraySize(g_xlT);
            ArrayResize(g_xlT, n + 1);
            ArrayResize(g_xlE, n + 1);
            ArrayResize(g_xlO, n + 1);
            g_xlT[n] = o == 0 ? A[i] : B[i];
            g_xlE[n] = e;
            g_xlO[n] = o == 0;
           }
     }
  }

// an alert before the symbol's market closes (one chart per symbol) and before a shown exchange opens (one chart in all)
void MkAlerts()
  {
   datetime now = TimeTradeServer();
   if(g_mk_cm > 0)
     {
      MkCache(now);
      if(g_mk_ok && g_mk_open && g_mk_chg > now && g_mk_chg - now <= g_mk_cm * 60 && g_mk_said != g_mk_chg && AlertOwner())
        {
         g_mk_said = g_mk_chg;
         Notify("Market hours", "Market closes soon", "the market closes soon", ShowHm(g_mk_chg) + " (" + Span(g_mk_chg - now) + ")", "");
        }
     }
   if(g_mk_om <= 0)
      return;
   for(int e = 0; e < 4; e++)
     {
      if((g_xcs & (1 << e)) == 0)
         continue;
      datetime a, b;
      if(XcNow(e, now, a, b) || a <= now || a - now > g_mk_om * 60)
         continue;
      string key = "SD_XO_" + IntegerToString(e);                // one alert for every chart and symbol
      if(!GlobalVariableCheck(key))
         GlobalVariableSet(key, 0);
      double last = GlobalVariableGet(key);
      if(last >= (double)a || !GlobalVariableSetOnCondition(key, (double)a, last))
         continue;
      Notify("Market hours", "Exchange opens soon", XC_NM[e] + " opens soon", ShowHm(a) + " (" + Span(a - now) + ")", "");
     }
  }

// ---------------- 1.70: the card is closed by default; the quick bar's gear opens it for the selected drawing
bool CardOn() { return HasSel() && g_card_for != NULL && g_card_for == g_d[g_sel]; }
void CardOpen() { if(HasSel()) g_card_for = g_d[g_sel]; }
void CardClose() { g_card_for = NULL; }

// ---------------- 1.70: other programs' price objects on the inverted chart. Only their visibility (OBJPROP_TIMEFRAMES)
// is changed, and put back when the inverted chart ends; their prices, times, colours and texts are never touched.
bool MirType(const ENUM_OBJECT ty)
  {
   return ty == OBJ_HLINE || ty == OBJ_TREND || ty == OBJ_ARROWED_LINE || ty == OBJ_TRENDBYANGLE || ty == OBJ_RECTANGLE ||
          ty == OBJ_TRIANGLE || ty == OBJ_TEXT || ty == OBJ_ARROW_RIGHT_PRICE || ty == OBJ_ARROW_LEFT_PRICE ||
          ty == OBJ_ARROW_BUY || ty == OBJ_ARROW_SELL || ty == OBJ_ARROW;
  }

// this timeframe as an OBJPROP_TIMEFRAMES flag
long TfFlag()
  {
   switch(_Period)
     {
      case PERIOD_M1: return OBJ_PERIOD_M1;   case PERIOD_M2: return OBJ_PERIOD_M2;   case PERIOD_M3: return OBJ_PERIOD_M3;
      case PERIOD_M4: return OBJ_PERIOD_M4;   case PERIOD_M5: return OBJ_PERIOD_M5;   case PERIOD_M6: return OBJ_PERIOD_M6;
      case PERIOD_M10: return OBJ_PERIOD_M10; case PERIOD_M12: return OBJ_PERIOD_M12; case PERIOD_M15: return OBJ_PERIOD_M15;
      case PERIOD_M20: return OBJ_PERIOD_M20; case PERIOD_M30: return OBJ_PERIOD_M30; case PERIOD_H1: return OBJ_PERIOD_H1;
      case PERIOD_H2: return OBJ_PERIOD_H2;   case PERIOD_H3: return OBJ_PERIOD_H3;   case PERIOD_H4: return OBJ_PERIOD_H4;
      case PERIOD_H6: return OBJ_PERIOD_H6;   case PERIOD_H8: return OBJ_PERIOD_H8;   case PERIOD_H12: return OBJ_PERIOD_H12;
      case PERIOD_D1: return OBJ_PERIOD_D1;   case PERIOD_W1: return OBJ_PERIOD_W1;   case PERIOD_MN1: return OBJ_PERIOD_MN1;
     }
   return OBJ_ALL_PERIODS;
  }

bool TfShows(const long v) { return v == OBJ_ALL_PERIODS || (v & TfFlag()) != 0; }

string MirFile() { return "SlotDraw\\inv_hidden.txt"; }

int MirIndex(const string nm)
  {
   for(int i = ArraySize(g_mh_nm) - 1; i >= 0; i--)
      if(g_mh_nm[i] == nm)
         return i;
   return -1;
  }

void MirAdd(const string nm, const long tf)
  {
   int k = ArraySize(g_mh_nm);
   ArrayResize(g_mh_nm, k + 1);
   ArrayResize(g_mh_tf, k + 1);
   g_mh_nm[k] = nm;
   g_mh_tf[k] = tf;
  }

void MirRemove(const int i)
  {
   int n = ArraySize(g_mh_nm);
   for(int k = i; k < n - 1; k++)
     {
      g_mh_nm[k] = g_mh_nm[k + 1];
      g_mh_tf[k] = g_mh_tf[k + 1];
     }
   ArrayResize(g_mh_nm, n - 1);
   ArrayResize(g_mh_tf, n - 1);
  }

// the file: one line per hidden object ("chart <tab> timeframes before <tab> name"); the other charts' lines are kept
bool MirLine(const string ln, long &chart, long &tf, string &nm)
  {
   int a = StringFind(ln, "\t");
   int b = a < 0 ? -1 : StringFind(ln, "\t", a + 1);
   if(b < 0)
      return false;
   chart = StringToInteger(StringSubstr(ln, 0, a));
   tf = StringToInteger(StringSubstr(ln, a + 1, b - a - 1));
   nm = StringSubstr(ln, b + 1);
   return nm != "";
  }

void MirWrite()
  {
   string keep[];
   int nk = 0;
   long me = ChartID();
   int h = FileOpen(MirFile(), FILE_READ | FILE_TXT | FILE_UNICODE);
   if(h != INVALID_HANDLE)
     {
      while(!FileIsEnding(h))
        {
         string ln = FileReadString(h);
         long c, tf;
         string nm;
         if(MirLine(ln, c, tf, nm) && c != me)
           {
            ArrayResize(keep, nk + 1);
            keep[nk++] = ln;
           }
        }
      FileClose(h);
     }
   MirSave(keep, nk);
  }

// the other charts' lines `keep`, then this chart's list
void MirSave(const string &keep[], const int nk)
  {
   long me = ChartID();
   int h = INVALID_HANDLE;
   int n = ArraySize(g_mh_nm);
   if(nk == 0 && n == 0)
     {
      FileDelete(MirFile());
      return;
     }
   h = FileOpen(MirFile(), FILE_WRITE | FILE_TXT | FILE_UNICODE);
   if(h == INVALID_HANDLE)
      return;
   for(int i = 0; i < nk; i++)
      FileWriteString(h, keep[i] + "\r\n");
   for(int i = 0; i < n; i++)
      FileWriteString(h, IntegerToString(me) + "\t" + IntegerToString(g_mh_tf[i]) + "\t" + g_mh_nm[i] + "\r\n");
   FileClose(h);
  }

bool ChartLive(const long id)
  {
   for(long c = ChartFirst(); c >= 0; c = ChartNext(c))
      if(c == id)
         return true;
   return false;
  }

// start: this chart's list back (inverted before a timeframe change); objects left hidden by a chart that is gone
// (MetaTrader stopped while it was inverted) shown again
void MirLoad(const bool mine)
  {
   ArrayResize(g_mh_nm, 0);
   ArrayResize(g_mh_tf, 0);
   int h = FileOpen(MirFile(), FILE_READ | FILE_TXT | FILE_UNICODE);
   if(h == INVALID_HANDLE)
      return;
   long me = ChartID();
   int back = 0, nk = 0;
   string keep[];
   while(!FileIsEnding(h))
     {
      long c, tf;
      string nm, ln = FileReadString(h);
      if(!MirLine(ln, c, tf, nm))
         continue;
      bool here = ObjectFind(0, nm) >= 0 && ObjectGetInteger(0, nm, OBJPROP_TIMEFRAMES) == OBJ_NO_PERIODS;
      if(c == me && mine)
        {
         if(ObjectFind(0, nm) >= 0)
            MirAdd(nm, tf);
        }
      else if((c == me || !ChartLive(c)) && here)
        {
         ObjectSetInteger(0, nm, OBJPROP_TIMEFRAMES, tf);
         back++;
        }
      else if(c != me)
        {
         ArrayResize(keep, nk + 1);                         // another chart's (alive, or gone and not here)
         keep[nk++] = ln;
        }
     }
   FileClose(h);
   MirSave(keep, nk);
   if(back > 0)
      Print("Slot Draw: ", back, " object(s) of other programs were left hidden by an inverted chart; shown again");
  }

// while inverted: every other program's price object shown on this timeframe is hidden and kept in the list
void MirHide()
  {
   bool ch = false;
   for(int i = ArraySize(g_mh_nm) - 1; i >= 0; i--)
      if(ObjectFind(0, g_mh_nm[i]) < 0)
        {
         MirRemove(i);                                      // its program removed it
         ch = true;
        }
   int n = ObjectsTotal(0, 0, -1);
   for(int i = 0; i < n; i++)
     {
      string nm = ObjectName(0, i, 0, -1);
      if(StringFind(nm, SD) == 0)
         continue;
      if(!MirType((ENUM_OBJECT)ObjectGetInteger(0, nm, OBJPROP_TYPE)))
         continue;
      long v = ObjectGetInteger(0, nm, OBJPROP_TIMEFRAMES);
      if(v == OBJ_NO_PERIODS || !TfShows(v))
         continue;                                          // hidden already, or not on this timeframe anyway
      int k = MirIndex(nm);
      if(k >= 0)
         g_mh_tf[k] = v;                                    // its program showed it again
      else
         MirAdd(nm, v);
      ObjectSetInteger(0, nm, OBJPROP_TIMEFRAMES, OBJ_NO_PERIODS);
      ch = true;
     }
   if(ch)
     {
      MirWrite();
      ChartRedraw();
      g_need_d = true;
     }
  }

// the inverted chart ends (or Slot Draw stops): every object back as it was
void MirShow()
  {
   if(ArraySize(g_mh_nm) == 0)
      return;
   for(int i = 0; i < ArraySize(g_mh_nm); i++)
      if(ObjectFind(0, g_mh_nm[i]) >= 0 && ObjectGetInteger(0, g_mh_nm[i], OBJPROP_TIMEFRAMES) == OBJ_NO_PERIODS)
         ObjectSetInteger(0, g_mh_nm[i], OBJPROP_TIMEFRAMES, g_mh_tf[i]);
   ArrayResize(g_mh_nm, 0);
   ArrayResize(g_mh_tf, 0);
   MirWrite();
   ChartRedraw();
  }

int MirStyle(const long st) { return st == STYLE_DASH || st == STYLE_DASHDOT ? 1 : (st == STYLE_DOT || st == STYLE_DASHDOTDOT ? 2 : 0); }

int MirAnchor(const long an)
  {
   int ax = (an == ANCHOR_LEFT_UPPER || an == ANCHOR_LEFT || an == ANCHOR_LEFT_LOWER) ? AX_L :
            ((an == ANCHOR_RIGHT_UPPER || an == ANCHOR_RIGHT || an == ANCHOR_RIGHT_LOWER) ? AX_R : AX_C);
   int ay = (an == ANCHOR_LEFT_UPPER || an == ANCHOR_UPPER || an == ANCHOR_RIGHT_UPPER) ? AY_T :
            ((an == ANCHOR_LEFT_LOWER || an == ANCHOR_LOWER || an == ANCHOR_RIGHT_LOWER) ? AY_B : AY_M);
   return ax | ay;
  }

// a line from (x1, y1) to (x2, y2), on to the chart's edges when it is a ray
void MirRay(CSurf &s, const int x1, const int y1, const int x2, const int y2, const bool rl, const bool rr, const color c, const int w,
            const int st)
  {
   double ax = x1, ay = y1, bx = x2, by = y2;
   if(x2 < x1)
     {
      ax = x2; ay = y2; bx = x1; by = y1;                   // a: the left end, b: the right end
     }
   if(bx != ax)
     {
      double k = (by - ay) / (bx - ax);
      if(rr)
        {
         by = by + k * (PlotW() + 10 - bx);
         bx = PlotW() + 10;
        }
      if(rl)
        {
         ay = ay + k * (-10 - ax);
         ax = -10;
        }
     }
   s.Ln(ax, ay, bx, by, c, w, st);
  }

// other programs' objects upside down (their real place is kept: only Slot Draw's picture is upside down)
void MirDraw()
  {
   datetime last = iTime(_Symbol, _Period, 0);
   for(int i = 0; i < ArraySize(g_mh_nm); i++)
     {
      string nm = g_mh_nm[i];
      if(ObjectFind(0, nm) < 0 || !TfShows(g_mh_tf[i]))
         continue;
      ENUM_OBJECT ty = (ENUM_OBJECT)ObjectGetInteger(0, nm, OBJPROP_TYPE);
      color c = (color)ObjectGetInteger(0, nm, OBJPROP_COLOR);
      if(c == clrNONE)
         continue;
      int w = (int)MathMax(1, MathMin(5, ObjectGetInteger(0, nm, OBJPROP_WIDTH)));
      int st = MirStyle(ObjectGetInteger(0, nm, OBJPROP_STYLE));
      double p1 = ObjectGetDouble(0, nm, OBJPROP_PRICE, 0), p2 = ObjectGetDouble(0, nm, OBJPROP_PRICE, 1);
      datetime t1 = (datetime)ObjectGetInteger(0, nm, OBJPROP_TIME, 0), t2 = (datetime)ObjectGetInteger(0, nm, OBJPROP_TIME, 1);
      int x1, y1, x2, y2;
      if(ty == OBJ_HLINE)
        {
         if(XY(last, p1, x1, y1))
            g_front.Ln(0, y1, PlotW() - 1, y1, c, w, st);
         continue;
        }
      if(!XY(t1, p1, x1, y1))
         continue;
      if(ty == OBJ_TREND || ty == OBJ_ARROWED_LINE || ty == OBJ_TRENDBYANGLE)
        {
         if(XY(t2, p2, x2, y2))
            MirRay(g_front, x1, y1, x2, y2, ObjectGetInteger(0, nm, OBJPROP_RAY_LEFT) != 0, ObjectGetInteger(0, nm, OBJPROP_RAY_RIGHT) != 0, c, w, st);
        }
      else if(ty == OBJ_RECTANGLE)
        {
         if(!XY(t2, p2, x2, y2))
            continue;
         int l = MathMin(x1, x2), r = MathMax(x1, x2), t = MathMin(y1, y2), b = MathMax(y1, y2);
         if(ObjectGetInteger(0, nm, OBJPROP_FILL) != 0)
           {
            if(ObjectGetInteger(0, nm, OBJPROP_BACK) != 0)
               g_back.Box(l, t, r, b, c, 1.0);
            else
               g_front.Box(l, t, r, b, c, 0.6);
           }
         else
           {
            g_front.Ln(l, t, r, t, c, w, st);
            g_front.Ln(r, t, r, b, c, w, st);
            g_front.Ln(r, b, l, b, c, w, st);
            g_front.Ln(l, b, l, t, c, w, st);
           }
        }
      else if(ty == OBJ_TRIANGLE)
        {
         int x3, y3;
         if(!XY(t2, p2, x2, y2) || !XY((datetime)ObjectGetInteger(0, nm, OBJPROP_TIME, 2), ObjectGetDouble(0, nm, OBJPROP_PRICE, 2), x3, y3))
            continue;
         if(ObjectGetInteger(0, nm, OBJPROP_FILL) != 0)
           {
            double xs[3], ys[3];
            xs[0] = x1; xs[1] = x2; xs[2] = x3; ys[0] = y1; ys[1] = y2; ys[2] = y3;
            g_back.Poly(xs, ys, 3, c, 1.0);
           }
         else
           {
            g_front.Ln(x1, y1, x2, y2, c, w, st);
            g_front.Ln(x2, y2, x3, y3, c, w, st);
            g_front.Ln(x3, y3, x1, y1, c, w, st);
           }
        }
      else if(ty == OBJ_TEXT)
        {
         int fs = (int)ObjectGetInteger(0, nm, OBJPROP_FONTSIZE);
         Tx(g_front, x1, y1, ObjectGetString(0, nm, OBJPROP_TEXT), c, fs > 0 ? fs : 9, false, MirAnchor(ObjectGetInteger(0, nm, OBJPROP_ANCHOR)), false);
        }
      else if(ty == OBJ_ARROW_RIGHT_PRICE || ty == OBJ_ARROW_LEFT_PRICE)
        {
         string tx = DoubleToString(p1, _Digits);
         int tw = TW(tx, 8, false, false) + 10;
         int xa = ty == OBJ_ARROW_RIGHT_PRICE ? x1 : x1 - tw;
         g_front.Box(xa, y1 - 8, xa + tw, y1 + 8, c, 1.0);
         Tx(g_front, xa + 5, y1, tx, Lum(c) > 150 ? C'15,20,30' : clrWhite, 8, false, AX_L | AY_M, false);
        }
      else
         g_front.Disc(x1, y1, 2.5 + w, c);                 // an arrow or a deal mark: a dot at its place
     }
  }

// the trade levels upside down (MetaTrader's are hidden while inverted): this symbol's positions and pending orders.
// Display only: nothing here can move or change an order.
void InvTradeLine(const double p, const color c, const string tag)
  {
   datetime last = iTime(_Symbol, _Period, 0);
   int x, y;
   if(p <= 0 || !XY(last, p, x, y) || y < 0 || y >= g_h)
      return;
   g_front.Ln(0, y, PlotW() - 1, y, c, 1, 1, 0.95);
   int tw = TW(tag, 8, false, false) + 12;
   g_front.Box(4, y - 8, 4 + tw, y + 8, c, 0.95);
   Tx(g_front, 10, y, tag, Lum(c) > 150 ? C'15,20,30' : clrWhite, 8, false, AX_L | AY_M, false);
  }

void InvTrades()
  {
   if(g_ivo[10] == 0)
      return;                                               // trade levels were off on this chart
   color up = C'8,153,129', dn = C'242,54,69', cs = (color)ChartGetInteger(0, CHART_COLOR_STOP_LEVEL);
   if(cs == clrNONE)
      cs = dn;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      if(PositionGetSymbol(i) != _Symbol)
         continue;
      bool buy = PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY;
      string tk = "#" + IntegerToString(PositionGetInteger(POSITION_TICKET));
      InvTradeLine(PositionGetDouble(POSITION_PRICE_OPEN), buy ? up : dn, tk + (buy ? " buy " : " sell ") + DoubleToString(PositionGetDouble(POSITION_VOLUME), 2));
      InvTradeLine(PositionGetDouble(POSITION_SL), cs, tk + " sl");
      InvTradeLine(PositionGetDouble(POSITION_TP), cs, tk + " tp");
     }
   for(int i = OrdersTotal() - 1; i >= 0; i--)
     {
      ulong tk = OrderGetTicket(i);
      if(tk == 0 || OrderGetString(ORDER_SYMBOL) != _Symbol)
         continue;
      long ty = OrderGetInteger(ORDER_TYPE);
      if(ty < ORDER_TYPE_BUY_LIMIT || ty > ORDER_TYPE_SELL_STOP_LIMIT)
         continue;
      bool buy = ty == ORDER_TYPE_BUY_LIMIT || ty == ORDER_TYPE_BUY_STOP || ty == ORDER_TYPE_BUY_STOP_LIMIT;
      string kind = ty == ORDER_TYPE_BUY_LIMIT ? "buy limit" : (ty == ORDER_TYPE_SELL_LIMIT ? "sell limit" : (ty == ORDER_TYPE_BUY_STOP ? "buy stop" :
                    (ty == ORDER_TYPE_SELL_STOP ? "sell stop" : (buy ? "buy stop limit" : "sell stop limit"))));
      string t = "#" + IntegerToString((long)tk);
      InvTradeLine(OrderGetDouble(ORDER_PRICE_OPEN), buy ? up : dn, t + " " + kind + " " + DoubleToString(OrderGetDouble(ORDER_VOLUME_CURRENT), 2));
      InvTradeLine(OrderGetDouble(ORDER_SL), cs, t + " sl");
      InvTradeLine(OrderGetDouble(ORDER_TP), cs, t + " tp");
     }
  }

// ---------------- auto (1.40): levels, session boxes, the session panel, fair value gaps
string SesName(const int s) { return s == 0 ? "Asia" : (s == 1 ? "London" : "New York"); }

// one session of one day (M5 candles): open, high, low, close, when the high / low came; false before it starts
bool SesData(const datetime day0, const int s, double &o, double &h, double &l, double &c, datetime &ta, datetime &tb,
             datetime &th, datetime &tl, bool &running)
  {
   int a, b;
   SesTimes(s, a, b);
   ta = day0 + a * 60;
   tb = day0 + b * 60;
   if(b <= a)
      tb += 86400;
   datetime now = TimeCurrent();
   if(ta >= now)
      return false;
   running = tb > now;
   MqlRates r[];
   int n = CopyRates(_Symbol, PERIOD_M5, ta, (running ? now : tb) - 1, r);
   if(n <= 0)
      return false;
   o = r[0].open;
   c = r[n - 1].close;
   h = r[0].high;
   l = r[0].low;
   th = r[0].time;
   tl = r[0].time;
   for(int i = 1; i < n; i++)
     {
      if(r[i].high > h) { h = r[i].high; th = r[i].time; }
      if(r[i].low < l) { l = r[i].low; tl = r[i].time; }
     }
   return true;
  }

// how the price moved in a session
string SesType(const double o, const double h, const double l, const double c, const datetime th, const datetime tl)
  {
   double R = h - l;
   if(R <= 0)
      return "Flat";
   double pos = (c - l) / R, net = c - o;
   if(tl < th && pos >= 0.66 && o - l >= 0.35 * R) return "Reversal up";      // down first, then closed high
   if(th < tl && pos <= 0.34 && h - o >= 0.35 * R) return "Reversal down";
   if(net >= 0.5 * R && pos >= 0.7) return "Trend up";
   if(-net >= 0.5 * R && pos <= 0.3) return "Trend down";
   if(MathAbs(net) < 0.3 * R) return "Range";
   return net > 0 ? "Drifting up" : "Drifting down";
  }

void LvAdd(const string nm, const double pr, const datetime t, const color c, const int maxtf)
  {
   if(pr <= 0 || t <= 0)
      return;
   int n = ArraySize(g_lvP);
   ArrayResize(g_lvP, n + 1); ArrayResize(g_lvT, n + 1); ArrayResize(g_lvN, n + 1); ArrayResize(g_lvC, n + 1); ArrayResize(g_lvF, n + 1);
   g_lvP[n] = pr; g_lvT[n] = t; g_lvN[n] = nm; g_lvC[n] = c; g_lvF[n] = maxtf;
  }

void LevelsBuild()
  {
   ArrayResize(g_lvP, 0); ArrayResize(g_lvT, 0); ArrayResize(g_lvN, 0); ArrayResize(g_lvC, 0); ArrayResize(g_lvF, 0);
   int h4 = PeriodSeconds(PERIOD_H4), d1 = PeriodSeconds(PERIOD_D1), h1 = PeriodSeconds(PERIOD_H1);
   if(g_lv_pd)
     {
      LvAdd("PDH", iHigh(_Symbol, PERIOD_D1, 1), iTime(_Symbol, PERIOD_D1, 1), C'255,152,0', h4);
      LvAdd("PDL", iLow(_Symbol, PERIOD_D1, 1), iTime(_Symbol, PERIOD_D1, 1), C'255,152,0', h4);
     }
   if(g_lv_do)
      LvAdd("Day open", iOpen(_Symbol, PERIOD_D1, 0), iTime(_Symbol, PERIOD_D1, 0), C'120,123,134', h4);
   if(g_lv_wo)
      LvAdd("Week open", iOpen(_Symbol, PERIOD_W1, 0), iTime(_Symbol, PERIOD_W1, 0), C'156,39,176', d1);
   if(g_lv_pw)
     {
      LvAdd("PWH", iHigh(_Symbol, PERIOD_W1, 1), iTime(_Symbol, PERIOD_W1, 1), C'233,30,99', d1);
      LvAdd("PWL", iLow(_Symbol, PERIOD_W1, 1), iTime(_Symbol, PERIOD_W1, 1), C'233,30,99', d1);
     }
   if(g_lv_sh)
     {
      datetime now = TimeCurrent(), day0 = now - now % 86400;
      for(int k = 0; k < 3; k++)
        {
         double o, h, l, c;
         datetime ta, tb, th, tl;
         bool run;
         if(!SesData(day0, k, o, h, l, c, ta, tb, th, tl, run))
            continue;
         LvAdd(SesName(k) + " high", h, ta, SES_C[k], h1);
         LvAdd(SesName(k) + " low", l, ta, SES_C[k], h1);
        }
     }
  }

void SesBoxBuild()
  {
   ArrayResize(g_sbA, 0); ArrayResize(g_sbB, 0); ArrayResize(g_sbH, 0); ArrayResize(g_sbL, 0); ArrayResize(g_sbS, 0);
   if(!g_sb_on)
      return;
   datetime now = TimeCurrent(), day0 = now - now % 86400;
   int found = 0;
   for(int dd = 0; dd < 15 && found < g_sb_days; dd++)
     {
      bool any = false;
      for(int k = 0; k < 3; k++)
        {
         if(!g_sb_s[k])
            continue;
         double o, h, l, c;
         datetime ta, tb, th, tl;
         bool run;
         if(!SesData(day0 - dd * 86400, k, o, h, l, c, ta, tb, th, tl, run))
            continue;
         int n = ArraySize(g_sbA);
         ArrayResize(g_sbA, n + 1); ArrayResize(g_sbB, n + 1); ArrayResize(g_sbH, n + 1); ArrayResize(g_sbL, n + 1); ArrayResize(g_sbS, n + 1);
         g_sbA[n] = ta; g_sbB[n] = tb; g_sbH[n] = h; g_sbL[n] = l; g_sbS[n] = k;
         any = true;
        }
      if(any)
         found++;
     }
  }

// fair value gaps: three candles where the third does not overlap the first; the box shrinks as the price fills it
void FvgBuild()
  {
   ArrayResize(g_fvT, 0); ArrayResize(g_fvE, 0); ArrayResize(g_fvTop, 0); ArrayResize(g_fvBot, 0); ArrayResize(g_fvUp, 0);
   if(!g_fv_on)
      return;
   MqlRates r[];
   int n = CopyRates(_Symbol, _Period, 0, g_fv_look + 16, r);
   if(n < 20)
      return;
   double tr[], atr[];
   ArrayResize(tr, n);
   ArrayResize(atr, n);
   double sum = 0;
   for(int i = 0; i < n; i++)
     {
      tr[i] = r[i].high - r[i].low;
      if(i > 0)
         tr[i] = MathMax(tr[i], MathMax(MathAbs(r[i].high - r[i - 1].close), MathAbs(r[i].low - r[i - 1].close)));
      sum += tr[i];
      if(i >= 14)
         sum -= tr[i - 14];
      atr[i] = sum / MathMin(i + 1, 14);
     }
   for(int i = 2; i < n; i++)
     {
      bool up = r[i].low > r[i - 2].high, dn = r[i].high < r[i - 2].low;
      if(!up && !dn)
         continue;
      double top = up ? r[i].low : r[i - 2].low, bot = up ? r[i - 2].high : r[i].high;
      if(top - bot < g_fv_min * atr[i])
         continue;
      datetime filled = 0;
      for(int j = i + 1; j < n && filled == 0; j++)
        {
         if(up)
           {
            if(r[j].low <= bot) filled = r[j].time;
            else if(r[j].low < top) top = r[j].low;
           }
         else
           {
            if(r[j].high >= top) filled = r[j].time;
            else if(r[j].high > bot) bot = r[j].high;
           }
        }
      if(filled > 0 && !g_fv_keep)
         continue;
      if(filled > 0)
        {
         top = up ? r[i].low : r[i - 2].low;               // a filled one: its first size, faded
         bot = up ? r[i - 2].high : r[i].high;
        }
      int m = ArraySize(g_fvT);
      ArrayResize(g_fvT, m + 1); ArrayResize(g_fvE, m + 1); ArrayResize(g_fvTop, m + 1); ArrayResize(g_fvBot, m + 1); ArrayResize(g_fvUp, m + 1);
      g_fvT[m] = r[i - 1].time; g_fvE[m] = filled; g_fvTop[m] = top; g_fvBot[m] = bot; g_fvUp[m] = up;
     }
  }

// the economic calendar of the symbol's currency (MetaTrader's own; times are server time)
void NewsBuild()
  {
   g_news_at = GetTickCount();
   ArrayResize(g_nwT, 0); ArrayResize(g_nwI, 0); ArrayResize(g_nwN, 0); ArrayResize(g_nwA, 0); ArrayResize(g_nwF, 0); ArrayResize(g_nwId, 0);
   string cur = SymbolInfoString(_Symbol, SYMBOL_CURRENCY_PROFIT);
   datetime now = TimeTradeServer(), day0 = now - now % 86400;
   MqlCalendarValue v[];
   g_news_ok = CalendarValueHistory(v, day0, now + 86400, NULL, cur);
   if(!g_news_ok)
      return;
   for(int i = 0; i < ArraySize(v); i++)
     {
      MqlCalendarEvent ev;
      if(!CalendarEventById(v[i].event_id, ev) || ev.importance < CALENDAR_IMPORTANCE_MODERATE)
         continue;
      int n = ArraySize(g_nwT), k = n;
      while(k > 0 && g_nwT[k - 1] > v[i].time)
         k--;                                               // kept in time order
      ArrayResize(g_nwT, n + 1); ArrayResize(g_nwI, n + 1); ArrayResize(g_nwN, n + 1); ArrayResize(g_nwA, n + 1); ArrayResize(g_nwF, n + 1); ArrayResize(g_nwId, n + 1);
      for(int j = n; j > k; j--)
        {
         g_nwT[j] = g_nwT[j - 1]; g_nwI[j] = g_nwI[j - 1]; g_nwN[j] = g_nwN[j - 1]; g_nwA[j] = g_nwA[j - 1]; g_nwF[j] = g_nwF[j - 1]; g_nwId[j] = g_nwId[j - 1];
        }
      g_nwT[k] = v[i].time;
      g_nwI[k] = ev.importance == CALENDAR_IMPORTANCE_HIGH ? 2 : 1;
      g_nwN[k] = ev.name;
      g_nwA[k] = v[i].actual_value != LONG_MIN ? DoubleToString(v[i].actual_value / 1e6, (int)ev.digits) : "";
      g_nwF[k] = v[i].forecast_value != LONG_MIN ? DoubleToString(v[i].forecast_value / 1e6, (int)ev.digits) : "";
      g_nwId[k] = v[i].id;
     }
  }

void SpLine(const int k, const string t, const color c)
  {
   int n = ArraySize(g_spL);
   ArrayResize(g_spL, n + 1); ArrayResize(g_spK, n + 1); ArrayResize(g_spC, n + 1);
   g_spL[n] = t; g_spK[n] = k; g_spC[n] = c;
  }

// the 10-day average range of each session (once a day)
void SesAvg()
  {
   datetime now = TimeCurrent(), day0 = now - now % 86400;
   if(g_ses_avg_day == day0)
      return;
   bool any = false;
   for(int k = 0; k < 3; k++)
     {
      double sum = 0;
      int m = 0;
      for(int dd = 1; dd <= 21 && m < 10; dd++)
        {
         double o, h, l, c;
         datetime ta, tb, th, tl;
         bool run;
         if(SesData(day0 - dd * 86400, k, o, h, l, c, ta, tb, th, tl, run) && !run)
           {
            sum += h - l;
            m++;
           }
        }
      g_ses_avg[k] = m > 0 ? sum / m : 0;
      any = any || m > 0;
     }
   if(any)
      g_ses_avg_day = day0;
  }

// the session panel's text: now, today's sessions, news
void SpBuild()
  {
   ArrayResize(g_spL, 0); ArrayResize(g_spK, 0); ArrayResize(g_spC, 0);
   if(!g_sp_on)
      return;
   Look();                                                 // the colours of the theme
   if(GetTickCount() - g_news_at > 60000 || g_news_at == 0)
      NewsBuild();
   SesAvg();
   if(GetTickCount() - g_hol_at > 600000 || g_hol_at == 0)
      HolBuild();                                         // 1.80: holidays (every 10 min)
   MkLines();                                             // 1.80: the market section
   datetime now = TimeCurrent(), day0 = now - now % 86400;
   int m = (int)((now % 86400) / 60), nact = 0, nx = -1, nxd = 99999;
   string act = "";
   if(g_tz == 0)
      SpLine(0, LangTrPlain("Server time") + " " + TimeToString(TimeTradeServer(), TIME_MINUTES), U_DIM);
   else
      SpLine(0, TzLabel() + " " + ShowHm(TimeTradeServer()) + "  ·  " + LangTrPlain("Server time") + " " + TimeToString(TimeTradeServer(), TIME_MINUTES), U_DIM);
   for(int k = 0; k < 3; k++)
     {
      int a, b;
      SesTimes(k, a, b);
      bool in = a < b ? (m >= a && m < b) : (m >= a || m < b);
      if(in)
        {
         SpLine(0, LangTrPlain(SesName(k)) + "  ·  " + Span(((b - m + 1440) % 1440) * 60) + " " + LangTrPlain("left"), SES_C[k]);
         act += (nact > 0 ? " + " : "") + LangTrPlain(SesName(k));
         nact++;
        }
      else
        {
         int dd = (a - m + 1440) % 1440;
         if(dd < nxd) { nxd = dd; nx = k; }
        }
     }
   if(nact == 0)
      SpLine(0, LangTrPlain("Between sessions"), U_DIM);
   if(nact >= 2)
      SpLine(0, LangTrPlain("Overlap") + ": " + act, U_ON);
   if(nx >= 0)
     {
      int a, b;
      SesTimes(nx, a, b);
      SpLine(0, LangTrPlain("Next") + ": " + LangTrPlain(SesName(nx)) + " " + SesHm(day0, a) + "  →  " + Span(nxd * 60), U_DIM);
     }
   double pdh = iHigh(_Symbol, PERIOD_D1, 1), pdl = iLow(_Symbol, PERIOD_D1, 1), sh[3], sl[3];
   bool have[3];
   for(int k = 0; k < 3; k++)
     {
      double o, h, l, c;
      datetime ta, tb, th, tl;
      bool run;
      int a, b;
      SesTimes(k, a, b);
      have[k] = SesData(day0, k, o, h, l, c, ta, tb, th, tl, run);
      if(!have[k])
        {
         SpLine(1, LangTrPlain(SesName(k)) + "  ·  " + LangTrPlain("starts") + " " + SesHm(day0, a), U_DIM);
         continue;
        }
      sh[k] = h;
      sl[k] = l;
      double R = h - l;
      string rng = DoubleToString(R / _Point, 0) + " pts";
      if(g_ses_avg[k] > 0)
         rng += " (" + DoubleToString(R / g_ses_avg[k] * 100, 0) + "% " + LangTrPlain("of normal") + ")";
      SpLine(1, LangTrPlain(SesName(k)) + " " + SesHm(day0, a) + "–" + SesHm(day0, b) + (run ? "  ·  " + LangTrPlain("live") : "") + "  ·  " + rng, SES_C[k]);
      string liq = "";
      if(pdh > 0 && h > pdh) liq += ", took PDH";
      if(pdl > 0 && l < pdl) liq += ", took PDL";
      for(int e = 0; e < k; e++)
         if(have[e])
           {
            if(h > sh[e]) liq += ", took " + SesName(e) + " high";
            if(l < sl[e]) liq += ", took " + SesName(e) + " low";
           }
      SpLine(1, "   " + LangTrPlain(SesType(o, h, l, c, th, tl) + (liq != "" ? "  ·  " + StringSubstr(liq, 2) : "")), U_TXT);
     }
   datetime ns = TimeTradeServer();
   if(!g_news_ok)
      SpLine(2, LangTrPlain("No calendar data (is MetaTrader connected?)"), U_DIM);
   else
     {
      int shown = 0;
      for(int i = 0; i < ArraySize(g_nwT) && shown < 4; i++)
         if(g_nwT[i] > ns)
           {
            SpLine(2, ShowHm(g_nwT[i]) + "  " + (g_nwI[i] == 2 ? "●●●" : "●●") + "  " + g_nwN[i] + "  →  " + Span(g_nwT[i] - ns),
                   g_nwI[i] == 2 ? C'242,54,69' : C'255,152,0');
            shown++;
           }
      int past = 0;
      for(int i = ArraySize(g_nwT) - 1; i >= 0 && past < 4; i--)
         if(g_nwT[i] <= ns && g_nwT[i] >= day0)
           {
            SpLine(2, ShowHm(g_nwT[i]) + "  " + (g_nwI[i] == 2 ? "●●●" : "●●") + "  " + g_nwN[i] +
                   (g_nwA[i] != "" ? "  ·  " + g_nwA[i] + (g_nwF[i] != "" ? " (f " + g_nwF[i] + ")" : "") : ""), U_DIM);
            past++;
           }
      if(shown + past == 0)
         SpLine(2, LangTrPlain("No medium or high-impact news today"), U_DIM);
     }
  }

// an alert 15 minutes before each high-impact event (one chart per symbol)
void NewsAlerts()
  {
   if(!g_sp_na || !g_news_ok)
      return;
   datetime ns = TimeTradeServer();
   for(int i = 0; i < ArraySize(g_nwT); i++)
     {
      if(g_nwI[i] != 2 || g_nwT[i] <= ns || g_nwT[i] - ns > 15 * 60)
         continue;
      bool said = false;
      for(int k = 0; k < ArraySize(g_nw_said); k++)
         if(g_nw_said[k] == g_nwId[i]) { said = true; break; }
      if(said || !AlertOwner())
         continue;
      int n = ArraySize(g_nw_said);
      ArrayResize(g_nw_said, n + 1);
      g_nw_said[n] = g_nwId[i];
      Notify("News", "News in 15 min", "high-impact news soon", ShowHm(g_nwT[i]), g_nwN[i]);
     }
  }

void AutoBuild()
  {
   g_auto_at = GetTickCount();
   LevelsBuild();
   SesBoxBuild();
   FvgBuild();
   XlBuild();                                            // 1.80
   SpBuild();
   Need();
  }

// drawn behind the drawings; not clickable; hidden with the eye
void AutoDraw()
  {
   int ps = PeriodSeconds(_Period);
   for(int i = 0; i < ArraySize(g_fvT); i++)
     {
      int xa, ya, xb, yb, k;
      if(!XY(g_fvT[i], g_fvTop[i], xa, ya) || !XY(g_fvT[i], g_fvBot[i], k, yb))
         continue;
      xb = g_w - 1;
      if(g_fvE[i] > 0 && !XY(g_fvE[i], g_fvBot[i], xb, k))
         continue;
      if(xb < 0 || xa > g_w)
         continue;
      color c = g_fvUp[i] ? g_fv_bull : g_fv_bear;
      g_back.Box(xa, ya, xb, yb, c, g_fvE[i] > 0 ? 0.07 : 0.18);
      if(g_fvE[i] == 0)
        {
         g_front.Ln(xa, ya, xb, ya, c, 1, 0, 0.45);
         g_front.Ln(xa, yb, xb, yb, c, 1, 0, 0.45);
        }
     }
   if(ps <= 3600)                                          // session boxes: H1 and below
      for(int i = 0; i < ArraySize(g_sbA); i++)
        {
         int xa, ya, xb, yb;
         if(!XY(g_sbA[i], g_sbH[i], xa, ya) || !XY(g_sbB[i], g_sbL[i], xb, yb))
            continue;
         if(xb < 0 || xa > g_w)
            continue;
         color c = SES_C[g_sbS[i]];
         g_back.Box(xa, ya, xb, yb, c, 0.07);
         g_front.Ln(xa, ya, xb, ya, c, 1, 2, 0.7);
         g_front.Ln(xa, yb, xb, yb, c, 1, 2, 0.7);
         g_front.Ln(xa, ya, xa, yb, c, 1, 2, 0.5);
         g_front.Ln(xb, ya, xb, yb, c, 1, 2, 0.5);
         g_front.Ln(xa, (ya + yb) / 2.0, xb, (ya + yb) / 2.0, c, 1, 1, 0.55);
         Tx(g_front, xa + 4, ya - 3, SesName(g_sbS[i]) + "  " + DoubleToString((g_sbH[i] - g_sbL[i]) / _Point, 0) + " pts", c, 8, true, AX_L | AY_B);
         if(g_sb_ext)
           {
            datetime de = g_sbA[i] - g_sbA[i] % 86400 + 86400;
            int xe, k;
            if(XY(de, g_sbH[i], xe, k) && xe > xb)
              {
               g_front.Ln(xb, ya, xe, ya, c, 1, 2, 0.45);
               g_front.Ln(xb, yb, xe, yb, c, 1, 2, 0.45);
              }
           }
        }
   if(ps <= 3600)                                          // 1.80: the exchanges' opens and closes (H1 and below)
      for(int i = 0; i < ArraySize(g_xlT); i++)
        {
         int xx, yy;
         if(!XY(g_xlT[i], ChartGetDouble(0, CHART_PRICE_MAX, 0), xx, yy) || xx < 0 || xx > PlotW())
            continue;
         color c = XC_C[g_xlE[i]];
         g_back.Ln(xx, 0, xx, g_h - 1, c, 1, 1, g_xlO[i] ? 0.6 : 0.35);
         Tx(g_front, xx + 3, g_h - 10, XC_NM[g_xlE[i]] + (g_xlO[i] ? " open " : " close ") + ShowHm(g_xlT[i]), c, 8, false, AX_L | AY_M);
        }
   for(int i = 0; i < ArraySize(g_lvP); i++)
     {
      if(ps > g_lvF[i])
         continue;
      int x, y;
      if(!XY(g_lvT[i], g_lvP[i], x, y) || y < -20 || y > g_h + 20)
         continue;
      g_front.Ln(MathMax(0, x), y, g_w - 1, y, g_lvC[i], 1, 1, 0.85);
      Tag(g_front, TagX(y), y, LangTrPlain(g_lvN[i]) + " " + DoubleToString(g_lvP[i], _Digits), g_lvC[i], AX_R | AY_M, 8);
     }
  }

// ---------------- session volume profile
void SvpClear()
  {
   for(int i = 0; i < ArraySize(g_sv); i++)
      delete g_sv[i];
   ArrayResize(g_sv, 0);
  }

void SvpBuild()
  {
   SvpClear();
   g_sv_at = GetTickCount();
   if(!g_svp)
      return;
   datetime now = TimeCurrent();
   if(now <= 0)
      return;
   datetime day0 = now - now % 86400;
   string sn[3] = {"Asia", "London", "New York"};
   int found = 0;
   for(int dd = 0; dd < 21 && found < g_svd; dd++)
     {
      bool any = false;
      for(int s = 0; s < 3; s++)
        {
         if(!g_svs[s])
            continue;
         int a, b;
         SesTimes(s, a, b);
         datetime ta = day0 - dd * 86400 + a * 60, tb = day0 - dd * 86400 + b * 60;
         if(b <= a)
            tb += 86400;
         if(ta >= now)
            continue;
         if(tb > now)
            tb = now;
         CDraw *v = new CDraw();
         v.type = T_VP;
         v.Add(ta, 0);
         v.Add(tb, 0);
         v.clr = g_def[T_VP].clr;
         v.dclr = g_def[T_VP].dclr;
         v.op = g_def[T_VP].op;
         v.rows = g_svr;
         v.va = g_sva;
         v.poc = g_svpoc;
         v.vav = true;
         v.text = sn[s];
         if(VpCompute(v))
           {
            int m = ArraySize(g_sv);
            ArrayResize(g_sv, m + 1);
            g_sv[m] = v;
            any = true;
           }
         else
            delete v;
        }
      if(any)
         found++;
     }
   g_need_d = true;
  }

// ---------------- buttons
void ToolOn(const int t)
  {
   int was = g_tool;
   Cancel();
   g_tpend = -1;
   g_tool = t == was ? 0 : t;
   g_fly = -1;
   if(g_tool != 0)
     {
      SelectOnly(-1);
      if(g_panel == 1 || g_panel == 3)
         g_panel = 0;
      int g = ToolGroup(g_tool);
      if(g >= 0 && g_gcur[g] != g_tool)
        {
         g_gcur[g] = g_tool;
         SetSave();
        }
      Toast(TypeName(g_tool) + ToolHint(g_tool));
     }
   Need();
  }

// one style button on one drawing; true when it changed something
bool ApplyId(CDraw *x, const string id)
  {
   if(StringFind(id, "CLR") == 0) { x.clr = g_pal[(int)StringToInteger(StringSubstr(id, 3))]; return true; }
   if(StringFind(id, "TXC") == 0) { x.tclr = g_pal[(int)StringToInteger(StringSubstr(id, 3))]; return true; }
   if(StringFind(id, "LBH") == 0) { x.lh = (int)StringToInteger(StringSubstr(id, 3)); return true; }
   if(StringFind(id, "LBV") == 0) { x.lv = (int)StringToInteger(StringSubstr(id, 3)); return true; }
   if(StringFind(id, "LBF") == 0) { x.lfs = (int)StringToInteger(StringSubstr(id, 3)); return true; }
   if(id == "LBB") { x.lb = !x.lb; return true; }
   if(id == "LBP") { x.lpx = !x.lpx; return true; }
   if(id == "LBA") { x.tclr = clrNONE; return true; }
   if(id == "LBR") { x.lrot = x.lrot == 1 ? 0 : 1; return true; }
   if(StringFind(id, "DCL") == 0) { x.dclr = g_pal[(int)StringToInteger(StringSubstr(id, 3))]; return true; }
   if(StringFind(id, "FIL") == 0) { x.fill = g_pal[(int)StringToInteger(StringSubstr(id, 3))]; if(x.op == 0) x.op = 20; return true; }
   if(StringFind(id, "W") == 0 && StringLen(id) == 2) { x.width = (int)StringToInteger(StringSubstr(id, 1)); return true; }
   if(StringFind(id, "ST") == 0) { x.style = (int)StringToInteger(StringSubstr(id, 2)); return true; }
   if(id == "EXL") { x.extl = !x.extl; return true; }
   if(id == "EXR") { x.extr = !x.extr; return true; }
   if(id == "MID") { x.mid = !x.mid; return true; }
   if(id == "PIN") { x.pin = !x.pin; return true; }
   if(StringFind(id, "FS") == 0) { x.fs = (int)StringToInteger(StringSubstr(id, 2)); return true; }
   if(id == "GCOL") { x.gcol = !x.gcol; return true; }
   if(id == "GLAB") { x.glab = !x.glab; return true; }
   if(StringFind(id, "GB") == 0) { x.gmask ^= (1 << (int)StringToInteger(StringSubstr(id, 2))); return true; }
   if(id == "POC") { x.poc = !x.poc; return true; }
   if(id == "VAV") { x.vav = !x.vav; return true; }
   if(StringFind(id, "BND") == 0) { x.bnd = (int)StringToInteger(StringSubstr(id, 3)); return true; }
   if(StringFind(id, "TF") == 0)
     {
      if(id == "TFA") x.tfm = TF_ALL;
      else if(id == "TFH") x.tfm = 1 << TfBucket();
      else
        {
         int m = x.tfm ^ (1 << (int)StringToInteger(StringSubstr(id, 2)));
         if((m & TF_ALL) == 0)
            return false;
         x.tfm = m;
        }
      return true;
     }
   if((id == "PSL" && x.type == T_SHORT) || (id == "PSS" && x.type == T_LONG))
     {
      x.type = x.type == T_LONG ? T_SHORT : T_LONG;           // the other side: stop and target mirrored around the entry
      x.p[1] = NormalizeDouble(2 * x.p[0] - x.p[1], _Digits);
      x.p[2] = NormalizeDouble(2 * x.p[0] - x.p[2], _Digits);
      return true;
     }
   if(StringFind(id, "RR") == 0 && (x.type == T_LONG || x.type == T_SHORT))
     {
      double k = id == "RR15" ? 1.5 : (double)StringToInteger(StringSubstr(id, 2));
      double risk = MathAbs(x.p[0] - x.p[1]);
      x.p[2] = NormalizeDouble(x.type == T_LONG ? x.p[0] + k * risk : x.p[0] - k * risk, _Digits);
      return true;
     }
   if(StringFind(id, "AL") == 0)
     {
      x.al = (int)StringToInteger(StringSubstr(id, 2));
      x.armed = x.al != AL_OFF;
      x.fired = 0;
      x.tin = x.al == AL_TOUCH && TouchDist(x) <= TouchTol();
      if(x.armed)
         Toast("Alert armed");
      return true;
     }
   if(StringFind(id, "RP") == 0) { x.rep = StringSubstr(id, 2) == "1"; x.armed = x.al != AL_OFF; return true; }
   return false;
  }

// rulers that are not kept: removed (no undo step: they are a passing measure)
bool DropRulers()
  {
   bool any = false;
   for(int i = DCount() - 1; i >= 0; i--)
      if(g_d[i].type == T_RULER && !g_d[i].pin)
        {
         DRemove(i);
         any = true;
        }
   if(any)
     {
      g_sel = -1;
      for(int k = 0; k < DCount(); k++)
         g_d[k].ms = false;
      FieldsReset();
      Need();
     }
   return any;
  }

void DeleteSel()
  {
   if(SelCount() == 0)
      return;
   Snap();
   for(int i = DCount() - 1; i >= 0; i--)
      if(IsTarget(i))
         DRemove(i);
   g_sel = -1;
   g_pick = "";
   FieldsReset();
   Changed();
  }

void Ui(const string id)
  {
   Need();
   // tools and their groups
   int tool = ToolOf(id);
   if(tool >= 0)
     {
      ToolOn(tool);
      return;
     }
   int g = GroupOf(id);
   if(g >= 0)
     {
      ToolOn(g_gcur[g]);
      return;
     }
   if(StringFind(id, "CHV") == 0)
     {
      int k = (int)StringToInteger(StringSubstr(id, 3));
      g_fly = g_fly == k ? -1 : k;
      return;
     }
   if(id == "FLYSVP")
     {
      g_svp = !g_svp;
      g_fly = -1;
      SetSave();
      SvpBuild();
      g_panel = g_svp ? 4 : (g_panel == 4 ? 0 : g_panel);
      FieldsReset();
      Toast(g_svp ? "Session volume profile on" : "Session volume profile off");
      return;
     }
   if(StringFind(id, "FLYP") == 0)                         // a tool with one of its templates
     {
      int k = (int)StringToInteger(StringSubstr(id, 4));
      if(k < 0 || k >= ArraySize(g_tpT))
         return;
      g_fly = -1;
      if(g_tool != g_tpT[k])
         ToolOn(g_tpT[k]);
      if(g_tool == g_tpT[k])
        {
         g_tpend = k;
         Toast(TypeName(g_tool) + " · " + TplName(k));
        }
      return;
     }
   if(StringFind(id, "FLYT") == 0)
     {
      int t = (int)StringToInteger(StringSubstr(id, 4));
      g_fly = -1;
      if(t != g_tool)
         ToolOn(t);
      return;
     }
   if(id == "QBGRIP")                                       // 1.70: a double click puts the quick bar back above the drawing
     {
      if(g_qbx >= 0 && GetTickCount() - g_qb_click < 450)
        {
         g_qbx = -1;
         g_qby = -1;
         GlobalVariableSet("SD_QBX", -1);
         GlobalVariableSet("SD_QBY", -1);
         g_qb_click = 0;
         Toast("Quick bar back above the drawing");
        }
      else
         g_qb_click = GetTickCount();
      return;
     }
   if(id == "FLYBG" || id == "CARD" || id == "CHEAD" || id == "QBBG")
      return;
   if(id == "MNBG")
     {
      g_mkeep = true;
      return;
     }
   // toolbar
   if(id == "GRIP")
     {
      if(GetTickCount() - g_grip_at < 450)               // double-click: turn the toolbar
        {
         g_vert = !g_vert;
         g_grip_at = 0;
         TbSave();
         Toast(g_vert ? "Vertical" : "Horizontal");
        }
      else
         g_grip_at = GetTickCount();
      return;
     }
   if(id == "FOLD") { g_fold = !g_fold; g_fly = -1; GlobalVariableSet("SD_FOLD", g_fold); return; }
   if(id == "MAG") { g_magnet = !g_magnet; GlobalVariableSet("SD_MAGNET", g_magnet); Toast(g_magnet ? "Magnet ON" : "Magnet OFF"); return; }
   if(id == "ALR") { g_panel = g_panel == 1 ? 0 : 1; FieldsReset(); return; }
   if(id == "GEAR") { g_panel = g_panel == 2 ? 0 : 2; FieldsReset(); return; }
   if(id == "LIST") { g_panel = g_panel == 3 ? 0 : 3; FieldsReset(); return; }
   if(id == "MKT") { g_panel = g_panel == 5 ? 0 : 5; FieldsReset(); return; }
   if(id == "MT0" || id == "MT1" || id == "MT2" || id == "MT3") { g_mtab = (int)StringToInteger(StringSubstr(id, 2)); FieldsReset(); return; }
   if(StringFind(id, "LV_") == 0 || StringFind(id, "SB_") == 0 || StringFind(id, "SP_") == 0 || StringFind(id, "FV_") == 0 ||
      id == "TZP" || id == "TZN" || StringFind(id, "MX_") == 0 || StringFind(id, "MK_") == 0) { AutoClick(id); return; }
   if(id == "PNH") { g_sp_fold = !g_sp_fold; SetSave(); return; }
   if(StringFind(id, "PNS") == 0) { int k = (int)StringToInteger(StringSubstr(id, 3)); if(k >= 0 && k < 4) g_sp_sec[k] = !g_sp_sec[k]; SetSave(); return; }
   if(id == "PNC") { g_sp_on = false; SetSave(); Toast("Session panel hidden (Auto card)"); return; }
   if(id == "PNBG")
      return;
   if(id == "EYE") { g_hidden = !g_hidden; GlobalVariableSet("SD_HIDDEN", g_hidden); Toast(g_hidden ? "Drawings hidden (alerts still work)" : "Drawings shown"); return; }
   if(id == "UNDO") { Undo(); return; }
   if(id == "RESET") { ResetChart(); return; }
   if(id == "INV" || id == "INVX") { InvSet(!g_inv); return; }
   if(id == "GONOW") { GoNow(); return; }
   if(id == "AUTO") { ChartSetInteger(0, CHART_SCALEFIX, false); ChartRedraw(); return; }
   if(id == "NAV")
     {
      g_nav = !g_nav;
      GlobalVariableSet("SD_FREE2", g_nav ? 1 : 0);
      g_scroll_off = g_nav;                                  // the chart's own scrolling: off with free move
      ChartSetInteger(0, CHART_MOUSE_SCROLL, g_nav ? 0 : 1);
      if(g_nav)
         ChartSetInteger(0, CHART_EVENT_MOUSE_WHEEL, true);
      Toast(g_nav ? "Free chart move on" : "Free chart move off");
      return;
     }
   if(StringFind(id, "THM") == 0) { g_theme = (int)StringToInteger(StringSubstr(id, 3)); GlobalVariableSet("SD_THEME", g_theme); FieldsReset(); return; }
   if(StringFind(id, "ACC") == 0) { g_acc = (int)StringToInteger(StringSubstr(id, 3)); GlobalVariableSet("SD_ACC", g_acc); return; }
   if(StringFind(id, "LNG") == 0) { g_lang = (int)StringToInteger(StringSubstr(id, 3)); GlobalVariableSet("SD_LANG", g_lang); FieldsReset(); return; }
   if(id == "HALO") { g_halo = !g_halo; GlobalVariableSet("SD_HALO", g_halo ? 1 : 0); return; }
   if(id == "CDN") { g_cd = !g_cd; GlobalVariableSet("SD_CD", g_cd ? 1 : 0); CdRun(); return; }   // 1.71
   if(id == "WZ0" || id == "WZ1") { g_wheelzoom = id == "WZ1"; GlobalVariableSet("SD_WZ", g_wheelzoom ? 1 : 0); return; }
   if(StringFind(id, "RSP") == 0)
     {
      g_rspace = MathMax(10, MathMin(50, (int)StringToInteger(StringSubstr(id, 3))));
      GlobalVariableSet("SD_RSP", g_rspace);
      RightSpace();
      ChartRedraw();
      return;
     }
   if(id == "TRASH")
     {
      if(GetTickCount() - g_trash_at < 3000)
        {
         if(DCount() > 0)
           {
            Snap();
            DClear();
            g_sel = -1;
            FieldsReset();
            Changed();
            Toast("All drawings deleted (Ctrl+Z brings them back)");
           }
         g_trash_at = 0;
        }
      else
        {
         g_trash_at = GetTickCount();
         Toast("Click again to delete all drawings");
        }
      return;
     }
   if(id == "CLOSE")
     {
      if(g_panel != 0)
         g_panel = 0;
      else
         SelectOnly(-1);
      FieldsReset();
      return;
     }
   // toolbar settings
   if(id == "DIR0" || id == "DIR1") { g_vert = id == "DIR0"; TbSave(); return; }
   if(StringFind(id, "SZ") == 0)
     {
      int sv[3] = {28, 34, 40};
      int i = (int)StringToInteger(StringSubstr(id, 2));
      if(i >= 0 && i < 3)
         g_bs = sv[i];
      TbSave();
      return;
     }
   if(StringFind(id, "PL") == 0) { TbPlace((int)StringToInteger(StringSubstr(id, 2))); TbSave(); return; }
   if(id == "LOOK0" || id == "LOOK1") { g_glass = id == "LOOK0"; TbSave(); return; }
   if(id == "ORDR") { ItemsDefault(); SetSave(); Toast("Toolbar order reset"); return; }
   if(id == "CDOCK") { g_cfree = false; CardSave(); Toast("Card docked"); return; }
   // session profile
   if(id == "SVON" || id == "SVPOC" || StringFind(id, "SVS") == 0 || StringFind(id, "SVD") == 0)
     {
      if(id == "SVON") g_svp = !g_svp;
      else if(id == "SVPOC") g_svpoc = !g_svpoc;
      else if(StringFind(id, "SVS") == 0) { int i = (int)StringToInteger(StringSubstr(id, 3)); if(i >= 0 && i < 3) g_svs[i] = !g_svs[i]; }
      else g_svd = MathMax(1, MathMin(10, (int)StringToInteger(StringSubstr(id, 3))));
      SetSave();
      SvpBuild();
      return;
     }
   // the alert list
   if(id == "AT0" || id == "AT1") { g_atab = id == "AT1" ? 1 : 0; if(g_atab == 1) HistLoad(); FieldsReset(); return; }
   if(id == "HFS" || id == "HFA") { g_hall = id == "HFA"; g_hpage = 0; return; }
   if(id == "HPGP") { g_hpage = MathMax(0, g_hpage - 1); return; }
   if(id == "HPGN") { g_hpage++; return; }
   if(id == "HCLR")
     {
      if(GetTickCount() - g_hclr_at < 3000)
        {
         FileDelete(HistFile());
         HistLoad();
         g_hclr_at = 0;
         Toast("Alert history cleared");
        }
      else
         g_hclr_at = GetTickCount();
      return;
     }
   if(StringFind(id, "HR") == 0)
     {
      int i = (int)StringToInteger(StringSubstr(id, 2));
      if(i >= 0 && i < ArraySize(g_hT) && g_hS[i] == _Symbol)
         GoToTime(g_hT[i]);
      return;
     }
   if(StringFind(id, "AS") == 0)
     {
      int i = (int)StringToInteger(StringSubstr(id, 2));
      if(i >= 0 && i < DCount()) { g_panel = 0; SelectOnly(i); GoTo(g_d[i]); }
      return;
     }
   if(StringFind(id, "AX") == 0)
     {
      int i = (int)StringToInteger(StringSubstr(id, 2));
      if(i >= 0 && i < DCount()) { Snap(); g_d[i].al = AL_OFF; g_d[i].armed = false; Changed(); }
      return;
     }
   // the drawings list
   if(id == "LPGP") { g_lpage = MathMax(0, g_lpage - 1); return; }
   if(id == "LPGN") { g_lpage++; return; }
   if(id == "LSA")
     {
      Snap();
      for(int i = 0; i < DCount(); i++)
        {
         g_d[i].hid = false;
         g_d[i].tfm = TF_ALL;
        }
      g_hidden = false;
      GlobalVariableSet("SD_HIDDEN", 0);
      Changed();
      return;
     }
   if(StringFind(id, "LR") == 0 || StringFind(id, "LH") == 0 || StringFind(id, "LK") == 0 || StringFind(id, "LD") == 0)
     {
      int i = (int)StringToInteger(StringSubstr(id, 2));
      if(i < 0 || i >= DCount())
         return;
      string a = StringSubstr(id, 0, 2);
      if(a == "LR")
        {
         if(TerminalInfoInteger(TERMINAL_KEYSTATE_SHIFT) < 0)
           {
            g_d[i].ms = !g_d[i].ms;
            if(g_sel < 0 && g_d[i].ms) g_sel = i;
           }
         else
            SelectOnly(i, true);
         GoTo(g_d[i]);
         return;
        }
      Snap();
      if(a == "LH") g_d[i].hid = !g_d[i].hid;
      else if(a == "LK") g_d[i].lock = !g_d[i].lock;
      else
        {
         DRemove(i);
         g_sel = -1;
         for(int k = 0; k < DCount(); k++)
            g_d[k].ms = false;
         FieldsReset();
        }
      Changed();
      return;
     }
   if(StringFind(id, "CT") == 0) { g_ctab = (int)StringToInteger(StringSubstr(id, 2)); g_pick = ""; FieldsReset(); return; }
   if(!HasSel())
      return;
   CDraw *d = g_d[g_sel];
   // 1.60: the quick bar and its menus
   if(id == "TMENU" || id == "TMENU2" || id == "QBTPL") { MenuOpen("TPL", id); return; }
   if(id == "QBCLR") { MenuOpen("QCLR", id); return; }
   if(id == "QBFIL") { MenuOpen("QFIL", id); return; }
   if(id == "QBTXC") { MenuOpen("QTXC", id); return; }
   if(id == "QBW") { MenuOpen("QW", id); return; }
   if(id == "QBST") { MenuOpen("QST", id); return; }
   if(id == "QBALR" || id == "QBSET")
     {
      if(id == "QBSET" && CardOn())
         CardClose();                                       // 1.70: the gear opens and closes the card
      else
         CardOpen();
      if(id == "QBALR")
         g_ctab = 1;
      g_pick = "";
      FieldsReset();
      return;
     }
   if(id == "QBLCK") { Ui("LOCK"); return; }
   if(id == "QBDEL") { Ui("DEL"); return; }
   if(id == "MNSAVE") { g_tsave = !g_tsave; g_mkeep = true; FieldsReset(); return; }
   if(id == "MNUP" || id == "MNDN") { g_mscroll += id == "MNUP" ? -1 : 1; g_mkeep = true; return; }
   if(id == "MNEXP") { TplExport(); return; }
   if(id == "MNIMP") { TplImport(); g_mkeep = true; return; }
   if(StringFind(id, "MNX") == 0)
     {
      TplDel((int)StringToInteger(StringSubstr(id, 3)));
      SetSave();
      Toast("Template deleted");
      g_mkeep = true;
      return;
     }
   if(StringFind(id, "MNT") == 0)
     {
      TplUse((int)StringToInteger(StringSubstr(id, 3)));
      Toast("Template applied");
      return;
     }
   if(id == "MNDEF")
     {
      Snap();
      for(int i = 0; i < DCount(); i++)
         if(IsTarget(i) && g_d[i].type == d.type)
           {
            CDraw *f = Factory(d.type);
            DStyleApply(g_d[i], DStyle(f));
            delete f;
           }
      if(SelCount() == 1)
         Remember(d);
      FieldsReset();
      Changed();
      Toast("Style reset");
      return;
     }
   // colour picker (from a quick bar menu: on the card)
   if(id == "CLRX" || id == "FILX" || id == "DCLX" || id == "TXCX")
     {
      if(!CardOn() || g_panel != 0)
         CardOpen();
      if(id == "TXCX")
         g_ctab = 1;
      else if(id != "DCLX")
         g_ctab = 0;
      PickOpen(StringSubstr(id, 0, 3));
      return;
     }
   if(StringFind(id, "RC") == 0)
     {
      int i = (int)StringToInteger(StringSubstr(id, 2));
      if(i >= 0 && i < ArraySize(g_rc) && g_pick != "")
        {
         Snap();
         color c = g_rc[i];
         PickApply(c);
         RgbToHsv(c, g_ph, g_ps, g_pv);
         if(SelCount() == 1)
            Remember(d);
         FieldsReset();
         Changed();
        }
      return;
     }
   if(id == "MCOPY") { CopySel(); return; }
   if(id == "TRESET")
     {
      Snap();
      CDraw *f = Factory(d.type);
      DStyleApply(d, DStyle(f));
      delete f;
      FieldsReset();
      Remember(d);
      Changed();
      Toast("Style reset");
      return;
     }
   if(id == "DEL") { DeleteSel(); return; }
   if(id == "CLONE")
     {
      Snap();
      CDraw *c = DClone(d);
      int ps = PeriodSeconds();
      for(int i = 0; i < c.N(); i++)
        {
         if(c.type != T_HLINE) c.t[i] += 5 * ps;
         if(c.type == T_HLINE) c.p[i] += 20 * _Point;
        }
      DAdd(c);
      SelectOnly(DCount() - 1);
      Changed();
      return;
     }
   if(id == "LOCK")
     {
      Snap();
      bool lk = !d.lock;
      for(int i = 0; i < DCount(); i++)
         if(IsTarget(i))
            g_d[i].lock = lk;
      Changed();
      return;
     }
   // a style button: on every selected drawing
   Snap();
   bool any = false;
   bool single = StringFind(id, "AL") == 0 || StringFind(id, "RP") == 0 || id == "PSL" || id == "PSS" || StringFind(id, "RR") == 0;
   for(int i = 0; i < DCount(); i++)
      if(single ? i == g_sel : IsTarget(i))
         if(ApplyId(g_d[i], id))
            any = true;
   if(!any)
     {
      SnapDrop();
      return;
     }
   if(id == "PSL" || id == "PSS")
      FieldsReset();
   if(SelCount() == 1 && StringFind(id, "AL") != 0 && StringFind(id, "RP") != 0 && StringFind(id, "RR") != 0)
      Remember(d);
   Changed();
  }

void Undo()
  {
   Cancel();
   if(UndoStep())
     {
      g_sel = -1;
      g_pick = "";
      FieldsReset();
      g_save = true;
      g_save_at = GetTickCount();
      Toast("Undone");
     }
   else
      Toast("Nothing to undo");
   Need();
  }

// ---------------- alerts: one chart per symbol checks them (SD_AL_<symbol>_OWNER)
bool AlertOwner()
  {
   string ko = "SD_AL_" + _Symbol + "_OWNER", kb = "SD_AL_" + _Symbol + "_BEAT";
   double me = (double)(ChartID() % 1000000007);
   double now = (double)GetTickCount64();
   bool has = GlobalVariableCheck(ko);
   double own = has ? GlobalVariableGet(ko) : -1;
   double beat = GlobalVariableCheck(kb) ? GlobalVariableGet(kb) : 0;
   if(has && own != me && now - beat < 5000 && now >= beat)
      return false;
   GlobalVariableSet(ko, me);
   GlobalVariableSet(kb, now);
   return true;
  }

// ---------------- alert history: every alert that fired, all symbols, the last 500 (MQL5\Files\SlotDraw\alert_history.txt)
string HistFile() { return "SlotDraw\\alert_history.txt"; }

void HistPush(const datetime t, const string sym, const string tool, const string cond, const string px, const string lab)
  {
   int n = ArraySize(g_hT);
   ArrayResize(g_hT, n + 1); ArrayResize(g_hS, n + 1); ArrayResize(g_hW, n + 1);
   ArrayResize(g_hC, n + 1); ArrayResize(g_hP, n + 1); ArrayResize(g_hL, n + 1);
   g_hT[n] = t; g_hS[n] = sym; g_hW[n] = tool; g_hC[n] = cond; g_hP[n] = px; g_hL[n] = lab;
  }

void HistLoad()
  {
   g_hist_at = GetTickCount();
   ArrayResize(g_hT, 0); ArrayResize(g_hS, 0); ArrayResize(g_hW, 0);
   ArrayResize(g_hC, 0); ArrayResize(g_hP, 0); ArrayResize(g_hL, 0);
   int h = FileOpen(HistFile(), FILE_READ | FILE_TXT | FILE_UNICODE | FILE_SHARE_READ | FILE_SHARE_WRITE);
   if(h == INVALID_HANDLE)
      return;
   while(!FileIsEnding(h))
     {
      string ln = FileReadString(h);
      StringTrimRight(ln);
      string v[];
      if(StringSplit(ln, '\t', v) >= 6)
         HistPush((datetime)StringToInteger(v[0]), v[1], v[2], v[3], v[4], v[5]);
     }
   FileClose(h);
   int n = ArraySize(g_hT);
   if(n > 600)                                             // keep the last 500
     {
      int h2 = FileOpen(HistFile(), FILE_WRITE | FILE_TXT | FILE_UNICODE);
      if(h2 != INVALID_HANDLE)
        {
         for(int i = n - 500; i < n; i++)
            FileWriteString(h2, StringFormat("%I64d\t%s\t%s\t%s\t%s\t%s\r\n", (long)g_hT[i], g_hS[i], g_hW[i], g_hC[i], g_hP[i], g_hL[i]));
         FileClose(h2);
        }
      HistLoad();
     }
  }

void HistAdd(const string tool, const string cond, const string px, string lab)
  {
   StringReplace(lab, "\t", " ");
   FolderCreate("SlotDraw");
   int h = FileOpen(HistFile(), FILE_READ | FILE_WRITE | FILE_TXT | FILE_UNICODE | FILE_SHARE_READ | FILE_SHARE_WRITE);
   if(h != INVALID_HANDLE)
     {
      FileSeek(h, 0, SEEK_END);
      FileWriteString(h, StringFormat("%I64d\t%s\t%s\t%s\t%s\t%s\r\n", (long)TimeCurrent(), _Symbol, tool, cond, px, lab));
      FileClose(h);
     }
   HistPush(TimeCurrent(), _Symbol, tool, cond, px, lab);
  }

// one alert: pop-up and sound, the phone (when on), the history
void Notify(const string tool, const string cond, const string what, const string px, const string lab)
  {
   string msg = _Symbol + " " + LangTrPlain(tool) + ": " + LangTrPlain(what) + (lab != "" ? " (" + lab + ")" : "") + " @ " + px;
   Alert(msg);
   if(InpPush)
     {
      if(!TerminalInfoInteger(TERMINAL_NOTIFICATIONS_ENABLED) || !SendNotification("SD: " + msg))
         g_push_fail = true;
     }
   HistAdd(tool, cond, px, lab);
   g_need_u = true;
  }

void Fire(CDraw *d, const string what, const string cond)
  {
   Notify(TypeName(d.type), cond, what, DoubleToString(SymbolInfoDouble(_Symbol, SYMBOL_BID), _Digits), d.text);
   d.fired = TimeCurrent();
   if(!d.rep)
      d.armed = false;
   Changed();
  }

// touch: the distance (2 x the spread unless set in points) and how far the price is from a drawing now
double TouchTol()
  {
   double sp = SymbolInfoDouble(_Symbol, SYMBOL_ASK) - SymbolInfoDouble(_Symbol, SYMBOL_BID);
   return g_touch > 0 ? g_touch * _Point : MathMax(2 * sp, 2 * _Point);
  }

double TouchDist(CDraw *d)
  {
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   if(d.type == T_BOX)
     {
      double lo = MathMin(d.p[0], d.p[1]), hi = MathMax(d.p[0], d.p[1]);
      return bid > hi ? bid - hi : (bid < lo ? lo - bid : 0);
     }
   double lv;
   return LevelNow(d, lv) ? MathAbs(bid - lv) : 1e18;
  }

void AlertsRun()
  {
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   if(bid <= 0)
      return;
   bool any = g_lv_al && ArraySize(g_lvP) > 0;
   for(int i = 0; i < DCount() && !any; i++)
      if(g_d[i].al != AL_OFF && g_d[i].armed)
         any = true;
   if(!any || !AlertOwner())
     {
      g_prev_bid = bid;
      return;
     }
   double pb = g_prev_bid;
   g_prev_bid = bid;
   if(pb <= 0 || pb == bid)
      return;
   for(int i = 0; i < DCount(); i++)
     {
      CDraw *d = g_d[i];
      if(d.al == AL_OFF || !d.armed)
         continue;
      if(d.rep && d.fired > 0 && TimeCurrent() - d.fired < 60)
         continue;
      double tol = TouchTol();
      if(d.type == T_BOX)
        {
         double lo = MathMin(d.p[0], d.p[1]), hi = MathMax(d.p[0], d.p[1]);
         bool was = pb >= lo && pb <= hi, is = bid >= lo && bid <= hi;
         if(d.al == AL_ENTER && !was && is) Fire(d, "price entered the box", "Goes in");
         if(d.al == AL_EXIT && was && !is) Fire(d, "price left the box", "Goes out");
         if(d.al == AL_TOUCH)
           {
            double dist = TouchDist(d);
            if(dist <= tol && !d.tin)
              {
               d.tin = true;
               Fire(d, "price touched the box", "Touch");
              }
            else if(dist > 3 * tol)
               d.tin = false;                               // it went away: the next touch counts
           }
         continue;
        }
      double lv;
      if(!LevelNow(d, lv))
         continue;
      bool up = pb < lv && bid >= lv, dn = pb > lv && bid <= lv;
      if(d.al == AL_TOUCH)
        {
         double dist = MathAbs(bid - lv);
         if((dist <= tol || up || dn) && !d.tin)
           {
            d.tin = true;
            Fire(d, "price touched the line", "Touch");
           }
         else if(dist > 3 * tol)
            d.tin = false;
         continue;
        }
      if((d.al == AL_CROSS && (up || dn)) || (d.al == AL_UP && up) || (d.al == AL_DOWN && dn))
         Fire(d, up ? "price crossed up" : "price crossed down", up ? "Cross up" : "Cross down");
     }
   // auto levels: once per level per day
   if(g_lv_al)
     {
      string day = TimeToString(iTime(_Symbol, PERIOD_D1, 0), TIME_DATE);
      for(int i = 0; i < ArraySize(g_lvP); i++)
        {
         double L = g_lvP[i];
         bool up = pb < L && bid >= L, dn = pb > L && bid <= L;
         if(!up && !dn)
            continue;
         string key = day + "|" + g_lvN[i];
         bool done = false;
         for(int k = 0; k < ArraySize(g_lv_fired); k++)
            if(g_lv_fired[k] == key) { done = true; break; }
         if(done)
            continue;
         int n = ArraySize(g_lv_fired);
         ArrayResize(g_lv_fired, n + 1);
         g_lv_fired[n] = key;
         Notify("Auto level", up ? "Cross up" : "Cross down", up ? "price crossed up" : "price crossed down", DoubleToString(bid, _Digits),
                g_lvN[i] + " " + DoubleToString(L, _Digits));
        }
     }
  }

// ---------------- events
int OnInit()
  {
   g_def[0] = NULL;
   for(int t = 1; t <= T_LAST; t++)
      g_def[t] = Factory(t);
   ItemsDefault();
   g_set_loaded = LoadSettings();
   LoadFile();
   if(!g_set_loaded)
      SetSave();                                         // first start: keep the styles found in the old file
   TbLoad();
   g_magnet = GV("SD_MAGNET", 0) != 0;
   g_hidden = GV("SD_HIDDEN", 0) != 0;
   g_fold = GV("SD_FOLD", 0) != 0;
   g_rev = GV(RevKey(_Symbol), 0);
   g_theme = MathMax(0, MathMin(2, (int)GV("SD_THEME", 0)));
   g_acc = MathMax(0, MathMin(4, (int)GV("SD_ACC", 3)));
   g_lang = GV("SD_LANG", 0) == 1 ? 1 : 0;
   g_nav = GV("SD_FREE2", 1) != 0;                         // free move: the wheel zooms, a drag moves the chart
   g_halo = GV("SD_HALO", 0) != 0;
   g_cd = GV("SD_CD", 1) != 0;                            // 1.71: the candle countdown, on by default
   GlobalVariableDel("SD_CARDOFF");                        // 1.70: the card is closed by default (the gear opens it)
   g_qbx = (int)GV("SD_QBX", -1);
   g_qby = (int)GV("SD_QBY", -1);
   g_wheelzoom = GV("SD_WZ", 1) != 0;
   g_rspace = MathMax(10, MathMin(50, (int)GV("SD_RSP", 20)));
   string mk = "SD_V131_" + IntegerToString(ChartID());
   if(!GlobalVariableCheck(mk))
     {
      OrigRestore();                                        // once: zoom, price scale, auto-scroll and right space as before 1.30
      GlobalVariableSet(mk, 1);
     }
   if(g_nav)
      ChartSetInteger(0, CHART_EVENT_MOUSE_WHEEL, true);
   if(GlobalVariableCheck(InvKey("on")))
     {
      g_inv = true;                                         // inverted before a timeframe or symbol change
      InvApply();
      MirLoad(true);                                        // 1.70: the objects it hid, with their settings before
     }
   else
     {
      InvRescue();
      MirLoad(false);                                       // 1.70: objects left hidden by a chart that is gone
     }
   g_spx = (int)GV("SD_SPX", -1);
   g_spy = (int)GV("SD_SPY", -1);
   HistLoad();
   AutoBuild();
   ChartSetInteger(0, CHART_MOUSE_SCROLL, g_nav ? 0 : 1);  // MetaTrader moves the chart
   g_scroll_off = g_nav;
   ChartSetInteger(0, CHART_EVENT_MOUSE_MOVE, true);
   FoScan();
   g_look_sig = LookSig();
   Look();
   SvpBuild();
   Need();
   Render();
   g_shot_at = GetTickCount() + 1500;
   EventSetMillisecondTimer(200);
   IndicatorSetString(INDICATOR_SHORTNAME, "Slot Draw");
   PrintFormat("Slot Draw 1.80 on %s: free move %s, wheel %s, halo %s", _Symbol, g_nav ? "on" : "off", g_wheelzoom ? "zoom" : "scroll",
               g_halo ? "on" : "off");
   return INIT_SUCCEEDED;
  }

void OnDeinit(const int reason)
  {
   EventKillTimer();
   // inverted: a timeframe or symbol change keeps it; MetaTrader closing puts the chart back and keeps it for the next start;
   // anything else (removed, recompiled, chart closed) puts the chart back and forgets it
   if(g_inv && reason != REASON_CHARTCHANGE)
     {
      MirShow();                                            // 1.70: other programs' objects as they were
      InvRestore();
      if(reason != REASON_CLOSE)
         InvForget();
     }
   if(g_save)
      SaveFile();
   if(g_set_save)
      SaveSettings();
   if(g_new != NULL)
      delete g_new;
   g_new = NULL;
   DClear();
   SvpClear();
   for(int t = 0; t <= T_LAST; t++)
      if(CheckPointer(g_def[t]) == POINTER_DYNAMIC)
         delete g_def[t];
   if(g_atr != INVALID_HANDLE)
      IndicatorRelease(g_atr);
   g_back.Destroy();
   g_front.Destroy();
   g_ui.Destroy();
   g_cdc.Destroy();
   ObjectsDeleteAll(0, SD);
   ChartSetInteger(0, CHART_MOUSE_SCROLL, true);           // the chart moves with the mouse again
   // mouse events stay on: other programs on this chart may use them
   string ko = "SD_AL_" + _Symbol + "_OWNER";
   if(GlobalVariableCheck(ko) && GlobalVariableGet(ko) == (double)(ChartID() % 1000000007))
      GlobalVariableDel(ko);
   ChartRedraw();
  }

int OnCalculate(const int rates_total, const int prev_calculated, const datetime &time[], const double &open[], const double &high[],
                const double &low[], const double &close[], const long &tick_volume[], const long &volume[], const int &spread[])
  {
   AlertsRun();
   if(g_inv)
      g_need_d = true;                                      // the last candle moves (drawn again by the timer)
   return rates_total;
  }

void OnTimer()
  {
   CdRun();                                              // 1.71: the candle countdown
   AlertsRun();
   datetime last = iTime(_Symbol, _Period, 0);
   // a volume profile or anchored VWAP that reaches the last bar follows it (every 5 s); one still loading tries again
   for(int i = 0; i < DCount(); i++)
     {
      CDraw *d = g_d[i];
      if(d.type == T_VP && (!d.vpok || (MathMax(d.t[0], d.t[1]) >= last && GetTickCount() - d.vpat > 5000)))
        {
         VpCompute(d);
         g_need_d = true;
        }
      if(d.type == T_AVWAP && (!d.avok || d.avlast != last || GetTickCount() - d.avat > 5000))
        {
         VwCompute(d);
         g_need_d = true;
        }
     }
   if(GetTickCount() - g_fo_at > 300)
      FoScan();
   if(GetTickCount() - g_auto_at > 5000)
     {
      AutoBuild();                                          // levels, sessions, gaps, the panel: every 5 s
      NewsAlerts();
      MkAlerts();                                           // 1.80: before the market closes / an exchange opens
     }
   if(g_panel == 1 && g_atab == 1 && GetTickCount() - g_hist_at > 3000)
     {
      HistLoad();                                           // alerts of other charts too
      g_need_u = true;
     }
   if(g_svp && GetTickCount() - g_sv_at > 15000)
      SvpBuild();
   if(g_save && GetTickCount() - g_save_at > 800)
      SaveFile();
   if(g_set_save && GetTickCount() - g_set_at > 1000)
      SaveSettings();
   // another chart of this symbol saved its drawings, or a copy came from another symbol: load them again
   double rv = GV(RevKey(_Symbol), 0);
   if(rv != g_rev && !g_save && !g_drag && g_new == NULL && g_mode == 0 && g_zdown == "")
     {
      g_rev = rv;
      LoadFile();
      g_sel = -1;
      g_pick = "";
      FieldsReset();
      Need();
     }
   if(GetTickCount() - g_look_at > 1000)                // the chart's background changed (auto theme)
     {
      g_look_at = GetTickCount();
      string sig = LookSig();
      if(sig != g_look_sig)
        {
         g_look_sig = sig;
         FieldsReset();
         Need();
        }
     }
   if(g_toast != "" && GetTickCount() - g_toast_at > 3500 && GetTickCount() - g_toast_at < 3800)
      g_need_u = true;
   if(g_trash_at > 0 && GetTickCount() - g_trash_at > 3000 && GetTickCount() - g_trash_at < 3300)
      g_need_u = true;
   if(g_need_d || g_need_u)
      Render();
   if(g_shot_at > 0 && GetTickCount() >= g_shot_at)
     {
      g_shot_at = 0;                                        // a picture for support, in MQL5\Files
      ChartScreenShot(0, "SlotDraw_" + _Symbol + ".png", g_w > 0 ? g_w : 1200, g_h > 0 ? g_h : 700, ALIGN_RIGHT);
     }
  }

void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
  {
   if(id == CHARTEVENT_MOUSE_MOVE)
     {
      int mx = (int)lparam, my = (int)dparam;
      int fl = (int)StringToInteger(sparam);
      bool down = (fl & 1) == 1;
      g_mx = mx;
      g_my = my;
      if(g_fpress)                                          // a press that began on another program's object
        {
         if(!down)
            g_fpress = false;
         g_down = down;
         return;
        }
      bool idle = !g_drag && !g_brushing && g_mode == 0 && g_zdown == "" && !g_pan && g_tool == 0 && g_new == NULL;
      if(idle && ZIndex(mx, my) < 0 && (mx >= g_w || my >= g_h || ForeignAt(mx, my)))
        {
         if(down && !g_down)
            g_fpress = true;                                // its line or panel: Slot Draw stays out of it
         if(g_uihover != "" || g_hover >= 0)
           {
            g_uihover = "";
            g_hover = -1;
            Need();
           }
         g_down = down;
         if(g_need_d || g_need_u)
            Render();
         return;
        }
      if(down && !g_down)
         Press(mx, my);
      else if(down && g_down)
         Drag(mx, my);
      else if(!down && g_down)
         Release(mx, my);
      else
         Hover(mx, my);
      g_down = down;
      ScrollGuard(mx, my);
      if((g_need_d || g_need_u) && GetTickCount() - g_render_at > 15)
         Render();
      return;
     }
   if(id == CHARTEVENT_MOUSE_WHEEL)
     {
      int mx = (int)(short)lparam, my = (int)(short)(lparam >> 16), keys = (int)(lparam >> 32);
      if(g_menu == "TPL" && InMenu(mx, my))                 // the wheel over the templates menu scrolls it
        {
         g_mscroll += dparam > 0 ? -1 : 1;
         g_need_u = true;
         Render();
         return;
        }
      if(!g_nav || mx < 0 || my < 0 || mx > g_w || my > g_h || ForeignAt(mx, my) || ZIndex(mx, my) >= 0)
         return;
      int dir = dparam > 0 ? 1 : -1;
      bool sh = (keys & 4) != 0, ct = (keys & 8) != 0;
      if(!g_said_wheel)
        {
         g_said_wheel = true;
         PrintFormat("Slot Draw: the wheel works here (%s)", ct ? "price zoom" : (g_wheelzoom != sh ? "zoom" : "scroll"));
        }
      if(ct)
         PriceZoom(my, dir);
      else if(g_wheelzoom != sh)
         WheelZoom(mx, dir);
      else
         WheelScroll(dir);
      Need();
      Render();
      return;
     }
   if(id == CHARTEVENT_CHART_CHANGE)
     {
      Need();
      Render();
      return;
     }
   if((id == CHARTEVENT_OBJECT_DRAG || id == CHARTEVENT_OBJECT_CHANGE || id == CHARTEVENT_OBJECT_CREATE || id == CHARTEVENT_OBJECT_DELETE) &&
      StringFind(sparam, SD) != 0)
     {
      FoScan();                                             // another program's object moved, changed, came or went
      return;
     }
   if(id == CHARTEVENT_OBJECT_CLICK && StringFind(sparam, SD + "ED_") == 0)
     {
      g_editing = true;
      return;
     }
   if(id == CHARTEVENT_OBJECT_ENDEDIT && StringFind(sparam, SD + "ED_") == 0)
     {
      g_editing = false;
      string v = ObjectGetString(0, sparam, OBJPROP_TEXT);
      if(sparam == SD + "ED_TCH")
        {
         g_touch = MathMax(0.0, StringToDouble(v));
         SetSave();
         FieldsReset();
         Need();
         Render();
         return;
        }
      if(sparam == SD + "ED_SVR" || sparam == SD + "ED_SVA")
        {
         if(sparam == SD + "ED_SVR") g_svr = (int)MathMax(4, MathMin(200, StringToInteger(v)));
         else g_sva = (int)MathMax(10, MathMin(100, StringToInteger(v)));
         SetSave();
         SvpBuild();
         Need();
         Render();
         return;
        }
      if(!HasSel())
         return;
      CDraw *d = g_d[g_sel];
      if(sparam == SD + "ED_TPN")                             // templates menu: save under this name
        {
         if(g_tsave && TplSaveAs(d, v))
            MenuClose();
         Need();
         Render();
         return;
        }
      if(sparam == SD + "ED_CPY")
        {
         CopyToSymbol(v);
         ObjectSetString(0, sparam, OBJPROP_TEXT, "");
         Need();
         Render();
         return;
        }
      Snap();
      if(sparam == SD + "ED_TXT") d.text = v;
      else if(sparam == SD + "ED_ROWS") { d.rows = (int)MathMax(4, MathMin(200, StringToInteger(v))); d.vpok = false; Remember(d); }
      else if(sparam == SD + "ED_VA") { d.va = (int)MathMax(10, MathMin(100, StringToInteger(v))); d.vpok = false; Remember(d); }
      else if(sparam == SD + "ED_GLP") { d.glp = Clean(v); Remember(d); }
      else if(sparam == SD + "ED_GLT") { d.glt = Clean(v); Remember(d); }
      else if(sparam == SD + "ED_HEX")
        {
         color c;
         if(ParseHex(v, c) && g_pick != "")
           {
            PickApply(c);
            RgbToHsv(c, g_ph, g_ps, g_pv);
            RecentAdd(c);
            if(SelCount() == 1)
               Remember(d);
           }
        }
      else if(sparam == SD + "ED_PE" || sparam == SD + "ED_PS" || sparam == SD + "ED_PT")
        {
         double pv = StringToDouble(v);
         int k = sparam == SD + "ED_PE" ? 0 : (sparam == SD + "ED_PS" ? 1 : 2);
         if(pv > 0 && d.N() >= 3)
            d.p[k] = NormalizeDouble(pv, _Digits);
        }
      if(d.type == T_VP)
         VpCompute(d);
      Changed();
      Render();
      return;
     }
   if(id == CHARTEVENT_KEYDOWN)
     {
      if(g_editing)
         return;
      int k = (int)lparam;
      bool ctrl = TerminalInfoInteger(TERMINAL_KEYSTATE_CONTROL) < 0;
      bool shift = TerminalInfoInteger(TERMINAL_KEYSTATE_SHIFT) < 0;
      if(k == 27)                                           // Esc: stop drawing / close a list or card / let go of the selection
        {
         if(g_menu != "")
            MenuClose();
         else if(g_new != NULL || g_tool != 0)
            Cancel();
         else if(g_fly >= 0)
            g_fly = -1;
         else if(g_pick != "")
           {
            g_pick = "";
            FieldsReset();
           }
         else if(g_panel != 0)
           {
            g_panel = 0;
            FieldsReset();
           }
         else if(CardOn())
            CardClose();                                    // 1.70: the card, then the selection, then the inverted chart
         else if(DropRulers())
           {
           }
         else if(SelCount() > 0)
            SelectOnly(-1);
         else if(g_inv)
            InvSet(false);
         Need();
        }
      else if(k == 46)                                       // Delete: every selected drawing
         DeleteSel();
      else if(ctrl && k == 'Z')
         Undo();
      else if(ctrl && k == 'C')
         CopySel();
      else if(ctrl && k == 'V')
         Paste();
      else if(ctrl && k == 'A')
        {
         g_sel = -1;
         for(int i = 0; i < DCount(); i++)
           {
            g_d[i].ms = Visible(g_d[i]);
            if(g_d[i].ms && g_sel < 0)
               g_sel = i;
           }
         g_pick = "";
         FieldsReset();
         if(g_panel != 2)
            g_panel = 0;
         Need();
        }
      else if(shift && !ctrl && k == 'Q')
         ResetChart();
      else if(shift && !ctrl && k == 'I')
         InvSet(!g_inv);
      else if(shift && !ctrl && k >= '1' && k <= '9')
         TplHot(k - '1');
      else if(shift && !ctrl && HotTool(k) > 0)
         ToolOn(HotTool(k));
      if(g_need_d || g_need_u)
         Render();
     }
  }
//+------------------------------------------------------------------+
