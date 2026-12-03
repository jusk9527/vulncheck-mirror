#!/usr/bin/env bash
# 用 dist/ 内容更新 latest release（删旧建新，保持"只留最新"）
set -euo pipefail

TAG="latest"
TITLE="VulnCheck backup $(date -u +%Y-%m-%d)"
NOTES="自动同步于 $(date -u '+%Y-%m-%d %H:%M UTC')。

固定下载地址（永远指向最新版）:
- vulncheck-kev: $(printf 'https://github.com/%s/releases/latest/download/vulncheck-kev.zip' "$GITHUB_REPOSITORY")
- nist-nvd2: $(printf 'https://github.com/%s/releases/latest/download/nist-nvd2.zip' "$GITHUB_REPOSITORY")
- mitre-cvelist-v5: $(printf 'https://github.com/%s/releases/latest/download/mitre-cvelist-v5.zip' "$GITHUB_REPOSITORY")
- initial-access-community: $(printf 'https://github.com/%s/releases/latest/download/initial-access-community.zip' "$GITHUB_REPOSITORY")

完整性校验见 manifest.json（含每个文件的 sha256）。"

# 删旧 release（连 tag 一起），没有则忽略
gh release view "$TAG" >/dev/null 2>&1 && {
  echo "删除旧 release..."
  gh release delete "$TAG" --yes --cleanup-tag || gh release delete "$TAG" --yes || true
}

# 清理可能的临时文件，避免误上传
rm -f dist/*.tmp dist/.*.tmp

gh release create "$TAG" dist/* --title "$TITLE" --notes "$NOTES"
echo "--- 发布完成 ---"
gh release view "$TAG" --json assets --jq '.assets[] | "\(.name)  \(.size) bytes"'
