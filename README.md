# AutoSaveCraft

AutoSaveCraft 是一款基于 SwiftUI 与 SwiftData 构建的原生 iOS 自动记账与储蓄目标应用，支持通过 Apple 快捷指令（AppIntents）自动解析银行短信与支付通知，并按规则自动存入储蓄目标。

## 功能特性

- **交易自动解析**：支持微信、支付宝、银行短信及英文支付通知解析，自动识别交易类型（收入 / 支出 / 退款 / 转账）、金额、商户与分类。
- **去重与待确认机制**：1 小时窗口内自动检测疑似重复交易并标记为待确认；无法解析的通知保留原文存入待确认列表供人工核对。
- **自动储蓄引擎**：支持「按收入百分比存入」与「消费凑整零钱存入」两种规则，支持幂等防重复与目标上限截断。
- **快捷指令集成**：内置 `记录交易` AppIntent 与 Siri 短语，配合快捷指令自动化实现收支自动入账。
- **全中文界面**：所有用户界面、提示文案与原型预览均为简体中文。

## 目录结构

```
AutoSaveCraft/
├── README.md
├── .gitignore
├── project.yml
├── mockups/                  # 简体中文 HTML 交互原型
├── .github/workflows/        # GitHub Actions (构建未签名 IPA & 部署 Pages)
└── AutoSaveCraft/
    ├── App/                  # 应用入口与根视图
    ├── Models/               # SwiftData 数据模型与枚举
    ├── Services/             # 交易解析器、储蓄引擎与共享容器
    ├── Intents/              # AppIntents 与快捷指令定义
    ├── Views/                # SwiftUI 视图
    └── Tests/                # 单元测试
```

## 构建与安装

1. 本项目使用 GitHub Actions（`macos-15` + `xcodegen`）自动运行单元测试并构建未签名 `.ipa`。
2. 从 Actions Artifacts 下载 `AutoSaveCraft-Unsigned-IPA`（内含 `AutoSaveCraft.ipa`）。
3. 使用 AltStore / Sideloadly 重签名后安装到 iPhone，或使用付费开发者账号签名安装。
