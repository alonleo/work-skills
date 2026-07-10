#!/bin/bash
# 验证远程 Maven 依赖是否可用
# 用法: ./verify-dependency.sh <group> <artifact> <version> [repository]
# 示例: ./verify-dependency.sh com.hihonor.mcs ads-lite 1.0.40.300

GROUP="$1"
ARTIFACT="$2"
VERSION="$3"
REPO="${4:-https://developer.hihonor.com/repo}"

if [ -z "$GROUP" ] || [ -z "$ARTIFACT" ] || [ -z "$VERSION" ]; then
    echo "用法: $0 <group> <artifact> <version> [repository]"
    echo "示例: $0 com.hihonor.mcs ads-lite 1.0.40.300"
    exit 1
fi

POM_PATH="${GROUP//.//}/${ARTIFACT}/${VERSION}/${ARTIFACT}-${VERSION}.pom"
URL="${REPO}/${POM_PATH}"

HTTP_CODE=$(curl -sL -o /dev/null -w "%{http_code}" "$URL")
if [ "$HTTP_CODE" = "200" ]; then
    echo "✅ 可用 (200): $URL"
    exit 0
else
    echo "❌ 不可用 ($HTTP_CODE): $URL"
    exit 1
fi
