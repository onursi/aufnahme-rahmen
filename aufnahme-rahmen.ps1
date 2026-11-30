# Aufnahme-Rahmen – Bildschirmaufnahme für Hochformat (9:16), Querformat (16:9) oder freien Ausschnitt.
# Formate: 9:16 (TikTok/Shorts/Reels, Video 1080×1920), 16:9 (YouTube, 1920×1080), Frei (Video = Ausschnittgröße).
# Größe: an Ecken/Kanten des Rahmens ziehen (bei 9:16/16:9 mit festem Seitenverhältnis) oder Mausrad auf der Leiste.
# Beschriftete Bedienleiste neben dem Rahmen (nie im Video), jede Zeile mit sichtbarem Tastenkürzel: Format,
# Aufnehmen mit laufender Zeit, Zoom, Stift/Rahmen/Pfeil in frei wählbarer Farbe, Löschen, Maus hervorheben, Einrasten, dazu Mikro, PC-Ton,
# Kamera, 60 Bilder/s, Sparsam und Abdunkeln als Schalter. Außerhalb des Rahmens abgedunkelt, 3-2-1 vor der
# Aufnahme, nach dem Stopp eine Vorschau-Karte: Video abspielen, vorne/hinten kürzen, Notiz, Behalten oder Wegwerfen.
# Zensieren (Alt+V): Kasten über Privates ziehen, er wird im fertigen Video verpixelt (die Rohaufnahme bleibt unzensiert).
# Zeichnungen und Maus-Kreis sind echte Fenster über dem Bild und landen im Video. Der Zoom wird nach dem Stopp
# aus den mitgeschriebenen Mauspunkten ins Video gerechnet (ffmpeg).
# Gefilmt wird der ganze Bildschirm, unter dem der Rahmen steht; der Weg des Rahmens wird mitgeschrieben und nach dem
# Stopp als wandernder Ausschnitt herausgeschnitten (Rahmen darf während der Aufnahme verschoben werden).
# Aufnahme: ffmpeg ddagrab (sonst gdigrab), Rohaufnahme verlustfrei (NVENC, sonst x264), danach Fertigstellung in Zielgröße.
# Ablage: Videos\Aufnahme-Rahmen. Optional lädt -Adresse das fertige Video per HTTP-POST an einen eigenen Dienst hoch.
# Optionen (gespeichert in einstellungen.json neben diesem Skript): Fenster einrasten (Alt+W), Mikro, PC-Ton,
# Kamera klein in der Ecke, 60 Bilder/s, sparsame Rohaufnahme (sehr gut statt verlustfrei, für lange Aufnahmen).
param(
  [string]$Adresse = '',                         # optional: Upload-Adresse (HTTP-POST des fertigen Videos), leer = nur lokal
  [string]$Ordner = '',                          # lokaler Ablageordner (leer = Videos\Aufnahme-Rahmen)
  [ValidateSet('9x16', '16x9', 'frei')][string]$Format = '9x16',
  [int]$X = -1, [int]$Y = -1, [int]$Hoehe = -1, [int]$Breite = -1,   # Startlage (für Tests)
  [double]$Probe = 0,                            # >0: Probeaufnahme von so vielen Sekunden, dann ablegen und beenden
  [string]$Einsatz = 'Probeaufnahme',            # Beschreibung im Probelauf
  [switch]$ProbeZeichnen, [switch]$ProbeZoom, [switch]$ProbeMaus,   # Probelauf: Testfiguren, Zoom, Maus-Kreis
  [switch]$ProbeVerschieben,                     # Probelauf: Rahmen während der Aufnahme verschieben
  [switch]$ProbeEinrasten,                       # Probelauf: vor der Aufnahme auf das Fenster unter der Maus einrasten
  [switch]$ProbeZensur,                          # Probelauf: Zensur-Kasten mitten im Rahmen (wird im Video verpixelt)
  [string]$ProbeKuerzen = '',                    # mit -ProbeKarte: "von,bis" in Sekunden setzen, dann kürzen und behalten
  [string]$Mikro = $null, [string]$KameraGeraet = $null,    # nur für Tests: überschreiben die gespeicherten Optionen
  [ValidateSet('', 'aus', 'rechts', 'links')][string]$Kamera = '',
  [int]$Fps = 0, [switch]$PcTon, [switch]$Sparsam,
  [switch]$NurZeigen,                            # nur Fenster zeigen (für Bildschirmfoto), nach 8 s zu
  [string]$ProbeKarte = ''                       # nur die Vorschau-Karte für diese Videodatei zeigen (Bildschirmfoto)
)
Add-Type -AssemblyName System.Windows.Forms, System.Drawing, System.Net.Http, Microsoft.VisualBasic
Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing @"
using System; using System.Collections.Generic; using System.Drawing; using System.Drawing.Drawing2D;
using System.Drawing.Imaging; using System.Runtime.InteropServices; using System.Windows.Forms;

public static class W32 {
  [DllImport("user32.dll")] public static extern bool SetWindowDisplayAffinity(IntPtr h, uint a);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern short GetAsyncKeyState(int k);
  [DllImport("user32.dll")] public static extern bool RegisterHotKey(IntPtr h, int id, uint mods, uint vk);
  [DllImport("user32.dll")] public static extern bool UnregisterHotKey(IntPtr h, int id);
  [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int i);
  [DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr h, int i, int v);
  [DllImport("user32.dll")] static extern IntPtr GetTopWindow(IntPtr h);
  [DllImport("user32.dll")] static extern IntPtr GetWindow(IntPtr h, uint cmd);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RC r);
  [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h, int a, out RC r, int size);
  [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h, int a, out int v, int size);
  [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr h, int a, ref int v, int size);
  // Windows 11: runde Ecken, dunkler Modus, feiner grauer Rand (ältere Windows ignorieren das einfach)
  public static void Rund(IntPtr h) {
    int v = 2; DwmSetWindowAttribute(h, 33, ref v, 4);
    v = 1; DwmSetWindowAttribute(h, 20, ref v, 4);
    v = 0x00504A46; DwmSetWindowAttribute(h, 34, ref v, 4);
  }
  // oberstes sichtbares fremdes Fenster unter dem Punkt (sichtbarer Rand ohne Schatten)
  public static Rectangle FensterUnter(Point p) {
    uint eigen = (uint)System.Diagnostics.Process.GetCurrentProcess().Id;
    for (IntPtr h = GetTopWindow(IntPtr.Zero); h != IntPtr.Zero; h = GetWindow(h, 2)) {
      if (!IsWindowVisible(h) || IsIconic(h)) continue;
      uint pid; GetWindowThreadProcessId(h, out pid); if (pid == eigen) continue;
      int verdeckt; if (DwmGetWindowAttribute(h, 14, out verdeckt, 4) == 0 && verdeckt != 0) continue;
      if ((GetWindowLong(h, -20) & 0x20) != 0) continue;   // durchklickbare Überlagerungen
      RC r; if (DwmGetWindowAttribute(h, 9, out r, 16) != 0) GetWindowRect(h, out r);
      if (r.R - r.L < 120 || r.B - r.T < 80) continue;
      if (p.X >= r.L && p.X < r.R && p.Y >= r.T && p.Y < r.B) return Rectangle.FromLTRB(r.L, r.T, r.R, r.B);
    }
    return Rectangle.Empty;
  }
  [DllImport("user32.dll")] static extern IntPtr GetDC(IntPtr h);
  [DllImport("user32.dll")] static extern int ReleaseDC(IntPtr h, IntPtr dc);
  [DllImport("gdi32.dll")] static extern IntPtr CreateCompatibleDC(IntPtr dc);
  [DllImport("gdi32.dll")] static extern bool DeleteDC(IntPtr dc);
  [DllImport("gdi32.dll")] static extern IntPtr SelectObject(IntPtr dc, IntPtr o);
  [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr o);
  [StructLayout(LayoutKind.Sequential)] public struct PT { public int x, y; }
  [StructLayout(LayoutKind.Sequential)] public struct SZ { public int cx, cy; }
  [StructLayout(LayoutKind.Sequential, Pack = 1)] public struct BF { public byte op, flags, alpha, fmt; }
  [StructLayout(LayoutKind.Sequential)] public struct RC { public int L, T, R, B; }
  [DllImport("user32.dll")] static extern bool UpdateLayeredWindow(IntPtr h, IntPtr dst, ref PT pos, ref SZ size, IntPtr src, ref PT srcPos, int key, ref BF bf, int flags);
  public static void Zeige(IntPtr fenster, Bitmap bmp, int x, int y) {
    IntPtr screen = GetDC(IntPtr.Zero); IntPtr mem = CreateCompatibleDC(screen);
    IntPtr hb = bmp.GetHbitmap(Color.FromArgb(0)); IntPtr alt = SelectObject(mem, hb);
    PT pos = new PT(); pos.x = x; pos.y = y; SZ size = new SZ(); size.cx = bmp.Width; size.cy = bmp.Height; PT src = new PT();
    BF bf = new BF(); bf.op = 0; bf.flags = 0; bf.alpha = 255; bf.fmt = 1;
    UpdateLayeredWindow(fenster, screen, ref pos, ref size, mem, ref src, 0, ref bf, 2);
    SelectObject(mem, alt); DeleteObject(hb); DeleteDC(mem); ReleaseDC(IntPtr.Zero, screen);
  }
}

// Durchsichtiges Fenster mit Alpha pro Bildpunkt (wird von Bildschirmaufnahmen mitgefilmt).
public class Ebenenfenster : Form {
  protected bool durchklickbar = true;
  public Ebenenfenster() { FormBorderStyle = FormBorderStyle.None; ShowInTaskbar = false; StartPosition = FormStartPosition.Manual; TopMost = true; }
  protected override bool ShowWithoutActivation { get { return true; } }
  protected override CreateParams CreateParams { get {
    CreateParams cp = base.CreateParams; cp.ExStyle |= 0x80000 | 0x80 | 0x08000000 | 0x8; if (durchklickbar) cp.ExStyle |= 0x20; return cp; } }
  public void Durchklickbar(bool ja) {
    durchklickbar = ja; if (!IsHandleCreated) return;
    int ex = W32.GetWindowLong(Handle, -20); ex = ja ? (ex | 0x20) : (ex & ~0x20); W32.SetWindowLong(Handle, -20, ex); }
  protected void Zeigen(Bitmap b, int x, int y) { if (IsHandleCreated) W32.Zeige(Handle, b, x, y); }
}

// Zensur-Kasten: Bildschirmkoordinaten, An/Aus in Sekunden seit Aufnahmebeginn (Aus = -1: bis zum Ende).
public class Zensur { public Rectangle R; public double An; public double Aus = -1; }
// Anzeige der Zensur-Kästen: eigenes Fenster, das nie gefilmt wird (im Video wird stattdessen verpixelt).
public class Zensuranzeige : Ebenenfenster { public void Bild(Bitmap b, int x, int y) { Zeigen(b, x, y); } }

public class Figur { public int Art; public Color C = Color.FromArgb(255, 255, 122, 26); public List<Point> P = new List<Point>(); }

// Zeichenebene genau über dem Aufnahmebereich: 1 = Stift, 2 = Rahmen, 3 = Pfeil, 4 = Zensieren (Kasten wird nicht
// gemalt, sondern nach dem Stopp im Video verpixelt; sichtbar nur in der nie gefilmten Zensuranzeige).
public class Zeichenebene : Ebenenfenster {
  List<Figur> figuren = new List<Figur>(); Figur aktuell; int modus; Rectangle lage;
  public Color Farbe = Color.FromArgb(255, 255, 122, 26);
  public Zeichenebene() { Cursor = Cursors.Cross; }
  public List<Zensur> Zensuren = new List<Zensur>(); public Zensuranzeige Anzeige; public System.Diagnostics.Stopwatch Uhr; public bool Laeuft;
  double Jetzt() { return (Laeuft && Uhr != null) ? Uhr.Elapsed.TotalSeconds : 0; }
  static Rectangle Kasten(Figur f) { Point a = f.P[0], b = f.P[f.P.Count - 1]; return Rectangle.FromLTRB(Math.Min(a.X, b.X), Math.Min(a.Y, b.Y), Math.Max(a.X, b.X), Math.Max(a.Y, b.Y)); }
  public int ZensurAnzahl { get { int n = 0; foreach (Zensur z in Zensuren) if (z.Aus < 0) n++; return n; } }
  // Aufnahme beginnt: Kästen, die schon stehen, gelten ab Sekunde 0
  public void ZensurStart(System.Diagnostics.Stopwatch u) { Zensuren.RemoveAll(z => z.Aus >= 0); foreach (Zensur z in Zensuren) z.An = 0; Uhr = u; Laeuft = true; }
  // Aufnahme endet: Liste "x;y;b;h;an;aus" je Zeile, danach bleiben nur die noch stehenden Kästen
  public string ZensurStopp() {
    System.Text.StringBuilder sb = new System.Text.StringBuilder();
    foreach (Zensur z in Zensuren) sb.Append(string.Format(System.Globalization.CultureInfo.InvariantCulture, "{0};{1};{2};{3};{4};{5}\n", z.R.X, z.R.Y, z.R.Width, z.R.Height, z.An, z.Aus));
    Laeuft = false; Zensuren.RemoveAll(z => z.Aus >= 0); Malen(); return sb.ToString(); }
  // Rechte Maus im Zensier-Modus: Kasten unter der Maus weg (sonst den zuletzt gezogenen)
  public void ZensurWeg(Point p) {
    Zensur w = null, letzter = null;
    for (int i = Zensuren.Count - 1; i >= 0; i--) { Zensur z = Zensuren[i]; if (z.Aus >= 0) continue; if (letzter == null) letzter = z; if (w == null && z.R.Contains(p)) w = z; }
    if (w == null) w = letzter; if (w == null) return;
    if (Laeuft) w.Aus = Jetzt(); else Zensuren.Remove(w); Malen(); }
  public void ZensurTest() { Zensur z = new Zensur(); z.R = new Rectangle(lage.X + lage.Width / 4, lage.Y + lage.Height * 2 / 5, lage.Width / 2, lage.Height / 6); z.An = Jetzt(); Zensuren.Add(z); Malen(); }
  void ZensurMalen() {
    if (Anzeige == null || !Anzeige.IsHandleCreated) return;
    List<Rectangle> rs = new List<Rectangle>();
    foreach (Zensur z in Zensuren) if (z.Aus < 0) rs.Add(new Rectangle(z.R.X - lage.X, z.R.Y - lage.Y, z.R.Width, z.R.Height));
    if (aktuell != null && aktuell.Art == 4) rs.Add(Kasten(aktuell));
    using (Bitmap b = new Bitmap(lage.Width, lage.Height, PixelFormat.Format32bppArgb))
    using (Graphics g = Graphics.FromImage(b))
    using (HatchBrush hb = new HatchBrush(HatchStyle.WideUpwardDiagonal, Color.FromArgb(120, 255, 255, 255), Color.FromArgb(110, 20, 20, 22)))
    using (Pen pen = new Pen(Color.FromArgb(240, 255, 255, 255), 2))
    using (Font fo = new Font("Segoe UI Semibold", 10f))
    using (SolidBrush weiss = new SolidBrush(Color.White))
    using (SolidBrush grund = new SolidBrush(Color.FromArgb(210, 20, 20, 22))) {
      g.Clear(Color.FromArgb(0, 0, 0, 0)); g.SmoothingMode = SmoothingMode.AntiAlias; pen.DashStyle = DashStyle.Dash;
      foreach (Rectangle r in rs) {
        g.FillRectangle(hb, r); g.DrawRectangle(pen, r);
        string s = "wird verpixelt"; SizeF m = g.MeasureString(s, fo);
        if (r.Width > m.Width + 14 && r.Height > m.Height + 10) { g.FillRectangle(grund, r.X + 5, r.Y + 5, m.Width + 6, m.Height); g.DrawString(s, fo, weiss, r.X + 8, r.Y + 5); }
      }
      Anzeige.Bild(b, lage.X, lage.Y);
    } }
  public int Modus { get { return modus; } set { modus = value; aktuell = null; Durchklickbar(value == 0); Malen(); } }
  public int Anzahl { get { return figuren.Count; } }
  public void Setze(Rectangle r) { lage = r; Bounds = r; Malen(); }
  public void Loeschen() { figuren.Clear(); aktuell = null; Malen(); }
  public void Zurueck() { if (figuren.Count > 0) figuren.RemoveAt(figuren.Count - 1); aktuell = null; Malen(); }
  public void TestFiguren() {
    int w = lage.Width, h = lage.Height;
    Figur p = new Figur(); p.Art = 3; p.P.Add(new Point(w * 15 / 100, h * 80 / 100)); p.P.Add(new Point(w * 45 / 100, h * 58 / 100)); figuren.Add(p);
    Figur r = new Figur(); r.Art = 2; r.P.Add(new Point(w * 55 / 100, h * 12 / 100)); r.P.Add(new Point(w * 90 / 100, h * 30 / 100)); figuren.Add(r);
    Figur s = new Figur(); s.Art = 1; for (int i = 0; i <= 40; i++) s.P.Add(new Point(w * 10 / 100 + i * w * 2 / 100 / 3, h * 45 / 100 + (int)(Math.Sin(i / 4.0) * h * 3 / 100))); figuren.Add(s);
    Malen(); }
  protected override void OnMouseDown(MouseEventArgs e) {
    if (modus == 0) return;
    if (e.Button == MouseButtons.Right) { if (modus == 4) ZensurWeg(new Point(e.X + lage.X, e.Y + lage.Y)); else Zurueck(); return; }
    if (e.Button != MouseButtons.Left) return;
    aktuell = new Figur(); aktuell.Art = modus; aktuell.C = Farbe; aktuell.P.Add(e.Location); aktuell.P.Add(e.Location); figuren.Add(aktuell); Malen(); }
  protected override void OnMouseMove(MouseEventArgs e) {
    if (aktuell == null) return;
    if (aktuell.Art == 1) { Point l = aktuell.P[aktuell.P.Count - 1]; if (Math.Abs(l.X - e.X) + Math.Abs(l.Y - e.Y) < 3) return; aktuell.P.Add(e.Location); }
    else aktuell.P[1] = e.Location;
    Malen(); }
  protected override void OnMouseUp(MouseEventArgs e) {
    if (aktuell == null) return;
    if (aktuell.Art == 4) {
      figuren.Remove(aktuell); Rectangle k = Kasten(aktuell);
      if (k.Width >= 12 && k.Height >= 12) { Zensur z = new Zensur(); z.R = new Rectangle(k.X + lage.X, k.Y + lage.Y, k.Width, k.Height); z.An = Jetzt(); Zensuren.Add(z); }
      aktuell = null; Malen(); return; }
    Point a = aktuell.P[0], b = aktuell.P[aktuell.P.Count - 1];
    if (aktuell.Art != 1 && Math.Abs(a.X - b.X) + Math.Abs(a.Y - b.Y) < 8) figuren.Remove(aktuell);
    aktuell = null; Malen(); }
  static GraphicsPath Rund(Rectangle r, int rad) {
    GraphicsPath gp = new GraphicsPath(); int d = Math.Min(rad * 2, Math.Min(r.Width, r.Height)); if (d < 2) { gp.AddRectangle(r); return gp; }
    gp.AddArc(r.X, r.Y, d, d, 180, 90); gp.AddArc(r.Right - d, r.Y, d, d, 270, 90);
    gp.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90); gp.AddArc(r.X, r.Bottom - d, d, d, 90, 90); gp.CloseFigure(); return gp; }
  void Figur1(Graphics g, Figur f, Color c, float breite, int dx) {
    using (Pen pen = new Pen(c, breite)) {
      pen.StartCap = LineCap.Round; pen.EndCap = LineCap.Round; pen.LineJoin = LineJoin.Round;
      if (f.Art == 1) {
        if (f.P.Count < 2) return; Point[] q = new Point[f.P.Count];
        for (int i = 0; i < q.Length; i++) q[i] = new Point(f.P[i].X + dx, f.P[i].Y + dx);
        g.DrawLines(pen, q);
      } else if (f.Art == 2) {
        Point a = f.P[0], b = f.P[1];
        Rectangle r = Rectangle.FromLTRB(Math.Min(a.X, b.X) + dx, Math.Min(a.Y, b.Y) + dx, Math.Max(a.X, b.X) + dx, Math.Max(a.Y, b.Y) + dx);
        using (GraphicsPath gp = Rund(r, 14)) g.DrawPath(pen, gp);
      } else {
        PointF a = new PointF(f.P[0].X + dx, f.P[0].Y + dx), b = new PointF(f.P[1].X + dx, f.P[1].Y + dx);
        float vx = b.X - a.X, vy = b.Y - a.Y; float len = (float)Math.Sqrt(vx * vx + vy * vy); if (len < 1) return;
        float ux = vx / len, uy = vy / len; float kopf = Math.Min(34f, len * 0.6f), halb = kopf * 0.55f + breite * 0.3f;
        PointF basis = new PointF(b.X - ux * kopf, b.Y - uy * kopf);
        g.DrawLine(pen, a, new PointF(basis.X + ux * 2, basis.Y + uy * 2));
        PointF[] spitze = { new PointF(b.X + ux * breite * 0.3f, b.Y + uy * breite * 0.3f), new PointF(basis.X - uy * halb, basis.Y + ux * halb), new PointF(basis.X + uy * halb, basis.Y - ux * halb) };
        using (SolidBrush br = new SolidBrush(c)) g.FillPolygon(br, spitze);
      }
    } }
  public void Malen() {
    if (!IsHandleCreated || lage.Width < 2 || lage.Height < 2) return;
    using (Bitmap b = new Bitmap(lage.Width, lage.Height, PixelFormat.Format32bppArgb))
    using (Graphics g = Graphics.FromImage(b)) {
      g.Clear(Color.FromArgb(modus > 0 ? 1 : 0, 0, 0, 0));
      g.SmoothingMode = SmoothingMode.AntiAlias;
      foreach (Figur f in figuren) if (f.Art != 4) Figur1(g, f, Color.FromArgb(80, 0, 0, 0), 11, 2);
      foreach (Figur f in figuren) if (f.Art != 4) Figur1(g, f, f.C, 7, 0);
      Zeigen(b, lage.X, lage.Y);
    }
    ZensurMalen(); }
}

// Kreis um den Mauszeiger, Ring bei jedem Klick.
public class Zeigerkreis : Ebenenfenster {
  const int S = 200; Timer uhr = new Timer(); DateTime klick = DateTime.MinValue; bool war;
  public Point FesterPunkt = Point.Empty; public Color Farbe = Color.FromArgb(255, 255, 122, 26);
  public Zeigerkreis() { uhr.Interval = 15; uhr.Tick += delegate { Schritt(); }; }
  public void An() { if (!Visible) Show(); uhr.Start(); Schritt(); }
  public void Aus() { uhr.Stop(); Hide(); }
  public void Klick() { klick = DateTime.Now; }
  void Schritt() {
    bool unten = (W32.GetAsyncKeyState(1) & 0x8000) != 0 || (W32.GetAsyncKeyState(2) & 0x8000) != 0;
    if (unten && !war) klick = DateTime.Now; war = unten;
    Point p = FesterPunkt.IsEmpty ? Cursor.Position : FesterPunkt;
    using (Bitmap b = new Bitmap(S, S, PixelFormat.Format32bppArgb))
    using (Graphics g = Graphics.FromImage(b)) {
      g.Clear(Color.FromArgb(0, 0, 0, 0)); g.SmoothingMode = SmoothingMode.AntiAlias;
      float c = S / 2f, r = 24;
      using (SolidBrush br = new SolidBrush(Color.FromArgb(unten ? 120 : 70, Farbe))) g.FillEllipse(br, c - r, c - r, 2 * r, 2 * r);
      using (Pen pen = new Pen(Color.FromArgb(230, Farbe), 3)) g.DrawEllipse(pen, c - r, c - r, 2 * r, 2 * r);
      double t = (DateTime.Now - klick).TotalSeconds / 0.45;
      if (t >= 0 && t < 1) {
        float rr = r + (float)(62 * t); int a = (int)(255 * (1 - t));
        using (Pen pen = new Pen(Color.FromArgb(a, Farbe), 5)) g.DrawEllipse(pen, c - rr, c - rr, 2 * rr, 2 * rr);
      }
      Zeigen(b, p.X - S / 2, p.Y - S / 2);
    } }
}

// Der orange Rahmen selbst (bei eigener Aufnahme unsichtbar). Ecken und Kanten ziehen = Größe.
public class Rahmenfenster : Form {
  public double Verhaeltnis = 0; public bool Gesperrt = false; public int MinBreite = 120;
  public Color Farbe = Color.FromArgb(255, 255, 122, 26); public Rectangle ZoomRechteck = Rectangle.Empty;
  public Rectangle KameraRechteck = Rectangle.Empty; public string Schild = "";
  public const int Rand = 3;
  public Rahmenfenster() {
    FormBorderStyle = FormBorderStyle.None; ShowInTaskbar = false; TopMost = true; StartPosition = FormStartPosition.Manual;
    BackColor = Color.Magenta; TransparencyKey = Color.Magenta; DoubleBuffered = true;
    // Gegen orange Schlieren: bei jeder Größenänderung die ganze Fläche neu malen, nicht nur den neuen Streifen.
    SetStyle(ControlStyles.ResizeRedraw | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint, true); }
  protected override bool ShowWithoutActivation { get { return true; } }
  // 0x1|0x2 = CS_VREDRAW|CS_HREDRAW: Windows kopiert beim Ziehen keine alten Bildreste mehr.
  protected override CreateParams CreateParams { get { CreateParams cp = base.CreateParams; cp.ExStyle |= 0x80 | 0x08000000; cp.ClassStyle |= 0x1 | 0x2; return cp; } }
  protected override void OnResize(EventArgs e) { base.OnResize(e); Invalidate(); }
  protected override void OnPaint(PaintEventArgs e) {
    Graphics g = e.Graphics; int w = ClientSize.Width, h = ClientSize.Height;
    g.Clear(Color.Magenta);
    // Seit 2026-11-30 feiner: 2 px Linie mit dunkler Innenkante (hebt sich auch vor weißen Seiten ab),
    // schlanke Eckwinkel als Anfasser, kurze Griffe in der Kantenmitte. Ohne Kantenglättung, sonst rosa Säume (Farbschlüssel).
    using (SolidBrush br = new SolidBrush(Farbe)) using (SolidBrush dk = new SolidBrush(Color.FromArgb(255, 28, 28, 32))) {
      int L = 2;
      g.FillRectangle(dk, L, L, w - 2 * L, 1); g.FillRectangle(dk, L, h - L - 1, w - 2 * L, 1);
      g.FillRectangle(dk, L, L, 1, h - 2 * L); g.FillRectangle(dk, w - L - 1, L, 1, h - 2 * L);
      g.FillRectangle(br, 0, 0, w, L); g.FillRectangle(br, 0, h - L, w, L);
      g.FillRectangle(br, 0, 0, L, h); g.FillRectangle(br, w - L, 0, L, h);
      int s = Math.Min(30, Math.Min(w, h) / 5), d = 5;
      g.FillRectangle(br, 0, 0, s, d); g.FillRectangle(br, 0, 0, d, s);
      g.FillRectangle(br, w - s, 0, s, d); g.FillRectangle(br, w - d, 0, d, s);
      g.FillRectangle(br, 0, h - d, s, d); g.FillRectangle(br, 0, h - s, d, s);
      g.FillRectangle(br, w - s, h - d, s, d); g.FillRectangle(br, w - d, h - s, d, s);
      if (!Gesperrt) {
        int m = 12, t = 4;
        g.FillRectangle(br, w / 2 - m, 0, 2 * m, t); g.FillRectangle(br, w / 2 - m, h - t, 2 * m, t);
        g.FillRectangle(br, 0, h / 2 - m, t, 2 * m); g.FillRectangle(br, w - t, h / 2 - m, t, 2 * m);
      }
    }
    // Schild oben links: Format fett, dahinter Videogröße und Schärfe in Grau (nur wenn nicht aufgenommen wird)
    if (!Gesperrt && Schild.Length > 0 && w > 160 && h > 60) {
      g.TextRenderingHint = System.Drawing.Text.TextRenderingHint.ClearTypeGridFit;
      string vorn = Schild, hinten = ""; int k = Schild.IndexOf("  ·  ");
      if (k > 0) { vorn = Schild.Substring(0, k); hinten = Schild.Substring(k); }
      using (Font f1 = new Font("Segoe UI Semibold", 9.5f)) using (Font f2 = new Font("Segoe UI", 9.5f)) {
        SizeF a = g.MeasureString(vorn, f1), b = g.MeasureString(hinten, f2);
        int bw = (int)(a.Width + b.Width) + 16, bh = (int)a.Height + 8;
        if (bw > w - 28) { hinten = ""; bw = (int)a.Width + 16; }
        Rectangle r = new Rectangle(12, 12, bw, bh);
        using (SolidBrush hb = new SolidBrush(Color.FromArgb(255, 22, 22, 26))) g.FillRectangle(hb, r);
        using (SolidBrush ob = new SolidBrush(Farbe)) g.FillRectangle(ob, r.X, r.Y, 3, r.Height);
        using (SolidBrush tb = new SolidBrush(Color.FromArgb(255, 244, 244, 248))) g.DrawString(vorn, f1, tb, r.X + 9, r.Y + 4);
        if (hinten.Length > 0) using (SolidBrush gb = new SolidBrush(Color.FromArgb(255, 160, 160, 168))) g.DrawString(hinten, f2, gb, r.X + 9 + a.Width - 4, r.Y + 4);
      }
    }
    if (!ZoomRechteck.IsEmpty) using (Pen p = new Pen(Farbe, 3)) { p.DashStyle = DashStyle.Dash; g.DrawRectangle(p, ZoomRechteck); }
    if (!KameraRechteck.IsEmpty) {
      using (Pen p = new Pen(Farbe, 2)) { p.DashStyle = DashStyle.Dot; g.DrawRectangle(p, KameraRechteck); }
      using (Font f = new Font("Segoe UI", 10, FontStyle.Bold)) using (SolidBrush br = new SolidBrush(Farbe))
        g.DrawString("Kamera", f, br, KameraRechteck.X + 8, KameraRechteck.Y + 6);
    }
  }
  protected override void WndProc(ref Message m) {
    if (m.Msg == 0x84) {
      if (Gesperrt) { m.Result = IntPtr.Zero; return; }
      long lp = m.LParam.ToInt64(); int sx = (short)(lp & 0xFFFF), sy = (short)((lp >> 16) & 0xFFFF);
      Point p = PointToClient(new Point(sx, sy)); int w = ClientSize.Width, h = ClientSize.Height; int b = 18, c = 30;
      bool l = p.X < b, r = p.X >= w - b, t = p.Y < b, u = p.Y >= h - b;
      bool lc = p.X < c, rc = p.X >= w - c, tc = p.Y < c, uc = p.Y >= h - c;
      int ht = 0;
      if ((t && lc) || (l && tc)) ht = 13; else if ((t && rc) || (r && tc)) ht = 14;
      else if ((u && lc) || (l && uc)) ht = 16; else if ((u && rc) || (r && uc)) ht = 17;
      else if (l) ht = 10; else if (r) ht = 11; else if (t) ht = 12; else if (u) ht = 15;
      m.Result = (IntPtr)ht; return;
    }
    if (m.Msg == 0x214) {
      W32.RC rc = (W32.RC)Marshal.PtrToStructure(m.LParam, typeof(W32.RC));
      int edge = m.WParam.ToInt32(); int w = rc.R - rc.L, h = rc.B - rc.T;
      if (Verhaeltnis > 0) { if (edge == 3 || edge == 6) w = (int)Math.Round(h * Verhaeltnis); else h = (int)Math.Round(w / Verhaeltnis); }
      if (w < MinBreite) { w = MinBreite; if (Verhaeltnis > 0) h = (int)Math.Round(w / Verhaeltnis); }
      if (h < 80) { h = 80; if (Verhaeltnis > 0) w = (int)Math.Round(h * Verhaeltnis); }
      w &= ~1; h &= ~1;
      if (edge == 1 || edge == 4 || edge == 7) rc.L = rc.R - w; else rc.R = rc.L + w;
      if (edge == 3 || edge == 4 || edge == 5) rc.T = rc.B - h; else rc.B = rc.T + h;
      Marshal.StructureToPtr(rc, m.LParam, false); m.Result = (IntPtr)1; return;
    }
    base.WndProc(ref m);
  }
}

// Zeile der Bedienleiste: Symbol links, Beschriftung, rechts Wert und Tastenkürzel. Aktiv = orange hinterlegt.
// Art: 0 normal, 1 Aufnehmen (roter Punkt), 2 Stopp (rotes Quadrat), 3 Kopfzeile mit Griff (Punkte zum Ziehen),
// 4 Abschnitts-Überschrift (nicht klickbar), 5 Schalter (Apple-Kippschalter rechts), 6 Format-Symbol (Seitenverhältnis Form).
public class Symbolknopf : Control {
  public string Glyph = "", Beschriftung = "", Wert = "", Taste = ""; public bool An = false, Punkt = false, TasteFrei = true, Pfeil = false;
  public int Art = 0; public float Form = 0; bool hover = false, gedrueckt = false; public Color Tupfer = Color.Empty; public bool Palette = false;
  public Color WertFarbe = Color.Empty;
  public static Color Grund = Color.FromArgb(255, 28, 28, 32);
  public Color Akzent = Color.FromArgb(255, 255, 122, 26);
  static Font fIcon, fText, fZeile, fKlein, fKopf, fGross, fPfeil;
  public Symbolknopf() {
    SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.ResizeRedraw | ControlStyles.SupportsTransparentBackColor, true);
    SetStyle(ControlStyles.Selectable, false); Cursor = Cursors.Hand; TabStop = false; Size = new Size(34, 34);
    if (fIcon == null) {
      try { fIcon = new Font("Segoe Fluent Icons", 12f); } catch { fIcon = new Font("Segoe MDL2 Assets", 12f); }
      if (fIcon.Name != "Segoe Fluent Icons") fIcon = new Font("Segoe MDL2 Assets", 12f);
      fText = new Font("Segoe UI Semibold", 9.5f); fZeile = new Font("Segoe UI", 10f); fKlein = new Font("Segoe UI", 8.5f);
      fKopf = new Font("Segoe UI Semibold", 8f); fGross = new Font("Segoe UI Semibold", 11.5f);
    }
  }
  public void Setze(bool an) { An = an; Invalidate(); }
  protected override void OnMouseEnter(EventArgs e) { hover = true; Invalidate(); base.OnMouseEnter(e); }
  protected override void OnMouseLeave(EventArgs e) { hover = false; gedrueckt = false; Invalidate(); base.OnMouseLeave(e); }
  protected override void OnMouseDown(MouseEventArgs e) { gedrueckt = true; Invalidate(); base.OnMouseDown(e); }
  protected override void OnMouseUp(MouseEventArgs e) { gedrueckt = false; Invalidate(); base.OnMouseUp(e); }
  protected override void OnClick(EventArgs e) { if (Art != 4) base.OnClick(e); }
  protected override void OnEnabledChanged(EventArgs e) { Invalidate(); base.OnEnabledChanged(e); }
  protected override void OnTextChanged(EventArgs e) { Invalidate(); base.OnTextChanged(e); }
  public static GraphicsPath Rund(RectangleF r, float rad) {
    GraphicsPath p = new GraphicsPath(); float d = rad * 2;
    p.AddArc(r.X, r.Y, d, d, 180, 90); p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
    p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90); p.AddArc(r.X, r.Bottom - d, d, d, 90, 90); p.CloseFigure(); return p;
  }
  static void Mitte(Graphics g, string s, Font f, Color c, RectangleF r, StringAlignment h) {
    using (StringFormat sf = new StringFormat()) using (SolidBrush b = new SolidBrush(c)) {
      sf.Alignment = h; sf.LineAlignment = StringAlignment.Center; sf.Trimming = StringTrimming.EllipsisCharacter; sf.FormatFlags = StringFormatFlags.NoWrap;
      g.DrawString(s, f, b, r, sf);
    }
  }
  void Zeile(Graphics g) {
    // breite Zeile mit Beschriftung: [Symbol] Beschriftung ........ Wert [Taste]
    bool kopf = Art == 3, ueber = Art == 4;
    Color hell = Enabled ? Color.FromArgb(255, 238, 238, 242) : Color.FromArgb(255, 110, 110, 116);
    Color matt = Enabled ? Color.FromArgb(255, 158, 158, 166) : Color.FromArgb(255, 96, 96, 102);
    if (ueber) { Mitte(g, Beschriftung.ToUpper(), fKopf, Color.FromArgb(255, 140, 140, 148), new RectangleF(12, 2, Width - 16, Height - 2), StringAlignment.Near); return; }
    RectangleF r = new RectangleF(4, 1, Width - 8, Height - 2);
    bool rec = Art == 1 || Art == 2;
    if (rec) {
      // Aufnehmen: kräftige Fläche, rot getönt bei laufender Aufnahme
      Color f = Art == 2 ? Color.FromArgb(hover ? 120 : 92, 255, 59, 48) : Color.FromArgb(hover ? 70 : 44, 255, 255, 255);
      if (gedrueckt) f = Color.FromArgb(f.A + 30 > 255 ? 255 : f.A + 30, f.R, f.G, f.B);
      using (GraphicsPath p = Rund(r, 10)) using (SolidBrush b = new SolidBrush(f)) g.FillPath(b, p);
      using (GraphicsPath p = Rund(r, 10)) using (Pen pn = new Pen(Color.FromArgb(60, 255, 255, 255), 1f)) g.DrawPath(pn, p);
    } else if (An && Art != 5 && !Pfeil) {
      using (GraphicsPath p = Rund(r, 8)) using (SolidBrush b = new SolidBrush(Color.FromArgb(hover ? 110 : 84, 255, 122, 26))) g.FillPath(b, p);
      using (SolidBrush b = new SolidBrush(Akzent)) g.FillRectangle(b, 4, Height / 2f - 8, 3, 16);
    } else if ((hover || gedrueckt) && Enabled && !kopf) {
      using (GraphicsPath p = Rund(r, 8)) using (SolidBrush b = new SolidBrush(Color.FromArgb(gedrueckt ? 56 : 34, 255, 255, 255))) g.FillPath(b, p);
    }
    float ix = 26, cy = Height / 2f; float tx = 46;
    Color rot = Enabled ? Color.FromArgb(255, 255, 69, 58) : Color.FromArgb(255, 110, 60, 56);
    if (kopf) {
      using (SolidBrush b = new SolidBrush(Color.FromArgb(255, 120, 120, 128)))
        for (int i = 0; i < 3; i++) for (int k = 0; k < 2; k++) g.FillEllipse(b, 15 + k * 6, cy - 7 + i * 6, 3.4f, 3.4f);
      Mitte(g, Beschriftung, fText, hell, new RectangleF(36, 0, Width - 40, Height), StringAlignment.Near);
      return;
    } else if (Art == 1) {
      using (Pen pn = new Pen(Color.FromArgb(255, 220, 220, 226), 1.6f)) g.DrawEllipse(pn, ix - 10, cy - 10, 20, 20);
      using (SolidBrush b = new SolidBrush(rot)) g.FillEllipse(b, ix - 7, cy - 7, 14, 14);
    } else if (Art == 2) {
      using (GraphicsPath p = Rund(new RectangleF(ix - 7, cy - 7, 14, 14), 3)) using (SolidBrush b = new SolidBrush(Color.White)) g.FillPath(b, p);
    } else if (Art == 6) {
      // kleines Bild des Seitenverhältnisses (Form = Breite/Höhe, 0 = frei gestrichelt)
      float bw, bh; if (Form <= 0) { bw = 18; bh = 14; } else if (Form < 1) { bh = 18; bw = 18 * Form; } else { bw = 20; bh = 20 / Form; }
      using (Pen pn = new Pen(An ? Akzent : hell, 1.8f)) { if (Form <= 0) pn.DashStyle = DashStyle.Dash; g.DrawRectangle(pn, ix - bw / 2, cy - bh / 2, bw, bh); }
    } else if (Glyph.Length > 0) {
      Mitte(g, Glyph, fIcon, An ? Akzent : hell, new RectangleF(ix - 14, 1, 28, Height), StringAlignment.Center);
    }
    // rechts: Kippschalter, Tastenkürzel, Wert
    float rechts = Width - 10;
    if (Art == 5) {
      RectangleF s = new RectangleF(rechts - 34, cy - 10, 34, 20);
      using (GraphicsPath p = Rund(s, 10)) using (SolidBrush b = new SolidBrush(An ? Akzent : Color.FromArgb(255, 72, 72, 78))) g.FillPath(b, p);
      using (SolidBrush b = new SolidBrush(Color.White)) g.FillEllipse(b, An ? s.Right - 18 : s.X + 2, s.Y + 2, 16, 16);
      rechts -= 44;
    }
    if (Pfeil) { if (fPfeil == null) fPfeil = new Font(fIcon.FontFamily, 8f); Mitte(g, "", fPfeil, matt, new RectangleF(rechts - 14, 0, 14, Height), StringAlignment.Center); rechts -= 18; }
    if (Taste.Length > 0) {
      string t = TasteFrei ? Taste : Taste + " belegt";
      SizeF ts = g.MeasureString(t, fKlein);
      RectangleF c = new RectangleF(rechts - ts.Width - 8, cy - 10, ts.Width + 8, 20);
      using (GraphicsPath p = Rund(c, 5)) {
        using (SolidBrush b = new SolidBrush(Color.FromArgb(TasteFrei ? 34 : 60, TasteFrei ? 255 : 255, TasteFrei ? 255 : 69, TasteFrei ? 255 : 58))) g.FillPath(b, p);
        using (Pen pn = new Pen(Color.FromArgb(60, 255, 255, 255), 1f)) g.DrawPath(pn, p);
      }
      Mitte(g, t, fKlein, TasteFrei ? Color.FromArgb(255, 214, 214, 220) : Color.FromArgb(255, 255, 140, 130), c, StringAlignment.Center);
      rechts = c.X - 8;
    }
    Font fb = rec ? fGross : fZeile;
    string links = Text.Length > 0 ? Text : (Art == 2 ? "Stopp" : Beschriftung);
    SizeF bs = g.MeasureString(links, fb);
    Mitte(g, links, fb, An ? Color.White : hell, new RectangleF(tx, 0, Math.Max(10, rechts - tx), Height), StringAlignment.Near);
    if (Wert.Length > 0) {
      float wx = tx + bs.Width + 6;
      if (rechts - wx > 12) Mitte(g, Wert, rec ? fGross : fKlein, WertFarbe.IsEmpty ? matt : WertFarbe, new RectangleF(wx, rec ? 0 : 1, rechts - wx, Height), StringAlignment.Far);
    }
    if (Punkt) using (SolidBrush b = new SolidBrush(Akzent)) g.FillEllipse(b, ix + 7, cy - 11, 6, 6);
  }
  protected override void OnPaint(PaintEventArgs e) {
    Graphics g = e.Graphics; g.SmoothingMode = SmoothingMode.AntiAlias;
    g.TextRenderingHint = System.Drawing.Text.TextRenderingHint.ClearTypeGridFit;
    g.Clear(Grund);
    if ((Beschriftung.Length > 0 || Art >= 3) && Art != 7) { Zeile(g); return; }
    RectangleF r = new RectangleF(1.5f, 1.5f, Width - 3, Height - 3);
    if (Art == 7) {
      // Farbtupfer: gefüllter Kreis, gewählte Farbe mit weißem Ring, Hover hellt die Fläche auf
      float d = Math.Min(Width, Height) - 14, tx = (Width - d) / 2f, ty = (Height - d) / 2f;
      if (hover || gedrueckt) using (GraphicsPath p = Rund(r, 8)) using (SolidBrush b = new SolidBrush(Color.FromArgb(gedrueckt ? 56 : 34, 255, 255, 255))) g.FillPath(b, p);
      if (Palette) {
        // Farbrad: bunte Segmente, in der Mitte die eigene Farbe (falls gewählt)
        Color[] rad = { Color.FromArgb(255, 255, 59, 48), Color.FromArgb(255, 255, 204, 0), Color.FromArgb(255, 52, 199, 89),
                        Color.FromArgb(255, 0, 199, 190), Color.FromArgb(255, 10, 132, 255), Color.FromArgb(255, 175, 82, 222) };
        for (int i = 0; i < rad.Length; i++) using (SolidBrush b = new SolidBrush(rad[i])) g.FillPie(b, tx, ty, d, d, i * 60 - 90, 60);
        float m = d * 0.42f;
        using (SolidBrush b = new SolidBrush(Tupfer.IsEmpty ? Grund : Tupfer)) g.FillEllipse(b, tx + (d - m) / 2, ty + (d - m) / 2, m, m);
      } else using (SolidBrush b = new SolidBrush(Tupfer)) g.FillEllipse(b, tx, ty, d, d);
      using (Pen pn = new Pen(Color.FromArgb(70, 0, 0, 0), 1f)) g.DrawEllipse(pn, tx, ty, d, d);
      if (An) using (Pen pn = new Pen(Color.White, 2f)) g.DrawEllipse(pn, tx - 4, ty - 4, d + 8, d + 8);
      return;
    }
    Color vorne = Enabled ? Color.FromArgb(255, 236, 236, 240) : Color.FromArgb(255, 92, 92, 98);
    if (An) { using (GraphicsPath p = Rund(r, 8)) using (SolidBrush b = new SolidBrush(Color.FromArgb(110, 255, 122, 26))) g.FillPath(b, p); vorne = Color.White; }
    else if ((hover || gedrueckt) && Enabled) { using (GraphicsPath p = Rund(r, 8)) using (SolidBrush b = new SolidBrush(Color.FromArgb(gedrueckt ? 56 : 34, 255, 255, 255))) g.FillPath(b, p); }
    float cx = Width / 2f, cy = Height / 2f;
    Color rot = Enabled ? Color.FromArgb(255, 255, 59, 48) : Color.FromArgb(255, 110, 60, 56);
    if (Art == 1) {
      using (Pen pn = new Pen(Color.FromArgb(255, 200, 200, 205), 1.6f)) g.DrawEllipse(pn, cx - 10, cy - 10, 20, 20);
      using (SolidBrush b = new SolidBrush(rot)) g.FillEllipse(b, cx - 7, cy - 7, 14, 14);
    } else if (Art == 2) {
      using (GraphicsPath p = Rund(new RectangleF(cx - 7, cy - 7, 14, 14), 3)) using (SolidBrush b = new SolidBrush(rot)) g.FillPath(b, p);
    } else if (Art == 3) {
      using (SolidBrush b = new SolidBrush(Color.FromArgb(255, 120, 120, 126)))
        for (int i = 0; i < 3; i++) for (int k = 0; k < 2; k++) g.FillEllipse(b, cx - 4.5f + k * 6, cy - 8 + i * 6, 3.4f, 3.4f);
    } else {
      string s = Text.Length > 0 ? Text : Glyph; Font f = Text.Length > 0 ? fText : fIcon;
      using (StringFormat sf = new StringFormat()) using (SolidBrush b = new SolidBrush(vorne)) {
        sf.Alignment = StringAlignment.Center; sf.LineAlignment = StringAlignment.Center;
        g.DrawString(s, f, b, new RectangleF(0, Text.Length > 0 ? 0 : 1, Width, Height), sf);
      }
    }
    if (Punkt) using (SolidBrush b = new SolidBrush(Akzent)) g.FillEllipse(b, Width - 10, 5, 6, 6);
  }
}

// Schwebende Leiste und Hinweis-Kapsel: dunkel, runde Ecken (Windows 11), Schatten.
public class Kapselfenster : Form {
  public bool Aktivierbar = true;
  public Kapselfenster() { FormBorderStyle = FormBorderStyle.None; StartPosition = FormStartPosition.Manual; TopMost = true; BackColor = Color.FromArgb(255, 30, 30, 33); DoubleBuffered = true; }
  protected override bool ShowWithoutActivation { get { return !Aktivierbar; } }
  protected override CreateParams CreateParams { get { CreateParams cp = base.CreateParams; cp.ClassStyle |= 0x20000; if (!Aktivierbar) cp.ExStyle |= 0x80 | 0x08000000; return cp; } }
  // Echtes Milchglas (DWM Acrylic) geht mit WinForms nicht: GDI malt ohne Alphakanal, das Fenster wurde ganz durchsichtig
  // (getestet 2026-11-30). Darum fester dunkler Grafit-Ton wie ein macOS-HUD, Kante und Schatten macht Windows 11.
  protected override void OnHandleCreated(EventArgs e) { base.OnHandleCreated(e); W32.Rund(Handle); }
  protected override void OnPaintBackground(PaintEventArgs e) { e.Graphics.Clear(Symbolknopf.Grund); }
}
public class Hinweisfenster : Kapselfenster {
  string text = ""; Color farbe = Color.White; Font f = new Font("Segoe UI", 9.5f);
  public Hinweisfenster() { Aktivierbar = false; ShowInTaskbar = false; }
  public Size Setze(string t, Color c) {
    text = t; farbe = c;
    using (Graphics g = CreateGraphics()) { SizeF s = g.MeasureString(t, f, 520); Size = new Size((int)s.Width + 28, (int)s.Height + 14); }
    Invalidate(); return Size;
  }
  protected override void OnPaint(PaintEventArgs e) {
    e.Graphics.TextRenderingHint = System.Drawing.Text.TextRenderingHint.AntiAliasGridFit;
    using (SolidBrush b = new SolidBrush(farbe)) e.Graphics.DrawString(text, f, b, new RectangleF(14, 7, Width - 24, Height - 10));
  }
}

// Große Zahl 3-2-1 vor der Aufnahme (durchklickbar, nie im Video).
public class Zahlfenster : Ebenenfenster {
  public void Zahl(string z, int cx, int cy) {
    int S = 190;
    using (Bitmap b = new Bitmap(S, S, PixelFormat.Format32bppArgb)) using (Graphics g = Graphics.FromImage(b)) {
      g.SmoothingMode = SmoothingMode.AntiAlias; g.TextRenderingHint = System.Drawing.Text.TextRenderingHint.AntiAlias;
      using (SolidBrush k = new SolidBrush(Color.FromArgb(190, 18, 18, 20))) g.FillEllipse(k, 2, 2, S - 4, S - 4);
      using (Font f = new Font("Segoe UI Semibold", 72f, FontStyle.Regular, GraphicsUnit.Pixel))
      using (StringFormat sf = new StringFormat()) using (SolidBrush w = new SolidBrush(Color.White)) {
        sf.Alignment = StringAlignment.Center; sf.LineAlignment = StringAlignment.Center;
        g.DrawString(z, f, w, new RectangleF(0, 4, S, S), sf);
      }
      Zeigen(b, cx - S / 2, cy - S / 2);
    }
  }
}

// Abdunklung außerhalb des Rahmens: vier halbdurchsichtige, durchklickbare Streifen.
public class Schattenstreifen : Form {
  public Schattenstreifen() { FormBorderStyle = FormBorderStyle.None; ShowInTaskbar = false; StartPosition = FormStartPosition.Manual; TopMost = true; BackColor = Color.Black; Opacity = 0.32; }
  protected override bool ShowWithoutActivation { get { return true; } }
  protected override CreateParams CreateParams { get { CreateParams cp = base.CreateParams; cp.ExStyle |= 0x80000 | 0x20 | 0x80 | 0x08000000; return cp; } }
}

// Dunkles Menü hinter dem Zahnrad
public class DunkleFarben : ProfessionalColorTable {
  static Color G = Color.FromArgb(255, 34, 34, 37), H = Color.FromArgb(255, 58, 58, 63), L = Color.FromArgb(255, 70, 70, 76);
  public override Color ToolStripDropDownBackground { get { return G; } }
  public override Color ImageMarginGradientBegin { get { return G; } }
  public override Color ImageMarginGradientMiddle { get { return G; } }
  public override Color ImageMarginGradientEnd { get { return G; } }
  public override Color MenuBorder { get { return L; } }
  public override Color MenuItemBorder { get { return H; } }
  public override Color MenuItemSelected { get { return H; } }
  public override Color MenuItemSelectedGradientBegin { get { return H; } }
  public override Color MenuItemSelectedGradientEnd { get { return H; } }
  public override Color SeparatorDark { get { return L; } }
  public override Color SeparatorLight { get { return G; } }
  public override Color CheckBackground { get { return Color.FromArgb(255, 74, 44, 22); } }
  public override Color CheckSelectedBackground { get { return Color.FromArgb(255, 90, 54, 26); } }
  public override Color CheckPressedBackground { get { return Color.FromArgb(255, 90, 54, 26); } }
}
public class DunklerMaler : ToolStripProfessionalRenderer {
  public DunklerMaler() : base(new DunkleFarben()) { RoundedEdges = false; }
  protected override void OnRenderArrow(ToolStripArrowRenderEventArgs e) { e.ArrowColor = Color.FromArgb(255, 200, 200, 205); base.OnRenderArrow(e); }
  protected override void OnRenderItemText(ToolStripItemTextRenderEventArgs e) { e.TextColor = e.Item.Enabled ? Color.FromArgb(255, 236, 236, 240) : Color.FromArgb(255, 120, 120, 126); base.OnRenderItemText(e); }
  protected override void OnRenderItemCheck(ToolStripItemImageRenderEventArgs e) {
    Rectangle r = e.ImageRectangle; e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
    using (Pen p = new Pen(Color.FromArgb(255, 255, 122, 26), 2f)) e.Graphics.DrawLines(p, new PointF[] {
      new PointF(r.X + r.Width * 0.18f, r.Y + r.Height * 0.52f), new PointF(r.X + r.Width * 0.42f, r.Y + r.Height * 0.76f), new PointF(r.X + r.Width * 0.84f, r.Y + r.Height * 0.26f) });
  }
}

// PC-Ton: nimmt auf, was aus den Lautsprechern kommt (WASAPI-Loopback), und schreibt eine WAV-Datei.
// Bei Stille liefert Windows keine Pakete; dann wird mit Stille aufgefüllt, damit die Zeit zum Video passt.
[ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class MMDeviceEnumeratorCo {}
[ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IMMDeviceEnumerator { int EnumAudioEndpoints(int flow, int mask, out IntPtr d); int GetDefaultAudioEndpoint(int flow, int role, out IMMDevice d); }
[ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IMMDevice { int Activate(ref Guid iid, int ctx, IntPtr p, [MarshalAs(UnmanagedType.IUnknown)] out object o); }
[ComImport, Guid("1CB9AD4C-DBFA-4c32-B178-C2F568A703B2"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IAudioClient {
  int Initialize(int mode, int flags, long dauer, long periode, IntPtr fmt, IntPtr sitzung);
  int GetBufferSize(out uint n); int GetStreamLatency(out long l); int GetCurrentPadding(out uint p);
  int IsFormatSupported(int m, IntPtr f, out IntPtr c); int GetMixFormat(out IntPtr f);
  int GetDevicePeriod(out long d, out long m); int Start(); int Stop(); int Reset(); int SetEventHandle(IntPtr h);
  int GetService(ref Guid iid, [MarshalAs(UnmanagedType.IUnknown)] out object o);
}
[ComImport, Guid("C8ADBD64-E71E-48a0-A4DE-185C395CD317"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IAudioCaptureClient {
  int GetBuffer(out IntPtr data, out uint frames, out uint flags, out long pos, out long qpc);
  int ReleaseBuffer(uint frames); int GetNextPacketSize(out uint n);
}
public class PcTon {
  System.Threading.Thread th; volatile bool laeuft; string pfad; System.Diagnostics.Stopwatch uhr;
  public string Fehler = ""; public double StartSek = -1; public long Bilder = 0; public volatile bool Bereit = false;
  public void Start(string datei, System.Diagnostics.Stopwatch sw) {
    pfad = datei; uhr = sw; laeuft = true; Fehler = ""; StartSek = -1; Bilder = 0; Bereit = false;
    th = new System.Threading.Thread(Lauf); th.IsBackground = true; th.Start();
  }
  public void Stopp() { laeuft = false; if (th != null) th.Join(4000); }
  void Lauf() {
    System.IO.FileStream fs = null;
    try {
      IMMDeviceEnumerator en = (IMMDeviceEnumerator)new MMDeviceEnumeratorCo(); IMMDevice dev;
      Marshal.ThrowExceptionForHR(en.GetDefaultAudioEndpoint(0, 0, out dev));
      Guid iidClient = new Guid("1CB9AD4C-DBFA-4c32-B178-C2F568A703B2"); object o;
      Marshal.ThrowExceptionForHR(dev.Activate(ref iidClient, 23, IntPtr.Zero, out o)); IAudioClient ac = (IAudioClient)o;
      IntPtr fmt; Marshal.ThrowExceptionForHR(ac.GetMixFormat(out fmt));
      short kanaele = Marshal.ReadInt16(fmt, 2); int rate = Marshal.ReadInt32(fmt, 4); short block = Marshal.ReadInt16(fmt, 12);
      short cb = Marshal.ReadInt16(fmt, 16); int fmtLen = 18 + cb; byte[] fmtBytes = new byte[fmtLen]; Marshal.Copy(fmt, fmtBytes, 0, fmtLen);
      Marshal.ThrowExceptionForHR(ac.Initialize(0, 0x20000, 10000000, 0, fmt, IntPtr.Zero));
      Guid iidCap = new Guid("C8ADBD64-E71E-48a0-A4DE-185C395CD317"); object o2;
      Marshal.ThrowExceptionForHR(ac.GetService(ref iidCap, out o2)); IAudioCaptureClient cc = (IAudioCaptureClient)o2;
      fs = new System.IO.FileStream(pfad, System.IO.FileMode.Create);
      System.IO.BinaryWriter bw = new System.IO.BinaryWriter(fs);
      bw.Write(new char[] { 'R', 'I', 'F', 'F' }); bw.Write(0); bw.Write(new char[] { 'W', 'A', 'V', 'E' });
      bw.Write(new char[] { 'f', 'm', 't', ' ' }); bw.Write(fmtLen); bw.Write(fmtBytes);
      bw.Write(new char[] { 'd', 'a', 't', 'a' }); long datenPos = fs.Position; bw.Write(0);
      Marshal.ThrowExceptionForHR(ac.Start());
      StartSek = uhr.Elapsed.TotalSeconds; Bereit = true;
      byte[] puffer = new byte[block * rate]; byte[] stille = new byte[block * rate / 10];
      while (laeuft) {
        uint n; cc.GetNextPacketSize(out n);
        if (n == 0) {
          // keine Pakete: nach 100 ms Lücke mit Stille bis kurz vor jetzt auffüllen
          long soll = (long)((uhr.Elapsed.TotalSeconds - StartSek) * rate) - rate / 50;
          while (soll - Bilder > rate / 10) { bw.Write(stille); Bilder += stille.Length / block; }
          System.Threading.Thread.Sleep(5); continue;
        }
        while (n > 0) {
          IntPtr data; uint frames, flags; long pos, qpc;
          if (cc.GetBuffer(out data, out frames, out flags, out pos, out qpc) != 0) break;
          int bytes = (int)frames * block; if (bytes > puffer.Length) puffer = new byte[bytes];
          if ((flags & 2) != 0) Array.Clear(puffer, 0, bytes); else Marshal.Copy(data, puffer, 0, bytes);
          bw.Write(puffer, 0, bytes); Bilder += frames;
          cc.ReleaseBuffer(frames); cc.GetNextPacketSize(out n);
        }
      }
      ac.Stop();
      bw.Flush(); long ende = fs.Position;
      fs.Position = 4; bw.Write((int)(ende - 8)); fs.Position = datenPos; bw.Write((int)(ende - datenPos - 4)); bw.Flush();
    } catch (Exception e) { Fehler = e.Message; }
    finally { if (fs != null) fs.Dispose(); Bereit = true; }
  }
}

// Tastenkürzel, die überall gelten (auch wenn ein anderes Programm vorne ist).
// Zeitleiste der Vorschau-Karte: zwei Griffe (Anfang, Ende) und die weiße Abspielposition.
public class Schnittleiste : Control {
  public double Dauer = 1, A = 0, B = 1, Pos = 0; public Color Farbe = Color.FromArgb(255, 255, 122, 26);
  public int Zuletzt; public event EventHandler Geaendert; int ziehen; const int R = 10;
  public Schnittleiste() { SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true); Cursor = Cursors.Hand; }
  float X(double t) { return R + (float)((Width - 2 * R) * (Dauer > 0 ? Math.Max(0, Math.Min(Dauer, t)) / Dauer : 0)); }
  double T(int x) { double v = (x - R) / (double)Math.Max(1, Width - 2 * R) * Dauer; return Math.Max(0, Math.Min(Dauer, v)); }
  public double Luecke { get { return Math.Min(0.3, Dauer / 4); } }
  protected override void OnPaint(PaintEventArgs e) {
    Graphics g = e.Graphics; g.SmoothingMode = SmoothingMode.AntiAlias; g.Clear(BackColor);
    float m = Height / 2f, xa = X(A), xb = X(B), xp = X(Pos);
    using (SolidBrush b = new SolidBrush(Color.FromArgb(255, 62, 62, 68))) g.FillRectangle(b, R, m - 4, Width - 2 * R, 8);
    using (SolidBrush b = new SolidBrush(Color.FromArgb(170, Farbe))) g.FillRectangle(b, xa, m - 4, Math.Max(1, xb - xa), 8);
    foreach (float x in new float[] { xa, xb }) {
      using (SolidBrush b = new SolidBrush(Farbe)) g.FillRectangle(b, x - 5, 2, 10, Height - 4);
      using (Pen p = new Pen(Color.FromArgb(200, 255, 255, 255), 1)) { g.DrawLine(p, x - 1.5f, m - 5, x - 1.5f, m + 5); g.DrawLine(p, x + 1.5f, m - 5, x + 1.5f, m + 5); }
    }
    using (Pen p = new Pen(Color.White, 2)) g.DrawLine(p, xp, 0, xp, Height);
  }
  int Naechster(int x) { float da = Math.Abs(x - X(A)), db = Math.Abs(x - X(B)); if (Math.Min(da, db) > 12) return 3; return da <= db ? 1 : 2; }
  protected override void OnMouseDown(MouseEventArgs e) { if (e.Button != MouseButtons.Left) return; ziehen = Naechster(e.X); Ziehe(e.X); }
  protected override void OnMouseMove(MouseEventArgs e) { if (ziehen > 0) Ziehe(e.X); else Cursor = Naechster(e.X) == 3 ? Cursors.Hand : Cursors.SizeWE; }
  protected override void OnMouseUp(MouseEventArgs e) { ziehen = 0; }
  void Ziehe(int x) {
    double t = T(x);
    if (ziehen == 1) { A = Math.Max(0, Math.Min(t, B - Luecke)); Pos = A; }
    else if (ziehen == 2) { B = Math.Min(Dauer, Math.Max(t, A + Luecke)); Pos = B; }
    else Pos = t;
    Zuletzt = ziehen; Invalidate(); if (Geaendert != null) Geaendert(this, EventArgs.Empty); }
  public void SetzePos(double p) { Pos = p; Invalidate(); }
}

public class Tasten : NativeWindow {
  public int Letzte; public event EventHandler Gedrueckt;
  public Tasten() { CreateHandle(new CreateParams()); }
  public bool Anmelden(int id, uint mods, uint vk) { return W32.RegisterHotKey(Handle, id, mods | 0x4000, vk); }
  public void Abmelden(int id) { W32.UnregisterHotKey(Handle, id); }
  protected override void WndProc(ref Message m) {
    if (m.Msg == 0x312) { Letzte = m.WParam.ToInt32(); if (Gedrueckt != null) Gedrueckt(this, EventArgs.Empty); }
    base.WndProc(ref m); }
}
"@
[W32]::SetProcessDPIAware() | Out-Null
[System.Windows.Forms.Application]::EnableVisualStyles()

$inv = [Globalization.CultureInfo]::InvariantCulture
$deu = [Globalization.CultureInfo]::GetCultureInfo('de-DE')
function N($v) { ([double]$v).ToString('0.####', $inv) }
function Farbe($r, $g, $b) { [System.Drawing.Color]::FromArgb(255, $r, $g, $b) }
$orange = Farbe 255 122 26
$dunkel = Farbe 20 20 22
$dunkel2 = Farbe 34 34 38
$grau = Farbe 150 150 156
$linie = Farbe 64 64 70
$rot = Farbe 220 30 30
$gruen = Farbe 60 170 90
$aktivGrund = Farbe 80 42 14
$scr = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
$virt = [System.Windows.Forms.SystemInformation]::VirtualScreen
if (-not $Ordner) { $Ordner = Join-Path ([Environment]::GetFolderPath('MyVideos')) 'Aufnahme-Rahmen' }
$RohOrdner = Join-Path $Ordner 'roh'
New-Item -ItemType Directory -Force -Path $Ordner, $RohOrdner | Out-Null
$protokoll = Join-Path $Ordner 'protokoll.txt'
function Notiz($t) { try { Add-Content -LiteralPath $protokoll -Value ("{0:yyyy-MM-dd HH:mm:ss}  {1}" -f (Get-Date), $t) -Encoding UTF8 } catch {} }
function Gerade($v) { [int]([math]::Floor([double]$v / 2) * 2) }

# Fenster aus der Bildschirmaufnahme herausnehmen (Windows 10 2004+). Nur während der eigenen Aufnahme,
# damit Snipping-Tool-Aufnahmen den Rahmen weiter zeigen (Schnitt-Helfer sucht die orangen Pixel).
function Unsichtbar($form) { try { [W32]::SetWindowDisplayAffinity($form.Handle, 0x11) | Out-Null } catch {} }
function Sichtbar($form) { try { [W32]::SetWindowDisplayAffinity($form.Handle, 0) | Out-Null } catch {} }

# ------------------------------------------------ Fenster
$rahmenF = New-Object Rahmenfenster
$ebene = New-Object Zeichenebene
$zensurAnz = New-Object Zensuranzeige; $ebene.Anzeige = $zensurAnz
$zeiger = New-Object Zeigerkreis
# Startwerte sichern: PowerShell unterscheidet nicht zwischen $Breite und $script:breite
$startX = $X; $startY = $Y; $startB = $Breite; $startH = $Hoehe
$script:x = 0; $script:y = 0; $script:breite = 810; $script:hoehe = 1440; $script:format = $Format

# Bedienleiste neben dem Rahmen (nie im Video), seit 2026-11-30 wieder groß und beschriftet (Wunsch: in stressigen
# Momenten muss man sofort lesen können, was ein Knopf tut, und die Tastenkürzel sehen). Dunkler Grafit-Look wie ein macOS-HUD.
# Aufbau: Kopf mit Griff und Schließen | FORMAT | Aufnehmen (+ Zeit) | ZEIGEN | TON UND BILD | Ordner
$leiste = New-Object Kapselfenster
$leiste.ShowInTaskbar = $true; $leiste.Text = 'Aufnahme-Rahmen'
$leiste.Font = New-Object System.Drawing.Font 'Segoe UI', 9.5
$script:leisteB = 300
$leiste.ClientSize = New-Object System.Drawing.Size($script:leisteB, 600)
$tipp = New-Object System.Windows.Forms.ToolTip; $tipp.InitialDelay = 500; $tipp.ReshowDelay = 100
$script:tipps = @{}
$script:reihe = New-Object System.Collections.Generic.List[object]   # Zeilen: Liste von Knöpfen nebeneinander

function Schrift($groesse, [switch]$fett) { New-Object System.Drawing.Font 'Segoe UI', $groesse, $(if ($fett) { [System.Drawing.FontStyle]::Bold } else { [System.Drawing.FontStyle]::Regular }) }
# Zeile($glyph, $beschriftung, $tipptext, $taste, $hoehe, $breite): breite Zeile mit Beschriftung und Tastenkürzel
function Symbol($glyph, $beschriftung, $tipptext, $taste, $hoehe = 34, $breite = 0, [switch]$daneben) {
  $b = New-Object Symbolknopf
  if ($glyph) { $b.Glyph = [string][char][Convert]::ToInt32($glyph, 16) }
  $b.Beschriftung = [string]$beschriftung; if ($taste) { $b.Taste = $taste }
  $b.Size = New-Object System.Drawing.Size($(if ($breite -gt 0) { $breite } else { $script:leisteB - 12 }), $hoehe)
  if ($tipptext) { $tipp.SetToolTip($b, $tipptext) }
  if ($taste) { $script:tipps[$taste] = @($b, $tipptext) }
  $leiste.Controls.Add($b)
  if ($daneben -and $script:reihe.Count -gt 0) { $script:reihe[$script:reihe.Count - 1].Add($b) }
  else { $z = New-Object System.Collections.Generic.List[object]; $z.Add($b); $script:reihe.Add($z) }
  return $b
}
function Abschnitt($text) { $b = Symbol '' $text '' '' $(if ($text) { 26 } else { 4 }); $b.Art = 4; $b.Cursor = 'Default'; return $b }
function Aktiv($b, $an) { $b.An = [bool]$an; $b.Invalidate() }
function TasteBelegt($taste) {
  $t = $script:tipps[$taste]
  if ($t) { $t[0].TasteFrei = $false; $t[0].Invalidate(); $tipp.SetToolTip($t[0], "$($t[1])   ($taste ist von einem anderen Programm belegt)") }
}

$griff = Symbol '' 'Aufnahme-Rahmen' 'Hier ziehen = Rahmen verschieben  ·  Mausrad auf der Leiste = Größe' '' 40 ($script:leisteB - 48); $griff.Art = 3; $griff.Cursor = 'SizeAll'
$bZu = Symbol 'E711' '' 'Rahmen schließen' '' 34 34 -daneben
Abschnitt 'Format' | Out-Null
$bHoch = Symbol '' '9:16 Hochformat' 'Video 1080 × 1920 für TikTok, Shorts, Reels' ''; $bHoch.Art = 6; $bHoch.Form = 9 / 16; $bHoch.Wert = 'TikTok · Shorts'
$bQuer = Symbol '' '16:9 Querformat' 'Video 1920 × 1080 für YouTube' ''; $bQuer.Art = 6; $bQuer.Form = 16 / 9; $bQuer.Wert = 'YouTube'
$bFrei = Symbol '' 'Frei' 'Eigene Größe, z. B. nur ein Ausschnitt. An Ecken und Kanten ziehen.' ''; $bFrei.Art = 6; $bFrei.Form = 0; $bFrei.Wert = 'eigene Größe'
Abschnitt '' | Out-Null
$knopf = Symbol '' 'Aufnehmen' 'Aufnehmen / Stopp (vorher zählt 3-2-1)' 'Alt+A' 48; $knopf.Art = 1
Abschnitt 'Zeigen' | Out-Null
$bZoom = Symbol 'E71E' 'Zoom auf die Maus' 'Zoom folgt weich der Maus' 'Alt+Z' 34 ($script:leisteB - 12 - 52)
$bStufe = Symbol '' '' 'Zoomstufe wechseln (1,5× / 2× / 3×)' '' 34 48 -daneben; $bStufe.Text = '2×'
$bStift = Symbol 'E70F' 'Stift' 'Frei malen. Rechte Maus = letzten Strich weg, Esc = aus' 'Alt+S'
$bRechteck = Symbol 'E739' 'Rahmen ziehen' 'Einen Kasten um etwas ziehen' 'Alt+R'
$bPfeil = Symbol 'E72A' 'Pfeil' 'Einen Pfeil auf etwas ziehen' 'Alt+P'
$script:farbTupfer = @()
$script:farbenFest = 'FF7A1A', 'FF3B30', 'FFCC00', '34C759', '0A84FF', 'FFFFFF'
foreach ($fa in @(@('FF7A1A', 'Orange'), @('FF3B30', 'Rot'), @('FFCC00', 'Gelb'), @('34C759', 'Grün'), @('0A84FF', 'Blau'), @('FFFFFF', 'Weiß'))) {
  $ft = Symbol '' '' "Farbe für Stift, Rahmen, Pfeil und Maus-Ring: $($fa[1])" '' 32 36 -daneben:($script:farbTupfer.Count -gt 0)
  $ft.Art = 7; $ft.Tupfer = [System.Drawing.ColorTranslator]::FromHtml('#' + $fa[0]); $ft.Tag = $fa[0]
  $ft.Add_Click({ param($s) $script:opt.farbe = [string]$s.Tag; OptSpeichern; OptAnzeige })
  $script:farbTupfer += $ft
}
# Siebter Tupfer: Farbrad öffnet die Windows-Farbauswahl, dort lässt sich jede Farbe exakt wählen (auch per Hex/RGB)
$bPalette = Symbol '' '' 'Eigene Farbe wählen (ganze Farbpalette)' '' 32 36 -daneben; $bPalette.Art = 7; $bPalette.Palette = $true
$bPalette.Add_Click({
  $dlg = New-Object System.Windows.Forms.ColorDialog; $dlg.FullOpen = $true; $dlg.AnyColor = $true
  try { $dlg.Color = [System.Drawing.ColorTranslator]::FromHtml('#' + $script:opt.farbe) } catch {}
  if ($dlg.ShowDialog($leiste) -eq 'OK') {
    $script:opt.farbe = '{0:X2}{1:X2}{2:X2}' -f $dlg.Color.R, $dlg.Color.G, $dlg.Color.B; OptSpeichern; OptAnzeige
  }
  $dlg.Dispose()
})
$bZensur = Symbol 'E72E' 'Zensieren' 'Kasten über Privates ziehen: wird im Video verpixelt. Rechte Maus auf den Kasten = weg, Esc = aus' 'Alt+V'
$bLoeschen = Symbol 'E75C' 'Gemaltes löschen' 'Alles Gemalte löschen (Zensur-Kästen bleiben)' 'Alt+L'
$bMaus = Symbol 'E8B0' 'Maus hervorheben' 'Ring um die Maus und Welle bei jedem Klick' 'Alt+M'
$bEinrasten = Symbol 'E737' 'Auf Fenster einrasten' 'Rahmen springt nach 3 s auf das Fenster unter der Maus' 'Alt+W'
Abschnitt 'Ton und Bild' | Out-Null
$bMikro = Symbol 'E720' 'Mikro' 'Mikrofon wählen' ''; $bMikro.Pfeil = $true
$bPc = Symbol 'E767' 'PC-Ton' 'Klicks, Musik und Programme mit aufnehmen' ''; $bPc.Art = 5
$bKamera = Symbol 'E714' 'Kamera' 'Kamera klein in der Ecke' ''; $bKamera.Pfeil = $true
$bFps = Symbol 'E916' '60 Bilder/s' 'Flüssiger, braucht mehr Leistung' ''; $bFps.Art = 5
$bSparsam = Symbol 'E74E' 'Sparsam' 'Für lange Aufnahmen: sehr gut statt verlustfrei, viel kleinere Datei' ''; $bSparsam.Art = 5
$bAbdunkeln = Symbol 'E793' 'Außen abdunkeln' 'Alles außerhalb des Rahmens leicht abdunkeln' ''; $bAbdunkeln.Art = 5
$bZahnrad = Symbol 'E838' 'Aufnahmen-Ordner öffnen' 'Ordner mit allen Aufnahmen öffnen' ''

function Anordnen {
  $y = 6
  foreach ($z in $script:reihe) {
    $x = 6; $h = 0
    foreach ($c in $z) { $c.Location = New-Object System.Drawing.Point($x, $y); $x += $c.Width + 4; $h = [math]::Max($h, $c.Height) }
    $y += $h + 2
  }
  $leiste.ClientSize = New-Object System.Drawing.Size($script:leisteB, ($y + 6))
}
Anordnen
# Laufende Zeit steht während der Aufnahme direkt im Aufnehmen-Knopf
function ZeitZeigen($an) { if (-not $an) { $knopf.Wert = '' }; $knopf.Invalidate() }

# Hinweis-Kapsel unter (oder über) der Leiste: Status, Tipps, Fehler. Verschwindet nach ein paar Sekunden.
$hinweis = New-Object Hinweisfenster
$hinweisUhr = New-Object System.Windows.Forms.Timer; $hinweisUhr.Interval = 4500
$hinweisUhr.Add_Tick({ $hinweisUhr.Stop(); $hinweis.Hide() })
function HinweisSetzen {
  if (-not $hinweis.Visible) { return }
  $s = [System.Windows.Forms.Screen]::FromControl($leiste).WorkingArea
  $hx = [int]($leiste.Left + ($leiste.Width - $hinweis.Width) / 2)
  $hx = [math]::Max($s.Left + 4, [math]::Min($hx, $s.Right - $hinweis.Width - 4))
  $hy = if ($leiste.Bottom + 8 + $hinweis.Height -le $s.Bottom) { $leiste.Bottom + 8 } else { $leiste.Top - 8 - $hinweis.Height }
  $hinweis.Location = New-Object System.Drawing.Point([int]$hx, [int]$hy)
}
function Status($text, $farbe, [switch]$bleibt) {
  if (-not $farbe -or $farbe -eq $grau) { $farbe = Farbe 225 225 230 }
  $null = $hinweis.Setze($text, $farbe)
  if (-not $hinweis.Visible) { $hinweis.Show() }
  HinweisSetzen
  $hinweisUhr.Stop(); if (-not $bleibt) { $hinweisUhr.Start() }
}

# Zahnrad-Menü (dunkel)
[System.Windows.Forms.ToolStripManager]::Renderer = New-Object DunklerMaler
$menue = New-Object System.Windows.Forms.ContextMenuStrip
$menue.Font = New-Object System.Drawing.Font 'Segoe UI', 9.5; $menue.ShowImageMargin = $true; $menue.ShowCheckMargin = $false

# Große Zahl 3-2-1 und Abdunklung außerhalb des Rahmens
$zahl = New-Object Zahlfenster
$schatten = @(1..4 | ForEach-Object { New-Object Schattenstreifen })

# ------------------------------------------------ Lage, Format, Beschriftung
function Ausgabe {
  switch ($script:format) { '9x16' { return @(1080, 1920) } '16x9' { return @(1920, 1080) } default { return @((Gerade $script:breite), (Gerade $script:hoehe)) } }
}
function Anzeige {
  $name = switch ($script:format) { '9x16' { '9:16 Hochformat' } '16x9' { '16:9 Querformat' } default { 'Frei' } }
  $a = Ausgabe
  $faktor = $a[0] / [math]::Max(1, $script:breite)
  $de = [Globalization.CultureInfo]::GetCultureInfo('de-DE')
  $guete = if ($faktor -le 1.01) { 'scharf' } elseif ($faktor -le 1.5) { "$($faktor.ToString('0.0', $de))× vergrößert" } else { "$($faktor.ToString('0.0', $de))× vergrößert, wird weicher" }
  $rahmenF.Schild = "$name  ·  Video $($a[0]) × $($a[1])  ·  $guete"
  Aktiv $bHoch ($script:format -eq '9x16'); Aktiv $bQuer ($script:format -eq '16x9'); Aktiv $bFrei ($script:format -eq 'frei')
  KameraVorschau
}
# Leiste: rechts neben dem Rahmen (oben bündig), sonst links daneben, sonst innen rechts.
function LeisteSetzen {
  $w = $leiste.Width; $h = $leiste.Height; $abst = 14
  $s = [System.Windows.Forms.Screen]::FromRectangle($rahmenF.Bounds).WorkingArea
  if ($script:x + $script:breite + $abst + $w -le $s.Right) { $lx = $script:x + $script:breite + $abst }
  elseif ($script:x - $abst - $w -ge $s.Left) { $lx = $script:x - $abst - $w }
  else { $lx = [math]::Min($script:x + $script:breite, $s.Right) - $w - 20 }
  $ly = [math]::Max($s.Top + 8, $script:y)
  $ly = [math]::Max($s.Top, [math]::Min($ly, $s.Bottom - $h))
  $leiste.Location = New-Object System.Drawing.Point([int]$lx, [int]$ly)
  HinweisSetzen
}
function Abdunkeln {
  # Streifen bleiben immer offen (sonst rutschen sie beim Wiederzeigen über Leiste und Rahmen); leere werden weggeparkt.
  $weg = New-Object System.Drawing.Rectangle(-32000, -32000, 1, 1)
  $r = $rahmenF.Bounds
  if (-not $script:opt.abdunkeln -or -not $rahmenF.Visible) { foreach ($s in $schatten) { $s.Bounds = $weg }; return }
  $b = [System.Windows.Forms.Screen]::FromRectangle($r).Bounds
  $r = [System.Drawing.Rectangle]::Intersect($r, $b)
  $teile = @(
    @($b.Left, $b.Top, $b.Width, ($r.Top - $b.Top)), @($b.Left, $r.Bottom, $b.Width, ($b.Bottom - $r.Bottom)),
    @($b.Left, $r.Top, ($r.Left - $b.Left), $r.Height), @($r.Right, $r.Top, ($b.Right - $r.Right), $r.Height))
  for ($i = 0; $i -lt 4; $i++) {
    $t = $teile[$i]; $s = $schatten[$i]
    if ($t[2] -le 0 -or $t[3] -le 0) { $s.Bounds = $weg; continue }
    $s.Bounds = New-Object System.Drawing.Rectangle([int]$t[0], [int]$t[1], [int]$t[2], [int]$t[3])
  }
}
function Sync {
  $b = $rahmenF.Bounds
  $script:x = $b.X; $script:y = $b.Y; $script:breite = $b.Width; $script:hoehe = $b.Height
  $ebene.Setze($b); LeisteSetzen; Anzeige; Abdunkeln
  $rahmenF.Invalidate(); $rahmenF.Update()
}
function RahmenAuf($w, $h, $mx, $my) {
  $w = Gerade ([math]::Min($w, $scr.Width)); $h = Gerade ([math]::Min($h, $scr.Height))
  $nx = [int]([math]::Max($scr.Left, [math]::Min($mx - $w / 2, $scr.Right - $w)))
  $ny = [int]([math]::Max($scr.Top, [math]::Min($my - $h / 2, $scr.Bottom - $h)))
  $rahmenF.Bounds = New-Object System.Drawing.Rectangle($nx, $ny, $w, $h)
  Sync
}
function FormatSetzen($f) {
  if ($script:ff) { return }
  $script:format = $f
  $mx = $script:x + $script:breite / 2; $my = $script:y + $script:hoehe / 2
  switch ($f) {
    '9x16' { $rahmenF.Verhaeltnis = 9 / 16; $h = $scr.Height; $w = $h * 9 / 16 }
    '16x9' { $rahmenF.Verhaeltnis = 16 / 9; $w = 1920; $h = 1080; if ($w -gt $scr.Width -or $h -gt $scr.Height) { $h = $scr.Height * 0.9; $w = $h * 16 / 9 } }
    default { $rahmenF.Verhaeltnis = 0; $w = $script:breite; $h = $script:hoehe }
  }
  RahmenAuf $w $h $mx $my
}
function GroesseRad($delta) {
  if ($script:ff) { return }
  $f = if ($delta -gt 0) { 1.06 } else { 1 / 1.06 }
  $w = $script:breite * $f; $h = $script:hoehe * $f
  if ($w -lt 120 -or $h -lt 80) { return }
  if ($w -gt $scr.Width -or $h -gt $scr.Height) { $k = [math]::Min($scr.Width / $w, $scr.Height / $h); $w *= $k; $h *= $k }
  RahmenAuf $w $h ($script:x + $script:breite / 2) ($script:y + $script:hoehe / 2)
}
# ------------------------------------------------ Optionen (einstellungen.json neben dem Skript)
$optDatei = Join-Path $PSScriptRoot 'einstellungen.json'
$script:opt = @{ mikro = ''; pcton = $false; kamera = 'aus'; kameraGeraet = ''; fps = 30; sparsam = $false; abdunkeln = $true; farbe = 'FF7A1A' }
try {
  if (Test-Path -LiteralPath $optDatei) {
    $j = Get-Content -LiteralPath $optDatei -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($k in @($script:opt.Keys)) { if ($null -ne $j.$k) { $script:opt[$k] = $j.$k } }
  }
} catch { Notiz "Einstellungen lesen: $_" }
# Testaufrufe überschreiben die Optionen nur für diesen Lauf und speichern nichts
$ueber = $false
if ($PSBoundParameters.ContainsKey('Mikro')) { $script:opt.mikro = $Mikro; $ueber = $true }
if ($PSBoundParameters.ContainsKey('KameraGeraet')) { $script:opt.kameraGeraet = $KameraGeraet; $ueber = $true }
if ($Kamera) { $script:opt.kamera = $Kamera; $ueber = $true }
if ($Fps -gt 0) { $script:opt.fps = $Fps; $ueber = $true }
if ($PcTon) { $script:opt.pcton = $true; $ueber = $true }
if ($Sparsam) { $script:opt.sparsam = $true; $ueber = $true }
$script:optFest = $ueber -or ($Probe -gt 0)
function OptSpeichern {
  if ($script:optFest) { return }
  try { [IO.File]::WriteAllText($optDatei, ($script:opt | ConvertTo-Json), (New-Object Text.UTF8Encoding $false)) } catch { Notiz "Einstellungen speichern: $_" }
}
function Geraete {
  $v = New-Object System.Collections.Generic.List[string]; $a = New-Object System.Collections.Generic.List[string]
  try {
    $zeilen = & ffmpeg -hide_banner -list_devices true -f dshow -i dummy 2>&1 | ForEach-Object { "$_" }
    foreach ($z in $zeilen) { if ($z -match '"([^"]+)" \((video|audio)\)') { if ($Matches[2] -eq 'video') { $v.Add($Matches[1]) } else { $a.Add($Matches[1]) } } }
  } catch { Notiz "Geräteliste: $_" }
  return @{ video = $v; audio = $a }
}
$script:geraete = Geraete
function Kurz($n) { if ($n -match '\(([^)]+)\)') { $n = $Matches[1] }; if ($n.Length -gt 22) { $n = $n.Substring(0, 22) + '…' }; return $n }
function KameraAn { return ($script:opt.kamera -ne 'aus' -and [bool]$script:opt.kameraGeraet) }
function KameraMasse($OW, $OH) { $kw = Gerade (0.42 * [math]::Min($OW, $OH)); return @($kw, (Gerade ($kw * 9 / 16)), 32) }
function KameraVorschau {
  if (-not (KameraAn)) { $rahmenF.KameraRechteck = [System.Drawing.Rectangle]::Empty }
  else {
    $a = Ausgabe; $m = KameraMasse $a[0] $a[1]; $f = $script:breite / $a[0]
    $kw = ($m[0] + 8) * $f; $kh = ($m[1] + 8) * $f; $rd = $m[2] * $f
    $kx = if ($script:opt.kamera -eq 'links') { $rd } else { $script:breite - $rd - $kw }
    $rahmenF.KameraRechteck = New-Object System.Drawing.Rectangle([int]$kx, [int]($script:hoehe - $rd - $kh), [int]$kw, [int]$kh)
  }
  $rahmenF.Invalidate()
}
function OptText {
  $o = $script:opt; $ecke = if ($o.kamera -eq 'links') { 'unten links' } else { 'unten rechts' }
  $teile = @(('Mikro ' + $(if ($o.mikro) { Kurz $o.mikro } else { 'aus' })), ('PC-Ton ' + $(if ($o.pcton) { 'an' } else { 'aus' })),
    ('Kamera ' + $(if (KameraAn) { "$(Kurz $o.kameraGeraet), $ecke" } else { 'aus' })), "$($o.fps) Bilder/s")
  if ($o.sparsam) { $teile += 'sparsam' }
  return ($teile -join '  ·  ')
}
function OptAnzeige {
  $o = $script:opt
  # Zustand steht direkt in den Zeilen: Gerät oder „aus“, Kippschalter an/aus
  $bMikro.Wert = $(if ($o.mikro) { Kurz $o.mikro } else { 'aus' }); Aktiv $bMikro ([bool]$o.mikro)
  $ecke = if ($o.kamera -eq 'links') { 'links' } else { 'rechts' }
  $bKamera.Wert = $(if (KameraAn) { "$(Kurz $o.kameraGeraet), $ecke" } else { 'aus' }); Aktiv $bKamera (KameraAn)
  Aktiv $bPc $o.pcton; Aktiv $bFps ($o.fps -eq 60); Aktiv $bSparsam $o.sparsam; Aktiv $bAbdunkeln $o.abdunkeln
  try { $fc = [System.Drawing.ColorTranslator]::FromHtml('#' + $o.farbe) } catch { $fc = $orange; $o.farbe = 'FF7A1A' }
  $ebene.Farbe = $fc; $zeiger.Farbe = $fc
  foreach ($ft in $script:farbTupfer) { Aktiv $ft ([string]$ft.Tag -eq [string]$o.farbe) }
  $eigen = $script:farbenFest -notcontains ([string]$o.farbe).ToUpper()
  $bPalette.Tupfer = $(if ($eigen) { $fc } else { [System.Drawing.Color]::Empty }); Aktiv $bPalette $eigen
  KameraVorschau; Abdunkeln
}
function Umschalten($k) {
  switch ($k) { 'pcton' { $script:opt.pcton = -not $script:opt.pcton } 'sparsam' { $script:opt.sparsam = -not $script:opt.sparsam }
    'abdunkeln' { $script:opt.abdunkeln = -not $script:opt.abdunkeln }
    'fps' { $script:opt.fps = $(if ($script:opt.fps -eq 60) { 30 } else { 60 }) } }
  OptSpeichern; OptAnzeige
}
# Zahnrad-Menü wird bei jedem Öffnen frisch gebaut (Geräte, Häkchen)
function MenuePunkt($eltern, $text, $an, $tag, $wirkung) {
  $i = New-Object System.Windows.Forms.ToolStripMenuItem $text; $i.Checked = [bool]$an; $i.Tag = $tag
  if ($wirkung) { $i.Add_Click($wirkung) }
  if ($eltern -is [System.Windows.Forms.ToolStripMenuItem]) { [void]$eltern.DropDownItems.Add($i) } else { [void]$eltern.Items.Add($i) }
  return $i
}
function MenueBauen {
  $menue.Items.Clear(); $o = $script:opt
  $m = MenuePunkt $menue ('Mikro:  ' + $(if ($o.mikro) { Kurz $o.mikro } else { 'aus' })) ([bool]$o.mikro) $null $null
  foreach ($g in @(@('') + @($script:geraete.audio))) {
    $null = MenuePunkt $m $(if ($g) { $g } else { 'Aus' }) ([string]$o.mikro -eq $g) $g { param($s) $script:opt.mikro = [string]$s.Tag; OptSpeichern; OptAnzeige }
  }
  $null = MenuePunkt $menue 'PC-Ton mitnehmen (Klicks, Musik, Programme)' $o.pcton $null { Umschalten 'pcton' }
  $ecke = if ($o.kamera -eq 'links') { 'unten links' } else { 'unten rechts' }
  $k = MenuePunkt $menue ('Kamera:  ' + $(if (KameraAn) { "$(Kurz $o.kameraGeraet), $ecke" } else { 'aus' })) (KameraAn) $null $null
  $null = MenuePunkt $k 'Aus' (-not (KameraAn)) @('aus', '') { param($s) $script:opt.kamera = 'aus'; OptSpeichern; OptAnzeige }
  foreach ($g in @($script:geraete.video)) {
    foreach ($e in @(@('rechts', 'unten rechts'), @('links', 'unten links'))) {
      $an = (KameraAn) -and $o.kameraGeraet -eq $g -and $o.kamera -eq $e[0]
      $null = MenuePunkt $k "$(Kurz $g)  ·  $($e[1])" $an @($e[0], $g) { param($s) $script:opt.kamera = $s.Tag[0]; $script:opt.kameraGeraet = $s.Tag[1]; OptSpeichern; OptAnzeige }
    }
  }
  [void]$menue.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator))
  $null = MenuePunkt $menue '60 Bilder pro Sekunde (flüssiger, mehr Last)' ($o.fps -eq 60) $null { Umschalten 'fps' }
  $null = MenuePunkt $menue 'Sparsam (für lange Aufnahmen)' $o.sparsam $null { Umschalten 'sparsam' }
  $null = MenuePunkt $menue 'Außerhalb des Rahmens abdunkeln' $o.abdunkeln $null { Umschalten 'abdunkeln' }
  [void]$menue.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator))
  $null = MenuePunkt $menue 'Aufnahmen-Ordner öffnen' $false $null { Start-Process explorer.exe "`"$Ordner`"" }
}

# Geräteauswahl direkt an der Zeile (Mikro, Kamera)
function MikroMenue {
  $menue.Items.Clear(); $o = $script:opt
  foreach ($g in @(@('') + @($script:geraete.audio))) {
    $null = MenuePunkt $menue $(if ($g) { $g } else { 'Aus' }) ([string]$o.mikro -eq $g) $g { param($s) $script:opt.mikro = [string]$s.Tag; OptSpeichern; OptAnzeige }
  }
  $menue.Show($bMikro, (New-Object System.Drawing.Point(40, ($bMikro.Height))))
}
function KameraMenue {
  $menue.Items.Clear(); $o = $script:opt
  $null = MenuePunkt $menue 'Aus' (-not (KameraAn)) @('aus', '') { param($s) $script:opt.kamera = 'aus'; OptSpeichern; OptAnzeige }
  foreach ($g in @($script:geraete.video)) {
    foreach ($e in @(@('rechts', 'unten rechts'), @('links', 'unten links'))) {
      $an = (KameraAn) -and $o.kameraGeraet -eq $g -and $o.kamera -eq $e[0]
      $null = MenuePunkt $menue "$(Kurz $g)  ·  $($e[1])" $an @($e[0], $g) { param($s) $script:opt.kamera = $s.Tag[0]; $script:opt.kameraGeraet = $s.Tag[1]; OptSpeichern; OptAnzeige }
    }
  }
  if (@($script:geraete.video).Count -eq 0) { $i = MenuePunkt $menue 'Keine Kamera gefunden' $false $null $null; $i.Enabled = $false }
  $menue.Show($bKamera, (New-Object System.Drawing.Point(40, ($bKamera.Height))))
}

# Rahmen legt sich genau auf das Fenster unter der Maus (z. B. den Browser); Format wird dabei „Frei“.
function Einrasten($p) {
  if ($script:ff -or $script:nach -or $script:hochladen) { return }
  $r = [W32]::FensterUnter($p)
  if ($r.IsEmpty) { Status 'Kein Fenster unter der Maus gefunden.' $orange; return }
  $r = [System.Drawing.Rectangle]::Intersect($r, [System.Windows.Forms.Screen]::FromPoint($p).Bounds)
  $script:format = 'frei'; $rahmenF.Verhaeltnis = 0
  $rahmenF.Bounds = New-Object System.Drawing.Rectangle($r.X, $r.Y, (Gerade $r.Width), (Gerade $r.Height))
  Sync; Status '✓ Rahmen liegt auf dem Fenster (Format Frei).' $gruen
  Notiz "Eingerastet: $($rahmenF.Bounds)"
}
$script:einrastenRest = 0
$einrastUhr = New-Object System.Windows.Forms.Timer; $einrastUhr.Interval = 1000
$einrastUhr.Add_Tick({
  $script:einrastenRest--
  if ($script:einrastenRest -le 0) { $einrastUhr.Stop(); Aktiv $bEinrasten $false; Einrasten ([System.Windows.Forms.Cursor]::Position) }
  else { Status "Zeig mit der Maus auf das Fenster … $($script:einrastenRest)" $orange }
})
function EinrastenKnopf {
  if ($script:ff) { return }
  $script:einrastenRest = 3; Aktiv $bEinrasten $true; Status 'Zeig mit der Maus auf das Fenster … 3' $orange; $einrastUhr.Start()
}

$rahmenF.Add_ResizeEnd({ try { Sync } catch { Notiz "Sync: $_" } })
$rahmenF.Add_SizeChanged({ try { if ($rahmenF.Visible) { $script:breite = $rahmenF.Width; $script:hoehe = $rahmenF.Height; Anzeige; Abdunkeln } } catch {} })

# ------------------------------------------------ Zoom (Vorschau als gestricheltes Rechteck, im Video nach dem Stopp eingerechnet)
$script:zAn = $false; $script:zStufe = 2.0; $script:zCur = 1.0; $script:zcx = 0.0; $script:zcy = 0.0
$script:kf = New-Object System.Collections.Generic.List[object]; $script:halten = $null; $script:letzterKf = $null; $script:probePunkt = $null
$script:sw = New-Object System.Diagnostics.Stopwatch
function KfMerken($z, [switch]$immer) {
  if (-not $script:ff) { return }
  $t = $script:sw.Elapsed.TotalSeconds; $neu = @($t, $z, $script:zcx, $script:zcy); $l = $script:letzterKf
  if (-not $immer -and $l -and [math]::Abs($l[1] - $z) -lt 0.002 -and [math]::Abs($l[2] - $neu[2]) -lt 1 -and [math]::Abs($l[3] - $neu[3]) -lt 1) { $script:halten = $neu; return }
  if ($script:halten) { $script:kf.Add($script:halten); $script:halten = $null }
  $script:kf.Add($neu); $script:letzterKf = $neu
}
# Weiche Kamera (seit 2026-11-30): Zoomstufe gleitet in fester Zeit mit sanftem Anfang und Ende (kein langes Nachkriechen),
# der Mittelpunkt folgt der Maus erst, wenn sie die ruhige Mitte verlässt, und läuft über eine Feder ohne Überschwingen.
$script:zVon = 1.0; $script:zZielAlt = 1.0; $script:zT0 = -10.0; $script:tx = 0.0; $script:ty = 0.0; $script:vx = 0.0; $script:vy = 0.0
$script:zsw = [System.Diagnostics.Stopwatch]::StartNew(); $script:zLetzt = 0.0
$script:zDauer = 0.45; $script:zFeder = 11.0
function Feder($e, $v, $dt) {
  # kritisch gedämpfte Feder, genau gelöst (bleibt bei jedem Zeitschritt ruhig)
  $w = $script:zFeder; $k = [math]::Exp(-$w * $dt); $c = $v + $w * $e
  return @((($e + $c * $dt) * $k), (($v - $w * $c * $dt) * $k))
}
function ZoomSchritt {
  $W = $script:breite; $H = $script:hoehe
  if ($script:probePunkt) { $mx = $script:probePunkt[0]; $my = $script:probePunkt[1] }
  else { $p = [System.Windows.Forms.Cursor]::Position; $mx = $p.X - $script:x; $my = $p.Y - $script:y }
  $jetzt = $script:zsw.Elapsed.TotalSeconds; $dt = [math]::Min(0.1, [math]::Max(0.001, $jetzt - $script:zLetzt)); $script:zLetzt = $jetzt
  $ziel = if ($script:zAn) { $script:zStufe } else { 1.0 }
  if ($ziel -ne $script:zZielAlt) { $script:zVon = $script:zCur; $script:zZielAlt = $ziel; $script:zT0 = $jetzt }
  if ($script:zCur -le 1.0001 -and $ziel -gt 1) {
    $script:zcx = [double]$mx; $script:zcy = [double]$my; $script:tx = $script:zcx; $script:ty = $script:zcy; $script:vx = 0.0; $script:vy = 0.0
    KfZaun $ziel; KfMerken 1.0 -immer }
  $u = [math]::Min(1.0, ($jetzt - $script:zT0) / $script:zDauer); $u = $u * $u * (3.0 - 2.0 * $u)
  $script:zCur = $script:zVon + ($ziel - $script:zVon) * $u
  # Leine: kleine Mausbewegungen in der Mitte lassen das Bild stehen
  $r = 0.12 * [math]::Min($W, $H) / [math]::Max(1.0, $script:zCur)
  $dx = $mx - $script:tx; $dy = $my - $script:ty; $d = [math]::Sqrt($dx * $dx + $dy * $dy)
  if ($d -gt $r) { $script:tx += $dx * (1.0 - $r / $d); $script:ty += $dy * (1.0 - $r / $d) }
  $fx = Feder ($script:zcx - $script:tx) $script:vx $dt; $script:zcx = $script:tx + $fx[0]; $script:vx = $fx[1]
  $fy = Feder ($script:zcy - $script:ty) $script:vy $dt; $script:zcy = $script:ty + $fy[0]; $script:vy = $fy[1]
  KfZaun $(if ($script:zAn) { $script:zStufe } else { $script:zCur })
  if ($script:zCur -gt 1.0001) { KfMerken $script:zCur } elseif ($script:letzterKf -and $script:letzterKf[1] -gt 1.0001) { KfMerken 1.0 -immer }
  if ($script:zCur -gt 1.001) {
    $hw = $W / (2 * $script:zCur); $hh = $H / (2 * $script:zCur)
    $rahmenF.ZoomRechteck = New-Object System.Drawing.Rectangle([int]($script:zcx - $hw), [int]($script:zcy - $hh), [int](2 * $hw), [int](2 * $hh))
  } else { $rahmenF.ZoomRechteck = [System.Drawing.Rectangle]::Empty }
  $rahmenF.Invalidate()
  if (-not $script:zAn -and $script:zCur -le 1.0001) { $zoomUhr.Stop() }
}
function KfZaun($z) {
  # Mittelpunkt so halten, dass der Ausschnitt im Bild bleibt
  $hw = $script:breite / (2 * $z); $hh = $script:hoehe / (2 * $z)
  $script:zcx = [math]::Max($hw, [math]::Min($script:breite - $hw, $script:zcx)); $script:zcy = [math]::Max($hh, [math]::Min($script:hoehe - $hh, $script:zcy))
  $script:tx = [math]::Max($hw, [math]::Min($script:breite - $hw, $script:tx)); $script:ty = [math]::Max($hh, [math]::Min($script:hoehe - $hh, $script:ty))
}
$zoomUhr = New-Object System.Windows.Forms.Timer; $zoomUhr.Interval = 33
$zoomUhr.Add_Tick({ try { ZoomSchritt } catch { Notiz "Zoom: $_" } })
function ZoomUmschalten { $script:zAn = -not $script:zAn; Aktiv $bZoom $script:zAn; $zoomUhr.Start() }
function StufeWechseln {
  $script:zStufe = switch ($script:zStufe) { 1.5 { 2.0 } 2.0 { 3.0 } default { 1.5 } }
  $bStufe.Text = ($script:zStufe.ToString('0.#', [Globalization.CultureInfo]::GetCultureInfo('de-DE'))) + '×'
  if ($script:zAn) { $zoomUhr.Start() }
}

function Ausduennen($pk) {
  # lässt nur Punkte stehen, ohne die die gerade Verbindung sichtbar abweichen würde (hält die Formel für ffmpeg kurz)
  $n = $pk.Count; $raus = New-Object System.Collections.Generic.List[object]
  if ($n -le 2) { foreach ($q in $pk) { $raus.Add($q) }; return ,$raus }
  $raus.Add($pk[0]); $k = 0
  for ($j = 2; $j -lt $n; $j++) {
    $ok = ($j - $k) -le 45; $a = $pk[$k]; $b = $pk[$j]; $sp = [math]::Max(1e-6, $b[0] - $a[0])
    for ($i = $k + 1; $ok -and $i -lt $j; $i++) {
      $c = $pk[$i]; $f = ($c[0] - $a[0]) / $sp
      if ([math]::Abs($a[1] + ($b[1] - $a[1]) * $f - $c[1]) -gt 0.003 -or
          [math]::Abs($a[2] + ($b[2] - $a[2]) * $f - $c[2]) -gt 0.5 -or
          [math]::Abs($a[3] + ($b[3] - $a[3]) * $f - $c[3]) -gt 0.5) { $ok = $false }
    }
    if (-not $ok) { $raus.Add($pk[$j - 1]); $k = $j - 1 }
  }
  $raus.Add($pk[$n - 1]); return ,$raus
}
function Ausdruck($ts, $vs, $tv = 't') {
  # stückweise gerade Linie durch die Punkte; $tv = Zeitvariable im Filter (perspective kennt kein t, dort '(in/30)')
  $n = $ts.Count
  if ($n -eq 1) { return (N $vs[0]) }
  $teile = New-Object System.Collections.Generic.List[string]
  for ($i = 0; $i -lt $n - 1; $i++) {
    $t0 = $ts[$i]; $t1 = $ts[$i + 1]; if ($t1 -le $t0) { continue }
    $v0 = $vs[$i]; $v1 = $vs[$i + 1]
    if ([math]::Abs($v1 - $v0) -lt 1e-6) { $teile.Add("gte($tv,$(N $t0))*lt($tv,$(N $t1))*($(N $v0))") }
    else { $k = ($v1 - $v0) / ($t1 - $t0); $teile.Add("gte($tv,$(N $t0))*lt($tv,$(N $t1))*($(N $v0)+($(N $k))*($tv-$(N $t0)))") }
  }
  if ($teile.Count -eq 0) { return (N $vs[$n - 1]) }
  return "if(lt($tv,$(N $ts[0])),$(N $vs[0]),if(gte($tv,$(N $ts[$n - 1])),$(N $vs[$n - 1]),$($teile -join '+')))"
}

# ------------------------------------------------ Zeichnen und Maus
function Malmodus($m) {
  $ebene.Modus = $(if ($ebene.Modus -eq $m) { 0 } else { $m })
  Aktiv $bStift ($ebene.Modus -eq 1); Aktiv $bRechteck ($ebene.Modus -eq 2); Aktiv $bPfeil ($ebene.Modus -eq 3); Aktiv $bZensur ($ebene.Modus -eq 4)
  if ($ebene.Modus -eq 4) { $null = $tasten.Anmelden(8, 0, 0x1B); Status 'Zensieren an: Kasten über Privates ziehen, im Video wird er verpixelt. Rechte Maus = weg, Esc = aus.' $orange }
  elseif ($ebene.Modus -gt 0) { $null = $tasten.Anmelden(8, 0, 0x1B); Status 'Malen an. Esc = aus, dann klickst du wieder normal.' $orange }
  else { $tasten.Abmelden(8); if (-not $script:ff) { Status 'Bereit. Klicks gehen durch den Rahmen durch.' $grau } }
}
function MausUmschalten { if ($zeiger.Visible) { $zeiger.Aus(); Aktiv $bMaus $false } else { $zeiger.An(); Aktiv $bMaus $true } }

# ------------------------------------------------ Aufnahme
$script:ff = $null; $script:datei = $null; $script:roh = $null; $script:blink = $false; $script:hochladen = $null; $script:nach = $null
$script:pc = New-Object PcTon; $script:pcWav = $null; $script:aufKam = $false; $script:aufMik = $false; $script:aufFps = 30
$script:sperrKnoepfe = @($bHoch, $bQuer, $bFrei, $bZu, $bEinrasten, $bZahnrad, $bMikro, $bPc, $bKamera, $bFps, $bSparsam)
$script:zaehlt = 0

function Fenster { @($rahmenF, $leiste, $hinweis, $zahl) + @($schatten) }
function Grundzustand {
  $knopf.Enabled = $true; $knopf.Text = ''; $knopf.Art = 1; $knopf.Invalidate(); ZeitZeigen $false
  $rahmenF.Farbe = $orange; $rahmenF.Gesperrt = $false; $rahmenF.Invalidate()
  foreach ($b in $script:sperrKnoepfe) { $b.Enabled = $true }
  foreach ($f in Fenster) { Sichtbar $f }
  Status 'Bereit  ·  Alt+A startet die Aufnahme' $grau
}

# 3-2-1 vor der Aufnahme (die große Zahl ist nie im Video). Nochmal klicken = abbrechen.
$zaehlUhr = New-Object System.Windows.Forms.Timer; $zaehlUhr.Interval = 800
function ZahlZeigen { $zahl.Zahl([string]$script:zaehlt, [int]($rahmenF.Left + $rahmenF.Width / 2), [int]($rahmenF.Top + $rahmenF.Height / 2)) }
$zaehlUhr.Add_Tick({
  $script:zaehlt--
  if ($script:zaehlt -le 0) { $zaehlUhr.Stop(); $zahl.Hide(); $script:zaehlt = 0; AufnahmeStarten; return }
  ZahlZeigen
})
function ZaehlenStarten {
  $script:zaehlt = 3; $hinweis.Hide(); ZahlZeigen; $zahl.Show(); Unsichtbar $zahl
  $knopf.Art = 2; $knopf.Invalidate(); $zaehlUhr.Start()
}
function ZaehlenAbbrechen { $zaehlUhr.Stop(); $script:zaehlt = 0; $zahl.Hide(); $knopf.Art = 1; $knopf.Invalidate(); Status 'Abgebrochen' $grau }

# Weg des Rahmens während der Aufnahme: (Zeit, x, y) relativ zum gefilmten Bildschirm
$script:weg = New-Object System.Collections.Generic.List[object]; $script:aufScr = $null
function WegMerken {
  if (-not $script:ff -or -not $script:aufScr) { return }
  $t = $script:sw.Elapsed.TotalSeconds
  $nx = $rahmenF.Left - $script:aufScr.X; $ny = $rahmenF.Top - $script:aufScr.Y
  $n = $script:weg.Count
  if ($n -gt 0) {
    $l = $script:weg[$n - 1]
    if ($l[1] -eq $nx -and $l[2] -eq $ny) { return }
    # nach einer Pause: alte Lage bis kurz vor jetzt halten, sonst würde der Ausschnitt schon vorher losgleiten
    if ($t - $l[0] -gt 0.1) { $script:weg.Add(@(($t - 0.034), $l[1], $l[2])) }
  }
  $script:weg.Add(@($t, $nx, $ny))
  if ($Probe -gt 0) { Notiz ("Weg {0:0.000} {1} {2}" -f $t, $nx, $ny) }
}
function InBildschirm($px, $py) {
  # beim Verschieben während der Aufnahme bleibt der Rahmen auf dem gefilmten Bildschirm
  $s = $script:aufScr
  return New-Object System.Drawing.Point(([int][math]::Max($s.Left, [math]::Min($px, $s.Right - $script:breite))), ([int][math]::Max($s.Top, [math]::Min($py, $s.Bottom - $script:hoehe))))
}

# Alle Aufnahmen tragen die echte Uhrzeit als Zeitstempel (-copyts + Uhrzeit), damit Bildschirm, Kamera, Mikro und
# PC-Ton beim Fertigstellen genau übereinandergelegt werden können.
function FfProzess($arg) {
  $psi = New-Object System.Diagnostics.ProcessStartInfo 'ffmpeg', $arg
  $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
  $psi.RedirectStandardInput = $true; $psi.RedirectStandardError = $true
  return [System.Diagnostics.Process]::Start($psi)
}
function FfmpegStarten($kodierer, $quelle = 'dda') {
  # Bildschirm. 'dda' = Abgriff über die Grafikkarte (schafft 30/60 Bilder/s auf dem breiten Schirm), 'gdi' = alter Weg
  $s = $script:aufScr; $w = Gerade $s.Width; $h = Gerade $s.Height; $o = $script:opt
  # Sparsam = sehr gute statt verlustfreie Rohaufnahme (für lange Aufnahmen)
  if ($kodierer -eq 'nvenc') { $enc = '-c:v h264_nvenc -preset p4 ' + $(if ($o.sparsam) { '-rc vbr -cq 16 -b:v 0' } else { '-tune lossless' }) }
  else { $enc = '-c:v libx264 -preset ultrafast -crf ' + $(if ($o.sparsam) { '16' } else { '8' }) }
  if ($quelle -eq 'dda') {
    $alle = [System.Windows.Forms.Screen]::AllScreens; $idx = 0
    for ($i = 0; $i -lt $alle.Count; $i++) { if ($alle[$i].Bounds -eq $s) { $idx = $i } }
    $ein = "-use_wallclock_as_timestamps 1 -thread_queue_size 512 -f lavfi -i ddagrab=output_idx=${idx}:framerate=$($script:aufFps):draw_mouse=1,hwdownload,format=bgra"
  } else {
    $ein = "-thread_queue_size 512 -f gdigrab -framerate $($script:aufFps) -draw_mouse 1 -offset_x $($s.X) -offset_y $($s.Y) -video_size ${w}x${h} -i desktop"
  }
  $arg = "-hide_banner -nostats -loglevel error -y -copyts $ein -map 0:v -vf crop=${w}:${h}:0:0,format=yuv420p $enc `"$($script:roh)`""
  Notiz "Start ($quelle/$kodierer): $arg"
  $script:sw.Restart(); $script:swUnix = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() / 1000.0
  return FfProzess $arg
}
function GeraeteStarten($kodierer, $mjpeg) {
  # Kamera und Mikro als eigene Aufnahme daneben (im selben Vorgang bremsten sie den Bildschirm auf 4–11 Bilder/s)
  $o = $script:opt; $kam = KameraAn; $mik = [bool]$o.mikro
  $quelle = @(); if ($kam) { $quelle += "video=$($o.kameraGeraet)" }; if ($mik) { $quelle += "audio=$($o.mikro)" }
  $vopt = if ($kam) { $(if ($mjpeg) { '-vcodec mjpeg ' } else { '' }) + '-video_size 1280x720 -framerate 30 ' } else { '' }
  $enc = if ($kodierer -eq 'nvenc') { '-c:v h264_nvenc -preset p4 -rc vbr -cq 18 -b:v 0' } else { '-c:v libx264 -preset ultrafast -crf 18' }
  $map = $(if ($kam) { "-map 0:v -pix_fmt yuv420p $enc " } else { '' }) + $(if ($mik) { '-map 0:a -c:a pcm_s16le ' } else { '' })
  $arg = "-hide_banner -nostats -loglevel error -y -copyts -f dshow -thread_queue_size 1024 -rtbufsize 256M -audio_buffer_size 50 " +
         "-use_wallclock_as_timestamps 1 $vopt-i `"$($quelle -join ':')`" $map`"$($script:rohGeraete)`""
  Notiz "Start Kamera/Mikro ($kodierer): $arg"
  $script:aufKam = $kam; $script:aufMik = $mik
  return FfProzess $arg
}
function Beenden($p, $name) {
  if (-not $p) { return }
  try { $p.StandardInput.Write('q'); $p.StandardInput.Flush(); $p.StandardInput.Close() } catch {}
  if (-not $p.WaitForExit(20000)) { Notiz "$name hing, beendet"; try { $p.Kill() } catch {} }
  $fehler = try { $p.StandardError.ReadToEnd() } catch { '' }
  if ($fehler) { Notiz "$name meldete: $fehler" }
}

function AufnahmeStarten {
  $w = $script:breite; $h = $script:hoehe
  $script:aufScr = [System.Windows.Forms.Screen]::FromRectangle($rahmenF.Bounds).Bounds; $s = $script:aufScr
  if ($script:x -lt $s.Left -or $script:y -lt $s.Top -or ($script:x + $w) -gt $s.Right -or ($script:y + $h) -gt $s.Bottom) {
    [System.Windows.Forms.MessageBox]::Show("Der Rahmen ragt über den Bildschirmrand.`nSchieb ihn ganz auf den Bildschirm oder mach ihn kleiner.", 'Aufnahme-Rahmen') | Out-Null
    return
  }
  $stempel = '{0:yyyyMMdd_HHmmss}' -f (Get-Date)
  $script:datei = Join-Path $Ordner "rahmen_$($script:format)_$stempel.mp4"
  $script:roh = Join-Path $RohOrdner "roh_$stempel.mkv"
  $script:aufW = $w; $script:aufH = $h; $script:aufFormat = $script:format
  $rahmenF.Gesperrt = $true; $rahmenF.Invalidate()
  foreach ($f in Fenster) { Unsichtbar $f }
  [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 150
  $script:kf.Clear(); $script:halten = $null; $script:letzterKf = $null; $script:weg.Clear()
  $script:wegStart = @(($script:x - $s.X), ($script:y - $s.Y))
  $script:aufFps = $(if ($script:opt.fps -eq 60) { 60 } else { 30 }); $script:aufKamEcke = $script:opt.kamera; $script:geraetWarnung = $false
  $script:rohGeraete = Join-Path $RohOrdner "roh_$stempel.geraete.mkv"; $script:geraeteProz = $null; $script:aufKam = $false; $script:aufMik = $false
  if ((KameraAn) -or [bool]$script:opt.mikro) {
    # zuerst Kamera/Mikro, damit sie bereit sind, wenn der Bildschirm losläuft
    Status 'Kamera/Mikro starten …' $orange; [System.Windows.Forms.Application]::DoEvents()
    $g = GeraeteStarten 'nvenc' $true; Start-Sleep -Milliseconds 1500
    if ($g.HasExited) { Notiz "Kamera/Mikro ging nicht: $($g.StandardError.ReadToEnd())"; $g = GeraeteStarten 'x264' $false; Start-Sleep -Milliseconds 1500 }
    if ($g.HasExited) {
      # z. B. Kamera von einem anderen Programm belegt: Bildschirm trotzdem aufnehmen, Hinweis in der Leiste
      Notiz "Kamera/Mikro ging auch so nicht: $($g.StandardError.ReadToEnd())"; $script:geraetWarnung = $true; $script:aufKam = $false; $script:aufMik = $false
    } else { $script:geraeteProz = $g }
  }
  $p = $null; $fehler = ''
  foreach ($weg in @(@('dda', 'nvenc'), @('dda', 'x264'), @('gdi', 'nvenc'), @('gdi', 'x264'))) {
    $p = FfmpegStarten $weg[1] $weg[0]; Start-Sleep -Milliseconds 1200
    if (-not $p.HasExited) { break }
    $fehler = $p.StandardError.ReadToEnd(); Notiz "$($weg -join '/') ging nicht: $fehler"
  }
  if ($p.HasExited) {
    Beenden $script:geraeteProz 'Kamera/Mikro'; $script:geraeteProz = $null
    foreach ($f in Fenster) { Sichtbar $f }; $rahmenF.Gesperrt = $false; $rahmenF.Invalidate()
    [System.Windows.Forms.MessageBox]::Show("Die Aufnahme ließ sich nicht starten.`n`n$fehler", 'Aufnahme-Rahmen') | Out-Null
    Grundzustand; return
  }
  $script:ff = $p
  $ebene.ZensurStart($script:sw)
  $script:pcWav = $null
  if ($script:opt.pcton) { $script:pcWav = [IO.Path]::ChangeExtension($script:roh, '.pc.wav'); $script:pc.Start($script:pcWav, $script:sw) }
  WegMerken
  if ($script:zCur -gt 1.0001) { KfMerken $script:zCur -immer }
  $knopf.Art = 2; $knopf.Wert = '00:00'; $knopf.WertFarbe = [System.Drawing.Color]::White; ZeitZeigen $true
  foreach ($b in $script:sperrKnoepfe) { $b.Enabled = $false }
  $rahmenF.Farbe = $rot; $rahmenF.Invalidate()
  if ($script:geraetWarnung) { Status 'Achtung: Kamera/Mikro gingen nicht, nur Bildschirm wird gefilmt' $rot -bleibt } else { $hinweis.Hide() }
  $uhr.Start()
}

function AufnahmeStoppen {
  if (-not $script:ff) { return }
  $uhr.Stop(); $knopf.Enabled = $false; $knopf.Art = 1; $knopf.Invalidate(); ZeitZeigen $false
  Status 'Video wird gespeichert …' $orange -bleibt
  [System.Windows.Forms.Application]::DoEvents()
  $tStopp = $script:sw.Elapsed.TotalSeconds
  $script:zensurText = $ebene.ZensurStopp()
  Beenden $script:ff 'Bildschirm'; $script:ff = $null
  Beenden $script:geraeteProz 'Kamera/Mikro'; $script:geraeteProz = $null
  if (($script:aufKam -or $script:aufMik) -and (-not (Test-Path -LiteralPath $script:rohGeraete) -or (Get-Item -LiteralPath $script:rohGeraete).Length -lt 1000)) {
    Notiz 'Kamera/Mikro-Aufnahme leer'; $script:aufKam = $false; $script:aufMik = $false }
  if ($script:pcWav) {
    $script:pc.Stopp()
    if ($script:pc.Fehler) { Notiz "PC-Ton ging nicht: $($script:pc.Fehler)"; $script:pcWav = $null }
    elseif (-not (Test-Path -LiteralPath $script:pcWav) -or (Get-Item -LiteralPath $script:pcWav).Length -lt 1000) { $script:pcWav = $null }
    else { Notiz "PC-Ton: Start $(N $script:pc.StartSek) s, $($script:pc.Bilder) Abtastwerte" }
  }
  if ($script:halten) { $script:kf.Add($script:halten); $script:halten = $null }
  foreach ($f in Fenster) { Sichtbar $f }
  if (-not (Test-Path -LiteralPath $script:roh) -or (Get-Item -LiteralPath $script:roh).Length -lt 1000) {
    [System.Windows.Forms.MessageBox]::Show('Das Video ist leider leer geblieben. Bitte noch mal versuchen.', 'Aufnahme-Rahmen') | Out-Null
    Grundzustand; return
  }
  Fertigstellen $tStopp
}

function StartZeit($datei) {
  try { return [double]::Parse((& ffprobe -v error -show_entries format=start_time -of csv=p=0 "$datei" | Select-Object -First 1).Trim(), $inv) } catch { return $null }
}
# Rohvideo → Zielgröße (9:16 = 1080×1920, 16:9 = 1920×1080, frei = Ausschnittgröße), Zoom wird hier eingerechnet.
function Fertigstellen($tStopp) {
  Status 'Video wird fertig gemacht …' $orange -bleibt
  [System.Windows.Forms.Application]::DoEvents()
  $W = $script:aufW; $H = $script:aufH
  $a = switch ($script:aufFormat) { '9x16' { @(1080, 1920) } '16x9' { @(1920, 1080) } default { @($W, $H) } }
  $OW = $a[0]; $OH = $a[1]
  # Versatz = Sekunden zwischen Stoppuhr-Start und erstem Bildschirmbild (beide als Uhrzeit bekannt)
  $S0 = StartZeit $script:roh; $dauer = 0.0
  $versatz = if ($null -ne $S0) { [math]::Max(0.0, $S0 - $script:swUnix) } else { 0.0 }
  # Ausschnitt aus dem ganzen Bildschirm, wandert mit dem Rahmen mit
  if ($script:weg.Count -eq 0) { $script:weg.Add(@(0.0, $script:wegStart[0], $script:wegStart[1])) }
  $wts = @($script:weg | ForEach-Object { [math]::Max(0.0, $_[0] - $versatz) })
  $WX = Ausdruck $wts @($script:weg | ForEach-Object { $_[1] })
  $WY = Ausdruck $wts @($script:weg | ForEach-Object { $_[2] })
  $ausschnitt = "crop=${W}:${H}:x='$WX':y='$WY',"
  Notiz "Rahmenweg: $($script:weg.Count) Wegpunkte"
  $zoom = @($script:kf | Where-Object { $_[1] -gt 1.001 }).Count -gt 0
  if ($zoom) {
    $kf = Ausduennen $script:kf
    $ts = @($kf | ForEach-Object { [math]::Max(0.0, $_[0] - $versatz) })
    # Ecken des Zoom-Ausschnitts in Zielpixeln. perspective schneidet auf Bruchteile eines Pixels genau aus und behält
    # die Bildgröße (früher: scale mit wechselnder Größe + crop; crop kannte die neue Größe nicht und zoomte immer links oben).
    $fps = $script:aufFps; $sx = $OW / $W; $sy = $OH / $H; $tv = "(in/$fps)"
    $zL = Ausdruck $ts @($kf | ForEach-Object { ($_[2] - $W / (2 * $_[1])) * $sx }) $tv
    $zR = Ausdruck $ts @($kf | ForEach-Object { ($_[2] + $W / (2 * $_[1])) * $sx }) $tv
    $zO = Ausdruck $ts @($kf | ForEach-Object { ($_[3] - $H / (2 * $_[1])) * $sy }) $tv
    $zU = Ausdruck $ts @($kf | ForEach-Object { ($_[3] + $H / (2 * $_[1])) * $sy }) $tv
    Notiz "Zoom ausgedünnt: $($script:kf.Count) → $($kf.Count) Punkte"
    if ($Probe -gt 0) { Set-Content -LiteralPath (Join-Path $Ordner 'zoom-punkte.csv') -Encoding UTF8 -Value (@("versatz;$versatz") + @($script:kf | ForEach-Object { ($_ | ForEach-Object { N $_ }) -join ';' })) }
    $filter = "scale=${OW}:${OH}:flags=lanczos,fps=${fps}:start_time=0," +
              "perspective=x0='$zL':y0='$zO':x1='$zR':y1='$zO':x2='$zL':y2='$zU':x3='$zR':y3='$zU':interpolation=cubic:eval=frame,setsar=1,format=yuv420p"
    Notiz "Zoom: $($script:kf.Count) Wegpunkte, Versatz $(N $versatz) s, Rohdauer $(N $dauer) s"
  } else {
    $filter = "scale=${OW}:${OH}:flags=lanczos,setsar=1,format=yuv420p"
  }
  $filter = $ausschnitt + $filter
  # Gesamtschaltung: Bild (Ausschnitt, Zoom), dazu Kamera in der Ecke und Ton aus Mikro und PC
  # Weitere Eingänge werden mit -itsoffset genau auf das erste Bildschirmbild gelegt; aresample füllt/kürzt den Tonanfang.
  $teile = New-Object System.Collections.Generic.List[string]; $script:eingWeitere = ''; $nr = 1; $gi = 0
  # Zensur: jeder Kasten wird im ganzen Rohbild (Bildschirmkoordinaten) verpixelt, bevor Ausschnitt und Zoom kommen.
  # So bleibt er an der Stelle auf dem Bildschirm, auch wenn der Rahmen wandert oder gezoomt wird.
  $quelle = '[0:v:0]'; $zn = 0
  $SW = Gerade $script:aufScr.Width; $SH = Gerade $script:aufScr.Height
  foreach ($zeile in ([string]$script:zensurText -split "`n")) {
    if (-not $zeile.Trim()) { continue }
    $v = @($zeile.Trim().Split(';') | ForEach-Object { [double]::Parse($_, $inv) })
    $x0 = Gerade ([math]::Max(0, $v[0] - $script:aufScr.X)); $y0 = Gerade ([math]::Max(0, $v[1] - $script:aufScr.Y))
    $x1 = [math]::Min($SW, $v[0] - $script:aufScr.X + $v[2]); $y1 = [math]::Min($SH, $v[1] - $script:aufScr.Y + $v[3])
    $zw = Gerade ($x1 - $x0); $zh = Gerade ($y1 - $y0)
    if ($zw -lt 8 -or $zh -lt 8) { continue }
    $von = [math]::Max(0.0, $v[4] - $versatz); $bis = if ($v[5] -lt 0) { 1e6 } else { $v[5] - $versatz }
    if ($bis -le $von) { continue }
    $pw = [math]::Max(2, [int][math]::Round($zw / 18)); $ph = [math]::Max(2, [int][math]::Round($zh / 18))
    $teile.Add("${quelle}split[zq$zn][zk$zn]")
    $teile.Add("[zk$zn]crop=${zw}:${zh}:${x0}:${y0},scale=${pw}:${ph}:flags=area,scale=${zw}:${zh}:flags=neighbor[zp$zn]")
    $teile.Add("[zq$zn][zp$zn]overlay=${x0}:${y0}:enable='between(t,$(N $von),$(N $bis))'[zv$zn]")
    $quelle = "[zv$zn]"; $zn++
  }
  if ($zn -gt 0) { Notiz "Zensur: $zn Kasten/Kästen werden verpixelt" }
  if ($script:aufKam -or $script:aufMik) {
    $G0 = StartZeit $script:rohGeraete
    $lage = if ($null -ne $G0 -and $null -ne $S0) { $G0 - $S0 } else { 0.0 }
    $script:eingWeitere += " -itsoffset $(N $lage) -i `"$($script:rohGeraete)`""; $gi = $nr; $nr++
    Notiz "Kamera/Mikro liegt $(N $lage) s nach Videobeginn"
  }
  $anpassen = 'aresample=48000:async=1:min_hard_comp=0.01:first_pts=0,aformat=sample_fmts=fltp:channel_layouts=stereo'
  if ($script:aufKam) {
    $m = KameraMasse $OW $OH; $kx = if ($script:aufKamEcke -eq 'links') { "$($m[2])" } else { "W-w-$($m[2])" }
    $teile.Add("$quelle$filter[bild]")
    $teile.Add("[${gi}:v:0]scale=$($m[0]):$($m[1]):flags=lanczos,pad=iw+8:ih+8:4:4:color=0xFF7A1A,setsar=1[kam]")
    $teile.Add("[bild][kam]overlay=x=${kx}:y=H-h-$($m[2]):eof_action=pass,format=yuv420p[v]")
  } else { $teile.Add("$quelle$filter[v]") }
  $ton = New-Object System.Collections.Generic.List[string]
  if ($script:aufMik) { $teile.Add("[${gi}:a:0]$anpassen[mik]"); $ton.Add('[mik]') }
  if ($script:pcWav) {
    $lage = if ($null -ne $S0) { $script:swUnix + $script:pc.StartSek - $S0 } else { $script:pc.StartSek - $versatz }
    $script:eingWeitere += " -itsoffset $(N $lage) -i `"$($script:pcWav)`""
    $teile.Add("[${nr}:a:0]$anpassen[pc]"); $ton.Add('[pc]'); $nr++
    Notiz "PC-Ton liegt $(N $lage) s nach Videobeginn"
  }
  if ($ton.Count -eq 2) { $teile.Add('[mik][pc]amix=inputs=2:normalize=0:duration=longest,apad[a]') }
  elseif ($ton.Count -eq 1) { $teile.Add("$($ton[0])apad[a]") }
  $script:hatTon = $ton.Count -gt 0
  $filter = $teile -join ';'
  $script:filterDatei = [IO.Path]::ChangeExtension($script:roh, '.filter.txt')
  [IO.File]::WriteAllText($script:filterDatei, $filter)
  if ($Probe -gt 0) { [IO.File]::WriteAllText((Join-Path $Ordner 'filter.txt'), $filter) }
  $script:nach = @{ kodierer = 'nvenc'; proz = (NachStarten 'nvenc') }
  $nachUhr.Start()
}
function NachStarten($kodierer) {
  $enc = if ($kodierer -eq 'nvenc') { '-c:v h264_nvenc -preset p5 -rc vbr -cq 19 -b:v 0' } else { '-c:v libx264 -preset veryfast -crf 18' }
  $map = '-map "[v]" ' + $(if ($script:hatTon) { '-map "[a]" -c:a aac -b:a 192k -shortest' } else { '-an' })
  $arg = "-hide_banner -nostats -loglevel error -y -i `"$($script:roh)`"$($script:eingWeitere) -/filter_complex `"$($script:filterDatei)`" " +
         "$map -r $($script:aufFps) $enc -profile:v high -movflags +faststart `"$($script:datei)`""
  $psi = New-Object System.Diagnostics.ProcessStartInfo 'ffmpeg', $arg
  $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true; $psi.RedirectStandardError = $true
  Notiz "Fertigstellen ($kodierer): $arg"
  return [System.Diagnostics.Process]::Start($psi)
}
$nachUhr = New-Object System.Windows.Forms.Timer; $nachUhr.Interval = 300
$nachUhr.Add_Tick({
  $n = $script:nach; if (-not $n -or -not $n.proz.HasExited) { return }
  $nachUhr.Stop()
  $fehler = try { $n.proz.StandardError.ReadToEnd() } catch { '' }
  $ok = ($n.proz.ExitCode -eq 0) -and (Test-Path -LiteralPath $script:datei) -and ((Get-Item -LiteralPath $script:datei).Length -gt 1000)
  if (-not $ok) {
    Notiz "Fertigstellen ($($n.kodierer)) ging nicht: $fehler"
    if ($n.kodierer -eq 'nvenc') { $script:nach = @{ kodierer = 'x264'; proz = (NachStarten 'x264') }; $nachUhr.Start(); return }
    $script:nach = $null
    [System.Windows.Forms.MessageBox]::Show("Das Video ließ sich nicht fertig machen. Die Rohaufnahme liegt hier:`n$($script:roh)", 'Aufnahme-Rahmen') | Out-Null
    Grundzustand; return
  }
  $script:nach = $null
  Notiz "Gespeichert: $($script:datei) ($((Get-Item -LiteralPath $script:datei).Length) Bytes)"
  $wegDateien = @($script:roh, $script:filterDatei); if ($script:pcWav) { $wegDateien += $script:pcWav }
  if (Test-Path -LiteralPath $script:rohGeraete) { $wegDateien += $script:rohGeraete }
  try { Remove-Item -LiteralPath $wegDateien -Force -ErrorAction Stop } catch { Notiz "Roh nicht gelöscht: $_" }
  Weiter
})

function Weiter {
  $datei = $script:datei
  if ($Probe -gt 0) { $text = $Einsatz } else {
    $text = Fragen
    if ($null -eq $text) {
      for ($i = 0; $i -lt 15; $i++) { try { [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($datei, 'OnlyErrorDialogs', 'SendToRecycleBin'); break } catch { Start-Sleep -Milliseconds 300 } }
      Notiz "Weggeworfen (Papierkorb): $datei"
      Status 'Video weggeworfen (Papierkorb)' $orange; $zurueck.Start()
      $knopf.Enabled = $true; return
    }
  }
  Ablegen $datei $text
}

# Vorschau-Karte unten rechts nach dem Stopp: Standbild, Länge, Format, Größe, Notiz, Behalten oder Wegwerfen
function Standbild($datei, $sek) {
  $png = Join-Path $env:TEMP ("rahmen_vorschau_{0}.png" -f [guid]::NewGuid().ToString('N'))
  try {
    & ffmpeg -hide_banner -loglevel error -y -ss (N $sek) -i "$datei" -frames:v 1 -vf 'scale=672:-2' "$png" 2>$null
    if (-not (Test-Path -LiteralPath $png)) { return $null }
    $b = [IO.File]::ReadAllBytes($png); Remove-Item -LiteralPath $png -Force -ErrorAction SilentlyContinue
    return [System.Drawing.Image]::FromStream((New-Object IO.MemoryStream(, $b)))
  } catch { return $null }
}
# Esc in der Karte: hier = ablegen ohne Notiz (öffentliche Fassung mit Upload-Adresse: nur lokal behalten)
$script:escWirkung = $(if ($Adresse) { 'Ignore' } else { 'OK' })
$script:nurLokal = $false
function Zeit($s) { $s = [math]::Max(0.0, [double]$s); '{0}:{1}' -f [int][math]::Floor($s / 60), ([math]::Floor(($s % 60) * 10) / 10).ToString('00.0', $deu) }
$script:wpf = $null
function WpfLaden {
  if ($null -eq $script:wpf) {
    try { Add-Type -AssemblyName PresentationCore, PresentationFramework, WindowsBase, WindowsFormsIntegration; $script:wpf = $true }
    catch { Notiz "Abspielen nicht möglich: $_"; $script:wpf = $false }
  }
  return $script:wpf
}
# Kürzen: genau auf das Bild (neu kodiert), Ergebnis ersetzt die Datei. Klappt es nicht, bleibt das ungekürzte Video.
function Kuerzen($datei, $von, $bis) {
  Status 'Video wird gekürzt …' $orange -bleibt; [System.Windows.Forms.Application]::DoEvents()
  $kurz = [IO.Path]::Combine([IO.Path]::GetDirectoryName($datei), [IO.Path]::GetFileNameWithoutExtension($datei) + '.kurz.mp4')
  $ton = [bool](& ffprobe -v error -select_streams a -show_entries stream=index -of csv=p=0 "$datei" 2>$null)
  $map = '-map 0:v:0 ' + $(if ($ton) { '-map 0:a:0 -c:a aac -b:a 192k' } else { '-an' })
  foreach ($enc in @('-c:v h264_nvenc -preset p5 -rc vbr -cq 19 -b:v 0', '-c:v libx264 -preset veryfast -crf 18')) {
    $arg = "-hide_banner -nostats -loglevel error -y -ss $(N $von) -i `"$datei`" -t $(N ($bis - $von)) $map $enc -profile:v high -movflags +faststart `"$kurz`""
    $psi = New-Object System.Diagnostics.ProcessStartInfo 'ffmpeg', $arg
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true; $psi.RedirectStandardError = $true
    $pr = [System.Diagnostics.Process]::Start($psi); $fehler = $pr.StandardError.ReadToEndAsync()
    while (-not $pr.HasExited) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 50 }
    if ($pr.ExitCode -eq 0 -and (Test-Path -LiteralPath $kurz) -and (Get-Item -LiteralPath $kurz).Length -gt 1000) {
      for ($i = 0; $i -lt 15; $i++) {
        try { Move-Item -LiteralPath $kurz -Destination $datei -Force -ErrorAction Stop; Notiz "Gekürzt auf $(N $von)–$(N $bis) s: $datei"; return $true }
        catch { Start-Sleep -Milliseconds 300 }
      }
      Notiz "Gekürzte Fassung ließ sich nicht einsetzen: $kurz"; return $false
    }
    Notiz "Kürzen ging nicht: $($fehler.Result)"
  }
  Remove-Item -LiteralPath $kurz -Force -ErrorAction SilentlyContinue
  return $false
}

# Vorschau-Karte unten rechts nach dem Stopp: Video zum Abspielen, Zeitleiste mit Griffen zum Kürzen, Notiz,
# Ablegen oder Wegwerfen. Ohne WPF-Spieler (sehr selten) gibt es wie früher nur ein Standbild.
function Fragen($datei = $script:datei, [int]$zuNach = 0) {
  $dauer = 0.0
  try { $dauer = [double]::Parse((& ffprobe -v error -show_entries format=duration -of csv=p=0 "$datei" | Select-Object -First 1).Trim(), $inv) } catch {}
  $mb = (Get-Item -LiteralPath $datei).Length / 1MB
  $fmt = switch -Wildcard ([IO.Path]::GetFileName($datei)) { '*_9x16_*' { '9:16' } '*_16x9_*' { '16:9' } default { 'Frei' } }
  $script:nurLokal = $false

  $KB = 400; $KH = 584
  $f = New-Object Kapselfenster; $f.Text = 'Aufnahme-Rahmen'; $f.ShowInTaskbar = $true; $f.KeyPreview = $true
  $f.ClientSize = New-Object System.Drawing.Size($KB, $KH); $f.Font = New-Object System.Drawing.Font 'Segoe UI', 9.5
  $wa = [System.Windows.Forms.Screen]::FromControl($rahmenF).WorkingArea
  $f.Location = New-Object System.Drawing.Point(($wa.Right - $KB - 24), ([math]::Max($wa.Top, $wa.Bottom - $KH - 24)))
  $bild = New-Object System.Windows.Forms.PictureBox; $bild.SetBounds(12, 12, 376, 300); $bild.SizeMode = 'Zoom'; $bild.BackColor = [System.Drawing.Color]::Black
  $me = $null; $spieler = $null
  if (WpfLaden) {
    try {
      $me = New-Object System.Windows.Controls.MediaElement
      $me.LoadedBehavior = [System.Windows.Controls.MediaState]::Manual; $me.UnloadedBehavior = [System.Windows.Controls.MediaState]::Manual
      $me.ScrubbingEnabled = $true; $me.Stretch = [System.Windows.Media.Stretch]::Uniform
      $gitter = New-Object System.Windows.Controls.Grid; $gitter.Background = [System.Windows.Media.Brushes]::Black; [void]$gitter.Children.Add($me)
      $spieler = New-Object System.Windows.Forms.Integration.ElementHost; $spieler.SetBounds(12, 12, 376, 300); $spieler.BackColor = [System.Drawing.Color]::Black; $spieler.Child = $gitter
    } catch { Notiz "Spieler ging nicht: $_"; $me = $null; $spieler = $null }
  }
  $schnitt = New-Object Schnittleiste; $schnitt.SetBounds(12, 320, 376, 30); $schnitt.BackColor = [Symbolknopf]::Grund; $schnitt.Farbe = $orange
  $schnitt.Dauer = [math]::Max(0.1, $dauer); $schnitt.A = 0; $schnitt.B = $schnitt.Dauer
  $knopfSchrift = New-Object System.Drawing.Font 'Segoe UI Semibold', 9
  $bSpiel = New-Object System.Windows.Forms.Button; $bSpiel.SetBounds(12, 358, 44, 30); $bSpiel.Font = New-Object System.Drawing.Font 'Segoe MDL2 Assets', 11
  $bSpiel.Text = [string][char]0xE768
  $bAnf = New-Object System.Windows.Forms.Button; $bAnf.SetBounds(62, 358, 104, 30); $bAnf.Text = 'Anfang hier'; $bAnf.Font = $knopfSchrift
  $bEnd = New-Object System.Windows.Forms.Button; $bEnd.SetBounds(172, 358, 92, 30); $bEnd.Text = 'Ende hier'; $bEnd.Font = $knopfSchrift
  $lZeit = New-Object System.Windows.Forms.Label; $lZeit.SetBounds(268, 358, 120, 30); $lZeit.TextAlign = 'MiddleRight'; $lZeit.ForeColor = Farbe 220 220 225
  foreach ($k in @($bSpiel, $bAnf, $bEnd)) { $k.FlatStyle = 'Flat'; $k.FlatAppearance.BorderSize = 0; $k.Cursor = 'Hand'; $k.BackColor = Farbe 52 52 57; $k.ForeColor = Farbe 235 235 240; $k.FlatAppearance.MouseOverBackColor = Farbe 70 70 76; $k.TabStop = $false }
  $lHilfe = New-Object System.Windows.Forms.Label; $lHilfe.SetBounds(12, 392, 376, 18); $lHilfe.ForeColor = $grau; $lHilfe.Font = New-Object System.Drawing.Font 'Segoe UI', 8.5
  $lHilfe.Text = 'Orange Griffe ziehen = vorne und hinten abschneiden'
  $titel = New-Object System.Windows.Forms.Label; $titel.Text = 'Aufnahme fertig'; $titel.SetBounds(12, 418, 376, 22)
  $titel.Font = New-Object System.Drawing.Font 'Segoe UI Semibold', 11.5; $titel.ForeColor = [System.Drawing.Color]::White
  $lInfo = New-Object System.Windows.Forms.Label; $lInfo.SetBounds(12, 441, 376, 20); $lInfo.ForeColor = $grau
  $l = New-Object System.Windows.Forms.Label; $l.Text = 'Notiz zum Video (darf leer bleiben)'; $l.SetBounds(12, 466, 376, 20); $l.ForeColor = Farbe 200 200 205
  $t = New-Object System.Windows.Forms.TextBox; $t.SetBounds(12, 488, 376, 26); $t.BorderStyle = 'FixedSingle'
  $t.BackColor = Farbe 44 44 48; $t.ForeColor = [System.Drawing.Color]::White; $t.Font = New-Object System.Drawing.Font 'Segoe UI', 10.5
  $ok = New-Object System.Windows.Forms.Button; $ok.Text = $(if ($Adresse) { 'Hochladen' } else { 'Behalten' }); $ok.SetBounds(12, 538, 246, 34); $ok.DialogResult = 'OK'
  $weg = New-Object System.Windows.Forms.Button; $weg.Text = 'Wegwerfen'; $weg.SetBounds(266, 538, 122, 34); $weg.DialogResult = 'Abort'
  foreach ($k in @($ok, $weg)) { $k.FlatStyle = 'Flat'; $k.FlatAppearance.BorderSize = 0; $k.Cursor = 'Hand'; $k.Font = New-Object System.Drawing.Font 'Segoe UI Semibold', 9.5 }
  $ok.BackColor = $orange; $ok.ForeColor = [System.Drawing.Color]::Black; $ok.FlatAppearance.MouseOverBackColor = Farbe 255 146 64
  $weg.BackColor = Farbe 52 52 57; $weg.ForeColor = Farbe 235 235 240; $weg.FlatAppearance.MouseOverBackColor = Farbe 70 70 76
  $f.Controls.AddRange(@($(if ($spieler) { $spieler } else { $bild }), $schnitt, $bSpiel, $bAnf, $bEnd, $lZeit, $lHilfe, $titel, $lInfo, $l, $t, $ok, $weg)); $f.AcceptButton = $ok
  if (-not $me) { foreach ($k in @($bSpiel, $bAnf, $bEnd)) { $k.Enabled = $false }; $lHilfe.Text = 'Griffe ziehen = vorne und hinten abschneiden (Abspielen geht hier nicht)' }

  $sp = @{ spielt = $false }
  $zeitzeile = {
    $lang = $schnitt.B - $schnitt.A; $gekuerzt = $schnitt.A -gt 0.05 -or $schnitt.B -lt $schnitt.Dauer - 0.05
    $lZeit.Text = "$(Zeit $schnitt.A) – $(Zeit $schnitt.B)"
    $laenge = if ($gekuerzt) { "Länge $(Zeit $lang) von $(Zeit $schnitt.Dauer)" } else { "Länge $(Zeit $lang)" }
    $lInfo.Text = '{0}  ·  {1}  ·  {2} MB' -f $laenge, $fmt, ([math]::Round($mb, 1).ToString($deu))
  }
  $halt = { if ($me) { $me.Pause() }; $sp.spielt = $false; $bSpiel.Text = [string][char]0xE768 }
  $springe = { param($sek) if ($me) { $me.Position = [TimeSpan]::FromSeconds([math]::Max(0.0, $sek)) } }
  $takt = New-Object System.Windows.Forms.Timer; $takt.Interval = 40
  $takt.Add_Tick({
    if (-not $me -or -not $sp.spielt) { return }
    $p = $me.Position.TotalSeconds
    if ($p -ge $schnitt.B) { & $halt; & $springe $schnitt.B; $p = $schnitt.B }
    $schnitt.SetzePos($p)
  })
  $schnitt.add_Geaendert({ & $halt; & $springe $schnitt.Pos; & $zeitzeile })
  $bSpiel.Add_Click({
    if (-not $me) { return }
    if ($sp.spielt) { & $halt; return }
    if ($schnitt.Pos -lt $schnitt.A -or $schnitt.Pos -ge $schnitt.B - 0.05) { $schnitt.SetzePos($schnitt.A); & $springe $schnitt.A }
    $me.Play(); $sp.spielt = $true; $bSpiel.Text = [string][char]0xE769; $takt.Start()
  })
  $bAnf.Add_Click({ $schnitt.A = [math]::Max(0.0, [math]::Min($schnitt.Pos, $schnitt.B - $schnitt.Luecke)); $schnitt.Invalidate(); & $zeitzeile })
  $bEnd.Add_Click({ & $halt; $schnitt.B = [math]::Min($schnitt.Dauer, [math]::Max($schnitt.Pos, $schnitt.A + $schnitt.Luecke)); $schnitt.SetzePos($schnitt.B); & $springe $schnitt.B; & $zeitzeile })
  & $zeitzeile

  $f.Add_KeyDown({ param($s, $e) if ($e.KeyCode -eq 'Escape') { $f.DialogResult = $script:escWirkung } })
  # Karte sofort zeigen, Video bzw. Standbild erst danach laden (ffmpeg braucht bei voller Grafikkarte ein paar Sekunden)
  $f.Add_Shown({
    if (-not $ProbeKarte) { Unsichtbar $f }; $f.Activate(); $t.Focus(); $f.Refresh()
    if ($me) {
      $me.Add_MediaFailed({ Notiz "Abspielen ging nicht: $($_.ErrorException.Message)"; $sp.spielt = $false
        foreach ($k in @($bSpiel, $bAnf, $bEnd)) { $k.Enabled = $false }; $f.Controls.Remove($spieler); $f.Controls.Add($bild)
        $bild.Image = Standbild $datei ([math]::Max(0.0, $dauer / 2)) })
      $me.Add_MediaOpened({ $me.Pause(); & $springe 0.0 })
      $me.Source = New-Object Uri($datei); $me.Volume = 1; $me.Pause()
    } else { $bild.Image = Standbild $datei ([math]::Max(0.0, $dauer / 2)) }
    if ($ProbeKuerzen) {
      $w = @($ProbeKuerzen.Split(',') | ForEach-Object { [double]::Parse($_, $inv) })
      $schnitt.A = $w[0]; $schnitt.B = [math]::Min($schnitt.Dauer, $w[1]); $schnitt.SetzePos($w[0]); & $zeitzeile
    }
  })
  if ($zuNach -gt 0) {
    $zu = New-Object System.Windows.Forms.Timer; $zu.Interval = $zuNach * 1000
    $zu.Add_Tick({ $zu.Stop(); $f.DialogResult = $(if ($ProbeKuerzen) { 'OK' } else { 'Abort' }) }); $zu.Start()
    $los = New-Object System.Windows.Forms.Timer; $los.Interval = 2000; $los.Add_Tick({ $los.Stop(); $bSpiel.PerformClick() }); $los.Start()
  }
  $erg = $f.ShowDialog()
  $takt.Stop(); $von = $schnitt.A; $bis = $schnitt.B
  if ($me) { try { $me.Stop(); $me.Close(); $me.Source = $null } catch {} }
  $text = $t.Text.Trim(); if ($bild.Image) { $bild.Image.Dispose() }; $f.Dispose()
  if ($erg -eq 'Abort') { return $null }
  if ($von -gt 0.05 -or $bis -lt $dauer - 0.05) {
    if (-not (Kuerzen $datei $von $bis)) { Status 'Kürzen ging nicht, Video bleibt ungekürzt' $rot }
  }
  $script:nurLokal = ($erg -eq 'Ignore')
  return $text
}

function Ablegen($datei, $text) {
  if ($text) { Notiz "Notiz zu $([IO.Path]::GetFileName($datei)): $text" }
  if (-not $Adresse -or $script:nurLokal) { Fertig $true 'lokal'; return }
  Status 'Lade hoch …' $orange; $knopf.Text = 'lädt hoch …'
  try {
    $name = [IO.Path]::GetFileName($datei)
    $url = "$Adresse$(if ($Adresse.Contains('?')) { '&' } else { '?' })name=$([Uri]::EscapeDataString($name))&notiz=$([Uri]::EscapeDataString($text))"
    $client = New-Object System.Net.Http.HttpClient; $client.Timeout = [TimeSpan]::FromMinutes(30)
    $strom = [IO.File]::OpenRead($datei)
    $inhalt = New-Object System.Net.Http.StreamContent($strom)
    $inhalt.Headers.ContentType = New-Object System.Net.Http.Headers.MediaTypeHeaderValue('application/octet-stream')
    $script:hochladen = @{ task = $client.PostAsync($url, $inhalt); client = $client; strom = $strom; datei = $datei }
    $warten.Start()
  } catch { Fertig $false 'Die Upload-Adresse ist nicht erreichbar.' }
}

function Fertig($ok, $grund) {
  $warten.Stop()
  $h = $script:hochladen; $script:hochladen = $null
  if ($h) { try { $h.strom.Dispose() } catch {}; try { $h.client.Dispose() } catch {} }
  $datei = $script:datei
  Grundzustand
  if ($ok) {
    Notiz "Fertig ($grund): $datei"
    Status $(if ($Adresse -and $grund -ne 'lokal') { '✓ Hochgeladen' } else { '✓ Gespeichert in Videos\Aufnahme-Rahmen' }) $gruen
  } else {
    Notiz "Nicht abgelegt: $grund"
    Status 'Nur lokal gespeichert' $orange
    if ($Probe -le 0) {
      $a = [System.Windows.Forms.MessageBox]::Show("$grund`nDas Video ist aber gespeichert und liegt hier:`n`n$datei`n`nOrdner jetzt öffnen?", 'Aufnahme-Rahmen', 'YesNo')
      if ($a -eq 'Yes') { Start-Process explorer.exe "/select,`"$datei`"" }
    }
  }
  if ($Probe -gt 0) {
    Set-Content -LiteralPath (Join-Path $Ordner 'probe-ergebnis.txt') -Value "ok=$ok`ndatei=$datei`ngrund=$grund`nwegpunkte=$($script:kf.Count)" -Encoding UTF8
    Schliessen; return
  }
  $zurueck.Start()
}

$uhr = New-Object System.Windows.Forms.Timer; $uhr.Interval = 500
$uhr.Add_Tick({
  $script:blink = -not $script:blink
  $sek = [int][math]::Floor($script:sw.Elapsed.TotalSeconds)
  $knopf.Wert = '{0:00}:{1:00}' -f [int][math]::Floor($sek / 60), ($sek % 60)
  $knopf.WertFarbe = $(if ($script:blink) { Farbe 255 205 200 } else { [System.Drawing.Color]::White }); $knopf.Invalidate()
  if ($script:ff -and $script:ff.HasExited) {
    $uhr.Stop(); Notiz "ffmpeg brach ab: $($script:ff.StandardError.ReadToEnd())"; $script:ff = $null; $null = $ebene.ZensurStopp(); foreach ($f in Fenster) { Sichtbar $f }
    if ($script:pcWav) { $script:pc.Stopp() }
    Beenden $script:geraeteProz 'Kamera/Mikro'; $script:geraeteProz = $null
    [System.Windows.Forms.MessageBox]::Show("Die Aufnahme ist abgebrochen. Was bis dahin gefilmt war, liegt in:`n$RohOrdner", 'Aufnahme-Rahmen') | Out-Null
    Grundzustand
  }
})
$warten = New-Object System.Windows.Forms.Timer; $warten.Interval = 300
$warten.Add_Tick({
  $h = $script:hochladen; if (-not $h -or -not $h.task.IsCompleted) { return }
  if ($h.task.IsFaulted -or $h.task.IsCanceled) { Fertig $false "Die Upload-Adresse antwortet nicht ($Adresse)."; return }
  $r = $h.task.Result
  $body = try { $r.Content.ReadAsStringAsync().Result } catch { '' }
  if ($r.IsSuccessStatusCode) { Fertig $true $body } else { Fertig $false "Die Upload-Adresse hat das Video abgelehnt ($([int]$r.StatusCode)): $body" }
})
$zurueck = New-Object System.Windows.Forms.Timer; $zurueck.Interval = 5000
$zurueck.Add_Tick({ $zurueck.Stop(); if (-not $script:ff -and -not $script:hochladen -and -not $script:nach) { Grundzustand } })

function AufnahmeKnopf {
  if ($script:ff) { AufnahmeStoppen }
  elseif ($script:zaehlt -gt 0) { ZaehlenAbbrechen }
  elseif (-not $script:hochladen -and -not $script:nach -and $knopf.Enabled) { ZaehlenStarten }
}

# ------------------------------------------------ Bedienung
$knopf.Add_Click({ AufnahmeKnopf })
$bHoch.Add_Click({ FormatSetzen '9x16' }); $bQuer.Add_Click({ FormatSetzen '16x9' }); $bFrei.Add_Click({ FormatSetzen 'frei' })
$bZoom.Add_Click({ ZoomUmschalten }); $bStufe.Add_Click({ StufeWechseln })
$bStift.Add_Click({ Malmodus 1 }); $bRechteck.Add_Click({ Malmodus 2 }); $bPfeil.Add_Click({ Malmodus 3 }); $bZensur.Add_Click({ Malmodus 4 })
$bLoeschen.Add_Click({ $ebene.Loeschen() }); $bMaus.Add_Click({ MausUmschalten })
$bEinrasten.Add_Click({ EinrastenKnopf })
$bZahnrad.Add_Click({ Start-Process explorer.exe "`"$Ordner`"" })
$bMikro.Add_Click({ MikroMenue }); $bKamera.Add_Click({ KameraMenue })
$bPc.Add_Click({ Umschalten 'pcton' }); $bFps.Add_Click({ Umschalten 'fps' })
$bSparsam.Add_Click({ Umschalten 'sparsam' }); $bAbdunkeln.Add_Click({ Umschalten 'abdunkeln' })
function Schliessen {
  foreach ($id in 1..10) { try { $tasten.Abmelden($id) } catch {} }
  try { $zeiger.Aus() } catch {}
  $ebene.Close(); $zensurAnz.Close(); $zeiger.Close(); $rahmenF.Close(); $leiste.Close()
}
$bZu.Add_Click({ if (-not $script:ff -and -not $script:nach -and -not $script:hochladen) { Schliessen } })

$script:ziehen = $false
# Verschieben geht auch während der Aufnahme (dann nur innerhalb des gefilmten Bildschirms, Größe bleibt fest)
$ziehenStart = { param($s, $e) if ($script:nach -or $script:hochladen -or $e.Button -ne 'Left') { return }; $script:ziehen = $true; $script:start = [System.Windows.Forms.Cursor]::Position; $script:sx = $script:x; $script:sy = $script:y }
$ziehenBewegen = { if ($script:ziehen) { $p = [System.Windows.Forms.Cursor]::Position
    RahmenNach ($script:sx + $p.X - $script:start.X) ($script:sy + $p.Y - $script:start.Y) } }
$ziehenEnde = { if ($script:ziehen) { $script:ziehen = $false; Sync; WegMerken } }
function RahmenNach($px, $py) {
  $ziel = if ($script:ff) { InBildschirm $px $py } else { New-Object System.Drawing.Point([int]$px, [int]$py) }
  $rahmenF.Location = $ziel
  $script:x = $rahmenF.Left; $script:y = $rahmenF.Top; LeisteSetzen; Abdunkeln
  if ($script:ff) { $ebene.Setze($rahmenF.Bounds); WegMerken }
}
foreach ($c in @($griff, $leiste)) {
  $c.Add_MouseDown($ziehenStart); $c.Add_MouseMove($ziehenBewegen); $c.Add_MouseUp($ziehenEnde)
}
$griff.Add_MouseEnter({ if ([System.Windows.Forms.Form]::ActiveForm -ne $leiste) { $leiste.Activate() }; $leiste.ActiveControl = $null })
# Mausrad auf der Leiste = Rahmen größer/kleiner
$leiste.Add_MouseWheel({ param($s, $e) if (-not $script:ff) { GroesseRad $e.Delta } })
$leiste.Add_FormClosing({ if ($script:ff) { try { $script:ff.StandardInput.Write('q'); $script:ff.StandardInput.Close(); $script:ff.WaitForExit(15000) | Out-Null } catch {} }
  if ($script:geraeteProz) { try { $script:geraeteProz.StandardInput.Write('q'); $script:geraeteProz.StandardInput.Close(); $script:geraeteProz.WaitForExit(15000) | Out-Null } catch {} }
  if ($script:pcWav) { try { $script:pc.Stopp() } catch {} } })

# Tastenkürzel (Alt+Buchstabe, gelten überall)
$tasten = New-Object Tasten
$tasten.add_Gedrueckt({
  try {
    switch ($tasten.Letzte) {
      1 { AufnahmeKnopf } 2 { ZoomUmschalten } 3 { Malmodus 1 } 4 { Malmodus 2 } 5 { Malmodus 3 }
      6 { $ebene.Loeschen() } 7 { MausUmschalten } 8 { if ($ebene.Modus -gt 0) { Malmodus $ebene.Modus } }
      9 { Einrasten ([System.Windows.Forms.Cursor]::Position) } 10 { Malmodus 4 }
    }
  } catch { Notiz "Taste: $_" }
})
$belegung = @{ 1 = 0x41; 2 = 0x5A; 3 = 0x53; 4 = 0x52; 5 = 0x50; 6 = 0x4C; 7 = 0x4D; 9 = 0x57; 10 = 0x56 }
$namen = @{ 1 = 'Alt+A'; 2 = 'Alt+Z'; 3 = 'Alt+S'; 4 = 'Alt+R'; 5 = 'Alt+P'; 6 = 'Alt+L'; 7 = 'Alt+M'; 9 = 'Alt+W'; 10 = 'Alt+V' }
foreach ($id in $belegung.Keys) {
  if (-not $tasten.Anmelden($id, 1, $belegung[$id])) {
    Notiz "Tastenkürzel $id belegt"
    if ($namen[$id]) { TasteBelegt $namen[$id] }
  }
}

# ------------------------------------------------ Start
foreach ($st in $schatten) { $st.Bounds = New-Object System.Drawing.Rectangle(-32000, -32000, 1, 1); $st.Show() }
$ebene.Show(); $zensurAnz.Show(); Unsichtbar $zensurAnz; $rahmenF.Show()
$zahl.Show(); $zahl.Hide()
$rahmenF.Verhaeltnis = switch ($Format) { '9x16' { 9 / 16 } '16x9' { 16 / 9 } default { 0 } }
if ($startH -gt 0 -or $startB -gt 0) {
  $h = if ($startH -gt 0) { $startH } else { $startB / $rahmenF.Verhaeltnis }
  $w = if ($startB -gt 0) { $startB } elseif ($rahmenF.Verhaeltnis -gt 0) { $h * $rahmenF.Verhaeltnis } else { $h }
  $w = Gerade $w; $h = Gerade $h
  $sx = if ($startX -ge 0) { $startX } else { [int](($scr.Width - $w) / 2) }; $sy = if ($startY -ge 0) { $startY } else { 0 }
  $rahmenF.Bounds = New-Object System.Drawing.Rectangle($sx, $sy, $w, $h); Sync
} else {
  $script:x = [int]($scr.Width / 2 - 405); $script:y = 0; $script:breite = 810; $script:hoehe = 1440
  FormatSetzen $Format
  if ($startX -ge 0 -or $startY -ge 0) { $rahmenF.Location = New-Object System.Drawing.Point($(if ($startX -ge 0) { $startX } else { $rahmenF.Left }), $(if ($startY -ge 0) { $startY } else { $rahmenF.Top })); Sync }
}
$zeiger.Show(); $zeiger.Hide()

if ($Probe -gt 0) {
  $script:probeStart = Get-Date
  $probeUhr = New-Object System.Windows.Forms.Timer; $probeUhr.Interval = 100
  $script:probeSchritte = @{}
  $probeUhr.Add_Tick({
    $t = ((Get-Date) - $script:probeStart).TotalSeconds
    if (-not $script:probeSchritte.start -and $t -ge 1.5) {
      $script:probeSchritte.start = $true
      if ($ProbeEinrasten) { Einrasten ([System.Windows.Forms.Cursor]::Position) }
      if ($ProbeMaus) { $zeiger.FesterPunkt = New-Object System.Drawing.Point(($script:x + [int]($script:breite * 0.7)), ($script:y + [int]($script:hoehe * 0.6))); $zeiger.An() }
      AufnahmeStarten
      if (-not $script:ff) { Set-Content -LiteralPath (Join-Path $Ordner 'probe-ergebnis.txt') -Value "ok=False`ngrund=Start ging nicht" -Encoding UTF8; $probeUhr.Stop(); Schliessen; return }
      $script:probeAuf = Get-Date
    }
    if (-not $script:probeAuf) { return }
    $a = ((Get-Date) - $script:probeAuf).TotalSeconds
    if ($ProbeZeichnen -and -not $script:probeSchritte.zeichnen -and $a -ge 0.8) { $script:probeSchritte.zeichnen = $true; $ebene.TestFiguren() }
    if ($ProbeZensur -and -not $script:probeSchritte.zensur -and $a -ge 1.0) { $script:probeSchritte.zensur = $true; $ebene.ZensurTest() }
    if ($ProbeVerschieben -and $a -ge 1.0 -and $a -le 3.2) {
      if (-not $script:probeSchritte.wegAb) { $script:probeSchritte.wegAb = @($script:x, $script:y) }
      $k = [math]::Min(1.0, ($a - 1.0) / 2.0); $ab = $script:probeSchritte.wegAb
      RahmenNach ($ab[0] + 500 * $k) ($ab[1] + 200 * $k) }
    if ($ProbeMaus -and -not $script:probeSchritte.klick -and $a -ge 1.0) { $script:probeSchritte.klick = $true; $zeiger.Klick() }
    if ($ProbeZoom -and -not $script:probeSchritte.zoomAn -and $a -ge 1.5) {
      $script:probeSchritte.zoomAn = $true; $script:probePunkt = @(($script:breite * 0.3), ($script:hoehe * 0.3)); ZoomUmschalten }
    if ($ProbeZoom -and $a -ge 2.6 -and $a -le 3.1) {   # Maus wandert schnell ans andere Ende, Kamera soll weich folgen
      $k = ($a - 2.6) / 0.5; $script:probePunkt = @(($script:breite * (0.3 + 0.45 * $k)), ($script:hoehe * (0.3 + 0.4 * $k))) }
    if ($ProbeZoom -and -not $script:probeSchritte.zoomAus -and $a -ge ($Probe - 1.5)) { $script:probeSchritte.zoomAus = $true; ZoomUmschalten }
    if (-not $script:probeSchritte.stopp -and $a -ge $Probe) { $script:probeSchritte.stopp = $true; $probeUhr.Stop(); AufnahmeStoppen }
  })
  $probeUhr.Start()
}
if ($NurZeigen) {
  $zuUhr = New-Object System.Windows.Forms.Timer; $zuUhr.Interval = 8000
  $zuUhr.Add_Tick({ $zuUhr.Stop(); Schliessen }); $zuUhr.Start()
}

if ($ProbeKarte) {
  # nur die Vorschau-Karte für eine fertige Datei zeigen (Bildschirmfoto), nach 8 s zu
  $kartenUhr = New-Object System.Windows.Forms.Timer; $kartenUhr.Interval = 600
  $kartenUhr.Add_Tick({ $kartenUhr.Stop(); $null = Fragen $ProbeKarte 8; Schliessen }); $kartenUhr.Start()
}

Anordnen; LeisteSetzen; Anzeige; OptAnzeige; Abdunkeln
if ($Probe -le 0 -and -not $ProbeKarte) { Status 'Bereit  ·  Alt+A startet die Aufnahme' $grau }
[System.Windows.Forms.Application]::Run($leiste)
