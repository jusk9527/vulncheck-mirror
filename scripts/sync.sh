#!/usr/bin/env bash
# 下载 VulnCheck backup zip + sha256 校验，输出到 dist/
set -euo pipefail

INDEXES="${INDEXES:-vulncheck-kev,nist-nvd2,mitre-cvelist-v5,initial-access-community,cnnvd}"

mkdir -p dist
rm -f dist/*.tmp dist/.*.tmp
echo "[]" > dist/manifest.json

for index in ${INDEXES//,/ }; do
  echo "=== $index ==="
  response=$(curl -sS -w '\n%{http_code}' --max-time 30 \
    -H "Authorization: Bearer ${VULNCHECK_TOKEN}" \
    "https://api.vulncheck.com/v3/backup/${index}")

  status=${response##*$'\n'}
  meta=${response%$'\n'*}
  case "$index:$status" in
    cnnvd:402|cnnvd:403|cnnvd:404)
      echo "::warning::cnnvd 备份不可用 (HTTP $status)，跳过" >&2
      continue ;;
    *:2??) ;;
    *) echo "$index: HTTP $status" >&2; exit 1 ;;
  esac

  url=$(jq -r '.data[0].url' <<<"$meta")
  sha=$(jq -r '.data[0].sha256' <<<"$meta")
  date_added=$(jq -r '.data[0].date_added' <<<"$meta")

  if [ -z "$url" ] || [ "$url" = "null" ]; then
    echo "!! $index: 无可用 backup，跳过" >&2
    continue
  fi

  # 签名 URL 有效期短，立即下载；统一命名保证固定下载地址
  curl -fL --retry 5 --retry-delay 3 --connect-timeout 20 \
    -o "dist/${index}.zip" "$url"

  # sha256 校验（CI 环境没有 CPU 限制）
  echo "${sha}  dist/${index}.zip" | sha256sum -c -

  size=$(stat -c%s "dist/${index}.zip")

  # 注意：ts 是字符串，必须用 --arg 而不是 --argjson
  jq --arg i "$index" --arg s "$sha" --arg d "$date_added" \
    --argjson sz "$size" --arg ts "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
    '. += [{"index":$i,"sha256":$s,"date_added":$d,"filename":("\($i).zip"),"size":$sz,"synced_at":$ts}]' \
    dist/manifest.json > dist/.manifest.tmp
  mv dist/.manifest.tmp dist/manifest.json

  echo "OK: ${index}.zip (${size} bytes)"
done

echo "--- dist 内容 ---"
ls -lh dist/
