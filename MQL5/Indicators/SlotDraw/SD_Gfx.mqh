//+------------------------------------------------------------------+
//| SD_Gfx.mqh - Slot Draw 1.10: clean drawing on a see-through layer |
//| CCanvas mixes the soft edge of a line or a letter with the black  |
//| of an empty pixel and makes it opaque: a dark rim ("shadow")      |
//| around every line, box and text. CSurf blends each pixel over     |
//| what the layer already holds (straight alpha), so edges stay      |
//| clean on a dark or a light chart. Pure pixels: no orders.         |
//| 1.60: text a little fuller (gamma) and text turned along a line.  |
//+------------------------------------------------------------------+
#include <Canvas\Canvas.mqh>

// text anchors (own numbers, not the terminal's TA_* values)
#define AX_L 0
#define AX_C 1
#define AX_R 2
#define AY_T 0
#define AY_M 4
#define AY_B 8

class CSurf : public CCanvas
  {
public:
   bool              m_crisp;                     // lines and text without soft edges (like MetaTrader's own objects)
                     CSurf(void)
     {
      m_crisp = false;
      for(int i = 0; i < 256; i++)
         m_gam[i] = MathPow(i / 255.0, 0.8);               // thin strokes of light text on a dark chart stay solid
     }
protected:
   uint              m_mask[];                    // coverage of a text, drawn white on black
   double            m_gam[256];

   double            MaskAt(const int i, const int j, const int bw, const int bh)
     {
      if(i < 0 || j < 0 || i >= bw || j >= bh)
         return 0;
      uint m = m_mask[j * bw + i];
      return MathMax(MathMax((m >> 16) & 0xFF, (m >> 8) & 0xFF), m & 0xFF) / 255.0;
     }

   void              Rgb(const color c, uint &r, uint &g, uint &b)
     {
      uint u = (uint)c;
      r = u & 0xFF;
      g = (u >> 8) & 0xFF;
      b = (u >> 16) & 0xFF;
     }

   // Liang-Barsky: cut a segment to the surface grown by m pixels; false when nothing is left
   bool              Clip(double &x1, double &y1, double &x2, double &y2, const double m)
     {
      double xmin = -m, ymin = -m, xmax = m_width - 1 + m, ymax = m_height - 1 + m;
      double t0 = 0, t1 = 1, dx = x2 - x1, dy = y2 - y1;
      double p[4], q[4];
      p[0] = -dx; q[0] = x1 - xmin;
      p[1] = dx;  q[1] = xmax - x1;
      p[2] = -dy; q[2] = y1 - ymin;
      p[3] = dy;  q[3] = ymax - y1;
      for(int i = 0; i < 4; i++)
        {
         if(MathAbs(p[i]) < 1e-12)
           {
            if(q[i] < 0)
               return false;
            continue;
           }
         double r = q[i] / p[i];
         if(p[i] < 0) { if(r > t1) return false; if(r > t0) t0 = r; }
         else         { if(r < t0) return false; if(r < t1) t1 = r; }
        }
      double ax = x1 + t0 * dx, ay = y1 + t0 * dy, bx = x1 + t1 * dx, by = y1 + t1 * dy;
      x1 = ax; y1 = ay; x2 = bx; y2 = by;
      return true;
     }

   double            Seg(const double px, const double py, const double x1, const double y1, const double x2, const double y2)
     {
      double dx = x2 - x1, dy = y2 - y1, l2 = dx * dx + dy * dy;
      double k = l2 < 1e-12 ? 0.0 : ((px - x1) * dx + (py - y1) * dy) / l2;
      if(k < 0) k = 0;
      if(k > 1) k = 1;
      double cx = x1 + k * dx - px, cy = y1 + k * dy - py;
      return MathSqrt(cx * cx + cy * cy);
     }

public:
   int               Wd() const { return m_width; }
   int               Ht() const { return m_height; }

   // one pixel: colour r,g,b with opacity a (0..1) over what the pixel holds
   void              Mix(const int x, const int y, const uint r, const uint g, const uint b, const double a)
     {
      if(a <= 0.004 || x < 0 || y < 0 || x >= m_width || y >= m_height)
         return;
      int i = y * m_width + x;
      uint d = m_pixels[i];
      uint d8 = d >> 24;
      if(a >= 0.996 || d8 == 0)
        {
         uint A = (uint)(MathMin(1.0, a) * 255.0 + 0.5);
         m_pixels[i] = (A << 24) | (r << 16) | (g << 8) | b;
         return;
        }
      double da = d8 / 255.0, k = da * (1.0 - a), oa = a + k;
      uint R = (uint)((r * a + ((d >> 16) & 0xFF) * k) / oa + 0.5);
      uint G = (uint)((g * a + ((d >> 8) & 0xFF) * k) / oa + 0.5);
      uint B = (uint)((b * a + (d & 0xFF) * k) / oa + 0.5);
      m_pixels[i] = ((uint)(oa * 255.0 + 0.5) << 24) | (R << 16) | (G << 8) | B;
     }

   void              MixC(const int x, const int y, const color c, const double a)
     {
      uint r, g, b;
      Rgb(c, r, g, b);
      Mix(x, y, r, g, b, a);
     }

   // a filled rectangle (corners included), opacity 0..1
   void              Box(int x1, int y1, int x2, int y2, const color c, const double a)
     {
      if(a <= 0.004)
         return;
      if(x1 > x2) { int k = x1; x1 = x2; x2 = k; }
      if(y1 > y2) { int k = y1; y1 = y2; y2 = k; }
      x1 = MathMax(0, x1); y1 = MathMax(0, y1); x2 = MathMin(m_width - 1, x2); y2 = MathMin(m_height - 1, y2);
      uint r, g, b;
      Rgb(c, r, g, b);
      for(int y = y1; y <= y2; y++)
         for(int x = x1; x <= x2; x++)
            Mix(x, y, r, g, b, a);
     }

   // an anti-aliased line of width w with round ends; style 0 solid, 1 dashed, 2 dotted
   void              Ln(double x1, double y1, double x2, double y2, const color c, const double w, const int style = 0, const double alpha = 1.0)
     {
      double hw = MathMax(0.5, w / 2.0), ext = hw + 1.0;
      double ox = x1, oy = y1;
      if(!Clip(x1, y1, x2, y2, ext + 2.0))
         return;
      double ph0 = MathSqrt((x1 - ox) * (x1 - ox) + (y1 - oy) * (y1 - oy));     // dash phase where the cut line starts
      int iw = (int)MathRound(w);
      if(MathAbs(y2 - y1) < 1e-9 && iw % 2 == 0) { y1 += 0.5; y2 += 0.5; }      // even widths sit between two pixel rows
      if(MathAbs(x2 - x1) < 1e-9 && iw % 2 == 0) { x1 += 0.5; x2 += 0.5; }
      double dx = x2 - x1, dy = y2 - y1, len = MathSqrt(dx * dx + dy * dy);
      if(len < 1e-6)
        {
         Disc(x1, y1, hw, c, alpha);
         return;
        }
      uint r, g, b;
      Rgb(c, r, g, b);
      double ux = dx / len, uy = dy / len;
      double on = 0, per = 0;
      if(style == 1) { on = MathMax(5.0, 4.0 * w); per = on + MathMax(4.0, 3.0 * w); }
      else if(style == 2) { on = MathMax(1.0, w * 0.9); per = on + MathMax(3.0, 2.0 * w + 1.0); }
      bool xm = MathAbs(dx) >= MathAbs(dy);
      double band = ext * len / (xm ? MathAbs(dx) : MathAbs(dy));
      double a0 = xm ? MathMin(x1, x2) : MathMin(y1, y2), a1 = xm ? MathMax(x1, x2) : MathMax(y1, y2);
      int ia = (int)MathFloor(a0 - ext), ib = (int)MathCeil(a1 + ext);
      int lim = xm ? m_width - 1 : m_height - 1, vlim = xm ? m_height - 1 : m_width - 1;
      if(ia < 0) ia = 0;
      if(ib > lim) ib = lim;
      double slope = xm ? dy / dx : dx / dy;
      for(int u = ia; u <= ib; u++)
        {
         double uc = MathMax(a0, MathMin(a1, (double)u));
         double vc = xm ? y1 + (uc - x1) * slope : x1 + (uc - y1) * slope;
         int va = (int)MathFloor(vc - band), vb = (int)MathCeil(vc + band);
         if(va < 0) va = 0;
         if(vb > vlim) vb = vlim;
         for(int v = va; v <= vb; v++)
           {
            int x = xm ? u : v, y = xm ? v : u;
            double px = x - x1, py = y - y1;
            double t = px * ux + py * uy;
            double tc = t < 0 ? 0 : (t > len ? len : t);
            double qx = px - tc * ux, qy = py - tc * uy;
            double cov = hw + 0.5 - MathSqrt(qx * qx + qy * qy);
            if(cov <= 0)
               continue;
            if(m_crisp)
              {
               if(cov < 0.5)
                  continue;
               cov = 1;
              }
            if(per > 0)
              {
               double f = MathMod(t + ph0, per);
               if(f < 0) f += per;
               if(f > on)
                  continue;
              }
            Mix(x, y, r, g, b, (cov > 1 ? 1.0 : cov) * alpha);
           }
        }
     }

   // a polyline through the points (round joins)
   void              Lns(const double &xs[], const double &ys[], const int n, const color c, const double w, const double alpha = 1.0)
     {
      for(int i = 1; i < n; i++)
         Ln(xs[i - 1], ys[i - 1], xs[i], ys[i], c, w, 0, alpha);
     }

   void              Disc(const double cx, const double cy, const double rad, const color c, const double alpha = 1.0)
     {
      uint r, g, b;
      Rgb(c, r, g, b);
      int x0 = MathMax(0, (int)MathFloor(cx - rad - 1)), x1 = MathMin(m_width - 1, (int)MathCeil(cx + rad + 1));
      int y0 = MathMax(0, (int)MathFloor(cy - rad - 1)), y1 = MathMin(m_height - 1, (int)MathCeil(cy + rad + 1));
      for(int y = y0; y <= y1; y++)
         for(int x = x0; x <= x1; x++)
           {
            double cov = rad + 0.5 - MathSqrt((x - cx) * (x - cx) + (y - cy) * (y - cy));
            if(cov > 0)
               Mix(x, y, r, g, b, (cov > 1 ? 1.0 : cov) * alpha);
           }
     }

   void              Ring(const double cx, const double cy, const double rad, const double w, const color c, const double alpha = 1.0)
     {
      uint r, g, b;
      Rgb(c, r, g, b);
      double e = rad + w / 2.0 + 1.0;
      int x0 = MathMax(0, (int)MathFloor(cx - e)), x1 = MathMin(m_width - 1, (int)MathCeil(cx + e));
      int y0 = MathMax(0, (int)MathFloor(cy - e)), y1 = MathMin(m_height - 1, (int)MathCeil(cy + e));
      for(int y = y0; y <= y1; y++)
         for(int x = x0; x <= x1; x++)
           {
            double cov = w / 2.0 + 0.5 - MathAbs(MathSqrt((x - cx) * (x - cx) + (y - cy) * (y - cy)) - rad);
            if(cov > 0)
               Mix(x, y, r, g, b, (cov > 1 ? 1.0 : cov) * alpha);
           }
     }

   // signed distance of a pixel to a rounded rectangle (negative inside)
   double            RSd(const double px, const double py, const double cx, const double cy, const double hx, const double hy, const double rad)
     {
      double qx = MathAbs(px - cx) - (hx - rad), qy = MathAbs(py - cy) - (hy - rad);
      double mx = qx > 0 ? qx : 0, my = qy > 0 ? qy : 0;
      double out = (mx > 0 || my > 0) ? MathSqrt(mx * mx + my * my) : 0;
      double in = MathMin(MathMax(qx, qy), 0.0);
      return out + in - rad;
     }

   // a filled rounded rectangle; colour and opacity go from c1/a1 at the top to c2/a2 at the bottom
   void              RRect(const double x, const double y, const double w, const double h, double rad, const color c1, const double a1,
                           const color c2 = clrNONE, const double a2 = -1.0)
     {
      if(w <= 0 || h <= 0)
         return;
      rad = MathMax(0.0, MathMin(rad, MathMin(w, h) / 2.0));
      double cx = x + (w - 1) / 2.0, cy = y + (h - 1) / 2.0, hx = w / 2.0, hy = h / 2.0;
      color cb = c2 == clrNONE ? c1 : c2;
      double ab = a2 < 0 ? a1 : a2;
      uint r1, g1, b1, r2, g2, b2;
      Rgb(c1, r1, g1, b1);
      Rgb(cb, r2, g2, b2);
      bool grad = cb != c1 || ab != a1;
      int X0 = MathMax(0, (int)MathFloor(x)), X1 = MathMin(m_width - 1, (int)MathCeil(x + w - 1));
      int Y0 = MathMax(0, (int)MathFloor(y)), Y1 = MathMin(m_height - 1, (int)MathCeil(y + h - 1));
      for(int py = Y0; py <= Y1; py++)
        {
         uint r = r1, g = g1, b = b1;
         double a = a1;
         if(grad)
           {
            double k = h > 1 ? (py - y) / (h - 1) : 0;
            k = MathMax(0.0, MathMin(1.0, k));
            r = (uint)MathRound(r1 + ((double)r2 - (double)r1) * k);
            g = (uint)MathRound(g1 + ((double)g2 - (double)g1) * k);
            b = (uint)MathRound(b1 + ((double)b2 - (double)b1) * k);
            a = a1 + (ab - a1) * k;
           }
         for(int px = X0; px <= X1; px++)
           {
            double cov = 0.5 - RSd(px, py, cx, cy, hx, hy, rad);
            if(cov > 0)
               Mix(px, py, r, g, b, (cov > 1 ? 1.0 : cov) * a);
           }
        }
     }

   // the inner border (bw pixels) of a rounded rectangle; opacity from aTop to aBot
   void              RLine(const double x, const double y, const double w, const double h, double rad, const color c, const double aTop,
                           const double aBot, const double bw = 1.0)
     {
      if(w <= 0 || h <= 0)
         return;
      rad = MathMax(0.0, MathMin(rad, MathMin(w, h) / 2.0));
      double cx = x + (w - 1) / 2.0, cy = y + (h - 1) / 2.0, hx = w / 2.0, hy = h / 2.0;
      uint r, g, b;
      Rgb(c, r, g, b);
      int X0 = MathMax(0, (int)MathFloor(x)), X1 = MathMin(m_width - 1, (int)MathCeil(x + w - 1));
      int Y0 = MathMax(0, (int)MathFloor(y)), Y1 = MathMin(m_height - 1, (int)MathCeil(y + h - 1));
      for(int py = Y0; py <= Y1; py++)
        {
         double k = h > 1 ? (py - y) / (h - 1) : 0;
         double a = aTop + (aBot - aTop) * MathMax(0.0, MathMin(1.0, k));
         bool edge_row = py <= y + bw + rad + 1 || py >= y + h - 2 - bw - rad;
         for(int px = X0; px <= X1; px++)
           {
            if(!edge_row && px > x + bw + 1 && px < x + w - 2 - bw)
              {
               px = (int)MathFloor(x + w - 2 - bw);                // skip the inside of the row
               continue;
              }
            double sd = RSd(px, py, cx, cy, hx, hy, rad);
            double c0 = MathMax(0.0, MathMin(1.0, 0.5 - sd)), c1 = MathMax(0.0, MathMin(1.0, 0.5 - (sd + bw)));
            double cov = c0 - c1;
            if(cov > 0)
               Mix(px, py, r, g, b, cov * a);
           }
        }
     }

   // a soft shadow (or glow) around a rounded rectangle, not under the rectangle itself
   void              Shadow(const double x, const double y, const double w, const double h, double rad, const double blur, const double alpha,
                            const double dy = 0, const color c = clrBlack)
     {
      if(w <= 0 || h <= 0 || blur <= 0 || alpha <= 0)
         return;
      rad = MathMax(0.0, MathMin(rad, MathMin(w, h) / 2.0));
      uint r, g, b;
      Rgb(c, r, g, b);
      double cx = x + (w - 1) / 2.0, cy = y + (h - 1) / 2.0, hx = w / 2.0, hy = h / 2.0;
      int X0 = MathMax(0, (int)MathFloor(x - blur)), X1 = MathMin(m_width - 1, (int)MathCeil(x + w + blur));
      int Y0 = MathMax(0, (int)MathFloor(y + dy - blur)), Y1 = MathMin(m_height - 1, (int)MathCeil(y + h + dy + blur));
      for(int py = Y0; py <= Y1; py++)
         for(int px = X0; px <= X1; px++)
           {
            if(RSd(px, py, cx, cy, hx, hy, rad) < -0.5)
               continue;
            double sd = RSd(px, py, cx, cy + dy, hx, hy, rad);
            double v = sd <= 0 ? 1.0 : 1.0 - sd / blur;
            if(v > 0)
               Mix(px, py, r, g, b, alpha * v * v);
           }
     }

   // a filled polygon with soft edges (small shapes: icons)
   void              Poly(const double &xs[], const double &ys[], const int n, const color c, const double alpha = 1.0)
     {
      if(n < 3)
         return;
      double minx = xs[0], maxx = xs[0], miny = ys[0], maxy = ys[0];
      for(int i = 1; i < n; i++)
        {
         minx = MathMin(minx, xs[i]); maxx = MathMax(maxx, xs[i]);
         miny = MathMin(miny, ys[i]); maxy = MathMax(maxy, ys[i]);
        }
      uint r, g, b;
      Rgb(c, r, g, b);
      int X0 = MathMax(0, (int)MathFloor(minx - 1)), X1 = MathMin(m_width - 1, (int)MathCeil(maxx + 1));
      int Y0 = MathMax(0, (int)MathFloor(miny - 1)), Y1 = MathMin(m_height - 1, (int)MathCeil(maxy + 1));
      for(int py = Y0; py <= Y1; py++)
         for(int px = X0; px <= X1; px++)
           {
            bool in = false;
            double dist = 1e9;
            for(int i = 0, j = n - 1; i < n; j = i++)
              {
               if(((ys[i] > py) != (ys[j] > py)) && (px < (xs[j] - xs[i]) * (py - ys[i]) / (ys[j] - ys[i]) + xs[i]))
                  in = !in;
               dist = MathMin(dist, Seg(px, py, xs[j], ys[j], xs[i], ys[i]));
              }
            double cov = 0.5 + (in ? dist : -dist);
            if(cov > 0)
               Mix(px, py, r, g, b, (cov > 1 ? 1.0 : cov) * alpha);
           }
     }

   // the size of a text in a font
   void              Measure(const string s, const string font, const int size, const int weight, int &w, int &h)
     {
      w = 0;
      h = 0;
      if(s == "")
         return;
      ::TextSetFont(font, -size * 10, weight);
      uint tw = 0, th = 0;
      ::TextGetSize(s, tw, th);
      w = (int)tw;
      h = (int)th;
     }

   // a text with clean edges: drawn white on black, the brightness is how much of each pixel the letters cover
   int               Write(const int x, const int y, const string s, const color c, const string font, const int size, const int weight,
                           const int anchor, const double alpha = 1.0)
     {
      if(s == "" || alpha <= 0)
         return 0;
      ::TextSetFont(font, -size * 10, weight);
      uint tw = 0, th = 0;
      ::TextGetSize(s, tw, th);
      if(tw == 0 || th == 0)
         return 0;
      int bw = (int)tw + 4, bh = (int)th + 2, n = bw * bh;
      if(ArraySize(m_mask) < n)
         ArrayResize(m_mask, n);
      for(int i = 0; i < n; i++)
         m_mask[i] = 0xFF000000;
      ::TextOut(s, 2, 1, TA_LEFT | TA_TOP, m_mask, (uint)bw, (uint)bh, 0xFFFFFFFF, COLOR_FORMAT_XRGB_NOALPHA);
      int ox = x, oy = y, hz = anchor & 3, vt = anchor & 12;
      if(hz == AX_C) ox = x - (int)tw / 2;
      else if(hz == AX_R) ox = x - (int)tw;
      if(vt == AY_M) oy = y - (int)th / 2;
      else if(vt == AY_B) oy = y - (int)th;
      uint r, g, b;
      Rgb(c, r, g, b);
      for(int j = 0; j < bh; j++)
        {
         int py = oy - 1 + j;
         if(py < 0 || py >= m_height)
            continue;
         for(int i = 0; i < bw; i++)
           {
            uint m = m_mask[j * bw + i];
            uint v = MathMax(MathMax((m >> 16) & 0xFF, (m >> 8) & 0xFF), m & 0xFF);
            if(m_crisp)
               v = v >= 128 ? 255 : 0;
            if(v > 0)
               Mix(ox - 2 + i, py, r, g, b, m_gam[v] * alpha);
           }
        }
      return (int)tw;
     }

   // a text turned by ang (radians, clockwise on the screen) around its anchor (x, y): AX_ / AY_ of the text's own box
   int               WriteRot(const double x, const double y, const string s, const color c, const string font, const int size,
                              const int weight, const double ang, const int anchor, const double alpha = 1.0)
     {
      if(MathAbs(ang) < 0.002)
         return Write((int)MathRound(x), (int)MathRound(y), s, c, font, size, weight, anchor, alpha);
      if(s == "" || alpha <= 0)
         return 0;
      ::TextSetFont(font, -size * 10, weight);
      uint tw = 0, th = 0;
      ::TextGetSize(s, tw, th);
      if(tw == 0 || th == 0)
         return 0;
      int bw = (int)tw + 4, bh = (int)th + 2, n = bw * bh;
      if(ArraySize(m_mask) < n)
         ArrayResize(m_mask, n);
      for(int i = 0; i < n; i++)
         m_mask[i] = 0xFF000000;
      ::TextOut(s, 2, 1, TA_LEFT | TA_TOP, m_mask, (uint)bw, (uint)bh, 0xFFFFFFFF, COLOR_FORMAT_XRGB_NOALPHA);
      int hz = anchor & 3, vt = anchor & 12;
      double ax = hz == AX_C ? tw / 2.0 : (hz == AX_R ? (double)tw : 0), ay = vt == AY_M ? th / 2.0 : (vt == AY_B ? (double)th : 0);
      double cs = MathCos(ang), sn = MathSin(ang);
      double uu[4], vv[4];
      uu[0] = -ax; uu[1] = tw - ax; uu[2] = tw - ax; uu[3] = -ax;
      vv[0] = -ay; vv[1] = -ay; vv[2] = th - ay; vv[3] = th - ay;
      double x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9;
      for(int i = 0; i < 4; i++)
        {
         double px = x + uu[i] * cs - vv[i] * sn, py = y + uu[i] * sn + vv[i] * cs;
         x0 = MathMin(x0, px); x1 = MathMax(x1, px); y0 = MathMin(y0, py); y1 = MathMax(y1, py);
        }
      uint r, g, b;
      Rgb(c, r, g, b);
      int X0 = MathMax(0, (int)MathFloor(x0) - 2), X1 = MathMin(m_width - 1, (int)MathCeil(x1) + 2);
      int Y0 = MathMax(0, (int)MathFloor(y0) - 2), Y1 = MathMin(m_height - 1, (int)MathCeil(y1) + 2);
      for(int py = Y0; py <= Y1; py++)
         for(int px = X0; px <= X1; px++)
           {
            double dx = px - x, dy = py - y;
            double fi = dx * cs + dy * sn + ax + 2, fj = -dx * sn + dy * cs + ay + 1;   // the place in the text's mask
            int i0 = (int)MathFloor(fi), j0 = (int)MathFloor(fj);
            if(i0 < -1 || j0 < -1 || i0 >= bw || j0 >= bh)
               continue;
            double fx = fi - i0, fy = fj - j0;
            double cv = MaskAt(i0, j0, bw, bh) * (1 - fx) * (1 - fy) + MaskAt(i0 + 1, j0, bw, bh) * fx * (1 - fy) +
                        MaskAt(i0, j0 + 1, bw, bh) * (1 - fx) * fy + MaskAt(i0 + 1, j0 + 1, bw, bh) * fx * fy;
            if(cv > 0.004)
               Mix(px, py, r, g, b, m_gam[(int)MathMin(255.0, cv * 255.0 + 0.5)] * alpha);
           }
      return (int)tw;
     }
  };
//+------------------------------------------------------------------+
