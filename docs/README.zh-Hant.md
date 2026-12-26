# AI-Awake Lockscreen

[English](../README.md) · [简体中文](README.zh-Hans.md) · **繁體中文** · [日本語](README.ja.md) · [한국어](README.ko.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md)

## 鎖定螢幕，讓 AI 繼續工作。

讓 AI 寫程式、跑測試，自己先去吃飯。AI-Awake Lockscreen 能讓 Mac 保持喚醒、螢幕常亮，並用獨立密碼遮住所有顯示器。孩子好奇敲鍵盤，或有人走到你的電腦前，都不容易打斷手上的工作。

**[↓ 免費下載 Mac 版](https://github.com/jason-jm/AI-Awake-Lockscreen/releases/latest/download/AI-Awake-Lockscreen-universal.dmg)** · [SHA-256](https://github.com/jason-jm/AI-Awake-Lockscreen/releases/latest/download/AI-Awake-Lockscreen-universal.dmg.sha256) · [所有版本](https://github.com/jason-jm/AI-Awake-Lockscreen/releases)

免費開放原始碼 · MIT · macOS 13+ · Apple silicon + Intel

![AI-Awake Lockscreen 選單與全螢幕鎖定畫面](images/zh-Hant.jpg)

## 開始使用

**從 Keep Awake 升級？** 請先解鎖並結束舊版，將舊程式移出「應用程式」後再安裝 AI-Awake Lockscreen。原本的設定與鎖定密碼會保留。

1. 打開 DMG，將 **AI-Awake Lockscreen** 拖到「應用程式」後開啟。支援 macOS 13 以上版本，適用於 Apple 晶片及 Intel Mac。
2. 按一下選單列的咖啡杯。開啟主開關，Mac 和螢幕就不會因閒置而睡眠。點選地球圖示可切換語言，預設跟隨系統。
3. 開始執行 AI 工作，按 **立即鎖定**。首次使用請設定至少 6 個字元的獨立密碼，請勿使用 Mac 登入密碼。離開前請確認所有螢幕都已遮住。
4. 回來後輸入應用程式鎖密碼即可解鎖，並恢復先前的喚醒設定。

## 何時讓 Mac 進入睡眠？

**自動暫停** 會讓 Mac 恢復原本的睡眠設定。**定時睡眠** 可指定日期與時間、設定倒數計時，或每天重複。請讓應用程式持續執行。鎖定期間會暫停自動暫停的倒數計時，並略過到期的睡眠排程。

## 哪些工作可以繼續？

背景 AI 工作、終端機指令、編譯和下載通常能繼續執行。需要檢視或操作桌面的工作可能暫停。闔上機蓋、電量不足或裝置管理政策仍可能讓 Mac 進入睡眠。

**這項功能適合防止誤觸或他人隨手操作。** 強制結束應用程式、程式當掉或重新啟動都會移除遮罩。如需保護敏感資料，請使用 macOS 的鎖定螢幕功能。

## 隱私權與權限

無須帳號，不蒐集使用統計資料，也不連接網路服務。密碼驗證資料保存在本機鑰匙圈。保持喚醒、定時睡眠與鎖定螢幕無須模擬輸入權限。全新安裝時預設關閉 **模擬輸入**。啟用並授權後，鎖定時可定時送出選定的功能鍵，請避開已設定快捷指令的按鍵。

---

[建置與貢獻](../CONTRIBUTING.md) · [安全性與密碼復原](../SECURITY.md) · [授權條款](../LICENSE)
