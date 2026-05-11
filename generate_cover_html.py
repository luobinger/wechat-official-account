#!/usr/bin/env python3
"""Generate cover HTML for 卫心研科技每日情报."""

import base64, os, sys
from datetime import datetime

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
ARTICLES_DIR = os.path.join(SCRIPT_DIR, "articles")
QR_PATH = os.path.join(SCRIPT_DIR, "IMG_2812.JPG")

# Read args
if len(sys.argv) >= 4:
    year, month, day = sys.argv[1], sys.argv[2], sys.argv[3]
    weekday_name = sys.argv[4] if len(sys.argv) >= 5 else ""
else:
    today = datetime.now()
    year, month, day = str(today.year), f"{today.month:02d}", f"{today.day:02d}"
    weekday_name = ""

# QR code
if os.path.exists(QR_PATH):
    with open(QR_PATH, "rb") as f:
        qr_b64 = base64.b64encode(f.read()).decode()
else:
    qr_b64 = ""

# Filename
fn = f"卫心研科技每日情报|{year}年{month}月{day}日（{weekday_name}）.html"
out_path = os.path.join(ARTICLES_DIR, fn)

html = f"""<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=1138">
<title>卫心研科技每日情报 | {year}年{month}月{day}日</title>
<style>
  * {{ margin: 0; padding: 0; box-sizing: border-box; }}
  body {{
    width: 1138px; height: 465px; overflow: hidden;
    font-family: -apple-system, "PingFang SC", "Microsoft YaHei", "Helvetica Neue", sans-serif;
    background: linear-gradient(135deg, #0a0e27 0%, #1a1040 30%, #0d1b3e 60%, #0a0e27 100%);
    position: relative; color: #fff;
  }}
  .grid {{
    position: absolute; inset: 0;
    background-image:
      linear-gradient(rgba(100,140,255,0.06) 1px, transparent 1px),
      linear-gradient(90deg, rgba(100,140,255,0.06) 1px, transparent 1px);
    background-size: 40px 40px;
    pointer-events: none;
  }}
  .orb {{ position: absolute; border-radius: 50%; filter: blur(70px); opacity: 0.25; pointer-events: none; }}
  .orb-1 {{ width: 320px; height: 320px; background: #6366f1; top: -100px; right: 80px; }}
  .orb-2 {{ width: 280px; height: 280px; background: #06b6d4; bottom: -80px; left: 180px; }}
  .orb-3 {{ width: 220px; height: 220px; background: #8b5cf6; top: 80px; left: -60px; }}
  .scanlines {{
    position: absolute; inset: 0;
    background: repeating-linear-gradient(0deg, transparent, transparent 2px, rgba(0,0,0,0.04) 2px, rgba(0,0,0,0.04) 4px);
    pointer-events: none;
  }}
  .content {{ position: relative; z-index: 1; padding: 34px 52px; height: 100%; display: flex; flex-direction: column; justify-content: space-between; }}
  .top-bar {{ display: flex; align-items: center; justify-content: space-between; }}
  .logo {{ display: flex; align-items: center; gap: 10px; }}
  .logo-icon {{ width: 34px; height: 34px; background: linear-gradient(135deg, #6366f1, #06b6d4); border-radius: 8px; display: flex; align-items: center; justify-content: center; font-size: 18px; font-weight: 700; color: #fff; }}
  .logo-text {{ font-size: 14px; color: rgba(165,180,252,0.7); letter-spacing: 2px; }}
  .date-badge {{ background: rgba(99,102,241,0.15); border: 1px solid rgba(99,102,241,0.35); padding: 5px 16px; border-radius: 20px; font-size: 12px; color: #a5b4fc; letter-spacing: 1px; }}
  .title-area {{ text-align: center; padding: 8px 0; }}
  .title-area h1 {{ font-size: 40px; font-weight: 700; letter-spacing: 6px; background: linear-gradient(90deg, #c7d2fe, #ffffff, #67e8f9); -webkit-background-clip: text; -webkit-text-fill-color: transparent; background-clip: text; margin-bottom: 4px; }}
  .title-area .sub {{ font-size: 13px; color: rgba(165,180,252,0.5); letter-spacing: 8px; }}
  .tags {{ display: flex; gap: 8px; justify-content: center; }}
  .tag {{ padding: 4px 14px; border-radius: 14px; font-size: 11px; letter-spacing: 0.5px; border: 1px solid; }}
  .t1 {{ background: rgba(16,185,129,0.12); border-color: rgba(16,185,129,0.3); color: #6ee7b7; }}
  .t2 {{ background: rgba(168,85,247,0.12); border-color: rgba(168,85,247,0.3); color: #d8b4fe; }}
  .t3 {{ background: rgba(251,146,60,0.12); border-color: rgba(251,146,60,0.3); color: #fdba74; }}
  .t4 {{ background: rgba(59,130,246,0.12); border-color: rgba(59,130,246,0.3); color: #93c5fd; }}
  .t5 {{ background: rgba(236,72,153,0.12); border-color: rgba(236,72,153,0.3); color: #f9a8d4; }}
  .t6 {{ background: rgba(234,179,8,0.12); border-color: rgba(234,179,8,0.3); color: #fde68a; }}
  .t7 {{ background: rgba(6,182,212,0.12); border-color: rgba(6,182,212,0.3); color: #67e8f9; }}
  .t8 {{ background: rgba(244,114,182,0.12); border-color: rgba(244,114,182,0.3); color: #fbcfe8; }}
  .bar {{ display: flex; align-items: center; justify-content: space-between; border-top: 1px solid rgba(99,102,241,0.2); padding-top: 12px; }}
  .bar-left {{ font-size: 11px; color: rgba(165,180,252,0.4); letter-spacing: 1px; }}
  .stats {{ display: flex; gap: 24px; }}
  .stat {{ text-align: center; }}
  .stat-num {{ font-size: 17px; font-weight: 700; color: #a5b4fc; line-height: 1.3; }}
  .stat-label {{ font-size: 9px; color: rgba(165,180,252,0.45); letter-spacing: 0.5px; }}
  .qr-block {{ text-align: right; }}
  .qr-img {{ width: 52px; height: 52px; border-radius: 6px; border: 1px solid rgba(255,255,255,0.15); }}
  .qr-label {{ font-size: 8px; color: rgba(165,180,252,0.4); margin-top: 2px; text-align: center; }}
  .deco {{ position: absolute; height: 1px; pointer-events: none; }}
  .d1 {{ top: 78px; left: 0; width: 100%; background: linear-gradient(90deg, transparent, rgba(99,102,241,0.25), transparent); }}
  .d2 {{ top: 358px; left: 0; width: 100%; background: linear-gradient(90deg, transparent, rgba(99,102,241,0.25), transparent); }}
  .corner {{ position: absolute; width: 60px; height: 60px; pointer-events: none; }}
  .corner::before, .corner::after {{ content: ''; position: absolute; background: rgba(99,102,241,0.25); }}
  .ct {{ top: 14px; left: 14px; }} .ct::before {{ top: 0; left: 0; width: 22px; height: 1px; }} .ct::after {{ top: 0; left: 0; width: 1px; height: 22px; }}
  .cb {{ bottom: 14px; right: 14px; }} .cb::before {{ bottom: 0; right: 0; width: 22px; height: 1px; }} .cb::after {{ bottom: 0; right: 0; width: 1px; height: 22px; }}
</style>
</head>
<body>
<div class="grid"></div>
<div class="orb orb-1"></div>
<div class="orb orb-2"></div>
<div class="orb orb-3"></div>
<div class="scanlines"></div>
<div class="deco d1"></div>
<div class="deco d2"></div>
<div class="corner ct"></div>
<div class="corner cb"></div>

<div class="content">
  <div class="top-bar">
    <div class="logo">
      <div class="logo-icon">研</div>
      <div class="logo-text">卫心研科技</div>
    </div>
    <div class="date-badge">{year}年{month}月{day}日 · {weekday_name}</div>
  </div>

  <div class="title-area">
    <h1>AI 每日情报</h1>
    <div class="sub">前 沿 技 术 动 态 · 开 源 生 态 · Agent 革 新</div>
  </div>

  <div class="tags">
    <span class="tag t1">GPT-5.5 Pro</span>
    <span class="tag t2">Claude Opus 4.7</span>
    <span class="tag t3">DeepSeek-V4</span>
    <span class="tag t4">Kimi K2.6</span>
    <span class="tag t5">Qwen3.6-27B</span>
    <span class="tag t6">Gemini 3.1</span>
    <span class="tag t7">Agent Frameworks</span>
    <span class="tag t8">arXiv 研究</span>
  </div>

  <div class="bar">
    <div class="bar-left">westack_ai · 每日 AI 前沿资讯</div>
    <div class="stats">
      <div class="stat"><div class="stat-num">6</div><div class="stat-label">前沿模型</div></div>
      <div class="stat"><div class="stat-num">5</div><div class="stat-label">Agent架构</div></div>
      <div class="stat"><div class="stat-num">4</div><div class="stat-label">研究论文</div></div>
      <div class="stat"><div class="stat-num">8K+</div><div class="stat-label">全文字数</div></div>
    </div>
    <div class="qr-block">
      <img class="qr-img" src="data:image/jpeg;base64,{qr_b64}" alt="公众号二维码">
      <div class="qr-label">扫码关注公众号</div>
    </div>
  </div>
</div>
</body>
</html>"""

with open(out_path, "w", encoding="utf-8") as f:
    f.write(html)

print(f"HTML saved: {out_path}")
