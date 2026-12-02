"""Static checks of Slot Draw (SlotDraw/): an indicator with drawing tools and alerts that has no trading code at all.
Run: python tests/test_slot_draw.py   (or pytest)"""
import pathlib
import re
import sys

TOOL = pathlib.Path(__file__).resolve().parent.parent / "MQL5" / "Indicators" / "SlotDraw"
TRADE = ["OrderSend", "OrderSendAsync", "CTrade", "Trade.mqh", "PositionClose", "PositionModify", "OrderModify", "OrderDelete",
         "TRADE_ACTION", "MqlTradeRequest", "OrderCheck"]


def _src(name):
    return (TOOL / name).read_text(encoding="utf-8")


def test_no_trading_code():
    files = list(TOOL.glob("*.mq5")) + list(TOOL.glob("*.mqh"))
    assert len(files) >= 3, files
    for f in files:
        src = f.read_text(encoding="utf-8")
        for w in TRADE:
            assert re.search(r"\b" + re.escape(w) + r"\b", src) is None, f"{f.name}: {w}"


def test_is_an_indicator_and_restores_the_chart():
    main = _src("SlotDraw.mq5")
    assert "#property indicator_chart_window" in main and "MessageBox(" not in main      # indicators cannot open dialogs
    deinit = main[main.index("void OnDeinit("):main.index("int OnCalculate(")]
    for w in ("CHART_MOUSE_SCROLL, true", "ObjectsDeleteAll(0, SD)"):
        assert w in deinit, w
    assert "CHART_EVENT_MOUSE_MOVE, false" not in deinit and "CHART_EVENT_MOUSE_WHEEL, false" not in deinit


def test_no_link_to_the_risk_panel():
    # 1.31: Slot Draw is on its own: no names, settings or flags of the Slot Risk Manager, no Enter key (the panel's too)
    files = list(TOOL.glob("*.mq5")) + list(TOOL.glob("*.mqh"))
    for f in files:
        src = f.read_text(encoding="utf-8")
        words = ('"RM_', "RM_S_", "RM_UI_PANEL", "RM_Lang", "SD_SEND", "SD_BUSY", "CHART_QUICK_NAVIGATION", "Slot Risk Manager")
        if f.name == "SD_Lang.mqh":                                                    # phrase text only (shared Persian sentences)
            words = ("RM_S_", "RM_UI_PANEL", "SD_SEND", "SD_BUSY", "CHART_QUICK_NAVIGATION", "GlobalVariable")
        for w in words:
            assert w not in src, f"{f.name}: {w}"
    main = _src("SlotDraw.mq5")
    assert "k == 13" not in main
    move = main[main.index("if(id == CHARTEVENT_MOUSE_MOVE)"):main.index("if(id == CHARTEVENT_MOUSE_WHEEL)")]
    assert "ForeignAt(mx, my)" in move and "g_fpress" in move                             # other programs' lines and panels keep the mouse


def test_alerts_one_chart_and_rate():
    main = _src("SlotDraw.mq5")
    run = main[main.index("void AlertsRun()"):main.index("// ---------------- events")]
    assert "AlertOwner()" in run and "TimeCurrent() - d.fired < 60" in run               # no duplicates, at most once a minute
    assert "d.armed = false" in main[main.index("void Fire("):main.index("void AlertsRun()")]


def test_clean_edges_no_dark_rim():
    # 1.10: CCanvas makes soft edges opaque and black on a see-through layer (a dark rim); every stroke and text goes through CSurf
    main, gfx = _src("SlotDraw.mq5"), _src("SD_Gfx.mqh")
    for w in (".LineThick(", ".LineAA(", ".TextOut(", ".FillCircle(", ".FillRectangle(", ".CircleAA(", ".FillPolygon(", ".PixelSet("):
        assert w not in main, w
    assert "class CSurf : public CCanvas" in gfx and "void              Mix(" in gfx
    assert "COLOR_FORMAT_XRGB_NOALPHA" in gfx                                            # text: coverage mask, then blended


def test_toolbar_moves_turns_and_reorders():
    main = _src("SlotDraw.mq5")
    for w in ('"SD_TBX"', '"SD_VERT"', '"SD_BS"', "void MoveItem(", "int InsertAt(", 'g_zdown == "GRIP"', 'g_zdown == "CHEAD"'):
        assert w in main, w
    assert '"EYE"' in main and 'id == "EYE"' in main                                     # hide / show is an eye


def test_styles_kept_for_all_symbols_and_templates():
    main, core = _src("SlotDraw.mq5"), _src("SD_Core.mqh")
    assert '"SlotDraw\\\\settings.txt"' in main and '"tpl:"' in main and '"def:"' in main
    assert "string DStyle(CDraw *d)" in core and "void DStyleApply(" in core
    save = main[main.index("void SaveFile()"):main.index("void LoadFile()")]
    assert "#def" not in save                                                             # 1.00 kept styles per symbol


def test_gann_box_and_rectangle_options():
    core, main = _src("SD_Core.mqh"), _src("SlotDraw.mq5")
    for w in ("int GLevels(", "gmask", "bool     mid;", "color    dclr;"):
        assert w in core, w
    for w in ('"GLP"', '"GLT"', '"GCOL"', '"MID"', '"POC"', '"VAV"', '"DCL"'):
        assert w in main, w


def test_short_words_in_its_own_table():
    # "Off", "Up", "Top" ... are in Slot Draw's own Persian table
    sd = _src("SD_Lang.mqh")
    for w in ('"Off"', '"Up"', '"Top"', '"Bottom"', '"Reset"', '"Glass"'):
        assert w in sd, w


def test_new_tools_and_groups():
    core, main = _src("SD_Core.mqh"), _src("SlotDraw.mq5")
    for w in ("T_FIB", "T_FIBX", "T_CHAN", "T_LONG", "T_SHORT", "T_AVWAP", "bool VwCompute(", "int TfBucket()", "bool Visible("):
        assert w in core, w
    for w in ("int GrTools(", "void Flyout()", "void SvpBuild()", "int ListBody(", "int Picker(", "void BandSelect(", "int TfChips("):
        assert w in main, w


def test_area_drawings_hold_only_at_their_edges():
    main = _src("SlotDraw.mq5")
    hit = main[main.index("int HitTest("):main.index("// ---------------- tools and their groups")]
    assert "inside_ok = IsTarget(i)" in hit and "NearRect(" in hit                       # inside a box only once it is selected


def test_hotkeys_are_shift_letters_and_chart_is_restored():
    main = _src("SlotDraw.mq5")
    keys = main[main.index("if(id == CHARTEVENT_KEYDOWN)"):]
    assert "shift && !ctrl && HotTool(k) > 0" in keys and "ctrl && k == 'C'" in keys and "ctrl && k == 'V'" in keys
    assert "Shift+Q" in main


def test_other_charts_reload_after_a_save():
    main = _src("SlotDraw.mq5")
    save = main[main.index("void SaveFile()"):main.index("void LoadFile()")]
    assert "RevKey(_Symbol)" in save
    assert "rv != g_rev && !g_save" in main[main.index("void OnTimer()"):]


def test_chart_navigation_and_restore():
    main = _src("SlotDraw.mq5")
    for w in ("void ResetChart()", "void GoNow()", "void PanMove(", "void WheelZoom(", "void PriceZoom(", "void NavButtons()",
              "if(id == CHARTEVENT_MOUSE_WHEEL)", "k == 'Q'"):
        assert w in main, w
    reset = main[main.index("void ResetChart()"):main.index("string OrigKey(")]
    assert "CHART_SCALEFIX, false" in reset and "CHART_AUTOSCROLL, true" in main[main.index("void GoNow()"):]
    init = main[main.index("int OnInit()"):main.index("void OnDeinit(")]
    assert 'g_nav = GV("SD_FREE2", 1) != 0' in init and 'g_halo = GV("SD_HALO", 0) != 0' in init
    assert '"SD_V131_"' in init and "OrigRestore();" in init                              # once: the chart as before 1.30
    guard = main[main.index("void ScrollGuard("):main.index("// ---------------- copy, paste")]
    assert "off ? 0 : 1" in guard and "g_scroll_orig" not in guard


def test_moving_goes_by_candles_and_box_handles():
    # 1.32: a moved drawing keeps its place among the candles (no stretch or flip over gaps), no magnet on the whole drawing
    main = _src("SlotDraw.mq5")
    drag = main[main.index("void Drag(const int mx"):main.index("// Shift + drag on the chart")]
    assert "IdxTime(g_sb[o + i] - db)" in drag and "pr - g_p0raw" in drag and "(long)t - (long)g_t0" not in drag
    assert "int nh = d.type == T_BOX ? 6 : 4;" in main and "else if(g_dh == 4) d.t[0] = t;" in main
    assert "CHART_BEGIN" not in main                                                       # relative moves only
    assert "double glow = !g_halo ? 0.0" in main and "g_front.m_crisp = false;" in main     # 1.60: always smooth
    assert "bool              m_crisp;" in _src("SD_Gfx.mqh")


def test_ray_ruler_touch_history():
    core, main = _src("SD_Core.mqh"), _src("SlotDraw.mq5")
    for w in ("#define T_RAY", "#define T_RULER", "#define AL_TOUCH", "bool     pin;"):
        assert w in core, w
    for w in ("bool DropRulers()", "double TouchTol()", "void HistAdd(", "int HistBody(", '"SlotDraw\\\\alert_history.txt"'):
        assert w in main, w
    save = main[main.index("void SaveFile()"):main.index("void LoadFile()")]
    assert "g_d[i].type != T_RULER || g_d[i].pin" in save                                    # a passing ruler is not kept
    fire = main[main.index("void Fire(CDraw *d"):main.index("double TouchTol()")]
    assert "Notify(" in fire and "d.armed = false" in fire
    note = main[main.index("void Notify("):main.index("void Fire(CDraw *d")]
    assert "SendNotification(" in note and "HistAdd(" in note                                # every alert: phone and history


def test_auto_levels_sessions_gaps():
    main = _src("SlotDraw.mq5")
    for w in ("void LevelsBuild()", "void SesBoxBuild()", "void FvgBuild()", "void NewsBuild()", "void SpBuild()", "void SessionPanel()",
              "int AutoBody(", "CalendarValueHistory(", '"MKT"'):
        assert w in main, w
    run = main[main.index("void AlertsRun()"):main.index("// ---------------- events")]
    assert "g_lv_fired" in run                                                               # a level alert once per day
    for w in ("OrderSend", "CTrade", "TRADE_ACTION"):
        assert w not in main


def test_inverted_chart_draws_and_is_restored():
    main = _src("SlotDraw.mq5")
    for w in ('"INV"', "k == 'I'", "void InvChart()", "void InvScale()", "void InvBadge()", "InvRescue();"):
        assert w in main, w
    # every chart setting it hides is kept first and put back
    for p in ("CHART_COLOR_CANDLE_BULL", "CHART_COLOR_CANDLE_BEAR", "CHART_SHOW_PRICE_SCALE", "CHART_SHOW_GRID",
              "CHART_SHOW_BID_LINE", "CHART_SHOW_TRADE_LEVELS"):
        assert p in main[main.index("ENUM_CHART_PROPERTY_INTEGER IV_P"):main.index("long    g_ivo")], p
    deinit = main[main.index("void OnDeinit("):main.index("int OnCalculate(")]
    assert "InvRestore();" in deinit and "REASON_CHARTCHANGE" in deinit
    # 1.70: drawing, editing, pasting and undo work on the inverted chart too
    for fn in ("void ToolOn(", "void Paste()", "void DeleteSel()", "void Undo()"):
        body = main[main.index(fn):]
        assert "if(g_inv" not in body[:body.index("\n  }")], fn
    press = main[main.index("void Press("):main.index("void Drag(")]
    assert "if(g_inv)" not in press
    # other programs' objects: hidden and drawn upside down; put back on exit, on Shift+I and after a crash
    assert "MirShow();" in deinit and deinit.index("MirShow();") < deinit.index("InvRestore();")
    inv = main[main.index("void InvSet(const bool on)"):]
    assert "MirShow();" in inv[:inv.index("\n  }\n")]
    init = main[main.index("int OnInit("):main.index("void OnDeinit(")]
    assert "MirLoad(true);" in init and "MirLoad(false);" in init
    # only their visibility is changed: never their prices, times, colours or texts, never deleted
    mir = main[main.index("bool MirType("):]
    mir = mir[:mir.index("// ---------------- auto (1.40)")]
    for w in ("ObjectSetDouble(", "ObjectSetString(", "ObjectMove(", "ObjectDelete(", "ObjectCreate("):
        assert w not in mir, w
    sets = re.findall(r"ObjectSetInteger\(0, [^,]+, (\w+)", mir)
    assert sets and set(sets) == {"OBJPROP_TIMEFRAMES"}, sets
    assert "void MirDraw()" in mir and "void InvTrades()" in mir
    # other programs' objects are found where MetaTrader draws them, not mirrored
    foreign = main[main.index("bool ForeignAt("):main.index("void Need()")]
    assert "XY(" not in foreign.replace("XYRaw(", "")


def test_170_movable_quick_bar_and_card_closed_by_default():
    main = _src("SlotDraw.mq5")
    assert re.search(r'#property version   "1\.[7-9]\d"', main)
    # the quick bar has a grip: drag moves it (kept for every drawing and the next start), double click puts it back
    for w in ('"QBGRIP"', "g_mode = 9;", 'GlobalVariableSet("SD_QBX", g_qbx);', 'GlobalVariableSet("SD_QBX", -1);'):
        assert w in main, w
    ui = main[main.index("void Ui(const string id)"):]
    grip = ui[ui.index('if(id == "QBGRIP")'):]
    assert "g_qb_click" in grip[:grip.index("return;")]
    # the card is closed by default: only the gear (and the text tool, the colour picker) open it
    assert "g_cardoff" not in main
    for w in ("bool CardOn()", "void CardOpen()", "void CardClose()", 'GlobalVariableDel("SD_CARDOFF");'):
        assert w in main, w
    card = main[main.index("void Card()"):]
    assert "!CardOn()" in card[:card.index("\n  }\n")]
    draw = main[main.index("void RenderDraw()"):main.index("void RenderUi()")]
    assert draw.index("InvChart();") < draw.index("MirDraw();") < draw.index("InvTrades();")
    assert "OrderSend" not in main and "CTrade" not in main


def test_labels_templates_quick_bar_and_smooth_text():
    main, core, gfx = _src("SlotDraw.mq5"), _src("SD_Core.mqh"), _src("SD_Gfx.mqh")
    # smooth: the halo switch is only the glow
    assert "g_front.m_crisp = false;" in main and "m_crisp = !g_halo" not in main
    assert "int               WriteRot(" in gfx and "m_gam[" in gfx
    # labels: place, text colour, size, bold, price (on / off), along the line; kept with the look
    for k in ("|lh=", "|lv=", "|tc=", "|lfs=", "|lb=", "|lpx=", "|lr="):
        assert k in core, k
    for w in ("void LineLabel(", "void VLabel(", "void BoxLabel(", '"LBH"', '"LBV"', '"LBF"', '"LBP"', '"LBR"', '"TXC"'):
        assert w in main, w
    # templates by name: up to 50 a tool, A to Z, menu, export / import, tool lists, Shift+1..9
    for w in ("#define TPL_MAX 50", "int TplList(", "bool TplSaveAs(", "void TplExport()", "void TplImport()",
              '"MNSAVE"', '"MNDEF"', '"MNT"', '"MNX"', 'ED_TPN', '"FLYP"', "TplHot(k - '1')", "|nm=Template "):
        assert w in main, w
    assert "Up to 8 templates per tool" not in main                       # the old limit and chips are gone
    # the quick bar over the selected drawing; the card can be hidden from it
    for w in ("void QuickBar()", '"QBTPL"', '"QBCLR"', '"QBW"', '"QBST"', '"QBLCK"', '"QBDEL"', '"QBSET"', "SD_CARDOFF"):
        assert w in main, w
    ui = main[main.index("void RenderUi()"):main.index("void Render()")]
    assert ui.index("Card();") < ui.index("QuickBar();") < ui.index("Menu();") < ui.index("FieldSweep();")
    assert "OrderSend" not in main and "CTrade" not in main


def test_171_candle_countdown():
    main = _src("SlotDraw.mq5")
    assert re.search(r'#property version   "1\.(7[1-9]|[89]\d)"', main)
    for w in ("datetime CdClose()", "bool CdOpen(", "string CdText(", "void CdRun(", '"CDN"', 'GV("SD_CD", 1)',
              '"Candle countdown"', "PERIOD_MN1"):
        assert w in main, w
    run = main[main.index("void CdRun("):]
    run = run[:run.index("\n  }\n")]
    # server time keeps running between ticks; hidden outside the trading sessions
    assert "TimeTradeServer()" in run and "TimeCurrent()" not in run and "CdOpen(now)" in run
    assert "MkCache(now);" in main[main.index("bool CdOpen("):main.index("string CdText(")]      # 1.80: the merged trading hours
    # its own small layer, made after the drawings and before the toolbar (the toolbar covers it)
    lay = main[main.index("bool Layers()"):main.index("// ---------------- selection")]
    assert lay.index("g_front.CreateBitmapLabel") < lay.index("g_cdc.CreateBitmapLabel") < lay.index("g_ui.CreateBitmapLabel")
    # follows the chart in the same frame, and the clock from the timer; removed with the indicator
    assert "CdRun(false);" in main[main.index("void Render()"):main.index("void Changed()")]
    timer = main[main.index("void OnTimer()"):]
    assert "CdRun();" in timer[:timer.index("\n  }\n")]
    deinit = main[main.index("void OnDeinit("):main.index("int OnCalculate(")]
    assert "g_cdc.Destroy();" in deinit
    assert "OrderSend" not in main and "CTrade" not in main


def test_180_market_hours_in_the_users_time_zone():
    main = _src("SlotDraw.mq5")
    assert '#property version   "1.80"' in main
    # time zones: server, this computer, fixed ones with their daylight saving (US, Europe, Australia)
    for w in ("#define TZ_N 16", '"Tehran"', "TZ_B[TZ_N]", "TZ_R[TZ_N]", "bool DstOn(", "int SunDay(", "long SrvOff()",
              "datetime ShowT(", "string TzLabel()", "TimeGMTOffset()", '"TZP"', '"TZN"'):
        assert w in main, w
    # the symbol's trading hours from the broker, merged; the exchanges' official hours; holidays from the calendar
    mk = main[main.index("void MkCache("):main.index("datetime XcSrv(")]
    assert "SymbolInfoSessionTrade(" in mk
    for w in ('string  XC_NM[4] = {"Sydney", "Tokyo", "London", "New York"};', "void XcList(", "bool XcNow(", "void HolBuild()",
              "CALENDAR_TYPE_HOLIDAY", "void MkLines()", "void XlBuild()", "void MkAlerts()"):
        assert w in main, w
    # every time in the session panel goes through the chosen zone (news, session times, the clock)
    sp = main[main.index("void SpBuild()"):main.index("void NewsAlerts()")]
    assert "MkLines();" in sp and "HolBuild();" in sp and "TimeToString(g_nwT" not in sp
    assert "Hhmm(a)" not in sp and "SesHm(day0, a)" in sp
    body = main[main.index("int SpBody("):main.index("void SessionPanel()")]
    assert 'int ord[4] = {3, 0, 1, 2};' in body                       # market hours first
    # the Auto card's fourth tab; settings kept in settings.txt
    assert 'string tn[4] = {"Levels", "Sessions", "Gaps", "Market"};' in main
    assert 'StringFormat("mkt:' in main and 'StringFind(ln, "mkt:") == 0' in main
    # alerts: before close one chart per symbol, before an exchange opens one chart in all
    al = main[main.index("void MkAlerts()"):]
    al = al[:al.index("\n  }\n")]
    assert "AlertOwner()" in al and "GlobalVariableSetOnCondition(" in al and al.count("Notify(") == 2
    assert "MkAlerts();" in main[main.index("void OnTimer()"):]
    # the countdown shows the time until the market opens when it is closed
    run = main[main.index("void CdRun("):]
    assert '"Market closed"' in run[:run.index("\n  }\n")]
    assert "OrderSend" not in main and "CTrade" not in main


if __name__ == "__main__":
    fails = 0
    for name, fn in list(globals().items()):
        if name.startswith("test_") and callable(fn):
            try:
                fn()
                print("ok  ", name)
            except AssertionError as ex:
                fails += 1
                print("FAIL", name, ex)
    sys.exit(1 if fails else 0)
