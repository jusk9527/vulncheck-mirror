#!/usr/bin/env bash
# 用 dist/ 内容更新 latest release（删旧建新，保持"只留最新"）
set -euo pipefail

TAG="latest"
TITLE="VulnCheck backup $(date -u +%Y-%m-%d)"
if ! jq -e 'length > 0' dist/manifest.json >/dev/null; then
  echo "没有可发布的备份，保留原 release" >&2
  exit 1
fi
links=$(jq -r --arg repo "$GITHUB_REPOSITORY" \
  '.[] | "- \(.index): https://github.com/\($repo)/releases/latest/download/\(.filename)"' dist/manifest.json)
NOTES="自动同步于 $(date -u '+%Y-%m-%d %H:%M UTC')。

固定下载地址（永远指向最新版）:
$links

完整性校验见 manifest.json（含每个文件的 sha256）。"

# 删旧 release（连 tag 一起），没有则忽略
gh release view "$TAG" >/dev/null 2>&1 && {
  echo "删除旧 release..."
  gh release delete "$TAG" --yes --cleanup-tag || gh release delete "$TAG" --yes || true
}

# 清理可能的临时文件，避免误上传
rm -f dist/*.tmp dist/.*.tmp

assets=(dist/manifest.json)
while IFS= read -r filename; do
  assets+=("dist/$filename")
done < <(jq -r '.[].filename' dist/manifest.json)
gh release create "$TAG" "${assets[@]}" --title "$TITLE" --notes "$NOTES"
echo "--- 发布完成 ---"
gh release view "$TAG" --json assets --jq '.assets[] | "\(.name)  \(.size) bytes"'
