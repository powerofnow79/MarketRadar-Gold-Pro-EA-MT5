//+------------------------------------------------------------------+
//|                                          MarketRadar_Gold_EA.mq5 |
//|                     MarketRadar AI — Institutional Gold (XAUUSD) |
//|     v2.00: Pro Realtime Visual Dashboard + Causal Gold Engine    |
//+------------------------------------------------------------------+
#property copyright "MarketRadar AI"
#property link      "https://marketradarai.tech"
#property version   "2.00"
#property strict

#include <Trade\Trade.mqh>

//--- 1. Risk & Capital Protection
input group "=== 1. QUẢN LÝ VỐN & BẢO VỆ TÀI KHOẢN (RISK & SAFETY) ==="
input double   InpRiskPercent        = 1.0;       // Rủi ro mỗi lệnh (% Equity)
input double   InpFixedLot           = 0.0;       // Lot cố định (0 = Tự động tính theo % Risk)
input double   InpMaxLot             = 2.0;       // Giới hạn Lot tối đa mỗi lệnh
input double   InpMaxSpreadUsd       = 0.45;      // Spread tối đa cho phép ($) (VD: 0.45 = 4.5 pips Vàng)
input double   InpDailyMaxLossPct    = 3.0;       // Khóa Bot trong ngày nếu lỗ vượt (% Balance đầu ngày)
input int      InpMaxOpenTrades      = 1;         // Số lệnh mở tối đa cùng lúc
input int      InpCooldownBars       = 2;         // Số nến nghỉ sau khi đóng lệnh
input ulong    InpMagicNumber        = 20260888;  // Magic Number định danh Bot

//--- 2. Gold Trading Session Filter
input group "=== 2. LỌC PHIÊN GIAO DỊCH VÀNG (SERVER TIME) ==="
input bool     InpUseSessionFilter   = true;      // Bật lọc phiên (Phiên Âu - Mỹ, tránh giờ Rollover)
input int      InpSessionStartHour   = 7;         // Giờ bắt đầu mở lệnh (Giờ Server sàn MT5)
input int      InpSessionEndHour     = 20;        // Giờ kết thúc mở lệnh mới (Giờ Server sàn MT5)
input bool     InpAvoidFridayLate    = true;      // Ngừng mở lệnh chiều tối Thứ 6 (tránh Gap cuối tuần)
input int      InpFridayCutoffHour   = 18;        // Giờ ngừng mở lệnh Thứ 6

//--- 3. Quant-Optimized Causal Gold Strategy Engines (M15 Recommended)
input group "=== 3. ĐỘNG CƠ TÍN HIỆU MARKETRADAR GOLD (ZERO LOOK-AHEAD) ==="
input ENUM_TIMEFRAMES InpTimeframe   = PERIOD_M15;// Khung giao dịch chính (Tối ưu nhất: M15)
input bool     InpUseKcxPanicEntry   = true;      // [Engine 1] Bắt nhịp KCX Panic Dip thuận xu hướng EMA 200
input bool     InpUsePullbackEma30   = true;      // [Engine 2] Bắt nhịp Pullback test EMA 30 + SuperTrend + ADX
input bool     InpUseDiamondBottom   = true;      // [Engine 3] Bắt đáy Diamond Bottom (Siêu Đáy / Đáy Mạnh + KSI)
input bool     InpUseRadarBreakout   = false;     // [Engine 4] Vào thẳng khi Radar >= 76 (Mặc định Tắt tránh FOMO)
input double   InpMinAdxTrend        = 20.0;      // Ngưỡng ADX(14) tối thiểu cho Engine Pullback
input double   InpKsiBigBoyMult      = 1.25;      // Ngưỡng đột biến KSI Cá Mập cho Vàng (Chuẩn Gold: 1.25x)
input double   InpMinVolRatio        = 0.90;      // Tỷ lệ Volume tối thiểu so với VMA(20)
input bool     InpRequireHTFAlign    = false;     // Bắt buộc đồng pha thêm H1 EMA 200
input ENUM_TIMEFRAMES InpHTF         = PERIOD_H1; // Khung thời gian lọc xu hướng lớn (HTF)
input bool     InpAllowBuy           = true;      // Cho phép vào lệnh BUY
input bool     InpAllowSell          = true;      // Cho phép vào lệnh SELL

//--- 4. ATR-Scaled SL / TP & Closed-Bar Smart Trade Management
input group "=== 4. CẮT LỖ (SL), CHỐT LỜI (TP) & TRAILING THEO ATR ==="
input int      InpAtrPeriod          = 14;        // Chu kỳ Wilder ATR
input double   InpSlAtrMult          = 2.2;       // Hệ số ATR đặt Stop Loss (Chuẩn Vàng: 2.2x ATR)
input double   InpMinSlPct           = 0.20;      // SL tối thiểu theo % giá Vàng (0.20% ~ $7-$8)
input double   InpMaxSlPct           = 0.85;      // SL tối đa theo % giá Vàng (0.85% ~ $30-$34)
input double   InpTpRiskReward       = 2.5;       // Tỷ lệ R:R cho Take Profit chính (1:2.5)
input bool     InpUsePartialTP       = true;      // Chốt trước 50% khối lượng khi đạt Partial R:R
input double   InpPartialRR          = 1.15;      // Mức R:R để chốt 50% & kéo SL về Hòa Vốn
input double   InpPartialClosePct    = 50.0;      // % Khối lượng chốt trước
input bool     InpUseBreakeven       = true;      // Tự động dời SL về Hòa Vốn (Breakeven)
input double   InpBeTriggerRR        = 1.15;      // Mức R:R kích hoạt dời SL về Hòa Vốn
input double   InpBeLockUsd          = 0.50;      // Khóa lãi (+) bù phí Spread khi dời SL ($)
input bool     InpUseAtrTrailing     = true;      // Bật Trailing Stop theo nến đóng
input double   InpTrailStartRR       = 1.30;      // Chỉ bắt đầu Trailing sau khi đạt >= 1.30R
input double   InpTrailAtrMult       = 1.8;       // Hệ số ATR cho Trailing Stop

//--- 5. Dashboard UI & Chart Overlays
input group "=== 5. GIAO DIỆN DASHBOARD & ĐƯỜNG MỨC GIÁ TRÊN CHART ==="
input bool     InpShowDashboard      = true;      // Bật Giao Diện Dashboard MarketRadar Pro
input bool     InpShowChartLevels    = true;      // Vẽ đường Daily OP, DTR+1, DTR-1 trên biểu đồ
input int      InpPanelX             = 14;        // Vị trí X của Dashboard (px từ lề trái)
input int      InpPanelY             = 18;        // Vị trí Y của Dashboard (px từ lề trên)

//--- 6. Optional Hybrid Filter (Massive Server Signal API - Cach 2)
input group "=== 6. TÙY CHỌN HYBRID: XÁC NHẬN TỪ SERVER MASSIVE ==="
input bool     InpUseMassiveConfirm  = false;     // Bật = Gọi thêm API MarketRadar (Bỏ qua khi Backtest)
input string   InpMassiveSignalUrl   = "https://marketradarai.tech/api/bot/signal?symbol=C:XAUUSD&tf=15m";
input string   InpMassiveApiToken    = "";        // Bearer Token (Nếu bật Hybrid)

//--- Palette Constants (MarketRadar AI Institutional Dark Obsidian Theme)
#define CLR_BG_MAIN      C'11,17,32'    // #0B1120 Deep Obsidian
#define CLR_BG_HEADER    C'15,23,42'    // #0F172A Slate Header
#define CLR_BG_CARD      C'17,24,39'    // #111827 Elevated Card
#define CLR_BG_TRACK     C'30,41,59'    // #1E293B Meter Track
#define CLR_BORDER       C'51,65,85'    // #334155 Subtle Hairline
#define CLR_GOLD         C'245,158,11'  // #F59E0B Gold Accent
#define CLR_BULL         C'34,197,94'   // #22C55E Emerald Bull
#define CLR_BULL_BG      C'20,83,45'    // #14532D Dark Emerald Pill
#define CLR_BEAR         C'239,68,68'   // #EF4444 Coral Bear
#define CLR_BEAR_BG      C'127,29,29'   // #7F1D1D Dark Red Pill
#define CLR_CYAN         C'56,189,248'  // #38BDF8 Sky Cyan
#define CLR_WARN         C'251,191,36'  // #FBBF24 Amber Warning
#define CLR_TEXT_PRI     C'248,250,252' // #F8FAFC Crisp White
#define CLR_TEXT_SEC     C'148,163,184' // #94A3B8 Muted Slate
#define CLR_BTN_DARK     C'30,41,59'    // #1E293B Interactive Button

//--- Structs
struct VsaResult
{
   bool isAbsorptionBuy;
   bool isDistributionSell;
   bool isBullish;
   bool isBearish;
};

struct RadarSnapshot
{
   int      score;
   int      rawScore;
   int      supertrendDir;
   double   supertrendVal;
   double   ema30;
   double   ema200;
   double   rsi14;
   double   rsiAtLow;
   double   adx14;
   double   atr14;
   double   ksiRatio;
   double   liveKsiRatio;
   double   kcxVal;
   double   kcxRsi5;
   double   kcxRsi5Prev;
   bool     bigBoyBuy;
   bool     bigBoySell;
   int      diamondBottomLvl;
   double   diamondBottomLow;
   double   barOpen;
   double   barHigh;
   double   barLow;
   double   barClose;
   double   prevBarHigh;
   double   prevBarLow;
   double   dailyOP;
   double   dailyDTR;
   int      htfTrend;
   string   biasLabel;
};

//--- Global Objects & State
CTrade        g_trade;
RadarSnapshot g_snap;
string        g_prefix            = "MR_GOLD_UI_";
datetime      g_lastBarTime       = 0;
datetime      g_lastCloseBarTime  = 0;
ulong         g_lastUiTickMs      = 0;
double        g_dayStartBalance   = 0.0;
double        g_cachedDailyPnlPct = 0.0;
int           g_lastDayOfYear     = -1;
bool          g_dailyLocked       = false;
bool          g_botPaused         = false;
bool          g_uiMinimized       = false;
bool          g_showLevels        = true;
bool          g_uiCreated         = false;
string        g_lastActionNote    = "Đang quét tín hiệu theo nến đóng...";
ulong         g_partialDoneTickets[];

//+------------------------------------------------------------------+
//| Format Timeframe cleanly (M15, H1, M5...)                        |
//+------------------------------------------------------------------+
string FormatTF(ENUM_TIMEFRAMES tf)
{
   switch(tf)
   {
      case PERIOD_M1:  return "M1";
      case PERIOD_M5:  return "M5";
      case PERIOD_M15: return "M15";
      case PERIOD_M30: return "M30";
      case PERIOD_H1:  return "H1";
      case PERIOD_H4:  return "H4";
      case PERIOD_D1:  return "D1";
      default:         return EnumToString(tf);
   }
}

//+------------------------------------------------------------------+
//| Format Live Candle Countdown Timer (MM:SS or HH:MM:SS)           |
//+------------------------------------------------------------------+
string FormatCountdown()
{
   datetime barStart = iTime(_Symbol, InpTimeframe, 0);
   int periodSec = PeriodSeconds(InpTimeframe);
   if(barStart <= 0 || periodSec <= 0) return "--:--";

   int remain = (int)((barStart + periodSec) - TimeCurrent());
   if(remain < 0) return "ĐÓNG PHIÊN";
   int hrs  = remain / 3600;
   int mins = (remain % 3600) / 60;
   int secs = remain % 60;
   if(hrs > 0) return StringFormat("%02d:%02d:%02d", hrs, mins, secs);
   return StringFormat("%02d:%02d", mins, secs);
}

//+------------------------------------------------------------------+
//| Reset Snapshot explicitly                                        |
//+------------------------------------------------------------------+
void ResetSnapshot(RadarSnapshot &s)
{
   s.score            = 50;
   s.rawScore         = 50;
   s.supertrendDir    = 0;
   s.supertrendVal    = 0.0;
   s.ema30            = 0.0;
   s.ema200           = 0.0;
   s.rsi14            = 50.0;
   s.rsiAtLow         = 50.0;
   s.adx14            = 0.0;
   s.atr14            = 0.0;
   s.ksiRatio         = 1.0;
   s.liveKsiRatio     = 1.0;
   s.kcxVal           = 0.0;
   s.kcxRsi5          = 50.0;
   s.kcxRsi5Prev      = 50.0;
   s.bigBoyBuy        = false;
   s.bigBoySell       = false;
   s.diamondBottomLvl = 0;
   s.diamondBottomLow = 0.0;
   s.barOpen          = 0.0;
   s.barHigh          = 0.0;
   s.barLow           = 0.0;
   s.barClose         = 0.0;
   s.prevBarHigh      = 0.0;
   s.prevBarLow       = 0.0;
   s.dailyOP          = 0.0;
   s.dailyDTR         = 0.0;
   s.htfTrend         = 0;
   s.biasLabel        = "ĐI NGANG";
}

//+------------------------------------------------------------------+
//| Track tickets that have already taken Partial TP                 |
//+------------------------------------------------------------------+
bool IsPartialDone(ulong ticket)
{
   int total = ArraySize(g_partialDoneTickets);
   for(int i = 0; i < total; i++)
      if(g_partialDoneTickets[i] == ticket) return true;
   return false;
}

void MarkPartialDone(ulong ticket)
{
   if(IsPartialDone(ticket)) return;
   int sz = ArraySize(g_partialDoneTickets);
   if(sz > 64)
   {
      for(int i = 0; i < sz - 1; i++) g_partialDoneTickets[i] = g_partialDoneTickets[i + 1];
      g_partialDoneTickets[sz - 1] = ticket;
   }
   else
   {
      ArrayResize(g_partialDoneTickets, sz + 1);
      g_partialDoneTickets[sz] = ticket;
   }
}

ENUM_ORDER_TYPE_FILLING ResolveFillingMode()
{
   long filling = SymbolInfoInteger(_Symbol, SYMBOL_FILLING_MODE);
   if((filling & SYMBOL_FILLING_FOK) == SYMBOL_FILLING_FOK) return ORDER_FILLING_FOK;
   if((filling & SYMBOL_FILLING_IOC) == SYMBOL_FILLING_IOC) return ORDER_FILLING_IOC;
   return ORDER_FILLING_RETURN;
}

bool ShouldRenderUI()
{
   if(!InpShowDashboard) return false;
   if(MQLInfoInteger(MQL_TESTER) && !MQLInfoInteger(MQL_VISUAL_MODE)) return false;
   return true;
}

//+------------------------------------------------------------------+
//| UI Drawing Primitives (Crisp Hardware-Accelerated Chart Objects) |
//+------------------------------------------------------------------+
void CreateRect(string name, int x, int y, int w, int h, color bg, color border, int z = 1)
{
   string obj = g_prefix + name;
   if(ObjectFind(0, obj) < 0)
      ObjectCreate(0, obj, OBJ_RECTANGLE_LABEL, 0, 0, 0);
   ObjectSetInteger(0, obj, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, obj, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, obj, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, obj, OBJPROP_XSIZE, w);
   ObjectSetInteger(0, obj, OBJPROP_YSIZE, h);
   ObjectSetInteger(0, obj, OBJPROP_BGCOLOR, bg);
   ObjectSetInteger(0, obj, OBJPROP_COLOR, border);
   ObjectSetInteger(0, obj, OBJPROP_BORDER_TYPE, BORDER_FLAT);
   ObjectSetInteger(0, obj, OBJPROP_WIDTH, 1);
   ObjectSetInteger(0, obj, OBJPROP_BACK, false);
   ObjectSetInteger(0, obj, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, obj, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, obj, OBJPROP_ZORDER, z);
}

void CreateText(string name, int x, int y, string text, color clr, int fontSize = 8, string font = "Segoe UI", ENUM_ANCHOR_POINT anchor = ANCHOR_LEFT_UPPER)
{
   string obj = g_prefix + name;
   if(ObjectFind(0, obj) < 0)
      ObjectCreate(0, obj, OBJ_LABEL, 0, 0, 0);
   ObjectSetInteger(0, obj, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, obj, OBJPROP_ANCHOR, anchor);
   ObjectSetInteger(0, obj, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, obj, OBJPROP_YDISTANCE, y);
   ObjectSetString(0,  obj, OBJPROP_TEXT, text);
   ObjectSetString(0,  obj, OBJPROP_FONT, font);
   ObjectSetInteger(0, obj, OBJPROP_FONTSIZE, fontSize);
   ObjectSetInteger(0, obj, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, obj, OBJPROP_BACK, false);
   ObjectSetInteger(0, obj, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, obj, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, obj, OBJPROP_ZORDER, 5);
}

void CreateButton(string name, int x, int y, int w, int h, string text, color textClr, color bgClr, color borderClr, int fontSize = 8)
{
   string obj = g_prefix + name;
   if(ObjectFind(0, obj) < 0)
      ObjectCreate(0, obj, OBJ_BUTTON, 0, 0, 0);
   ObjectSetInteger(0, obj, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, obj, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, obj, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, obj, OBJPROP_XSIZE, w);
   ObjectSetInteger(0, obj, OBJPROP_YSIZE, h);
   ObjectSetString(0,  obj, OBJPROP_TEXT, text);
   ObjectSetString(0,  obj, OBJPROP_FONT, "Segoe UI Semibold");
   ObjectSetInteger(0, obj, OBJPROP_FONTSIZE, fontSize);
   ObjectSetInteger(0, obj, OBJPROP_COLOR, textClr);
   ObjectSetInteger(0, obj, OBJPROP_BGCOLOR, bgClr);
   ObjectSetInteger(0, obj, OBJPROP_BORDER_COLOR, borderClr);
   ObjectSetInteger(0, obj, OBJPROP_STATE, false);
   ObjectSetInteger(0, obj, OBJPROP_BACK, false);
   ObjectSetInteger(0, obj, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, obj, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, obj, OBJPROP_ZORDER, 10);
}

void DrawPriceLevelLine(string name, double price, color clr, ENUM_LINE_STYLE style, string labelText)
{
   string obj = g_prefix + "LVL_" + name;
   if(!g_showLevels || price <= 0.0 || !ShouldRenderUI())
   {
      if(ObjectFind(0, obj) >= 0) ObjectDelete(0, obj);
      return;
   }
   if(ObjectFind(0, obj) < 0)
      ObjectCreate(0, obj, OBJ_HLINE, 0, 0, price);
   ObjectSetDouble(0,  obj, OBJPROP_PRICE, price);
   ObjectSetInteger(0, obj, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, obj, OBJPROP_STYLE, style);
   ObjectSetInteger(0, obj, OBJPROP_WIDTH, 1);
   ObjectSetInteger(0, obj, OBJPROP_BACK, true);
   ObjectSetInteger(0, obj, OBJPROP_SELECTABLE, false);
   ObjectSetString(0,  obj, OBJPROP_TOOLTIP, labelText);
}

void ClearDashboardObjects()
{
   ObjectsDeleteAll(0, g_prefix);
   g_uiCreated = false;
}

//+------------------------------------------------------------------+
//| Build & Update Slick Visual Dashboard (Realtime)                 |
//+------------------------------------------------------------------+
void UpdateDashboardUI()
{
   if(!ShouldRenderUI()) return;

   int X = InpPanelX;
   int Y = InpPanelY;
   int W = 372;

   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double spreadUsd = ask - bid;
   bool   spreadOk  = (spreadUsd <= InpMaxSpreadUsd);
   string tfStr     = FormatTF(InpTimeframe);
   string cdStr     = FormatCountdown();

   //--- Minimized Compact Pill Mode ---
   if(g_uiMinimized)
   {
      if(g_uiCreated) ClearDashboardObjects();
      CreateRect("MIN_BG", X, Y, W, 34, CLR_BG_HEADER, CLR_BORDER, 1);
      CreateRect("MIN_ACC", X, Y, 4, 34, CLR_GOLD, CLR_GOLD, 2);

      color scoreClr = (g_snap.score >= 60) ? CLR_BULL : (g_snap.score <= 40 ? CLR_BEAR : CLR_WARN);
      CreateText("MIN_T1", X + 12, Y + 9, "MARKETRADAR GOLD", CLR_GOLD, 8, "Segoe UI Bold");
      CreateText("MIN_T2", X + 132, Y + 9, StringFormat("%d/100 %s", g_snap.score, g_snap.biasLabel), scoreClr, 8, "Segoe UI Bold");
      CreateText("MIN_T3", X + 258, Y + 9, StringFormat("PnL %+.2f%%", g_cachedDailyPnlPct), (g_cachedDailyPnlPct >= 0.0 ? CLR_BULL : CLR_BEAR), 8, "Consolas");
      CreateButton("BTN_MIN", X + W - 28, Y + 5, 22, 24, "+", CLR_TEXT_PRI, CLR_BTN_DARK, CLR_BORDER, 9);
      DrawPriceLevelLine("OP",     g_snap.dailyOP,                   CLR_GOLD, STYLE_DASH, StringFormat("MarketRadar Daily OP: %.2f", g_snap.dailyOP));
      DrawPriceLevelLine("DTR_P1", g_snap.dailyOP + g_snap.dailyDTR, CLR_BULL, STYLE_DOT,  StringFormat("MarketRadar DTR+1: %.2f", g_snap.dailyOP + g_snap.dailyDTR));
      DrawPriceLevelLine("DTR_M1", g_snap.dailyOP - g_snap.dailyDTR, CLR_BEAR, STYLE_DOT,  StringFormat("MarketRadar DTR-1: %.2f", g_snap.dailyOP - g_snap.dailyDTR));
      ChartRedraw(0);
      return;
   }

   //--- Full Institutional HUD Layout (372 x 426 px) ---
   int H = 426;
   if(!g_uiCreated)
   {
      ClearDashboardObjects();
      // Main Container & Gold Accent Bar
      CreateRect("BG_MAIN",   X, Y, W, H, CLR_BG_MAIN, CLR_BORDER, 1);
      CreateRect("BG_HEAD",   X + 1, Y + 1, W - 2, 46, CLR_BG_HEADER, CLR_BG_HEADER, 2);
      CreateRect("ACCENT_L",  X, Y, 4, 47, CLR_GOLD, CLR_GOLD, 3);

      // Section 1: Hero Radar Score Card
      CreateRect("CARD_RADAR", X + 10, Y + 54, W - 20, 74, CLR_BG_CARD, CLR_BORDER, 2);
      CreateRect("BAR_RADAR_TRK", X + 20, Y + 108, 170, 8, CLR_BG_TRACK, CLR_BG_TRACK, 3);

      // Section 2: Dual SmartMoney Cards (KSI & KCX)
      int halfW = (W - 28) / 2;
      CreateRect("CARD_KSI", X + 10, Y + 134, halfW, 66, CLR_BG_CARD, CLR_BORDER, 2);
      CreateRect("BAR_KSI_TRK", X + 18, Y + 166, halfW - 16, 7, CLR_BG_TRACK, CLR_BG_TRACK, 3);

      CreateRect("CARD_KCX", X + 18 + halfW, Y + 134, halfW, 66, CLR_BG_CARD, CLR_BORDER, 2);
      CreateRect("BAR_KCX_TRK", X + 26 + halfW, Y + 166, halfW - 16, 7, CLR_BG_TRACK, CLR_BG_TRACK, 3);

      // Section 3: Technical Structure & Daily DTR Card
      CreateRect("CARD_TECH", X + 10, Y + 206, W - 20, 72, CLR_BG_CARD, CLR_BORDER, 2);

      // Section 4: Account, Shield & Active Position / Checklist Card
      CreateRect("CARD_ACCT", X + 10, Y + 284, W - 20, 92, CLR_BG_CARD, CLR_BORDER, 2);
      CreateRect("BAR_SHIELD_TRK", X + 20, Y + 332, W - 40, 6, CLR_BG_TRACK, CLR_BG_TRACK, 3);

      // Minimize button
      CreateButton("BTN_MIN", X + W - 28, Y + 6, 20, 20, "-", CLR_TEXT_PRI, CLR_BTN_DARK, CLR_BORDER, 9);
      g_uiCreated = true;
   }

   //=== Populate HEADER ===
   string modeBadge = g_dailyLocked ? "ĐÃ KHÓA NGÀY" : (g_botPaused ? "TẠM DỪNG" : "AUTO LIVE");
   color  modeClr   = g_dailyLocked ? CLR_BEAR : (g_botPaused ? CLR_WARN : CLR_BULL);
   CreateText("HDR_BRAND", X + 12, Y + 6,  "MARKETRADAR AI", CLR_GOLD, 9, "Segoe UI Bold");
   CreateText("HDR_SUB",   X + 122, Y + 7, StringFormat("GOLD PRO  •  %s %s", _Symbol, tfStr), CLR_TEXT_SEC, 8, "Segoe UI Semibold");
   CreateText("HDR_PRICE", X + 12, Y + 25, StringFormat("Giá: %.2f   |   Spread: $%.2f", bid, spreadUsd), (spreadOk ? CLR_TEXT_PRI : CLR_BEAR), 8, "Consolas");
   CreateText("HDR_CD",    X + 215, Y + 25, StringFormat("Nến: %s", cdStr), CLR_CYAN, 8, "Consolas");
   CreateText("HDR_MODE",  X + W - 36, Y + 7, modeBadge, modeClr, 8, "Segoe UI Bold", ANCHOR_RIGHT_UPPER);

   //=== Populate SECTION 1: HERO RADAR SCORE ===
   color scoreClr  = (g_snap.score >= 60) ? CLR_BULL : (g_snap.score <= 40 ? CLR_BEAR : CLR_WARN);
   color pillBg    = (g_snap.score >= 60) ? CLR_BULL_BG : (g_snap.score <= 40 ? CLR_BEAR_BG : CLR_BG_TRACK);
   bool  above200  = (g_snap.ema200 > 0.0 && bid >= g_snap.ema200);
   string macroStr = above200 ? "▲ TĂNG (TRÊN EMA200)" : "▼ GIẢM (DƯỚI EMA200)";
   color  macroClr = above200 ? CLR_BULL : CLR_BEAR;
   string stStr    = (g_snap.supertrendDir > 0) ? StringFormat("SuperTrend: ▲ %.2f", g_snap.supertrendVal)
                                                : StringFormat("SuperTrend: ▼ %.2f", g_snap.supertrendVal);
   color  stClr    = (g_snap.supertrendDir > 0) ? CLR_BULL : CLR_BEAR;

   CreateText("R_LBL",  X + 20, Y + 60, "ĐIỂM RADAR AI (0-100)", CLR_TEXT_SEC, 7, "Segoe UI Semibold");
   CreateText("R_NUM",  X + 20, Y + 74, StringFormat("%d", g_snap.score), scoreClr, 17, "Segoe UI Bold");
   CreateText("R_OF",   X + 58, Y + 83, "/100", CLR_TEXT_SEC, 8, "Segoe UI");
   CreateRect("R_PILL", X + 92, Y + 77, 98, 21, pillBg, scoreClr, 3);
   CreateText("R_BIAS", X + 141, Y + 81, g_snap.biasLabel, scoreClr, 8, "Segoe UI Bold", ANCHOR_UPPER);

   int radarFillW = MathMax(4, (int)MathRound(170.0 * MathMax(0, MathMin(100, g_snap.score)) / 100.0));
   CreateRect("BAR_RADAR_FILL", X + 20, Y + 108, radarFillW, 8, scoreClr, scoreClr, 4);

   CreateText("R_TREND_LBL", X + 204, Y + 60, "XU HƯỚNG VĨ MÔ", CLR_TEXT_SEC, 7, "Segoe UI Semibold");
   CreateText("R_MACRO",     X + 204, Y + 76, macroStr, macroClr, 8, "Segoe UI Bold");
   CreateText("R_ST",        X + 204, Y + 93, stStr, stClr, 8, "Consolas");
   CreateText("R_EMA30",     X + 204, Y + 108, StringFormat("EMA30: %.2f", g_snap.ema30), CLR_CYAN, 8, "Consolas");

   //=== Populate SECTION 2: KSI (CÁ MẬP) & KCX (ĐÁM ĐÔNG) ===
   int halfW = (W - 28) / 2;
   double displayKsi = MathMax(g_snap.ksiRatio, g_snap.liveKsiRatio);
   int ksiFillW = MathMax(4, (int)MathRound((halfW - 16) * MathMin(1.0, displayKsi / 2.2)));
   color  ksiClr = (displayKsi >= InpKsiBigBoyMult) ? (g_snap.bigBoySell ? CLR_BEAR : CLR_BULL) : CLR_CYAN;
   string ksiTxt = g_snap.bigBoyBuy ? "● CÁ MẬP GOM HÀNG" :
                   g_snap.bigBoySell ? "● CÁ MẬP XẢ MẠNH" :
                   (displayKsi >= InpKsiBigBoyMult ? "● DÒNG TIỀN ĐỘT BIẾN" : "● DÒNG TIỀN ỔN ĐỊNH");

   CreateText("KSI_HDR", X + 18, Y + 140, "CÁ MẬP (KSI VOLUME)", CLR_TEXT_SEC, 7, "Segoe UI Semibold");
   CreateText("KSI_VAL", X + 18, Y + 151, StringFormat("%.2fx VMA20", displayKsi), ksiClr, 8, "Consolas");
   CreateRect("BAR_KSI_FILL", X + 18, Y + 166, ksiFillW, 7, ksiClr, ksiClr, 4);
   CreateText("KSI_ST",  X + 18, Y + 179, ksiTxt, ksiClr, 7, "Segoe UI Bold");

   double kcxPct = MathMin(1.0, MathAbs(g_snap.kcxVal) / 180.0);
   if(g_snap.kcxRsi5 < 30.0) kcxPct = MathMax(kcxPct, (35.0 - g_snap.kcxRsi5) / 35.0);
   int kcxFillW = MathMax(4, (int)MathRound((halfW - 16) * MathMin(1.0, kcxPct)));
   color  kcxClr = (g_snap.kcxRsi5 < 25.0) ? CLR_BULL :
                   (g_snap.kcxRsi5 < 35.0 ? CLR_CYAN :
                   (g_snap.kcxRsi5 > 75.0 ? CLR_BEAR : CLR_TEXT_SEC));
   string kcxTxt = (g_snap.kcxRsi5 < 25.0) ? "● HOẢNG LOẠN CỰC ĐẠI" :
                   (g_snap.kcxRsi5 < 35.0 ? "● ĐÁM ĐÔNG SỢ HÃI" :
                   (g_snap.kcxRsi5 > 75.0 ? "● FOMO QUÁ MUA" : "● TÂM LÝ CÂN BẰNG"));

   CreateText("KCX_HDR", X + 26 + halfW, Y + 140, "ĐÁM ĐÔNG (KCX PANIC)", CLR_TEXT_SEC, 7, "Segoe UI Semibold");
   CreateText("KCX_VAL", X + 26 + halfW, Y + 151, StringFormat("RSI5: %.1f  |  %.0f", g_snap.kcxRsi5, g_snap.kcxVal), kcxClr, 8, "Consolas");
   CreateRect("BAR_KCX_FILL", X + 26 + halfW, Y + 166, kcxFillW, 7, kcxClr, kcxClr, 4);
   CreateText("KCX_ST",  X + 26 + halfW, Y + 179, kcxTxt, kcxClr, 7, "Segoe UI Bold");

   //=== Populate SECTION 3: STRUCTURE & DAILY DTR ===
   string adxTag = (g_snap.adx14 >= InpMinAdxTrend) ? "Có sóng" : "Sideway";
   color  adxClr = (g_snap.adx14 >= InpMinAdxTrend) ? CLR_BULL : CLR_WARN;
   string dbTag  = (g_snap.diamondBottomLvl == 3) ? "SIÊU ĐÁY (LVL 3)" :
                   (g_snap.diamondBottomLvl == 2) ? "ĐÁY MẠNH (LVL 2)" :
                   (g_snap.diamondBottomLvl == 1) ? "ĐÁY NHẸ (LVL 1)" : "Chưa xuất hiện";
   color  dbClr  = (g_snap.diamondBottomLvl >= 2) ? CLR_GOLD : CLR_TEXT_SEC;

   CreateText("T_ROW1L", X + 20, Y + 213, StringFormat("ADX(14): %.1f (%s)", g_snap.adx14, adxTag), adxClr, 8, "Consolas");
   CreateText("T_ROW1R", X + 200, Y + 213, StringFormat("ATR(14): $%.2f", g_snap.atr14), CLR_TEXT_PRI, 8, "Consolas");
   CreateText("T_ROW2L", X + 20, Y + 232, StringFormat("RSI(14): %.1f (Râu: %.1f)", g_snap.rsi14, g_snap.rsiAtLow), CLR_TEXT_PRI, 8, "Consolas");
   CreateText("T_ROW2R", X + 200, Y + 232, "Đáy KC: " + dbTag, dbClr, 8, "Segoe UI Semibold");
   CreateText("T_ROW3",  X + 20, Y + 253, StringFormat("OP: %.2f   |   DTR+1: %.2f   |   DTR-1: %.2f",
                                          g_snap.dailyOP, g_snap.dailyOP + g_snap.dailyDTR, g_snap.dailyOP - g_snap.dailyDTR),
                                          CLR_GOLD, 8, "Consolas");

   //=== Populate SECTION 4: ACCOUNT, SHIELD & LIVE POSITION / CHECKLIST ===
   double equity = AccountInfoDouble(ACCOUNT_EQUITY);
   int    openCnt = CountBotPositions();
   double floatUsd = 0.0;
   string activePosLine = "";

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      if(PositionGetSymbol(i) != _Symbol) continue;
      if(PositionGetInteger(POSITION_MAGIC) != (long)InpMagicNumber) continue;
      floatUsd += PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP);
      if(activePosLine == "")
      {
         string pType = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) ? "BUY" : "SELL";
         activePosLine = StringFormat("ĐANG CHẠY: %s %.2f lot @ %.2f | SL %.2f | %+.2f$",
                                      pType, PositionGetDouble(POSITION_VOLUME),
                                      PositionGetDouble(POSITION_PRICE_OPEN),
                                      PositionGetDouble(POSITION_SL), floatUsd);
      }
   }

   double lossUsedRatio = (g_cachedDailyPnlPct < 0.0 && InpDailyMaxLossPct > 0.0)
                        ? MathMin(1.0, MathAbs(g_cachedDailyPnlPct) / InpDailyMaxLossPct)
                        : 0.0;
   int shieldW = (lossUsedRatio <= 0.0) ? (W - 40) : MathMax(6, (int)MathRound((W - 40) * (1.0 - lossUsedRatio)));
   color shieldClr = g_dailyLocked ? CLR_BEAR : (lossUsedRatio > 0.65 ? CLR_WARN : CLR_BULL);

   CreateText("A_ROW1L", X + 20, Y + 291, StringFormat("Equity: $%.2f", equity), CLR_TEXT_PRI, 8, "Consolas");
   CreateText("A_ROW1R", X + 200, Y + 291, StringFormat("Lệnh: %d/%d  |  Risk: %.1f%%", openCnt, InpMaxOpenTrades, InpRiskPercent), CLR_CYAN, 8, "Consolas");
   CreateText("A_ROW2L", X + 20, Y + 310, StringFormat("PnL Ngày: %+.2f%% (Giới hạn -%.1f%%)", g_cachedDailyPnlPct, InpDailyMaxLossPct),
              (g_cachedDailyPnlPct >= 0.0 ? CLR_BULL : CLR_BEAR), 8, "Consolas");
   CreateRect("BAR_SHIELD_FILL", X + 20, Y + 332, shieldW, 6, shieldClr, shieldClr, 4);

   if(activePosLine != "")
   {
      CreateText("A_STATUS", X + 20, Y + 347, activePosLine, (floatUsd >= 0.0 ? CLR_BULL : CLR_BEAR), 8, "Consolas");
   }
   else
   {
      string sessMark = IsWithinTradingSession() ? "✓Phiên" : "✕Phiên";
      string sprMark  = spreadOk ? "✓Spread" : "✕Spread";
      string trdMark  = (g_snap.adx14 >= InpMinAdxTrend) ? "✓Sóng" : "•Sideway";
      CreateText("A_STATUS", X + 20, Y + 345, StringFormat("%s  %s  %s  |  %s", sessMark, sprMark, trdMark, g_lastActionNote),
                 CLR_TEXT_SEC, 7, "Segoe UI Semibold");
   }

   //=== Populate SECTION 5: INTERACTIVE CONTROL BUTTONS ===
   int btnY = Y + 386;
   int btnH = 28;
   CreateButton("BTN_PAUSE", X + 10,  btnY, 100, btnH,
                (g_botPaused ? "▶ BẬT AUTO" : "⏸ TẠM DỪNG"),
                CLR_TEXT_PRI, (g_botPaused ? CLR_BULL_BG : CLR_BTN_DARK), (g_botPaused ? CLR_BULL : CLR_BORDER), 8);
   CreateButton("BTN_BE",    X + 116, btnY, 88,  btnH,
                "HÒA VỐN SL", CLR_CYAN, CLR_BTN_DARK, CLR_BORDER, 8);
   CreateButton("BTN_CLOSE", X + 210, btnY, 84,  btnH,
                "ĐÓNG LỆNH", CLR_BEAR, CLR_BTN_DARK, CLR_BEAR, 8);
   CreateButton("BTN_LINES", X + 300, btnY, 62,  btnH,
                (g_showLevels ? "DTR: ON" : "DTR: OFF"),
                (g_showLevels ? CLR_GOLD : CLR_TEXT_SEC), CLR_BTN_DARK, (g_showLevels ? CLR_GOLD : CLR_BORDER), 8);

   //=== Update Chart OP / DTR Price Lines ===
   DrawPriceLevelLine("OP",    g_snap.dailyOP,                   CLR_GOLD, STYLE_DASH, StringFormat("MarketRadar Daily OP: %.2f", g_snap.dailyOP));
   DrawPriceLevelLine("DTR_P1",g_snap.dailyOP + g_snap.dailyDTR, CLR_BULL, STYLE_DOT,  StringFormat("MarketRadar DTR+1: %.2f", g_snap.dailyOP + g_snap.dailyDTR));
   DrawPriceLevelLine("DTR_M1",g_snap.dailyOP - g_snap.dailyDTR, CLR_BEAR, STYLE_DOT,  StringFormat("MarketRadar DTR-1: %.2f", g_snap.dailyOP - g_snap.dailyDTR));

   ChartRedraw(0);
}

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
{
   g_trade.SetExpertMagicNumber(InpMagicNumber);
   g_trade.SetDeviationInPoints(30);
   g_trade.SetTypeFilling(ResolveFillingMode());

   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);
   g_lastDayOfYear     = dt.day_of_year;
   g_dayStartBalance   = AccountInfoDouble(ACCOUNT_BALANCE);
   g_cachedDailyPnlPct = 0.0;
   g_dailyLocked       = false;
   g_botPaused         = false;
   g_uiMinimized       = false;
   g_showLevels        = InpShowChartLevels;
   g_uiCreated         = false;
   ArrayResize(g_partialDoneTickets, 0);

   Comment(""); // Clear any legacy text comments
   ResetSnapshot(g_snap);
   EvaluateMarketRadar(g_snap);
   CalculateDailyPnlPct();

   if(ShouldRenderUI())
   {
      EventSetTimer(1); // 1-second realtime timer for countdown & instant button response even off-hours
      UpdateDashboardUI();
   }

   PrintFormat("[MarketRadar Gold Pro EA v2.00] Ready on %s (%s) | Risk=%.2f%% | MaxSpread=$%.2f",
               _Symbol, FormatTF(InpTimeframe), InpRiskPercent, InpMaxSpreadUsd);
   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   EventKillTimer();
   ClearDashboardObjects();
   Comment("");
}

//+------------------------------------------------------------------+
//| 1-Second Realtime Timer (Live Countdown & Weekend/Idle UI Sync)  |
//+------------------------------------------------------------------+
void OnTimer()
{
   if(ShouldRenderUI())
   {
      CalculateDailyPnlPct();
      UpdateDashboardUI();
   }
}

//+------------------------------------------------------------------+
//| Interactive Dashboard Button Click Handler                       |
//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id != CHARTEVENT_OBJECT_CLICK) return;

   if(sparam == g_prefix + "BTN_MIN")
   {
      g_uiMinimized = !g_uiMinimized;
      ClearDashboardObjects();
      UpdateDashboardUI();
      return;
   }

   if(sparam == g_prefix + "BTN_PAUSE")
   {
      g_botPaused = !g_botPaused;
      g_lastActionNote = g_botPaused ? "Người dùng đã Tạm dừng mở lệnh mới" : "Đã bật lại Auto Trading";
      UpdateDashboardUI();
      return;
   }

   if(sparam == g_prefix + "BTN_LINES")
   {
      g_showLevels = !g_showLevels;
      UpdateDashboardUI();
      return;
   }

   if(sparam == g_prefix + "BTN_BE")
   {
      int moved = ForceBreakevenAll();
      g_lastActionNote = (moved > 0) ? StringFormat("Đã dời Hòa Vốn %d lệnh!", moved) : "Chưa có lệnh đang dương để dời SL";
      UpdateDashboardUI();
      return;
   }

   if(sparam == g_prefix + "BTN_CLOSE")
   {
      int closed = CloseAllBotPositions();
      g_lastActionNote = (closed > 0) ? StringFormat("Đã đóng khẩn cấp %d lệnh Bot!", closed) : "Không có lệnh Bot nào đang mở";
      CalculateDailyPnlPct();
      UpdateDashboardUI();
      return;
   }
}

int ForceBreakevenAll()
{
   int moved = 0;
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
   double stopLevel = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * _Point;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      if(PositionGetSymbol(i) != _Symbol) continue;
      if(PositionGetInteger(POSITION_MAGIC) != (long)InpMagicNumber) continue;

      ulong  ticket    = PositionGetInteger(POSITION_TICKET);
      long   posType   = PositionGetInteger(POSITION_TYPE);
      double openPrice = PositionGetDouble(POSITION_PRICE_OPEN);
      double curSl     = PositionGetDouble(POSITION_SL);
      double curTp     = PositionGetDouble(POSITION_TP);

      if(posType == POSITION_TYPE_BUY && bid > openPrice + InpBeLockUsd + stopLevel)
      {
         double beSl = NormalizeDouble(openPrice + InpBeLockUsd, digits);
         if(beSl > curSl && g_trade.PositionModify(ticket, beSl, curTp)) moved++;
      }
      else if(posType == POSITION_TYPE_SELL && ask < openPrice - InpBeLockUsd - stopLevel)
      {
         double beSl = NormalizeDouble(openPrice - InpBeLockUsd, digits);
         if((curSl == 0.0 || beSl < curSl) && g_trade.PositionModify(ticket, beSl, curTp)) moved++;
      }
   }
   return moved;
}

int CloseAllBotPositions()
{
   int closed = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      if(PositionGetSymbol(i) != _Symbol) continue;
      if(PositionGetInteger(POSITION_MAGIC) != (long)InpMagicNumber) continue;
      ulong ticket = PositionGetInteger(POSITION_TICKET);
      if(g_trade.PositionClose(ticket)) closed++;
   }
   return closed;
}

//+------------------------------------------------------------------+
//| Math Helpers (Exact Ports of MarketRadar AI TypeScript Engine)   |
//+------------------------------------------------------------------+
void CalcEMA(const double &src[], int n, int period, double &out[])
{
   ArrayResize(out, n);
   ArrayInitialize(out, 0.0);
   if(n < period || period <= 0) return;

   double k = 2.0 / (period + 1.0);
   double sum = 0.0;
   for(int i = 0; i < period; i++) sum += src[i];
   out[period - 1] = sum / period;

   for(int i = period; i < n; i++)
      out[i] = src[i] * k + out[i - 1] * (1.0 - k);
}

void CalcSMA(const double &src[], int n, int period, double &out[])
{
   ArrayResize(out, n);
   ArrayInitialize(out, 0.0);
   if(n == 0 || period <= 0) return;

   double sum = 0.0;
   for(int i = 0; i < n; i++)
   {
      sum += src[i];
      if(i >= period) sum -= src[i - period];
      int denom = (i + 1 < period) ? (i + 1) : period;
      out[i] = sum / denom;
   }
}

void CalcWilderATR(const MqlRates &rates[], int n, int period, double &out[])
{
   ArrayResize(out, n);
   ArrayInitialize(out, 0.0);
   if(n == 0) return;

   double tr[];
   ArrayResize(tr, n);
   tr[0] = MathMax(0.0, rates[0].high - rates[0].low);
   for(int i = 1; i < n; i++)
   {
      double hl = rates[i].high - rates[i].low;
      double hc = MathAbs(rates[i].high - rates[i - 1].close);
      double lc = MathAbs(rates[i].low  - rates[i - 1].close);
      tr[i] = MathMax(hl, MathMax(hc, lc));
   }

   double runningSum = 0.0;
   for(int i = 0; i < n; i++)
   {
      if(i < period)
      {
         runningSum += tr[i];
         out[i] = runningSum / (i + 1);
      }
      else
         out[i] = (out[i - 1] * (period - 1) + tr[i]) / period;
   }
}

void CalcADX(const MqlRates &rates[], int n, int period, double &out[])
{
   ArrayResize(out, n);
   ArrayInitialize(out, 0.0);
   if(n <= period * 2) return;

   double tr[], pdm[], mdm[], dx[];
   ArrayResize(tr, n);  ArrayInitialize(tr, 0.0);
   ArrayResize(pdm, n); ArrayInitialize(pdm, 0.0);
   ArrayResize(mdm, n); ArrayInitialize(mdm, 0.0);
   ArrayResize(dx, n);  ArrayInitialize(dx, 0.0);

   for(int i = 1; i < n; i++)
   {
      double hl = rates[i].high - rates[i].low;
      double hc = MathAbs(rates[i].high - rates[i - 1].close);
      double lc = MathAbs(rates[i].low  - rates[i - 1].close);
      tr[i] = MathMax(hl, MathMax(hc, lc));

      double up = rates[i].high - rates[i - 1].high;
      double dn = rates[i - 1].low - rates[i].low;
      if(up > dn && up > 0.0) pdm[i] = up;
      if(dn > up && dn > 0.0) mdm[i] = dn;
   }

   double sTR = 0.0, sP = 0.0, sM = 0.0;
   for(int i = 1; i < n; i++)
   {
      if(i <= period) { sTR += tr[i]; sP += pdm[i]; sM += mdm[i]; }
      else
      {
         sTR = sTR - (sTR / period) + tr[i];
         sP  = sP  - (sP  / period) + pdm[i];
         sM  = sM  - (sM  / period) + mdm[i];
      }
      if(i >= period)
      {
         double pdi = (sTR > 0.0) ? (100.0 * sP / sTR) : 0.0;
         double mdi = (sTR > 0.0) ? (100.0 * sM / sTR) : 0.0;
         double sum = pdi + mdi;
         dx[i] = (sum > 0.0) ? (100.0 * MathAbs(pdi - mdi) / sum) : 0.0;
      }
   }

   double sDX = 0.0;
   for(int i = period; i < period * 2; i++) sDX += dx[i];
   out[period * 2 - 1] = sDX / period;
   for(int i = period * 2; i < n; i++)
      out[i] = (out[i - 1] * (period - 1) + dx[i]) / period;
}

void CalcWilderRSI(const double &closes[], int n, int period, double &out[])
{
   ArrayResize(out, n);
   ArrayInitialize(out, 50.0);
   if(n <= period) return;

   double gains = 0.0, losses = 0.0;
   for(int i = 1; i <= period; i++)
   {
      double diff = closes[i] - closes[i - 1];
      if(diff >= 0.0) gains += diff;
      else            losses -= diff;
   }
   double avgGain = gains / period;
   double avgLoss = losses / period;
   out[period] = (avgLoss == 0.0) ? 100.0 : (100.0 - 100.0 / (1.0 + avgGain / avgLoss));

   for(int i = period + 1; i < n; i++)
   {
      double diff = closes[i] - closes[i - 1];
      double g = (diff > 0.0) ? diff : 0.0;
      double l = (diff < 0.0) ? -diff : 0.0;
      avgGain = (avgGain * (period - 1) + g) / period;
      avgLoss = (avgLoss * (period - 1) + l) / period;
      out[i] = (avgLoss == 0.0) ? 100.0 : (100.0 - 100.0 / (1.0 + avgGain / avgLoss));
   }
}

void CalcRsiAtLow(const MqlRates &rates[], int n, int period, double &out[])
{
   ArrayResize(out, n);
   ArrayInitialize(out, 50.0);
   if(n <= period) return;

   double gains = 0.0, losses = 0.0;
   for(int i = 1; i <= period; i++)
   {
      double diff = rates[i].close - rates[i - 1].close;
      if(diff >= 0.0) gains += diff;
      else            losses -= diff;
   }
   double avgGain = gains / period;
   double avgLoss = losses / period;
   out[period] = (avgLoss == 0.0) ? 100.0 : (100.0 - 100.0 / (1.0 + avgGain / avgLoss));

   for(int i = period + 1; i < n; i++)
   {
      double diffLow = rates[i].low - rates[i - 1].close;
      double gLow = (diffLow > 0.0) ? diffLow : 0.0;
      double lLow = (diffLow < 0.0) ? -diffLow : 0.0;
      double agLow = (avgGain * (period - 1) + gLow) / period;
      double alLow = (avgLoss * (period - 1) + lLow) / period;
      out[i] = (alLow == 0.0) ? 100.0 : (100.0 - 100.0 / (1.0 + agLow / alLow));

      double diffClose = rates[i].close - rates[i - 1].close;
      avgGain = (avgGain * (period - 1) + ((diffClose > 0.0) ? diffClose : 0.0)) / period;
      avgLoss = (avgLoss * (period - 1) + ((diffClose < 0.0) ? -diffClose : 0.0)) / period;
   }
}

void CalcSuperTrend(const MqlRates &rates[], int n, int atrPeriod, double mult, double &stVal[], int &stDir[])
{
   ArrayResize(stVal, n);
   ArrayResize(stDir, n);
   ArrayInitialize(stVal, 0.0);
   ArrayInitialize(stDir, 1);
   if(n < atrPeriod) return;

   double atr[];
   CalcWilderATR(rates, n, atrPeriod, atr);

   bool isUp = true;
   double finalUpper = 0.0, finalLower = 0.0, st = 0.0;

   for(int i = 0; i < n; i++)
   {
      double hl2 = (rates[i].high + rates[i].low) * 0.5;
      double basicUpper = hl2 + mult * atr[i];
      double basicLower = hl2 - mult * atr[i];

      if(i == 0)
      {
         finalUpper = basicUpper;
         finalLower = basicLower;
         st = finalUpper;
      }
      else
      {
         double prevClose = rates[i - 1].close;
         double prevUpper = finalUpper;
         double prevLower = finalLower;

         finalUpper = (basicUpper < prevUpper || prevClose > prevUpper) ? basicUpper : prevUpper;
         finalLower = (basicLower > prevLower || prevClose < prevLower) ? basicLower : prevLower;

         if(st == prevUpper && rates[i].close <= finalUpper)      isUp = false;
         else if(st == prevUpper && rates[i].close > finalUpper)  isUp = true;
         else if(st == prevLower && rates[i].close >= finalLower) isUp = true;
         else if(st == prevLower && rates[i].close < finalLower)  isUp = false;

         st = isUp ? finalLower : finalUpper;
      }
      stVal[i] = st;
      stDir[i] = isUp ? 1 : -1;
   }
}

void ClassifyVSA(const MqlRates &c, VsaResult &res)
{
   double range     = MathMax(0.00001, c.high - c.low);
   double closeLoc  = (c.close - c.low) / range;
   double lowerWick = MathMin(c.open, c.close) - c.low;
   double upperWick = c.high - MathMax(c.open, c.close);
   double body      = MathAbs(c.close - c.open);

   bool absBuy =
      (closeLoc >= 0.50 && lowerWick >= range * 0.30) ||
      (lowerWick >= range * 0.40 && closeLoc >= 0.35) ||
      (lowerWick >= body * 1.30 && closeLoc >= 0.40);

   bool distSell =
      (closeLoc <= 0.50 && upperWick >= range * 0.30) ||
      (upperWick >= range * 0.40 && closeLoc <= 0.65) ||
      (upperWick >= body * 1.30 && closeLoc <= 0.60);

   res.isAbsorptionBuy    = false;
   res.isDistributionSell = false;
   res.isBullish          = false;
   res.isBearish          = false;

   if(absBuy && !distSell)    { res.isAbsorptionBuy = true;    res.isBullish = true; return; }
   if(distSell && !absBuy)    { res.isDistributionSell = true; res.isBearish = true; return; }
   if(closeLoc >= 0.55 && c.close >= c.open) { res.isBullish = true; return; }
   if(closeLoc <= 0.45 && c.close <= c.open) { res.isBearish = true; return; }

   res.isBullish = (c.close >= c.open && closeLoc >= 0.50);
   res.isBearish = (c.close <  c.open && closeLoc <  0.50);
}

int DetectGoldDiamondBottom(
   const MqlRates &rates[],
   int idx,
   const double &ema30[],
   const double &ema200[],
   const double &rsi14[],
   const double &rsiAtLow[],
   const double &vma20[],
   const double &atr14[],
   double &outBottomLow
)
{
   outBottomLow = 0.0;
   if(idx < 30 || InpTimeframe == PERIOD_M1) return 0;

   MqlRates c    = rates[idx];
   MqlRates prev = rates[idx - 1];
   double cClose    = c.close;
   double cOpen     = c.open;
   double cRange    = MathMax(0.00001, c.high - c.low);
   double cBody     = MathAbs(cClose - cOpen);
   double lowerWick = MathMin(cOpen, cClose) - c.low;
   double closeLoc  = (cClose - c.low) / cRange;

   double localPeak  = c.high;
   double swingLow20 = c.low;
   for(int j = MathMax(0, idx - 24); j <= idx; j++)
   {
      if(rates[j].high > localPeak) localPeak = rates[j].high;
      if(j >= idx - 18 && rates[j].low < swingLow20) swingLow20 = rates[j].low;
   }
   double dropFromHigh = (localPeak > 0.0) ? ((localPeak - c.low) / localPeak) : 0.0;
   double atrPct = (cClose > 0.0 && atr14[idx] > 0.0) ? (atr14[idx] / cClose) : 0.002;

   double minDropStrong = 0.0075;
   double minDropGem    = 0.0150;
   if(InpTimeframe == PERIOD_M5)       { minDropStrong = 0.0040; minDropGem = 0.0090; }
   else if(InpTimeframe == PERIOD_H1)  { minDropStrong = 0.0120; minDropGem = 0.0250; }
   else if(InpTimeframe >= PERIOD_H4)  { minDropStrong = 0.0200; minDropGem = 0.0400; }

   minDropStrong = MathMax(minDropStrong, atrPct * 3.0);
   minDropGem    = MathMax(minDropGem,    atrPct * 5.2);

   bool isGreen         = (cClose > cOpen);
   bool isHammer        = (lowerWick >= cBody * 2.0 && closeLoc >= 0.55 && cRange >= atr14[idx] * 0.45);
   bool isEngulfing     = (isGreen && prev.close < prev.open && cClose >= prev.open && cOpen <= prev.close + atr14[idx] * 0.1);
   bool isPiercing      = (isGreen && prev.close < prev.open && cClose >= (prev.open + prev.close) * 0.5 + (prev.open - prev.close) * 0.15);
   bool isSweepReversal = (isGreen && c.low < prev.low && cClose > prev.close && lowerWick >= cRange * 0.32);

   if(!(isHammer || isEngulfing || isPiercing || isSweepReversal)) return 0;

   double volRatio = (vma20[idx] > 0.0) ? ((double)c.tick_volume / vma20[idx]) : 1.0;
   double effRsi   = MathMin(rsi14[idx], rsiAtLow[idx]);
   if(c.low > swingLow20 + atr14[idx] * 0.25) return 0;

   outBottomLow = c.low;
   for(int k = MathMax(0, idx - 3); k <= idx; k++)
      if(rates[k].low < outBottomLow) outBottomLow = rates[k].low;

   if(dropFromHigh >= minDropGem && effRsi <= 28.0 && volRatio >= MathMax(1.45, InpKsiBigBoyMult * 1.15))
      return 3;

   bool underEma30 = (ema30[idx] > 0.0 && cClose < ema30[idx]);
   double rsiLimitStrong = underEma30 ? 30.0 : 34.0;
   if(dropFromHigh >= minDropStrong && effRsi <= rsiLimitStrong && volRatio >= MathMax(0.95, InpKsiBigBoyMult * 0.80))
      return 2;

   if(ema30[idx] > 0.0 && ema200[idx] > 0.0 && cClose > ema30[idx] && cClose > ema200[idx])
      if(dropFromHigh >= minDropStrong * 0.55 && effRsi <= 40.0 && volRatio >= 0.95)
         return 1;

   return 0;
}

//+------------------------------------------------------------------+
//| Full MarketRadar AI Causal Analysis on Closed Bars (shift=1)     |
//+------------------------------------------------------------------+
bool EvaluateMarketRadar(RadarSnapshot &snap)
{
   const int BARS = 300;
   MqlRates rates[];
   ArraySetAsSeries(rates, false);
   int copied = CopyRates(_Symbol, InpTimeframe, 1, BARS, rates);
   if(copied < 220) return false;

   double closes[], volumes[], rangePcts[];
   ArrayResize(closes, copied);
   ArrayResize(volumes, copied);
   ArrayResize(rangePcts, copied);

   for(int i = 0; i < copied; i++)
   {
      closes[i]    = rates[i].close;
      volumes[i]   = (double)rates[i].tick_volume;
      rangePcts[i] = (rates[i].close > 0.0) ? (((rates[i].high - rates[i].low) / rates[i].close) * 100.0) : 0.0;
   }

   double ema12[], ema13[], ema26[], ema30[], ema200[];
   CalcEMA(closes, copied, 12,  ema12);
   CalcEMA(closes, copied, 13,  ema13);
   CalcEMA(closes, copied, 26,  ema26);
   CalcEMA(closes, copied, 30,  ema30);
   CalcEMA(closes, copied, 200, ema200);

   double macdLine[], macdSignal[];
   ArrayResize(macdLine, copied);
   for(int i = 0; i < copied; i++) macdLine[i] = ema12[i] - ema26[i];
   CalcEMA(macdLine, copied, 9, macdSignal);

   double rsi14[], rsi5[], rsiLow[], atr14[], adx14[], vma20[], avgRange20[];
   CalcWilderRSI(closes, copied, 14, rsi14);
   CalcWilderRSI(closes, copied, 5,  rsi5);
   CalcRsiAtLow(rates, copied, 14, rsiLow);
   CalcWilderATR(rates, copied, InpAtrPeriod, atr14);
   CalcADX(rates, copied, 14, adx14);
   CalcSMA(volumes, copied, 20, vma20);
   CalcSMA(rangePcts, copied, 20, avgRange20);

   double stMult = (PeriodSeconds(InpTimeframe) <= 900) ? 2.0 : 3.0;
   double stVal[];
   int    stDir[];
   CalcSuperTrend(rates, copied, 10, stMult, stVal, stDir);

   int startBar = MathMax(205, copied - 60);
   double prevSmoothed = 50.0;
   int lastRawScore = 50, lastFinalScore = 50, lastDbLvl = 0;
   double lastDbLow = 0.0;
   bool lastBigBuy = false, lastBigSell = false;

   double tfPullbackScale = 1.0;
   if(InpTimeframe == PERIOD_D1)       tfPullbackScale = 4.5;
   else if(InpTimeframe == PERIOD_H4)  tfPullbackScale = 2.8;
   else if(InpTimeframe == PERIOD_H1)  tfPullbackScale = 1.75;
   else if(InpTimeframe == PERIOD_M30) tfPullbackScale = 1.3;
   double effPullbackMin  = 0.18 * tfPullbackScale;
   double effPullbackDeep = 0.45 * tfPullbackScale;

   for(int i = startBar; i < copied; i++)
   {
      double score  = 50.0;
      double cClose = rates[i].close;
      double cOpen  = rates[i].open;
      double cAtr   = (atr14[i] > 0.0) ? atr14[i] : cClose * 0.002;
      double cBody  = MathAbs(cClose - cOpen);
      double cRange = MathMax(0.0, rates[i].high - rates[i].low);

      score += (stDir[i] > 0) ? 10.0 : -10.0;

      bool isOverbought = (rsi14[i] > 70.0);
      bool isOversold   = (rsi14[i] < 30.0);
      if(rsi14[i] > 65.0 && !isOverbought)      score += 8.0;
      else if(rsi14[i] > 55.0 && !isOverbought) score += 4.0;
      else if(rsi14[i] < 35.0 && !isOversold)   score -= 8.0;
      else if(rsi14[i] < 45.0 && !isOversold)   score -= 4.0;

      double hist = macdLine[i] - macdSignal[i];
      if(hist > 0.0)      score += 4.0;
      else if(hist < 0.0) score -= 4.0;

      VsaResult vsa;
      ClassifyVSA(rates[i], vsa);
      double volRatio = (vma20[i] > 0.0) ? (volumes[i] / vma20[i]) : 1.0;

      bool isSpike    = (volRatio > 2.2);
      bool isElevated = (volRatio > InpKsiBigBoyMult);
      if(isSpike || isElevated)
      {
         if(vsa.isBullish)      score += (isSpike ? 8.0 : 4.0);
         else if(vsa.isBearish) score -= (isSpike ? 8.0 : 4.0);
      }

      bool hasBigBuy  = (volRatio > InpKsiBigBoyMult && vsa.isBullish);
      bool hasBigSell = (volRatio > InpKsiBigBoyMult && vsa.isBearish);
      if(hasBigBuy)       score += 12.0;
      else if(hasBigSell) score -= 12.0;

      if((rates[i].low - ema13[i]) < -(cClose * 0.008)) score -= 6.0;

      bool above30  = (ema30[i]  > 0.0 && cClose >= ema30[i]);
      bool below30  = (ema30[i]  > 0.0 && cClose <  ema30[i]);
      bool above200 = (ema200[i] > 0.0 && cClose >= ema200[i]);
      bool below200 = (ema200[i] > 0.0 && cClose <  ema200[i]);

      if(below30)       score -= 5.0;
      else if(above30)  score += 4.0;
      if(below200)      score -= 10.0;
      else if(above200) score += 6.0;

      bool isGreen = (cClose > cOpen);
      bool isRed   = (cClose < cOpen);
      int consec = 0;
      if(isGreen || isRed)
      {
         for(int j = i; j >= MathMax(0, i - 4); j--)
         {
            bool g = (rates[j].close > rates[j].open);
            bool r = (rates[j].close < rates[j].open);
            if((isGreen && g) || (isRed && r)) consec++;
            else break;
         }
         if(isRed)        score -= (consec >= 3 ? 6.0 : (consec == 2 ? 3.0 : 0.0));
         else if(isGreen) score += (consec >= 3 ? 6.0 : (consec == 2 ? 3.0 : 0.0));
      }

      bool meaningfulRed   = (isRed   && cBody >= 0.18 * cAtr);
      bool meaningfulGreen = (isGreen && cBody >= 0.18 * cAtr);
      bool meaningfulAbs   = (vsa.isAbsorptionBuy && cRange >= 0.25 * cAtr);

      if(meaningfulRed && !meaningfulAbs)        score -= 4.0;
      else if(meaningfulGreen || meaningfulAbs)  score += 3.0;

      double locHi = rates[i].high, locLo = rates[i].low;
      for(int j = MathMax(0, i - 7); j <= i; j++)
      {
         if(rates[j].high > locHi) locHi = rates[j].high;
         if(rates[j].low  < locLo) locLo = rates[j].low;
      }
      double dropPct   = (locHi > 0.0) ? ((locHi - cClose) / locHi * 100.0) : 0.0;
      double bouncePct = (locLo > 0.0) ? ((cClose - locLo) / locLo * 100.0) : 0.0;
      bool isPullback  = (dropPct   >= effPullbackMin && (isRed || dropPct >= effPullbackDeep));
      bool isBounce    = (bouncePct >= effPullbackMin && (isGreen || meaningfulAbs || bouncePct >= effPullbackDeep));
      if(isPullback && isBounce)
      {
         if(isRed && !meaningfulAbs) isBounce = false;
         else                        isPullback = false;
      }
      if(isPullback)    score -= MathMin(8.0, MathRound((dropPct   / effPullbackMin) * 3.0));
      else if(isBounce) score += MathMin(8.0, MathRound((bouncePct / effPullbackMin) * 3.0));

      int recentDbLvl = 0;
      double recentDbLow = 0.0;
      for(int k = i; k >= MathMax(30, i - 5); k--)
      {
         double tmpLow = 0.0;
         int lvl = DetectGoldDiamondBottom(rates, k, ema30, ema200, rsi14, rsiLow, vma20, atr14, tmpLow);
         if(lvl > recentDbLvl && cClose >= tmpLow - 0.15 * cAtr)
         {
            recentDbLvl = lvl;
            recentDbLow = tmpLow;
         }
      }
      if(recentDbLvl == 3)      score += 10.0;
      else if(recentDbLvl == 2) score += 8.0;
      else if(recentDbLvl == 1) score += 5.0;

      if(meaningfulRed && !meaningfulAbs) score = MathMin(80.0, score);
      if(meaningfulGreen || meaningfulAbs) score = MathMax(35.0, score);
      if(recentDbLvl >= 2) score = MathMax(above30 ? 60.0 : 44.0, score);
      if(isPullback) score = MathMin(75.0, score);
      if(isBounce)   score = MathMax(25.0, score);
      if(below200)   score = MathMin(72.0, score);
      if(above200)   score = MathMax(28.0, score);
      score = MathMax(0.0, MathMin(100.0, score));

      double finalScore = (i == startBar) ? score : MathRound(0.65 * score + 0.35 * prevSmoothed);
      if(below200)         finalScore = MathMin(72.0, finalScore);
      if(above200)         finalScore = MathMax(28.0, finalScore);
      if(recentDbLvl >= 2) finalScore = MathMax(above30 ? 60.0 : 44.0, finalScore);

      prevSmoothed   = finalScore;
      lastRawScore   = (int)MathRound(score);
      lastFinalScore = (int)MathRound(finalScore);
      lastDbLvl      = recentDbLvl;
      lastDbLow      = recentDbLow;
      lastBigBuy     = hasBigBuy;
      lastBigSell    = hasBigSell;
   }

   int last = copied - 1;
   double devPct = (ema13[last] > 0.0) ? ((rates[last].low - ema13[last]) / ema13[last] * 100.0) : 0.0;
   double avgRng = (avgRange20[last] > 0.0) ? avgRange20[last] : 0.25;
   double kcxVal = (devPct >= 0.0) ? 0.0 : MathMax(-300.0, (devPct / avgRng) * 100.0);

   // Daily OP & DTR(14)
   MqlRates dRates[];
   ArraySetAsSeries(dRates, false);
   int dCopied = CopyRates(_Symbol, PERIOD_D1, 0, 20, dRates);
   double dailyOP = 0.0, dailyDTR = 0.0;
   if(dCopied >= 15)
   {
      dailyOP = dRates[dCopied - 1].open;
      double dAtr[];
      CalcWilderATR(dRates, dCopied, 14, dAtr);
      dailyDTR = dAtr[dCopied - 1];
   }

   // Higher Timeframe (HTF) Macro Trend
   int htfTrend = 0;
   MqlRates htfRates[];
   ArraySetAsSeries(htfRates, false);
   int htfCopied = CopyRates(_Symbol, InpHTF, 1, 220, htfRates);
   if(htfCopied >= 205)
   {
      double htfCloses[], htfEma50[], htfEma200[];
      ArrayResize(htfCloses, htfCopied);
      for(int i = 0; i < htfCopied; i++) htfCloses[i] = htfRates[i].close;
      CalcEMA(htfCloses, htfCopied, 50,  htfEma50);
      CalcEMA(htfCloses, htfCopied, 200, htfEma200);
      double hClose = htfCloses[htfCopied - 1];
      double h50    = htfEma50[htfCopied - 1];
      double h200   = htfEma200[htfCopied - 1];
      if(hClose > h200 && hClose >= h50 * 0.999)      htfTrend =  1;
      else if(hClose < h200 && hClose <= h50 * 1.001) htfTrend = -1;
   }

   // Live intra-bar KSI tick volume ratio for realtime visual feedback on HUD
   long liveVol = iTickVolume(_Symbol, InpTimeframe, 0);
   double liveKsi = (vma20[last] > 0.0) ? ((double)liveVol / vma20[last]) : 0.0;

   snap.score            = lastFinalScore;
   snap.rawScore         = lastRawScore;
   snap.supertrendDir    = stDir[last];
   snap.supertrendVal    = stVal[last];
   snap.ema30            = ema30[last];
   snap.ema200           = ema200[last];
   snap.rsi14            = rsi14[last];
   snap.rsiAtLow         = rsiLow[last];
   snap.adx14            = adx14[last];
   snap.atr14            = atr14[last];
   snap.ksiRatio         = (vma20[last] > 0.0) ? (volumes[last] / vma20[last]) : 1.0;
   snap.liveKsiRatio     = liveKsi;
   snap.kcxVal           = kcxVal;
   snap.kcxRsi5          = rsi5[last];
   snap.kcxRsi5Prev      = rsi5[last - 1];
   snap.bigBoyBuy        = lastBigBuy;
   snap.bigBoySell       = lastBigSell;
   snap.diamondBottomLvl = lastDbLvl;
   snap.diamondBottomLow = lastDbLow;
   snap.barOpen          = rates[last].open;
   snap.barHigh          = rates[last].high;
   snap.barLow           = rates[last].low;
   snap.barClose         = rates[last].close;
   snap.prevBarHigh      = rates[last - 1].high;
   snap.prevBarLow       = rates[last - 1].low;
   snap.dailyOP          = dailyOP;
   snap.dailyDTR         = dailyDTR;
   snap.htfTrend         = htfTrend;

   if(snap.score >= 80)      snap.biasLabel = "MUA MẠNH";
   else if(snap.score >= 60) snap.biasLabel = "MUA";
   else if(snap.score <= 20) snap.biasLabel = "BÁN MẠNH";
   else if(snap.score <= 40) snap.biasLabel = "BÁN";
   else                      snap.biasLabel = "ĐI NGANG";

   return true;
}

//+------------------------------------------------------------------+
//| Optional Hybrid Confirmation via MarketRadar VPS API (Live Only) |
//+------------------------------------------------------------------+
bool ConfirmWithMassiveServer(string wantedDirection)
{
   if(!InpUseMassiveConfirm || MQLInfoInteger(MQL_TESTER))
      return true;

   char postData[];
   char resultData[];
   string resultHeaders = "";
   string reqHeaders = "Accept: application/json\r\n";
   if(StringLen(InpMassiveApiToken) > 0)
      reqHeaders += "Authorization: Bearer " + InpMassiveApiToken + "\r\n";

   int code = WebRequest("GET", InpMassiveSignalUrl, reqHeaders, 3000, postData, resultData, resultHeaders);
   if(code != 200) return true;
   string body = CharArrayToString(resultData);
   if(wantedDirection == "BUY")
      return (StringFind(body, "\"bullish\"") >= 0 || StringFind(body, "\"BUY\"") >= 0);
   if(wantedDirection == "SELL")
      return (StringFind(body, "\"bearish\"") >= 0 || StringFind(body, "\"SELL\"") >= 0);
   return true;
}

//+------------------------------------------------------------------+
//| Risk & Position Helpers                                          |
//+------------------------------------------------------------------+
int CountBotPositions()
{
   int count = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      if(PositionGetSymbol(i) == _Symbol && PositionGetInteger(POSITION_MAGIC) == (long)InpMagicNumber)
         count++;
   }
   return count;
}

double CalculateDailyPnlPct()
{
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);
   if(dt.day_of_year != g_lastDayOfYear)
   {
      g_lastDayOfYear   = dt.day_of_year;
      g_dayStartBalance = AccountInfoDouble(ACCOUNT_BALANCE);
      g_dailyLocked     = false;
   }

   dt.hour = 0; dt.min = 0; dt.sec = 0;
   datetime dayStart = StructToTime(dt);
   double closedPnl = 0.0;

   if(HistorySelect(dayStart, TimeCurrent()))
   {
      int deals = HistoryDealsTotal();
      for(int i = 0; i < deals; i++)
      {
         ulong ticket = HistoryDealGetTicket(i);
         if(HistoryDealGetString(ticket, DEAL_SYMBOL) != _Symbol) continue;
         if(HistoryDealGetInteger(ticket, DEAL_MAGIC) != (long)InpMagicNumber) continue;
         closedPnl += HistoryDealGetDouble(ticket, DEAL_PROFIT)
                    + HistoryDealGetDouble(ticket, DEAL_SWAP)
                    + HistoryDealGetDouble(ticket, DEAL_COMMISSION);
      }
   }

   double floatingPnl = 0.0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      if(PositionGetSymbol(i) == _Symbol && PositionGetInteger(POSITION_MAGIC) == (long)InpMagicNumber)
         floatingPnl += PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP);
   }

   double baseBal = (g_dayStartBalance > 0.0) ? g_dayStartBalance : AccountInfoDouble(ACCOUNT_BALANCE);
   g_cachedDailyPnlPct = (baseBal > 0.0) ? ((closedPnl + floatingPnl) / baseBal * 100.0) : 0.0;
   return g_cachedDailyPnlPct;
}

double NormalizeLots(double rawLot)
{
   double minLot  = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maxLot  = MathMin(InpMaxLot, SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX));
   double lotStep = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   if(lotStep <= 0.0) lotStep = 0.01;

   int lotDigits = (lotStep >= 1.0) ? 0 : (lotStep >= 0.1 ? 1 : 2);
   double clamped = MathMax(minLot, MathMin(maxLot, rawLot));
   double stepped = MathFloor(clamped / lotStep + 1e-9) * lotStep;
   return NormalizeDouble(MathMax(minLot, stepped), lotDigits);
}

double CalculateLotSize(double slDistancePrice)
{
   if(InpFixedLot > 0.0) return NormalizeLots(InpFixedLot);
   if(slDistancePrice <= 0.0) return NormalizeLots(0.01);

   double equity    = AccountInfoDouble(ACCOUNT_EQUITY);
   double riskUsd   = equity * (InpRiskPercent / 100.0);
   double tickSize  = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   double tickValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);

   if(tickSize <= 0.0 || tickValue <= 0.0) return NormalizeLots(0.01);

   double lossPerOneLot = (slDistancePrice / tickSize) * tickValue;
   if(lossPerOneLot <= 0.0) return NormalizeLots(0.01);

   return NormalizeLots(riskUsd / lossPerOneLot);
}

bool IsWithinTradingSession()
{
   if(!InpUseSessionFilter) return true;
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);

   if(InpAvoidFridayLate && dt.day_of_week == 5 && dt.hour >= InpFridayCutoffHour)
      return false;

   if(InpSessionStartHour <= InpSessionEndHour)
      return (dt.hour >= InpSessionStartHour && dt.hour < InpSessionEndHour);

   return (dt.hour >= InpSessionStartHour || dt.hour < InpSessionEndHour);
}

//+------------------------------------------------------------------+
//| Manage Active Positions: Partial TP, Breakeven & Bar-Close Trail |
//+------------------------------------------------------------------+
void ManageOpenPositions(bool isNewBar)
{
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
   double stopLevel = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * _Point;
   double trailDist = MathMax(bid * (InpMinSlPct / 100.0) * 0.75, g_snap.atr14 * InpTrailAtrMult);

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      if(PositionGetSymbol(i) != _Symbol) continue;
      if(PositionGetInteger(POSITION_MAGIC) != (long)InpMagicNumber) continue;

      ulong  ticket    = PositionGetInteger(POSITION_TICKET);
      long   posType   = PositionGetInteger(POSITION_TYPE);
      double openPrice = PositionGetDouble(POSITION_PRICE_OPEN);
      double curSl     = PositionGetDouble(POSITION_SL);
      double curTp     = PositionGetDouble(POSITION_TP);
      double curVol    = PositionGetDouble(POSITION_VOLUME);

      double initR = (curTp > 0.0 && InpTpRiskReward > 0.0)
                   ? (MathAbs(curTp - openPrice) / InpTpRiskReward)
                   : MathMax(openPrice * (InpMinSlPct / 100.0), g_snap.atr14 * InpSlAtrMult);
      if(initR <= 0.0) continue;

      if(posType == POSITION_TYPE_BUY)
      {
         double profitDist = bid - openPrice;

         if(InpUsePartialTP && !IsPartialDone(ticket) && profitDist >= initR * InpPartialRR)
         {
            double minLot   = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
            double closeVol = NormalizeLots(curVol * (InpPartialClosePct / 100.0));
            if(curVol - closeVol >= minLot && closeVol >= minLot)
            {
               if(g_trade.PositionClosePartial(ticket, closeVol))
               {
                  MarkPartialDone(ticket);
                  double beSl = NormalizeDouble(openPrice + InpBeLockUsd, digits);
                  if(bid - beSl > stopLevel && beSl > curSl)
                     g_trade.PositionModify(ticket, beSl, curTp);
                  g_lastActionNote = StringFormat("Chốt %.0f%% BUY & Hòa vốn @ %.2f", InpPartialClosePct, beSl);
                  continue;
               }
            }
            else MarkPartialDone(ticket);
         }

         if(InpUseBreakeven && curSl < openPrice && profitDist >= initR * InpBeTriggerRR)
         {
            double beSl = NormalizeDouble(openPrice + InpBeLockUsd, digits);
            if(bid - beSl > stopLevel && beSl > curSl)
            {
               g_trade.PositionModify(ticket, beSl, curTp);
               g_lastActionNote = StringFormat("Dời SL BUY Hòa vốn @ %.2f", beSl);
            }
         }

         if(InpUseAtrTrailing && isNewBar && g_snap.barClose >= openPrice + initR * InpTrailStartRR)
         {
            double newSl = NormalizeDouble(g_snap.barClose - trailDist, digits);
            if(newSl > curSl + 0.50 && (bid - newSl) > stopLevel)
               g_trade.PositionModify(ticket, newSl, curTp);
         }
      }
      else if(posType == POSITION_TYPE_SELL)
      {
         double profitDist = openPrice - ask;

         if(InpUsePartialTP && !IsPartialDone(ticket) && profitDist >= initR * InpPartialRR)
         {
            double minLot   = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
            double closeVol = NormalizeLots(curVol * (InpPartialClosePct / 100.0));
            if(curVol - closeVol >= minLot && closeVol >= minLot)
            {
               if(g_trade.PositionClosePartial(ticket, closeVol))
               {
                  MarkPartialDone(ticket);
                  double beSl = NormalizeDouble(openPrice - InpBeLockUsd, digits);
                  if(beSl - ask > stopLevel && (curSl == 0.0 || beSl < curSl))
                     g_trade.PositionModify(ticket, beSl, curTp);
                  g_lastActionNote = StringFormat("Chốt %.0f%% SELL & Hòa vốn @ %.2f", InpPartialClosePct, beSl);
                  continue;
               }
            }
            else MarkPartialDone(ticket);
         }

         if(InpUseBreakeven && (curSl == 0.0 || curSl > openPrice) && profitDist >= initR * InpBeTriggerRR)
         {
            double beSl = NormalizeDouble(openPrice - InpBeLockUsd, digits);
            if(beSl - ask > stopLevel && (curSl == 0.0 || beSl < curSl))
            {
               g_trade.PositionModify(ticket, beSl, curTp);
               g_lastActionNote = StringFormat("Dời SL SELL Hòa vốn @ %.2f", beSl);
            }
         }

         if(InpUseAtrTrailing && isNewBar && g_snap.barClose <= openPrice - initR * InpTrailStartRR)
         {
            double newSl = NormalizeDouble(g_snap.barClose + trailDist, digits);
            if((curSl == 0.0 || newSl < curSl - 0.50) && (newSl - ask) > stopLevel)
               g_trade.PositionModify(ticket, newSl, curTp);
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Execute Trade Entry on Confirmed Closed Bar (Zero Look-Ahead)    |
//+------------------------------------------------------------------+
void CheckEntrySignals(datetime currentBarTime)
{
   if(g_botPaused) return;

   double dailyPnlPct = CalculateDailyPnlPct();
   if(dailyPnlPct <= -InpDailyMaxLossPct)
   {
      g_dailyLocked = true;
      g_lastActionNote = StringFormat("KHÓA AN TOÀN: Lỗ ngày %.2f%%", dailyPnlPct);
      return;
   }
   if(g_dailyLocked) return;

   if(CountBotPositions() >= InpMaxOpenTrades) return;

   if(g_lastCloseBarTime > 0)
   {
      int barsSinceClose = (int)((currentBarTime - g_lastCloseBarTime) / PeriodSeconds(InpTimeframe));
      if(barsSinceClose < InpCooldownBars)
      {
         g_lastActionNote = StringFormat("Nghỉ Cooldown (%d/%d nến)", barsSinceClose, InpCooldownBars);
         return;
      }
   }

   if(!IsWithinTradingSession())
   {
      g_lastActionNote = "Ngoài phiên Vàng Âu-Mỹ";
      return;
   }

   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   if((ask - bid) > InpMaxSpreadUsd)
   {
      g_lastActionNote = StringFormat("Spread cao ($%.2f) - Đứng ngoài", (ask - bid));
      return;
   }

   int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
   double stopLevel = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * _Point;

   double rng       = MathMax(0.01, g_snap.barHigh - g_snap.barLow);
   double closeLoc  = (g_snap.barClose - g_snap.barLow) / rng;
   double lowerWick = MathMin(g_snap.barOpen, g_snap.barClose) - g_snap.barLow;
   double upperWick = g_snap.barHigh - MathMax(g_snap.barOpen, g_snap.barClose);
   bool   isGreen   = (g_snap.barClose > g_snap.barOpen);
   bool   isRed     = (g_snap.barClose < g_snap.barOpen);

   bool bullMacro = (g_snap.ema200 > 0.0 && g_snap.barClose > g_snap.ema200 && g_snap.ema30 > g_snap.ema200);
   bool bearMacro = (g_snap.ema200 > 0.0 && g_snap.barClose < g_snap.ema200 && g_snap.ema30 < g_snap.ema200);
   bool htfBullOk = (!InpRequireHTFAlign || g_snap.htfTrend >= 0);
   bool htfBearOk = (!InpRequireHTFAlign || g_snap.htfTrend <= 0);

   //--- BUY ENGINES ---
   bool kcxBuy =
      InpUseKcxPanicEntry && bullMacro && htfBullOk &&
      (g_snap.kcxRsi5Prev < 25.0 || g_snap.kcxRsi5 < 30.0) &&
      isGreen && closeLoc >= 0.55 && g_snap.ksiRatio >= InpMinVolRatio;

   bool pbBuy =
      InpUsePullbackEma30 && bullMacro && htfBullOk &&
      g_snap.supertrendDir > 0 && g_snap.adx14 >= InpMinAdxTrend &&
      MathMin(g_snap.barLow, g_snap.prevBarLow) <= (g_snap.ema30 + g_snap.atr14 * 0.45) &&
      g_snap.barClose > g_snap.ema30 &&
      ((isGreen && closeLoc >= 0.55) || (lowerWick >= rng * 0.35 && closeLoc >= 0.50)) &&
      g_snap.rsi14 >= 42.0 && g_snap.rsi14 <= 66.0 && g_snap.ksiRatio >= InpMinVolRatio;

   bool diamondBuy =
      InpUseDiamondBottom && g_snap.diamondBottomLvl >= 2 &&
      g_snap.ksiRatio >= InpKsiBigBoyMult * 0.90 && g_snap.rsi14 <= 55.0 &&
      (htfBullOk || g_snap.diamondBottomLvl == 3);

   bool radarBuy =
      InpUseRadarBreakout && bullMacro && htfBullOk &&
      g_snap.score >= 76 && g_snap.supertrendDir > 0 && g_snap.rsi14 <= 68.0 && !g_snap.bigBoySell;

   if(InpAllowBuy && (kcxBuy || pbBuy || diamondBuy || radarBuy))
   {
      if(!ConfirmWithMassiveServer("BUY"))
      {
         g_lastActionNote = "Chờ đồng thuận Hybrid Massive BUY";
         return;
      }

      double minSl  = ask * (InpMinSlPct / 100.0);
      double maxSl  = ask * (InpMaxSlPct / 100.0);
      double slDist = MathMax(minSl, MathMin(maxSl, g_snap.atr14 * InpSlAtrMult));

      double slPrice = NormalizeDouble(ask - slDist, digits);
      double tpPrice = NormalizeDouble(ask + slDist * InpTpRiskReward, digits);
      if(ask - slPrice <= stopLevel) return;

      double lots   = CalculateLotSize(slDist);
      string reason = kcxBuy ? "KCX_DIP" : (pbBuy ? "EMA30_PB" : (diamondBuy ? "DIAMOND" : "RADAR"));
      if(g_trade.Buy(lots, _Symbol, ask, slPrice, tpPrice, "MR_GOLD_BUY_" + reason))
      {
         g_lastActionNote = StringFormat("VÀO BUY %.2f @ %.2f [%s]", lots, ask, reason);
         Print("[MarketRadar Gold EA] ", g_lastActionNote);
      }
      return;
   }

   //--- SELL ENGINES ---
   bool kcxSell =
      InpUseKcxPanicEntry && bearMacro && htfBearOk &&
      (g_snap.kcxRsi5Prev > 75.0 || g_snap.kcxRsi5 > 70.0) &&
      isRed && closeLoc <= 0.45 && g_snap.ksiRatio >= InpMinVolRatio &&
      g_snap.diamondBottomLvl < 2;

   bool pbSell =
      InpUsePullbackEma30 && bearMacro && htfBearOk &&
      g_snap.supertrendDir < 0 && g_snap.adx14 >= InpMinAdxTrend &&
      MathMax(g_snap.barHigh, g_snap.prevBarHigh) >= (g_snap.ema30 - g_snap.atr14 * 0.45) &&
      g_snap.barClose < g_snap.ema30 &&
      ((isRed && closeLoc <= 0.45) || (upperWick >= rng * 0.35 && closeLoc <= 0.50)) &&
      g_snap.rsi14 >= 34.0 && g_snap.rsi14 <= 58.0 && g_snap.ksiRatio >= InpMinVolRatio &&
      g_snap.diamondBottomLvl < 2;

   bool radarSell =
      InpUseRadarBreakout && bearMacro && htfBearOk &&
      g_snap.score <= 24 && g_snap.supertrendDir < 0 && g_snap.rsi14 >= 32.0 &&
      g_snap.diamondBottomLvl < 2 && !g_snap.bigBoyBuy;

   if(InpAllowSell && (kcxSell || pbSell || radarSell))
   {
      if(!ConfirmWithMassiveServer("SELL"))
      {
         g_lastActionNote = "Chờ đồng thuận Hybrid Massive SELL";
         return;
      }

      double minSl  = bid * (InpMinSlPct / 100.0);
      double maxSl  = bid * (InpMaxSlPct / 100.0);
      double slDist = MathMax(minSl, MathMin(maxSl, g_snap.atr14 * InpSlAtrMult));

      double slPrice = NormalizeDouble(bid + slDist, digits);
      double tpPrice = NormalizeDouble(bid - slDist * InpTpRiskReward, digits);
      if(slPrice - bid <= stopLevel) return;

      double lots   = CalculateLotSize(slDist);
      string reason = kcxSell ? "KCX_TOP" : (pbSell ? "EMA30_PB" : "RADAR");
      if(g_trade.Sell(lots, _Symbol, bid, slPrice, tpPrice, "MR_GOLD_SELL_" + reason))
      {
         g_lastActionNote = StringFormat("VÀO SELL %.2f @ %.2f [%s]", lots, bid, reason);
         Print("[MarketRadar Gold EA] ", g_lastActionNote);
      }
      return;
   }

   g_lastActionNote = bullMacro ? "Canh hồi KCX / EMA30 để BUY" :
                      bearMacro ? "Canh nảy KCX / EMA30 để SELL" :
                      "Đang chờ xu hướng rõ ràng";
}

//+------------------------------------------------------------------+
//| Track position close to enforce Cooldown                         |
//+------------------------------------------------------------------+
void OnTradeTransaction(
   const MqlTradeTransaction &trans,
   const MqlTradeRequest &request,
   const MqlTradeResult &result
)
{
   if(trans.type == TRADE_TRANSACTION_DEAL_ADD && trans.symbol == _Symbol)
   {
      if(HistoryDealSelect(trans.deal))
      {
         long magic = HistoryDealGetInteger(trans.deal, DEAL_MAGIC);
         long entry = HistoryDealGetInteger(trans.deal, DEAL_ENTRY);
         if(magic == (long)InpMagicNumber && (entry == DEAL_ENTRY_OUT || entry == DEAL_ENTRY_OUT_BY))
         {
            g_lastCloseBarTime = iTime(_Symbol, InpTimeframe, 0);
            CalculateDailyPnlPct();
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
{
   datetime curBarTime = iTime(_Symbol, InpTimeframe, 0);
   bool isNewBar = (curBarTime != g_lastBarTime);

   if(isNewBar)
   {
      g_lastBarTime = curBarTime;
      if(EvaluateMarketRadar(g_snap))
      {
         if(CountBotPositions() > 0)
            ManageOpenPositions(true);
         CheckEntrySignals(curBarTime);
      }
      if(ShouldRenderUI())
      {
         CalculateDailyPnlPct();
         UpdateDashboardUI();
         g_lastUiTickMs = GetTickCount64();
      }
      return;
   }

   if(CountBotPositions() > 0)
      ManageOpenPositions(false);

   // Smooth realtime UI refresh (up to 4 FPS = 250ms throttle on ticks)
   if(ShouldRenderUI())
   {
      ulong nowMs = GetTickCount64();
      if(nowMs - g_lastUiTickMs >= 250)
      {
         g_lastUiTickMs = nowMs;
         long liveVol = iTickVolume(_Symbol, InpTimeframe, 0);
         if(g_snap.ksiRatio > 0.0 && liveVol > 0)
         {
            long prevVol = iTickVolume(_Symbol, InpTimeframe, 1);
            if(prevVol > 0) g_snap.liveKsiRatio = ((double)liveVol / (double)prevVol) * g_snap.ksiRatio;
         }
         UpdateDashboardUI();
      }
   }
}
//+------------------------------------------------------------------+
