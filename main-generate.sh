#!/bin/bash
# ============================================================
# 卫心研科技每日情报 - SubAgent 并行流水线
# 功能：并行采集 → 整合编排 → 预处理检查 → LLM审核(含重试) → 封面生成
# 用法：./main-generate.sh [--today | YYYY-MM-DD]
# ============================================================

set -euo pipefail

export LC_ALL=en_US.UTF-8
export LANG=en_US.UTF-8
SCRIPT_DIR="/Users/luobinger/Projects/02-微信公众号"
ARTICLES_DIR="${SCRIPT_DIR}/articles"
MEMORY_DIR="${SCRIPT_DIR}/memory"
TRACKER_FILE="${MEMORY_DIR}/.article-tracker.json"
TMP_DIR="${ARTICLES_DIR}/tmp"
LOGS_DIR="${SCRIPT_DIR}/logs"

CLAUDE_BIN=$(command -v claude)
if [[ -z "$CLAUDE_BIN" ]]; then
    echo "错误：找不到 claude 命令，请确保 Claude Code CLI 已安装"
    exit 1
fi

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

YEAR=$(echo "$TARGET_DATE" | cut -d'-' -f1)
MONTH=$(echo "$TARGET_DATE" | cut -d'-' -f2)
DAY=$(echo "$TARGET_DATE" | cut -d'-' -f3)
WEEKDAY_NUM=$(date -j -f "%Y-%m-%d" "${YEAR}-${MONTH}-${DAY}" '+%u' 2>/dev/null || echo "1")
WEEKDAY="${WEEKDAY_CN[$((WEEKDAY_NUM - 1))]}"

FILENAME="卫心研科技每日情报|${YEAR}年${MONTH}月${DAY}日（${WEEKDAY}）.md"
ARTICLE_PATH="${ARTICLES_DIR}/${FILENAME}"
COVER_FILENAME="卫心研科技每日情报|${YEAR}年${MONTH}月${DAY}日（${WEEKDAY}）.html"
COVER_PATH="${ARTICLES_DIR}/${COVER_FILENAME}"

# 临时文件前缀
DATE_TAG="${YEAR}${MONTH}${DAY}"

echo "============================================================"
echo " 卫心研科技每日情报 - SubAgent 流水线"
echo " 目标日期: ${YEAR}年${MONTH}月${DAY}日 (${WEEKDAY})"
echo " 输出文件: ${FILENAME}"
echo " 日志: ${LOGS_DIR}/cron-${TARGET_DATE}.log"
echo "============================================================"

# ---------- 目录初始化 ----------
mkdir -p "$ARTICLES_DIR" "$MEMORY_DIR" "$TMP_DIR" "$LOGS_DIR"

if [[ ! -f "$TRACKER_FILE" ]]; then
    echo '{"articles":[]}' > "$TRACKER_FILE"
fi

cd "$SCRIPT_DIR"

# ============================================================
# Phase 1: 并行资讯采集 (5个子Agent, Haiku模型, 背景执行)
# ============================================================
echo ""
echo "Phase 1: 并行资讯采集 (5个子Agent)..."

collect() {
    local section_name="$1"
    local label="$2"
    local outfile="$3"
    local prompt
    prompt="你是卫心研科技每日情报的AI资讯采集专员。通过WebSearch收集以下领域最新资讯。

## 采集领域
${section_name}

## 要求
- 每条包含:标题(含日期)、发布方、核心内容、技术细节、💡价值、🔗链接
- 来源可靠，优先最近7天(${TARGET_DATE}前7天)，至少3条最多6条
- 去重，同一事件只保留最详实的一条

## 输出格式
必须是纯JSON，不含markdown包装：
{\"items\":[{\"title\":\"...\",\"publisher\":\"...\",\"summary\":\"...\",\"details\":\"...\",\"value\":\"...\",\"link\":\"...\"}]}"

    $CLAUDE_BIN -p "$prompt" \
        --model haiku \
        --dangerously-skip-permissions \
        --max-turns 12 \
        --output-format text \
        2>"${TMP_DIR}/${label}.err" \
        > "$outfile"
}

# 5个并行采集器
collect "前沿模型动态：大模型发布（OpenAI, Google, Anthropic, Meta, 智谱, 通义, MiniMax, DeepSeek等）" \
    "collector-models" "${TMP_DIR}/news-models-${DATE_TAG}.json" &

collect "Agent架构与范式：AI Agent论文、框架、工具（OpenAI Agents SDK, LangChain, Microsoft Agent, Anthropic等）" \
    "collector-agents" "${TMP_DIR}/news-agents-${DATE_TAG}.json" &

collect "开源生态：HuggingFace热门模型、GitHub trending AI项目、重要开源发布" \
    "collector-oss" "${TMP_DIR}/news-oss-${DATE_TAG}.json" &

collect "AI工具与技巧：AI开发工具发布、使用技巧、最佳实践、效率提升" \
    "collector-tools" "${TMP_DIR}/news-tools-${DATE_TAG}.json" &

collect "值得深读的研究：arXiv上AI/ML论文、ICML/CVPR/NeurIPS接收论文、前沿研究方向" \
    "collector-research" "${TMP_DIR}/news-research-${DATE_TAG}.json" &

# 等待所有采集器完成
COLLECTOR_FAILURES=0
for job in $(jobs -p); do
    wait "$job" || COLLECTOR_FAILURES=$((COLLECTOR_FAILURES + 1))
done

if [[ $COLLECTOR_FAILURES -gt 0 ]]; then
    echo "  警告: ${COLLECTOR_FAILURES}/5 个采集器出现异常"
fi
echo "  采集完成，结果文件:"
for f in "${TMP_DIR}"/news-*-${DATE_TAG}.json; do
    if [[ -s "$f" ]]; then
        echo "    ✓ $(basename "$f") ($(wc -c < "$f") bytes)"
    else
        echo "    ✗ $(basename "$f") (空或失败)"
    fi
done

# ============================================================
# Phase 2: 整合编排 (1个子Agent, Sonnet模型)
# ============================================================
echo ""
echo "Phase 2: 文章整合编排..."

# 安全读取采集器输出，失败时使用空数据
read_collector_output() {
    local file="$1"
    if [[ -s "$file" ]]; then
        jq -c '.' "$file" 2>/dev/null || echo '{"items":[]}'
    else
        echo '{"items":[]}'
    fi
}

MODELS_DATA=$(read_collector_output "${TMP_DIR}/news-models-${DATE_TAG}.json")
AGENTS_DATA=$(read_collector_output "${TMP_DIR}/news-agents-${DATE_TAG}.json")
OSS_DATA=$(read_collector_output "${TMP_DIR}/news-oss-${DATE_TAG}.json")
TOOLS_DATA=$(read_collector_output "${TMP_DIR}/news-tools-${DATE_TAG}.json")
RESEARCH_DATA=$(read_collector_output "${TMP_DIR}/news-research-${DATE_TAG}.json")

# 构建聚合器输入JSON
AGGREGATOR_INPUT=$(jq -n \
    --arg models "$MODELS_DATA" \
    --arg agents "$AGENTS_DATA" \
    --arg oss "$OSS_DATA" \
    --arg tools "$TOOLS_DATA" \
    --arg research "$RESEARCH_DATA" \
    '{
        models: ($models | fromjson? // {"items":[]}),
        agents: ($agents | fromjson? // {"items":[]}),
        oss: ($oss | fromjson? // {"items":[]}),
        tools: ($tools | fromjson? // {"items":[]}),
        research: ($research | fromjson? // {"items":[]})
    }')

$CLAUDE_BIN -p "$(cat <<PROMPT
你是卫心研科技每日情报的排版编辑。根据以下采集的AI资讯数据，生成一篇完整的Markdown格式公众号文章。

## 日期
${YEAR}年${MONTH}月${DAY}日（${WEEKDAY}）

## 采集数据（JSON格式）
${AGGREGATOR_INPUT}

## 文章结构
标题：卫心研科技每日情报 | ${YEAR}年${MONTH}月${DAY}日（${WEEKDAY}）

1. **编者按**：日期 + 涵盖来源列表 + 约8000字 + 建议收藏
2. **前沿模型动态**：3-5个模型，含发布方、参数、核心理念、技术细节、💡、🔗
3. **Agent架构与范式**：3-6篇，含研究背景、核心方法、对比、💡、🔗
4. **开源生态**：3-5个项目，含功能、技术亮点、💡、🔗
5. **AI工具与技巧**：3-4个，含核心观点、操作细节、💡、🔗
6. **值得深读的研究**：4-6篇论文，含研究方法、核心发现、💡、🔗
7. **附录**：信息源列表（表格）+ 免责声明 + 反馈 + 下次更新时间

## 排版要求
- 简体中文，专业术语保留英文
- 每条：核心信息 → 技术细节/对比 → 💡价值 → 🔗链接
- 合理使用对比表格
- 注意去重：同一事件勿在不同板块重复
- 总字数约8000字
- 日期格式统一为 ${YEAR}年${MONTH}月${DAY}日

直接输出完整Markdown文章，不要额外说明。
PROMPT
)" \
    --model sonnet \
    --dangerously-skip-permissions \
    --max-turns 20 \
    > "$ARTICLE_PATH"

echo "  文章已生成: $(wc -c < "$ARTICLE_PATH") bytes"

# ============================================================
# Phase 3a: 预处理检查 (Shell层)
# ============================================================
echo ""
echo "Phase 3a: 预处理检查..."

PRE_VALID_PASS=true

# 1) 文件存在且非空
if [[ ! -s "$ARTICLE_PATH" ]]; then
    echo "  错误：文章文件为空"
    PRE_VALID_PASS=false
fi

# 2) UTF-8编码校验
if ! file "$ARTICLE_PATH" | grep -qi "utf-8\|text"; then
    echo "  警告：文件编码异常"
fi

# 3) 关键词覆盖检查
REQUIRED_TERMS=("💡" "🔗" "编者按" "前沿模型动态" "Agent" "开源" "值得深读")
MISSING_TERMS=()
for term in "${REQUIRED_TERMS[@]}"; do
    if ! grep -q "$term" "$ARTICLE_PATH"; then
        MISSING_TERMS+=("$term")
    fi
done

if [[ ${#MISSING_TERMS[@]} -gt 0 ]]; then
    echo "  警告：缺少关键要素: ${MISSING_TERMS[*]}"
fi

# 4) URL可达性检查
echo "  正在验证链接..."
DEAD_LINKS=()
while IFS= read -r url; do
    [[ -z "$url" ]] && continue
    http_code=$(curl -s -o /dev/null -w "%{http_code}" --max-time 5 --connect-timeout 3 "$url" 2>/dev/null || echo "000")
    if [[ "$http_code" == "000" || "$http_code" -ge 400 ]]; then
        DEAD_LINKS+=("${url} (HTTP ${http_code})")
    fi
done < <(grep -oP 'https?://[^\s\)\]>"]+' "$ARTICLE_PATH" 2>/dev/null | sort -u | head -20)

if [[ ${#DEAD_LINKS[@]} -gt 0 ]]; then
    echo "  链接异常 (${#DEAD_LINKS[@]}个):"
    for link in "${DEAD_LINKS[@]}"; do
        echo "    ✗ $link"
    done
else
    echo "   全部链接正常"
fi

# ============================================================
# Phase 3b: LLM内容审核 (含重试循环)
# ============================================================
echo ""
echo "Phase 3b: LLM内容审核..."

REVIEW_PASS=false
RETRY_COUNT=0
MAX_RETRIES=2

while [[ "$REVIEW_PASS" == "false" && "$RETRY_COUNT" -le "$MAX_RETRIES" ]]; do

    # 读取当前文章和之前文章(用于去重检查)
    ARTICLE_CONTENT=$(cat "$ARTICLE_PATH")
    PREV_FILES=()
    while IFS= read -r f; do
        PREV_FILES+=("$(cat "$f" 2>/dev/null || true)")
    done < <(ls -t "$ARTICLES_DIR"/*.md 2>/dev/null | grep -v "$FILENAME" | head -2)

    PREV_ARTICLE_1="${PREV_FILES[0]:-无}"
    PREV_ARTICLE_2="${PREV_FILES[1]:-无}"

    REVIEW_RESULT=$($CLAUDE_BIN -p "$(cat <<PROMPT
你是一名内容审核员。对以下文章逐项审核，输出纯JSON。

## 审核维度
1. **错别字检查**：中文错别字、语病、英文拼写、数字/单位
2. **排版检查**：标题格式、板块编号、表格、emoji、链接格式
3. **敏感信息**：未公开信息、不当言论、合规性
4. **信息准确性**：数据明显不合理（如日期年份错误、百分比超100%）
5. **重复性**：大段文字与之前文章完全重复

## 重要：判断标准
- 区分 **"必须修复"** 和 **"仅存疑"** 两类问题
- **仅存疑的问题（如"数据来源需要确认"、"Star数未核实"等核实性疑问"）不阻止通过**
- **必须修复的问题**：确凿的错别字、格式错误、敏感内容、确认的重复段落
- 如果仅剩存疑类问题，overall 标"通过"
- 不要复查上一轮已确认修复的问题

${RETRY_COUNT}/${MAX_RETRIES} 次审核
${RETRY_COUNT:+"注意：这是第${RETRY_COUNT}次审核"}

## 待审核文章
${ARTICLE_CONTENT:0:15000}

## 用于重复性检查的之前文章
--- 上一篇 ---
${PREV_ARTICLE_1:0:3000}
--- 上两篇 ---
${PREV_ARTICLE_2:0:3000}

## 输出格式
必须是纯JSON，不含markdown包装：
{"typos":[],"layout_issues":[],"sensitive_issues":[],"accuracy_issues":[],"duplicate_issues":[],"overall":"通过/需要修改","notes":"审核意见"}
无问题时数组保持为空。"存疑"级别的问题放入 notes 字段说明，不进数组
PROMPT
)" \
        --model haiku \
        --dangerously-skip-permissions \
        --max-turns 5 \
        --output-format text)

    # 解析审核结果（提取纯JSON，处理可能的markdown包装）
    extract_json() {
        local input="$1"
        if echo "$input" | jq '.' >/dev/null 2>&1; then
            echo "$input"
        elif echo "$input" | sed -n '/```/,/```/p' | grep -v '```' | jq '.' >/dev/null 2>&1; then
            echo "$input" | sed -n '/```/,/```/p' | grep -v '```'
        else
            echo '{"overall":"需要修改","notes":"无法解析审核结果"}'
        fi
    }
    REVIEW_JSON=$(extract_json "$REVIEW_RESULT")
    OVERALL=$(echo "$REVIEW_JSON" | jq -r '.overall // "需要修改"' 2>/dev/null || echo "需要修改")

    # 保存审核结果到文件用于调试
    echo "$REVIEW_RESULT" > "${TMP_DIR}/review-${DATE_TAG}.json"

    if [[ "$OVERALL" == "通过" ]]; then
        REVIEW_PASS=true
        echo "  审核通过 ✓"
    else
        echo "  审核发现问题 (第$((RETRY_COUNT + 1))次)"
        echo "  意见: $(echo "$REVIEW_JSON" | jq -r '.notes // "无"' 2>/dev/null || echo "无法解析")"
        RETRY_COUNT=$((RETRY_COUNT + 1))

        if [[ "$RETRY_COUNT" -le "$MAX_RETRIES" ]]; then
            echo "  正在修正 (第${RETRY_COUNT}次)..."
            ISSUES_JSON=$(echo "$REVIEW_JSON" | jq '{typos, layout_issues, sensitive_issues, accuracy_issues, duplicate_issues, notes}' 2>/dev/null || echo '{"notes":"无详细信息"}')

            $CLAUDE_BIN -p "$(cat <<PROMPT
修正以下文章中的问题，保持整体结构和风格不变，输出完整修正后文章。

## 需修正的问题
${ISSUES_JSON}

## 原始文章
$(cat "$ARTICLE_PATH")

## 要求
- 逐条修复问题
- 不要做其他改动
- 输出完整文章
PROMPT
)" \
                --model sonnet \
                --dangerously-skip-permissions \
                --max-turns 15 \
                > "$ARTICLE_PATH"
            echo "  修正完成"
        fi
    fi
done

if [[ "$REVIEW_PASS" == "false" ]]; then
    echo "  警告：已达最大重试次数，文章将标注为需复核"
    ARTICLE_STATUS="needs-review"
else
    ARTICLE_STATUS="published"
fi

# ============================================================
# Phase 4: 生成封面HTML
# ============================================================
echo ""
echo "Phase 4: 生成封面 HTML..."

if python3 "$SCRIPT_DIR/generate_cover_html.py" "$YEAR" "$MONTH" "$DAY" "$WEEKDAY"; then
    echo "  封面 HTML 生成成功: ${COVER_PATH}"
else
    echo "  警告：封面 HTML 生成失败"
fi

# ============================================================
# Phase 5: 更新追踪器
# ============================================================
echo ""
echo "Phase 5: 更新文章追踪器..."

# 提取关键词
TOPICS=$(grep '^### [0-9]' "$ARTICLE_PATH" 2>/dev/null | sed 's/^### [0-9]*\. *//' | head -10 | tr '\n' ',' | sed 's/,$//')
TOPICS_JSON=$(echo "$TOPICS" | jq -R 'split(",") | map(gsub("^\\s+|\\s+$";"")) | map(select(. != ""))' 2>/dev/null || echo '[]')

WORD_COUNT="~$(cat "$ARTICLE_PATH" | tr -cd '一-龥' | wc -c | tr -d ' ')字"

NEW_ENTRY=$(jq -n \
    --arg date "$TARGET_DATE" \
    --arg weekday "$WEEKDAY" \
    --arg filename "$FILENAME" \
    --argjson topics "$TOPICS_JSON" \
    --arg word_count "$WORD_COUNT" \
    --arg status "$ARTICLE_STATUS" \
    --arg cover_html "$COVER_FILENAME" \
    '{
        date: $date,
        weekday: $weekday,
        filename: $filename,
        topics: $topics,
        word_count: $word_count,
        status: $status,
        cover_html: $cover_html
    }')

UPDATED_TRACKER=$(jq --argjson entry "$NEW_ENTRY" '.articles += [$entry]' "$TRACKER_FILE" 2>/dev/null)
if [[ -n "$UPDATED_TRACKER" ]]; then
    echo "$UPDATED_TRACKER" > "$TRACKER_FILE"
    echo "  追踪器已更新"
fi

# ============================================================
echo ""
echo "============================================================"
echo " 流水线完成！"
echo " 状态: $ARTICLE_STATUS"
echo " ---------------------------------------------------------"
echo " 文章: ${ARTICLE_PATH}"
echo " 封面: ${COVER_PATH}"
echo " 采集数据: ${TMP_DIR}/news-*-${DATE_TAG}.json"
echo " 审核记录: ${TMP_DIR}/review-${DATE_TAG}.json"
echo " 日志: ${LOGS_DIR}/cron-${TARGET_DATE}.log"
echo "============================================================"
