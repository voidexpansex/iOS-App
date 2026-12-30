---
name: mist-environment
description: 晴隙 Mist 的開發與驗證環境指引，包含 iOS 27.1 SDK 原生目標規範與雲端 Linux 驗證流程。
---

# 晴隙 Mist 環境與驗證指引

## 原生 iOS SDK 目標（iOS 27.1 SDK）

- 往後原生開發、建置與 API 核對以 **iOS 27.1 SDK**（`Xcode 27.1`、`iphoneos27.1`／`iphonesimulator27.1`、Swift 6.4）為準；Xcode 27.1 需 Apple Silicon Mac 與 macOS 26.6 以上。
- GitHub Actions 對應執行器為 `xcode-27`（arm64），設定 `DEVELOPER_DIR=/Applications/Xcode_27.1.app/Contents/Developer`（`macos-26-intel` 最高僅支援 `Xcode 26.6`／`iOS 26.5 SDK`）。
- 依 `Docs/Requirements.md`，原生驗收機型維持 `iPhone 17 Pro Max`，不可未經確認擅自切換其他機型。GitHub Actions `xcode-27` 的 `iOS 27.1` 預裝模擬器僅含 `iPhone Duo`，更新 CI 或模擬器腳本前須先確認目標機型策略。
- 雲端 Linux 環境無 Xcode、Apple SDK、Metal 編譯器與 CoreSimulator，不可將 Linux 檢查當作原生 iOS 驗收。

## 雲端 Linux 驗證指令

`.agents/environment.json` 會自動安裝 Swift 6.4.4 工具鏈（加入 `$HOME/.bashrc` 的 `PATH`）、系統函式庫（`libcurl4-openssl-dev`、`libpython3-dev`、`libxml2-dev`、`libeccodes0`、`libeccodes-tools`）以及 `.venv`（含 `numpy==2.3.5`、`eccodes`）。

1. **共用 Swift 時間線與建議檢查**：

   ```bash
   swiftc -swift-version 5 Sources/Mist/{Advice,Astronomy,Demo,Weather}.swift Tools/TimelineChecks.swift -o /tmp/mist-timeline
   /tmp/mist-timeline
   ```

2. **C11 雷達核心、Python 單元測試與歷史回放**：

   ```bash
   .venv/bin/python3 -m unittest discover -s Tools -p 'test_*.py' -v
   .venv/bin/python3 Tools/backtest.py Samples/CWA-20261229.npz > /tmp/Backtest.txt
   diff -u Docs/Backtest.txt /tmp/Backtest.txt
   ```

3. **ECMWF IFS 格網工具**（需網路與近期 UTC 00／12 起報）：

   ```bash
   .venv/bin/python3 Tools/ecmwf.py YYYYMMDDHH /tmp/ifs.json
   ```

4. **公開庫提交前稽核**：

   ```bash
   .venv/bin/python3 Tools/audit.py INDEX
   ```

## 提交注意事項

- 維持台灣繁體中文交付。
- 提交前確認 Git 作者姓名與 `users.noreply.github.com` 信箱，並確認檔案不含本機家目錄絕對路徑、個人信箱、金鑰或私鑰。
- 勿將私人儲存庫歷史合併到公開庫。
