#!/usr/bin/env bash
# 下载 VulnCheck backup zip + sha256 校验，输出到 dist/
set -euo pipefail

INDEXES="${INDEXES:-vulncheck-kev,nist-nvd2,mitre-cvelist-v5,initial-access-community}"

mkdir -p dist
echo "[]" > dist/manifest.json

for index in ${INDEXES//,/ }; do
  echo "=== $index ==="
  meta=$(curl -sf --max-time 30 \
    -H "Authorization: Bearer ${VULNCHECK_TOKEN}" \
    "https://api.vulncheck.com/v3/backup/${index}")

  url=$(jq -r '.data[0].url' <<<"$meta")
  sha=$(jq -r '.data[0].sha256' <<<"$meta")
  date_added=$(jq -r '.data[0].date_added' <<<"$meta")
  filename=$(jq -r '.data[0].filename' <<<"$meta")

  if [ -z "$url" ] || [ "$url" = "null" ]; then
    echo "!! $index: 无可用 backup，跳过" >&2
    continue
  fi

  # 签名 URL 有效期短，立即下载
  curl -fL --retry 5 --retry-delay 3 --connect-timeout 20 \
    -o "dist/${filename}" "$url"

  # sha256 校验（CI 环境没有 CPU 限制）
  echo "${sha}  dist/${filename}" | sha256sum -c -

  size=$(stat -c%s "dist/${filename}")
  jq --arg i "$index" --arg s "$sha" --arg d "$date_added" --arg f "$filename" \
    --argjson sz "$size" --argjson ts "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
    '. += [{"index":$i,"sha256":$s,"date_added":$d,"filename":$f,"size":$sz,"synced_at":$ts}]' \
    dist/manifest.json > dist/manifest.tmp && mv dist/manifest.tmp dist/manifest.json

  echo "OK: ${filename} (${size} bytes)"
done

echo "--- dist 内容 ---"
ls -lh dist/
