# MarketRadar Gold Pro EA v2.00 (MetaTrader 5 — XAU/USD)

![MarketRadar AI Real-Time Multi-Asset Terminal](./og-image.png)

Strictly causal (**100% Zero Look-Ahead**) MQL5 Expert Advisor & Dark-Mode Real-Time Institutional Dashboard engineered specifically for **Spot Gold (XAU/USD)** on **MetaTrader 5 (M15)**.

- **Free Pre-Compiled Binary (`.ex5`) & Changelog:** [https://marketradarai.tech/en/gold-ea](https://marketradarai.tech/en/gold-ea)
- **Live Gold (XAU/USD) AI Radar Score & New York DTR Levels (Auto-Updated Every 4h):** [https://marketradarai.tech/en/market-outlook/xauusd](https://marketradarai.tech/en/market-outlook/xauusd)
- **Multi-Asset Web Terminal (44+ Gold, 14 Commodities, Crypto, US Stocks & Forex — 30-Min Free Live Preview):** [https://marketradarai.tech/en](https://marketradarai.tech/en)
- **19-Language Trading Academy (47+ Guides):** [https://marketradarai.tech/en/academy/gold-trading-guide](https://marketradarai.tech/en/academy/gold-trading-guide)

---

## Core Architecture Highlights

- **Interactive Dark-Mode MT5 Dashboard:** Displays live 0–100 AI Radar Score, **KSI** (SmartMoney volume absorption) vs. **KCX** (short-term retail panic) bars, EMA 30/200 macro regime, SuperTrend, ADX, New York Daily **OP / DTR±1** horizontal levels, candle close countdown, and 4 one-click controls (`Pause`, `Break-Even`, `Close All`, `Toggle DTR`).
- **100% Causal — Zero Look-Ahead (`shift = 1`):** Every signal evaluates strictly on closed bars with zero repainting, fully compatible with MT5 Strategy Tester (*Every tick based on real ticks*).
- **5-Layer Capital Protection (Zero Martingale, Zero Grid):**
  1. Broker-side hard ATR Stop Loss & Take Profit on every order (max 1 open position).
  2. Automatic equity-% lot sizing calibrated to stop distance (default 1%).
  3. USD Spread Guard & London/New York session filter (07:00–20:00 UTC).
  4. 50% partial take-profit at 1.15R + automatic Break-Even stop shift.
  5. 3% Daily Drawdown Circuit Breaker locking new entries until the next trading day.

---

## Transparent Zero Look-Ahead Benchmark (Real XAU/USD M15 Data, $0.40/oz Friction)

| Signal Engine (M15) | Real Win Rate | Profit Factor | Max Drawdown |
| :--- | :---: | :---: | :---: |
| **Engine 1:** KCX Panic Dip + EMA 200 Trend + KSI Confirmation | **62.5%** | **1.78** | **1.99%** |
| **Engine 2:** EMA 30 Pullback + SuperTrend + ADX >= 20 | **50.0%** | **1.20** | **2.97%** |
| **Combined Engine 1 + Engine 2** (London–NY 07:00–20:00 UTC) | **52.4%** | **1.32** | **2.97%** |

> **Risk Disclosure:** Historical backtest results do not guarantee future performance. Always verify on your own broker's tick data and forward-test on an **MT5 Demo account** for at least 2–4 weeks before using live capital.

---

## Quick 4-Step MetaTrader 5 Installation

1. Download the pre-compiled `MarketRadar_Gold_EA.ex5` from [marketradarai.tech/en/gold-ea](https://marketradarai.tech/en/gold-ea) — or compile `MarketRadar_Gold_EA.mq5` included in this repository using MetaEditor (0 errors, 0 warnings).
2. In MetaTrader 5, go to `File → Open Data Folder → MQL5 → Experts` and paste the `.ex5` file.
3. Right-click `Expert Advisors` in Navigator → click `Refresh` → drag `MarketRadar_Gold_EA` onto an **XAU/USD M15** chart.
4. Enable **Algo Trading** and test on a **Demo account** first to calibrate broker spread and symbol naming.

---

## Live Market Outlooks (Auto-Updated Every 4 Hours)

- [Gold (XAU/USD) Technical Analysis Today](https://marketradarai.tech/en/market-outlook/xauusd)
- [WTI Crude Oil (USOIL) Technical Analysis Today](https://marketradarai.tech/en/market-outlook/usoil)
- [Brent Crude Oil (UKOIL) Technical Analysis Today](https://marketradarai.tech/en/market-outlook/ukoil)
- [Arabica Coffee Futures (KC=F) Technical Analysis Today](https://marketradarai.tech/en/market-outlook/coffee)
- [Natural Gas (NG=F) Technical Analysis Today](https://marketradarai.tech/en/market-outlook/natgas)
- [Bitcoin (BTC/USDT) Technical Analysis Today](https://marketradarai.tech/en/market-outlook/btcusdt)
- [Ethereum (ETH/USDT) Technical Analysis Today](https://marketradarai.tech/en/market-outlook/ethusdt)
- [NVIDIA (NVDA) Technical Analysis Today](https://marketradarai.tech/en/market-outlook/nvda)

*Disclaimer: Analytical and educational trading software only — not financial or investment advice.*
