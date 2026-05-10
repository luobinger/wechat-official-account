# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

卫心研科技每日情报 — WeChat public account (微信号: westack_ai) AI daily newsletter generation pipeline. Automated via crontab at 9:00 AM daily.

## Directory Structure

```
├── main-generate.sh          # Main orchestrator: collects news → generates article via Claude CLI → generates cover HTML
├── generate_cover_html.py    # Python script: produces cover HTML with embedded QR code
├── articles/                 # Generated articles (.md) and cover HTMLs
├── memory/                   # Format specs, article tracker (.article-tracker.json)
├── logs/                     # Cron execution logs (cron-YYYY-MM-DD.log)
└── IMG_2812.JPG              # QR code image for covers
```

## Key Workflows

### Generate a daily article
```bash
./main-generate.sh          # Today's article (default)
./main-generate.sh --today  # Explicitly today
./main-generate.sh 2026-05-11  # Specific date
```

This calls `claude -p` with a detailed prompt for AI news collection, formatting, review, and saving.

### Article format spec
See `memory/format-ai-daily-intelligence.md` for the full template. Articles follow six fixed sections:
1. 编者按 (Editor's note)
2. 前沿模型动态 (3-5 items)
3. Agent架构与范式 (3-6 items)
4. 开源生态 (3-5 items)
5. AI工具与技巧 (3-4 items)
6. 值得深读的研究 (4-6 items)

Each entry includes: core info, technical details, value insight (💡), and source link (🔗).

### Article tracker
`memory/.article-tracker.json` records published articles with date, filename, topics, word count, and status. Update it when creating or modifying articles.

## Important Notes

- `generate_cover_html.py` references hardcoded paths under `~/Documents/06-claudecode/` for articles dir and QR code — these may need updating if files are moved
- The `claude -p` invocation inside `main-generate.sh` is the core content generation step; modifying the prompt there changes article structure
- All article filenames use the format: `卫心研科技每日情报|YYYY年MM月DD日（星期X）.md`
