#!/bin/bash
# ============================================================
# 卫心研科技每日情报 - 文章生成主编排脚本
# 功能：计算日期、采集资讯、生成文章、执行审核
# 用法：./main-generate.sh [today|yesterday|YYYY-MM-DD]
# ============================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ARTICLES_DIR="$SCRIPT_DIR/articles"
MEMORY_DIR="$SCRIPT_DIR/memory"
TRACKER_FILE="$MEMORY_DIR/.article-tracker.json"

# ---------- 日期计算 ----------
TODAY=$(date '+%Y-%m-%d')
WEEKDAY_CN=("星期一" "星期二" "星期三" "星期四" "星期五" "星期六" "星期日")

if [[ "${1:-}" == "--today" || "${1:-}" == "" ]]; then
    TARGET_DATE="$TODAY"
elif [[ "${1:-}" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then
    TARGET_DATE="$1"
else
    echo "用法: $0 [--today | YYYY-MM-DD]"
    exit 1
fi

# 计算星期
YEAR=${TARGET_DATE:0:4}
MONTH=${TARGET_DATE:5:2}
DAY=${TARGET_DATE:8:2}
WEEKDAY_NUM=$(date -j -f "%Y-%m-%d" "$YEAR-$MONTH-$DAY" '+%u' 2>/dev/null || echo "1")
WEEKDAY=${WEEKDAY_CN[$((WEEKDAY_NUM - 1))]}

# 输出文件名
FILENAME="卫心研科技每日情报|${YEAR}年${MONTH}月${DAY}日（${WEEKDAY}）.md"
ARTICLE_PATH="$ARTICLES_DIR/$FILENAME"

echo "============================================================"
echo " 卫心研科技每日情报 - 文章生成"
echo " 目标日期: $YEAR年$MONTH月$DAY日 ($WEEKDAY)"
echo " 输出文件: $FILENAME"
echo "============================================================"

# ---------- 确保目录结构 ----------
mkdir -p "$ARTICLES_DIR"
mkdir -p "$MEMORY_DIR"

# ---------- 追踪文件初始化 ----------
if [[ ! -f "$TRACKER_FILE" ]]; then
    echo '{"articles":[]}' > "$TRACKER_FILE"
fi

# ---------- 调用 Claude Code 执行完整流程 ----------
echo ""
echo "正在调用 Claude Code 执行信息采集与文章生成..."
echo ""

cd "$SCRIPT_DIR"

# 通过 Claude Code CLI 执行文章生成任务
# 使用 claude -p 参数传递详细指令
claude -p "你是卫心研科技每日情报的主编。请严格按照以下步骤执行：

## 任务：生成 $YEAR年$MONTH月$DAY日（$WEEKDAY）的AI每日情报文章

## 步骤

### 第一步：信息采集（使用 WebSearch 和 WebFetch 工具）
从以下来源收集最新AI资讯：
1. 大模型动态：搜索最新的AI大模型发布消息（如 OpenAI, Google, Anthropic, Meta, 智谱, 通义等）
2. Agent架构：搜索最新的AI Agent相关论文和研究
3. 开源生态：搜索HuggingFace和GitHub上的热门AI开源项目
4. AI工具与技巧：搜索最新的AI工具和使用技巧
5. 学术研究：搜索arXiv上值得关注的AI论文

要求：
- 每条资讯需要有：标题、核心内容、来源链接
- 尽量找到多角度的信息
- 确保信息来源可靠
- 时间范围：最近7天内的资讯

### 第二步：文章格式化
按照以下格式规范生成文章：

标题格式：卫心研科技每日情报 | $YEAR年$MONTH月$DAY日（$WEEKDAY）

板块结构：
1. 编者按
2. 前沿模型动态（3-5个）
3. Agent架构与范式（3-6篇）
4. 开源生态（3-5个）
5. AI工具与技巧（3-4个）
6. 值得深读的研究（4-6篇）
7. 附录：信息源列表

每个条目格式：
- 核心信息
- 技术细节
- 💡 对你的价值
- 🔗 来源链接

### 第三步：内容审核
检查以下内容：
- 错别字和语法错误
- 排版格式是否统一
- 是否有敏感信息
- 内容是否合规
- 信息是否准确
- 是否与之前文章重复

### 第四步：保存文章
将最终文章保存到 $ARTICLES_DIR/ 目录，文件名为：$FILENAME

注意：
- 如果某些板块资讯不足，可以灵活调整
- 文章总字数视资讯量而定
- 确保所有链接可访问
- 使用简体中文撰写"

# ---------- 生成封面 HTML ----------
echo ""
echo "正在生成封面 HTML..."
echo ""

COVER_FILENAME="卫心研科技每日情报|${YEAR}年${MONTH}月${DAY}日（${WEEKDAY}）.html"
COVER_PATH="$ARTICLES_DIR/$COVER_FILENAME"

python3 "$SCRIPT_DIR/generate_cover_html.py" "$YEAR" "$MONTH" "$DAY" "$WEEKDAY"
if [[ $? -eq 0 ]]; then
    echo "封面 HTML 生成成功：$COVER_PATH"
    echo "提示：用浏览器打开后，截图保存即可用作公众号封面"
else
    echo "警告：封面 HTML 生成失败"
fi

echo ""
echo "============================================================"
echo " 今日内容生成完成！"
echo " 文章: $ARTICLE_PATH"
echo " 封面HTML: $COVER_PATH"
echo "============================================================"
