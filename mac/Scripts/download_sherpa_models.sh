#!/usr/bin/env bash
set -euo pipefail

MODEL_DIR="${1:-$HOME/Documents/Models/sherpa-tts}"
mkdir -p "$MODEL_DIR"
cd "$MODEL_DIR"

unset http_proxy https_proxy HTTP_PROXY HTTPS_PROXY ALL_PROXY all_proxy || true

download() {
  local base_url="$1"
  local output="$2"
  if [[ -e "$output" && -s "$output" ]]; then
    echo "✓ 已存在 $output"
    return 0
  fi
  local mirrors=(
    "$base_url"
    "https://ghfast.top/${base_url}"
    "https://gh-proxy.com/${base_url}"
  )
  for url in "${mirrors[@]}"; do
    echo "→ 下载 $output"
    echo "  $url"
    if curl --noproxy '*' --http1.1 -L --connect-timeout 30 --max-time 7200 --retry 3 -o "$output" "$url" && [[ -s "$output" ]]; then
      echo "✓ 完成 $output"
      return 0
    fi
    rm -f "$output"
  done
  echo "✗ 下载失败: $output" >&2
  return 1
}

extract_if_needed() {
  local archive="$1"
  local folder="$2"
  if [[ -d "$folder" ]]; then
    echo "✓ 已解压 $folder"
    return 0
  fi
  tar xf "$archive"
  rm -f "$archive"
}

download "https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/matcha-icefall-zh-baker.tar.bz2" matcha.tar.bz2
extract_if_needed matcha.tar.bz2 matcha-icefall-zh-baker

download "https://github.com/k2-fsa/sherpa-onnx/releases/download/vocoder-models/vocos-22khz-univ.onnx" vocos-22khz-univ.onnx

download "https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/vits-piper-zh_CN-huayan-medium.tar.bz2" piper.tar.bz2
extract_if_needed piper.tar.bz2 vits-piper-zh_CN-huayan-medium

download "https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/kokoro-multi-lang-v1_0.tar.bz2" kokoro.tar.bz2
extract_if_needed kokoro.tar.bz2 kokoro-multi-lang-v1_0

echo
echo "全部模型已就绪：$MODEL_DIR"
du -sh "$MODEL_DIR"/*
