# 卫心研科技每日情报

WeChat Official Account: **westack_ai** — 每日 AI 资讯自动化生成与发布

## 项目简介

「卫心研科技每日情报」是一个自动化内容生产管线，每天定时采集最新 AI 行业资讯，通过 Claude Code CLI 生成结构化日报文章，并自动生成公众号封面图。

文章涵盖六大板块：前沿模型动态、Agent 架构与范式、开源生态、AI 工具与技巧、值得深读的研究，旨在为 AI 从业者和爱好者提供每日信息精选。

## 目录结构

```
├── main-generate.sh           # 主编排脚本：日期计算 → 资讯采集 → 文章生成 → 封面生成
├── generate_cover_html.py     # Python 脚本：生成带二维码的封面 HTML
├── CLAUDE.md                  # Claude Code 项目指令（文章格式规范）
├── articles/                  # 生成的文章 (.md) 与封面 HTML (.html)
│   ├── *.md                   # 每日 AI 情报文章
│   └── *.html                 # 对应封面 HTML
├── memory/                    # 格式规范、采集/审核/格式化 Agent 指令、文章追踪
│   ├── format-ai-daily-intelligence.md
│   ├── agent-gather.md
│   ├── agent-format.md
│   ├── agent-review.md
│   ├── .article-tracker.json  # 已发布文章索引
│   └── MEMORY.md
└── logs/                      # 定时任务执行日志
```

## 工作流程

```
┌─────────────────────────────────────────────────────┐
│  1. 日期计算 —— 支持 today / 指定日期                │
│  2. 信息采集 —— Claude 调用 WebSearch 检索最新资讯     │
│  3. 文章生成 —— 按六板块格式结构化输出                 │
│  4. 内容审核 —— 检查错别字、合规性、重复性              │
│  5. 文章保存 —— 写入 articles/ 目录                   │
│  6. 封面生成 —— Python 生成 HTML 封面（含二维码）       │
└─────────────────────────────────────────────────────┘
```

## 使用方法

### 生成今日文章

```bash
./main-generate.sh
```

### 生成指定日期文章

```bash
./main-generate.sh 2026-05-11
```

### 定时任务（crontab）

每天上午 9:00 自动执行：

```cron
0 9 * * * cd /path/to/project && ./main-generate.sh >> logs/cron-$(date +\%F).log 2>&1
```

## 技术栈

- **Bash** — 主编排脚本
- **Python 3** — 封面 HTML 生成
- **Claude Code CLI** — 资讯采集与文章生成

## 输出示例

文章采用统一标题格式：

> 卫心研科技每日情报 | 2026年5月10日（星期日）

## License

MIT
