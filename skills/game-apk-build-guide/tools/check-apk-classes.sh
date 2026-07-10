#!/bin/bash
# 检查 APK 中是否包含指定类
# 用法: ./check-apk-classes.sh <apk-path> <class-name-pattern>
# 示例: ./check-apk-classes.sh app-debug.apk "adsdk"

APK="$1"
PATTERN="$2"

if [ -z "$APK" ] || [ -z "$PATTERN" ]; then
    echo "用法: $0 <apk-path> <class-name-pattern>"
    echo "示例: $0 app-debug.apk adsdk"
    exit 1
fi

echo "🔍 检查 APK: $APK, 搜索模式: $PATTERN"
COUNT=0
for DEX in $(unzip -l "$APK" 2>/dev/null | grep '\.dex' | awk '{print $4}'); do
    C=$(unzip -p "$APK" "$DEX" 2>/dev/null | grep -a -c "$PATTERN" 2>/dev/null)
    if [ "$C" -gt 0 ]; then
        echo "   $DEX: 找到 $C 个匹配"
        COUNT=$((COUNT + C))
    fi
done

if [ "$COUNT" -gt 0 ]; then
    echo "✅ 共找到 $COUNT 个匹配"
    exit 0
else
    echo "❌ 未找到匹配"
    exit 1
fi
