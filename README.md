<div align="center">
  <img src="AppResources/AppIcon.png" width="112" height="112" alt="Flowline Icon" />
  <h1>Flowline</h1>
  <p><strong>一款为 macOS 打造的本地优先专注计时、学习清单与时间可视化应用</strong></p>
  <p><code>macOS 14.0+</code> · <code>Swift 6.0</code> · <code>SwiftUI + Charts</code> · <code>Local-First</code> · <code>零第三方依赖</code></p>
</div>

## 简介

**Flowline** 是一款面向高强度备考与深度学习场景的原生 macOS 效率工具。它采用纯 Swift 6、SwiftUI 与 Apple Charts 构建，零第三方依赖，无需账户与订阅，所有专注记录、提醒事项、学习清单与摘录均安全保存在本地。

## 界面预览

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/images/today.jpeg" alt="今天视图" /><br />
      <sub><strong>今天</strong> · 按早/中/晚浏览专注记录与提醒</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/images/timer.jpeg" alt="专注计时" /><br />
      <sub><strong>计时</strong> · 选择科目，一键进入专注状态</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="docs/images/stats-time.jpeg" alt="时间统计" /><br />
      <sub><strong>统计 · 时间</strong> · 概览、活跃趋势与科目占比</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/images/stats-activity.jpeg" alt="科目动态" /><br />
      <sub><strong>统计 · 动态</strong> · 各科目近 5 周投入热力图</sub>
    </td>
  </tr>
</table>

<details>
  <summary>查看学习清单页面截图</summary>
  <p align="center">
    <img src="docs/images/todo.jpeg" width="760" alt="学习清单" />
  </p>
</details>

## 核心特性

- **墙钟级精准计时**：基于真实时间戳与 `pauseIntervals` 精确记录每一段暂停起止，暂停时间不计入专注统计；合盖待机或重启应用后仍能完整保留计时状态与累计时长。
- **凌晨 1:00 统计日切换**：专为熬夜学习设计，凌晨 `01:00` 前的专注自动归入前一天；跨日记录按真实时间区间精确拆分到两侧统计日。
- **严谨的手动补录**：支持补录已完成的学习时段，自动校验结束时间不晚于当前时刻，并拦截与历史记录或当前计时重叠的时段，避免重复统计。
- **多维度时间可视化**：支持按天 / 周 / 月 / 年查看专注趋势、科目环形占比、周/月/年热力图、科目动态卡片以及每日 / 每周 / 每月目标进度。
- **独立学习清单与摘录**：内置每日 Todo、长期 Todo、已完成归档与灵感摘录，分组体系独立于计时科目，互不干扰。
- **本地优先与防覆盖保护**：数据以原子写入方式保存，每次写盘前自动维护安全备份；若主文件异常则自动回退备份，并暂停覆盖写入以保护历史数据。

## 快捷键

| 快捷键 | 功能 |
| :--- | :--- |
| `⌘ N` | 补录专注时间 |
| `⇧ ⌘ N` | 新建提醒事项 |
| `⇧ ⌘ T` | 切换到专注计时 |
| `⌘ 1` / `⌘ 2` / `⌘ 3` / `⌘ 4` | 快速切换「今天 / 清单 / 计时 / 统计」 |

## 项目结构

```text
Flowline/
├── Package.swift                  # SwiftPM 配置（macOS 14+，零外部依赖）
├── AppResources/                  # 应用图标、Info.plist 与图标生成脚本
├── Sources/
│   ├── FlowCore/                  # 核心计时引擎与统计日历算法（纯 Foundation）
│   │   └── FocusTimerEngine.swift
│   ├── Flowline/                  # SwiftUI 界面、状态管理与本地持久化
│   │   ├── FlowlineApp.swift      # 应用入口与菜单栏快捷键
│   │   ├── FlowStore.swift        # 全局状态、统计口径与原子持久化
│   │   ├── Models.swift           # 核心数据模型
│   │   ├── RootView.swift         # 主框架、导航与全局弹窗
│   │   ├── TodayScreen.swift      # 今日时间轴与记录编辑
│   │   ├── StudyListScreen.swift  # 独立学习清单、Todo 分组与摘录
│   │   ├── TimerScreen.swift      # 专注计时表盘与开始页
│   │   ├── InsightScreen.swift    # 时间统计、热力图、科目动态与目标
│   │   ├── ManualRecordEditor.swift
│   │   ├── EntryComposer.swift
│   │   ├── UpcomingScreen.swift
│   │   ├── CalendarDrawer.swift
│   │   ├── SubjectPicker.swift
│   │   ├── DonutSummary.swift
│   │   ├── FullScreenPanels.swift
│   │   └── Theme.swift
│   └── TimerLogicVerification/    # 核心计时与跨日逻辑验证可执行程序
├── Tests/FlowlineTests/           # 持久化、校验、状态恢复与渲染测试用例
├── Verification/                  # 命令行一键构建与验收脚本
└── docs/images/                   # README 展示截图
```

## 构建与验证

环境要求：**macOS 14.0+**、**Swift 6.0+**（Command Line Tools 或 Xcode）。

```bash
# 编译项目
swift build

# 直接运行应用
swift run Flowline

# 运行完整构建与验收测试（核心计时引擎 + FlowlineTests）
bash Verification/verify.sh
```

## 数据存储与隐私

Flowline 不包含任何网络请求、遥测或第三方 SDK。所有用户数据默认保存在本机：

```text
~/Library/Application Support/Flowline/
├── data.json          # 主数据文件
└── data.backup.json   # 自动维护的安全备份
```

也可随时在应用内 **设置 → 导出本地数据** 手动导出 JSON 备份。

## 后续迭代计划

- [ ] Apple macOS 原生双栏毛玻璃界面重构（Sidebar + Toolbar）与深色模式适配
- [ ] 全套 SF Pro / SF Pro Rounded 排版统一与热力图聚合缓存优化
- [ ] 菜单栏常驻极简计时器（MenuBarExtra）
- [ ] 正/倒计时双模式、持久化提示音与考试倒计时
