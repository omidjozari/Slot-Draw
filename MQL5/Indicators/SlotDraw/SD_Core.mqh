//+------------------------------------------------------------------+
//| SD_Core.mqh - Slot Draw: the drawings, their file, undo, geometry |
//| Pure data and maths: no orders, no chart objects.                 |
//| 1.10: one look string (DStyle) for drawings, defaults, templates. |
//| 1.20: Fibonacci, channel, long / short, anchored VWAP, timeframes.  |
//| 1.60: label place, text colour / size / bold, price, along a line.  |
//+------------------------------------------------------------------+

#define T_TREND 1
#define T_HLINE 2
#define T_VLINE 3
#define T_PATH  4
#define T_BOX   5
#define T_TEXT  6
#define T_BRUSH 7
#define T_GANN  8
#define T_VP    9
#define T_FIB   10                  // 1.20
#define T_FIBX  11
#define T_CHAN  12
#define T_LONG  13
#define T_SHORT 14
#define T_AVWAP 15
#define T_RAY   16                  // 1.40: a horizontal line from a candle to the right
#define T_RULER 17                  // 1.40: a measure (kept only when pinned)
#define T_LAST  17

// alert conditions
#define AL_OFF   0
#define AL_CROSS 1
#define AL_UP    2
#define AL_DOWN  3
#define AL_ENTER 4
#define AL_EXIT  5
#define AL_TOUCH 6                  // 1.40: a line: the price comes near it; a box: the price reaches an edge from outside

#define GANN_DEF "0, 0.25, 0.382, 0.5, 0.618, 0.75, 1"
#define FIB_DEF  "0, 0.236, 0.382, 0.5, 0.618, 0.786, 1, 1.618"
#define FIBX_DEF "0, 0.618, 1, 1.272, 1.618, 2, 2.618"
#define TF_ALL   511                // visible on every timeframe (M1 M5 M15 M30 H1 H4 D1 W1 MN)

class CDraw
  {
public:
   int      type;
   datetime t[];
   double   p[];
   color    clr;
   int      width;           // 1-4
   int      style;           // 0 solid, 1 dash, 2 dot
   color    fill;
   int      op;              // fill opacity 0-100
   bool     extl, extr;      // extend left / right (trend line)
   string   text;            // text, or the label of a line / box
   int      fs;              // font size
   bool     lock;
   int      al;              // alert condition (AL_*)
   bool     rep;             // every time (else once)
   bool     armed;
   datetime fired;
   int      rows, va;        // volume profile: rows, value area %
   // 1.10
   bool     mid;             // rectangle: the 50% line
   string   glp, glt;        // Gann box: price and time levels
   bool     gcol, glab;      // Gann box: coloured bands, level labels
   int      gmask;           // Gann box: bands switched off (a bit per band)
   bool     poc, vav;        // volume profile: POC line, value area lines
   color    dclr;            // volume profile: down volume colour; long / short: the stop side
   // 1.20
   int      tfm;             // timeframes it shows on (a bit per TF_ bucket)
   bool     hid;             // hidden from the drawings list (alerts still work)
   bool     ms;              // selected with others (not saved)
   bool     pin;             // a ruler kept on the chart (an unpinned one goes with the next click)
   bool     tin;             // touch alert: the price is near now (not saved)
   int      bnd;             // anchored VWAP: 0 no bands, 1 one, 2 one and two standard deviations
   // 1.60: the label of a line or a box
   int      lh, lv;          // place: 0 left, 1 centre, 2 right; 0 above (top), 1 on the line (middle), 2 below (bottom); -1 the tool's own
   color    tclr;            // text colour (clrNONE: the line's colour)
   int      lfs;             // text size
   bool     lb;              // bold
   bool     lpx;             // the price (a vertical line: the time) after the text
   int      lrot;            // along a slanted line: 1 yes, 0 no, -1 the tool's own
   // anchored VWAP, computed
   bool     avok;
   datetime avt[];
   double   avw[], avs[];
   datetime avlast;
   uint     avat;
   // volume profile, computed
   bool     vpok;
   datetime vpa, vpb;
   int      vpn;
   double   vplo, vphi;
   double   vpu[], vpd[];
   int      vppoc, vpvl, vpvh;
   uint     vpat;

                     CDraw()
     {
      type = 0; clr = C'41,98,255'; width = 2; style = 0; fill = C'41,98,255'; op = 20; extl = false; extr = false;
      text = ""; fs = 14; lock = false; al = AL_OFF; rep = false; armed = false; fired = 0; rows = 24; va = 70;
      mid = false; glp = GANN_DEF; glt = GANN_DEF; gcol = true; glab = true; gmask = 0; poc = true; vav = true; dclr = C'255,152,0';
      tfm = TF_ALL; hid = false; ms = false; bnd = 0; avok = false; avlast = 0; avat = 0; pin = false; tin = false;
      vpok = false; vpa = 0; vpb = 0; vpn = 0; vplo = 0; vphi = 0; vppoc = -1; vpvl = -1; vpvh = -1; vpat = 0;
      lh = -1; lv = 0; tclr = clrNONE; lfs = 10; lb = true; lpx = false; lrot = -1;
     }
   int               N() const { return ArraySize(t); }
   void              Add(const datetime tt, const double pp)
     {
      int n = ArraySize(t);
      ArrayResize(t, n + 1, 64);
      ArrayResize(p, n + 1, 64);
      t[n] = tt;
      p[n] = pp;
     }
  };

CDraw *g_d[];                       // the drawings, back to front

int  DCount() { return ArraySize(g_d); }

void DAdd(CDraw *d)
  {
   int n = ArraySize(g_d);
   ArrayResize(g_d, n + 1, 32);
   g_d[n] = d;
  }

void DRemove(const int i)
  {
   int n = ArraySize(g_d);
   if(i < 0 || i >= n)
      return;
   delete g_d[i];
   for(int k = i; k < n - 1; k++)
      g_d[k] = g_d[k + 1];
   ArrayResize(g_d, n - 1);
  }

void DClear()
  {
   for(int i = ArraySize(g_d) - 1; i >= 0; i--)
      delete g_d[i];
   ArrayResize(g_d, 0);
  }

string TypeName(const int t)
  {
   switch(t)
     {
      case T_TREND: return "Trend line";
      case T_HLINE: return "Horizontal line";
      case T_VLINE: return "Vertical line";
      case T_PATH:  return "Path";
      case T_BOX:   return "Rectangle";
      case T_TEXT:  return "Text";
      case T_BRUSH: return "Brush";
      case T_GANN:  return "Gann box";
      case T_VP:    return "Volume profile";
      case T_FIB:   return "Fib retracement";
      case T_FIBX:  return "Fib extension";
      case T_CHAN:  return "Parallel channel";
      case T_LONG:  return "Long position";
      case T_SHORT: return "Short position";
      case T_AVWAP: return "Anchored VWAP";
      case T_RAY:   return "Horizontal ray";
      case T_RULER: return "Ruler";
     }
   return "";
  }

// ---------------- the file: one line per drawing, key=value fields
string Clean(string v)
  {
   StringReplace(v, "|", "/");
   StringReplace(v, "\r", "");
   StringReplace(v, "\n", " ");
   return v;
  }

// the look of a drawing (no points, text or alert): drawings, tool defaults and templates
string DStyle(CDraw *d)
  {
   return "clr=" + IntegerToString((int)d.clr) + "|w=" + IntegerToString(d.width) + "|st=" + IntegerToString(d.style) +
          "|fill=" + IntegerToString((int)d.fill) + "|op=" + IntegerToString(d.op) + "|el=" + (d.extl ? "1" : "0") +
          "|er=" + (d.extr ? "1" : "0") + "|fs=" + IntegerToString(d.fs) + "|rows=" + IntegerToString(d.rows) +
          "|va=" + IntegerToString(d.va) + "|mid=" + (d.mid ? "1" : "0") + "|glp=" + Clean(d.glp) + "|glt=" + Clean(d.glt) +
          "|gc=" + (d.gcol ? "1" : "0") + "|gl=" + (d.glab ? "1" : "0") + "|gm=" + IntegerToString(d.gmask) +
          "|poc=" + (d.poc ? "1" : "0") + "|vav=" + (d.vav ? "1" : "0") + "|dc=" + IntegerToString((int)d.dclr) +
          "|tf=" + IntegerToString(d.tfm) + "|bnd=" + IntegerToString(d.bnd) +
          "|lh=" + IntegerToString(d.lh) + "|lv=" + IntegerToString(d.lv) + "|tc=" + IntegerToString((int)d.tclr) +
          "|lfs=" + IntegerToString(d.lfs) + "|lb=" + (d.lb ? "1" : "0") + "|lpx=" + (d.lpx ? "1" : "0") + "|lr=" + IntegerToString(d.lrot);
  }

string DLine(CDraw *d)
  {
   string s = "type=" + IntegerToString(d.type) + "|pts=";
   for(int i = 0; i < d.N(); i++)
      s += (i > 0 ? ";" : "") + IntegerToString((long)d.t[i]) + "," + DoubleToString(d.p[i], 8);
   s += "|" + DStyle(d) + "|lk=" + (d.lock ? "1" : "0") + "|al=" + IntegerToString(d.al) + "|rp=" + (d.rep ? "1" : "0") +
        "|ar=" + (d.armed ? "1" : "0") + "|fd=" + IntegerToString((long)d.fired) + "|hid=" + (d.hid ? "1" : "0") + "|pin=" + (d.pin ? "1" : "0") +
        "|txt=" + Clean(d.text);
   return s;
  }

// one key=value; style_only: only the look (templates, tool defaults)
void DKey(CDraw *d, const string k, const string v, const bool style_only)
  {
   if(k == "clr") d.clr = (color)StringToInteger(v);
   else if(k == "w") d.width = (int)StringToInteger(v);
   else if(k == "st") d.style = (int)StringToInteger(v);
   else if(k == "fill") d.fill = (color)StringToInteger(v);
   else if(k == "op") d.op = (int)StringToInteger(v);
   else if(k == "el") d.extl = v == "1";
   else if(k == "er") d.extr = v == "1";
   else if(k == "fs") d.fs = (int)StringToInteger(v);
   else if(k == "rows") d.rows = (int)StringToInteger(v);
   else if(k == "va") d.va = (int)StringToInteger(v);
   else if(k == "mid") d.mid = v == "1";
   else if(k == "glp") d.glp = v;
   else if(k == "glt") d.glt = v;
   else if(k == "gc") d.gcol = v == "1";
   else if(k == "gl") d.glab = v == "1";
   else if(k == "gm") d.gmask = (int)StringToInteger(v);
   else if(k == "poc") d.poc = v == "1";
   else if(k == "vav") d.vav = v == "1";
   else if(k == "dc") d.dclr = (color)StringToInteger(v);
   else if(k == "tf") d.tfm = (int)StringToInteger(v);
   else if(k == "bnd") d.bnd = (int)StringToInteger(v);
   else if(k == "lh") d.lh = (int)StringToInteger(v);
   else if(k == "lv") d.lv = (int)StringToInteger(v);
   else if(k == "tc") d.tclr = (color)StringToInteger(v);
   else if(k == "lfs") d.lfs = (int)StringToInteger(v);
   else if(k == "lb") d.lb = v == "1";
   else if(k == "lpx") d.lpx = v == "1";
   else if(k == "lr") d.lrot = (int)StringToInteger(v);
   else if(style_only) return;
   else if(k == "hid") d.hid = v == "1";
   else if(k == "pin") d.pin = v == "1";
   else if(k == "type") d.type = (int)StringToInteger(v);
   else if(k == "pts")
     {
      string pt[];
      int m = StringSplit(v, ';', pt);
      for(int j = 0; j < m; j++)
        {
         string tp[];
         if(StringSplit(pt[j], ',', tp) == 2)
            d.Add((datetime)StringToInteger(tp[0]), StringToDouble(tp[1]));
        }
     }
   else if(k == "lk") d.lock = v == "1";
   else if(k == "al") d.al = (int)StringToInteger(v);
   else if(k == "rp") d.rep = v == "1";
   else if(k == "ar") d.armed = v == "1";
   else if(k == "fd") d.fired = (datetime)StringToInteger(v);
   else if(k == "txt") d.text = v;
  }

string DefLevels(const int type) { return type == T_FIB ? FIB_DEF : (type == T_FIBX ? FIBX_DEF : GANN_DEF); }

void DFix(CDraw *d)
  {
   d.width = MathMax(1, MathMin(4, d.width));
   d.style = MathMax(0, MathMin(2, d.style));
   d.op = MathMax(0, MathMin(100, d.op));
   d.fs = MathMax(8, MathMin(40, d.fs));
   d.rows = MathMax(4, MathMin(200, d.rows));
   d.va = MathMax(10, MathMin(100, d.va));
   if(StringLen(d.glp) == 0) d.glp = DefLevels(d.type);
   if(StringLen(d.glt) == 0) d.glt = GANN_DEF;
   if((d.tfm & TF_ALL) == 0) d.tfm = TF_ALL;
   d.bnd = MathMax(0, MathMin(2, d.bnd));
   bool slant = d.type == T_TREND || d.type == T_CHAN;
   if(d.lh < 0 || d.lh > 2) d.lh = slant ? 1 : (d.type == T_VLINE ? 2 : 0);   // where 1.50 put the label
   d.lv = MathMax(0, MathMin(2, d.lv));
   d.lfs = MathMax(7, MathMin(32, d.lfs));
   if(d.lrot < 0 || d.lrot > 1) d.lrot = slant ? 1 : 0;
  }

void DKeys(CDraw *d, const string ln, const bool style_only)
  {
   string kv[];
   int n = StringSplit(ln, '|', kv);
   for(int i = 0; i < n; i++)
     {
      int e = StringFind(kv[i], "=");
      if(e > 0)
         DKey(d, StringSubstr(kv[i], 0, e), StringSubstr(kv[i], e + 1), style_only);
     }
  }

CDraw *DParse(const string ln)
  {
   CDraw *d = new CDraw();
   DKeys(d, ln, false);
   if(d.type < 1 || d.type > T_LAST || d.N() == 0)
     {
      delete d;
      return NULL;
     }
   DFix(d);
   return d;
  }

// the look of one drawing onto another (a template, a tool default, a copy)
void DStyleApply(CDraw *d, const string style)
  {
   DKeys(d, style, true);
   DFix(d);
   d.vpok = false;
  }

CDraw *DClone(CDraw *s)
  {
   CDraw *d = new CDraw();
   d.type = s.type;
   DStyleApply(d, DStyle(s));
   d.text = s.text;
   for(int i = 0; i < s.N(); i++)
      d.Add(s.t[i], s.p[i]);
   return d;
  }

// Gann box / Fibonacci levels from "0, 0.25, 0.5 ..." (sorted, no repeats, 2 to 13 of them)
int GLevels(const string s, double &L[], const string def = GANN_DEF)
  {
   string v = s;
   StringReplace(v, ";", ",");
   StringReplace(v, " ", ",");
   string parts[];
   int n = StringSplit(v, ',', parts), k = 0;
   ArrayResize(L, 0);
   for(int i = 0; i < n; i++)
     {
      string x = parts[i];
      StringTrimLeft(x);
      StringTrimRight(x);
      if(x == "")
         continue;
      double f = StringToDouble(x);
      if(f < -10 || f > 10)
         continue;
      bool dup = false;
      for(int j = 0; j < k; j++)
         if(MathAbs(L[j] - f) < 1e-9) { dup = true; break; }
      if(dup || k >= 13)
         continue;
      ArrayResize(L, k + 1);
      L[k] = f;
      k++;
     }
   if(k < 2)
      return s == def ? 0 : GLevels(def, L, def);
   ArraySort(L);
   return k;
  }

// ---------------- timeframes: M1 M5 M15 M30 H1 H4 D1 W1 MN (a timeframe in between counts as the next one up)
int TfBucket()
  {
   int ps = PeriodSeconds(_Period);
   int lim[8] = {60, 300, 900, 1800, 3600, 14400, 86400, 604800};
   for(int i = 0; i < 8; i++)
      if(ps <= lim[i])
         return i;
   return 8;
  }

bool Visible(CDraw *d) { return !d.hid && (d.tfm & (1 << TfBucket())) != 0; }

// ---------------- anchored VWAP from the anchor bar to the last bar (tick or real volume), with its standard deviation
bool VwCompute(CDraw *d)
  {
   d.avok = false;
   if(d.N() < 1)
      return false;
   int sh = iBarShift(_Symbol, _Period, d.t[0], false);
   if(sh < 0)
      return false;
   sh = MathMin(sh, 20000);
   MqlRates r[];
   int n = CopyRates(_Symbol, _Period, 0, sh + 1, r);        // oldest first
   if(n <= 0)
      return false;
   ArrayResize(d.avt, n);
   ArrayResize(d.avw, n);
   ArrayResize(d.avs, n);
   double pv = 0, vv = 0, p2 = 0;
   for(int i = 0; i < n; i++)
     {
      double v = r[i].real_volume > 0 ? (double)r[i].real_volume : (double)r[i].tick_volume;
      double tp = (r[i].high + r[i].low + r[i].close) / 3.0;
      if(v <= 0)
         v = 1;
      pv += tp * v;
      vv += v;
      p2 += tp * tp * v;
      double w = pv / vv;
      d.avt[i] = r[i].time;
      d.avw[i] = w;
      d.avs[i] = MathSqrt(MathMax(0.0, p2 / vv - w * w));
     }
   d.avlast = r[n - 1].time;
   d.avat = GetTickCount();
   d.avok = true;
   return true;
  }

string DAllText()
  {
   string s = "";
   for(int i = 0; i < ArraySize(g_d); i++)
      s += DLine(g_d[i]) + "\n";
   return s;
  }

void DFromText(const string s)
  {
   DClear();
   string ln[];
   int n = StringSplit(s, '\n', ln);
   for(int i = 0; i < n; i++)
     {
      string l = ln[i];
      StringTrimRight(l);
      if(l == "")
         continue;
      CDraw *d = DParse(l);
      if(d != NULL)
         DAdd(d);
     }
  }

// ---------------- undo: the whole set before each change (40 steps)
string g_undo[];

void Snap()
  {
   int n = ArraySize(g_undo);
   if(n >= 40)
     {
      for(int i = 0; i < n - 1; i++)
         g_undo[i] = g_undo[i + 1];
      n--;
     }
   ArrayResize(g_undo, n + 1);
   g_undo[n] = DAllText();
  }

void SnapDrop()
  {
   int n = ArraySize(g_undo);
   if(n > 0)
      ArrayResize(g_undo, n - 1);
  }

bool UndoStep()
  {
   int n = ArraySize(g_undo);
   if(n == 0)
      return false;
   string s = g_undo[n - 1];
   ArrayResize(g_undo, n - 1);
   DFromText(s);
   return true;
  }

// ---------------- geometry
double SegDist(const double px, const double py, const double x1, const double y1, const double x2, const double y2)
  {
   double dx = x2 - x1, dy = y2 - y1;
   double l2 = dx * dx + dy * dy;
   if(l2 < 1e-9)
      return MathSqrt((px - x1) * (px - x1) + (py - y1) * (py - y1));
   double k = ((px - x1) * dx + (py - y1) * dy) / l2;
   k = MathMax(0.0, MathMin(1.0, k));
   double cx = x1 + k * dx, cy = y1 + k * dy;
   return MathSqrt((px - cx) * (px - cx) + (py - cy) * (py - cy));
  }

// cut a segment to the rectangle 0..w-1, 0..h-1 (Liang-Barsky); false when nothing is left
bool ClipSeg(double &x1, double &y1, double &x2, double &y2, const int w, const int h)
  {
   double t0 = 0, t1 = 1, dx = x2 - x1, dy = y2 - y1;
   double pp[4], qq[4];
   pp[0] = -dx; qq[0] = x1;
   pp[1] = dx;  qq[1] = (w - 1) - x1;
   pp[2] = -dy; qq[2] = y1;
   pp[3] = dy;  qq[3] = (h - 1) - y1;
   for(int i = 0; i < 4; i++)
     {
      if(MathAbs(pp[i]) < 1e-12)
        {
         if(qq[i] < 0)
            return false;
         continue;
        }
      double r = qq[i] / pp[i];
      if(pp[i] < 0) { if(r > t1) return false; if(r > t0) t0 = r; }
      else          { if(r < t0) return false; if(r < t1) t1 = r; }
     }
   double ax = x1 + t0 * dx, ay = y1 + t0 * dy, bx = x1 + t1 * dx, by = y1 + t1 * dy;
   x1 = ax; y1 = ay; x2 = bx; y2 = by;
   return true;
  }

// bar position of a time on this timeframe: 0 = the last bar, negative = the future
double BarIdx(const datetime t)
  {
   datetime last = iTime(_Symbol, _Period, 0);
   int ps = PeriodSeconds();
   if(last <= 0 || ps <= 0)
      return 0;
   if(t > last)
      return -((double)(t - last)) / ps;
   int sh = iBarShift(_Symbol, _Period, t, false);
   return sh < 0 ? 0 : sh;
  }

// the price of a trend line or horizontal line at the last bar (for alerts); false outside a trend line's span
bool LevelNow(CDraw *d, double &lv)
  {
   if(d.type == T_HLINE)
     {
      lv = d.p[0];
      return true;
     }
   if(d.type == T_RAY)                                  // from its candle on
     {
      lv = d.p[0];
      return d.N() >= 1 && d.t[0] <= TimeCurrent();
     }
   if(d.type != T_TREND || d.N() < 2)
      return false;
   int a = d.t[0] <= d.t[1] ? 0 : 1, b = 1 - a;
   double ia = BarIdx(d.t[a]), ib = BarIdx(d.t[b]);
   if(MathAbs(ia - ib) < 1e-9)
      return false;
   double inow = 0;
   if(inow < ib - 1e-9 && !d.extr)
      return false;                                     // the line ends before now
   if(inow > ia + 1e-9 && !d.extl)
      return false;
   lv = d.p[a] + (d.p[b] - d.p[a]) * (ia - inow) / (ia - ib);
   return true;
  }

// ---------------- fixed range volume profile: tick (or real) volume of each bar spread over its high-low range
bool VpCompute(CDraw *d)
  {
   d.vpok = false;
   if(d.N() < 2)
      return false;
   datetime a = MathMin(d.t[0], d.t[1]), b = MathMax(d.t[0], d.t[1]);
   datetime last = iTime(_Symbol, _Period, 0) + PeriodSeconds();
   if(b > last)
      b = last;
   if(b <= a)
      return false;
   ENUM_TIMEFRAMES tf = PERIOD_M1;
   int cnt = Bars(_Symbol, PERIOD_M1, a, b);
   if(cnt <= 0 || cnt > 30000)
      tf = _Period;
   MqlRates r[];
   int n = CopyRates(_Symbol, tf, a, b, r);
   if(n <= 0)
      return false;
   double lo = r[0].low, hi = r[0].high;
   for(int i = 1; i < n; i++) { lo = MathMin(lo, r[i].low); hi = MathMax(hi, r[i].high); }
   if(hi <= lo)
      return false;
   int rows = MathMax(4, MathMin(200, d.rows));
   ArrayResize(d.vpu, rows);
   ArrayResize(d.vpd, rows);
   ArrayInitialize(d.vpu, 0);
   ArrayInitialize(d.vpd, 0);
   double step = (hi - lo) / rows;
   for(int i = 0; i < n; i++)
     {
      double v = r[i].real_volume > 0 ? (double)r[i].real_volume : (double)r[i].tick_volume;
      if(v <= 0)
         continue;
      bool up = r[i].close >= r[i].open;
      double bl = r[i].low, bh = r[i].high;
      if(bh - bl < step * 1e-6)
        {
         int k = MathMax(0, MathMin(rows - 1, (int)((bl - lo) / step)));
         if(up) d.vpu[k] += v; else d.vpd[k] += v;
         continue;
        }
      int k1 = MathMax(0, MathMin(rows - 1, (int)((bl - lo) / step)));
      int k2 = MathMax(0, MathMin(rows - 1, (int)((bh - lo) / step)));
      for(int k = k1; k <= k2; k++)
        {
         double ov = MathMin(bh, lo + (k + 1) * step) - MathMax(bl, lo + k * step);
         if(ov <= 0)
            continue;
         double part = v * ov / (bh - bl);
         if(up) d.vpu[k] += part; else d.vpd[k] += part;
        }
     }
   int poc = 0;
   double total = 0;
   for(int k = 0; k < rows; k++)
     {
      double vk = d.vpu[k] + d.vpd[k];
      total += vk;
      if(vk > d.vpu[poc] + d.vpd[poc])
         poc = k;
     }
   if(total <= 0)
      return false;
   double target = total * d.va / 100.0, acc = d.vpu[poc] + d.vpd[poc];
   int lo_i = poc, hi_i = poc;
   while(acc < target && (lo_i > 0 || hi_i < rows - 1))
     {
      double vdn = lo_i > 0 ? d.vpu[lo_i - 1] + d.vpd[lo_i - 1] : -1;
      double vup = hi_i < rows - 1 ? d.vpu[hi_i + 1] + d.vpd[hi_i + 1] : -1;
      if(vup >= vdn) { hi_i++; acc += vup; }
      else { lo_i--; acc += vdn; }
     }
   d.vplo = lo; d.vphi = hi; d.vppoc = poc; d.vpvl = lo_i; d.vpvh = hi_i;
   d.vpa = MathMin(d.t[0], d.t[1]); d.vpb = MathMax(d.t[0], d.t[1]); d.vpn = n;
   d.vpok = true;
   d.vpat = GetTickCount();
   return true;
  }
//+------------------------------------------------------------------+
