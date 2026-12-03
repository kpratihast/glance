#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
if [[ ! -x .local-server/venv/bin/vllm ]]; then
    print -u2 'Run scripts/setup-local-server.sh first.'
    exit 1
fi
export HF_HOME="$PWD/.local-server/huggingface"
export HF_HUB_CACHE="$PWD/.local-server/huggingface/hub"
export HF_HUB_DISABLE_IMPLICIT_TOKEN=1
export HF_HUB_OFFLINE=1
export VLLM_CACHE_ROOT="$PWD/.local-server/vllm-cache"
export HF_HUB_DISABLE_TELEMETRY=1
export DO_NOT_TRACK=1
export VLLM_NO_USAGE_STATS=1
export TOKENIZERS_PARALLELISM=false
export VLLM_METAL_MULTIMODAL_MODE=multimodal-native
checkpoint="$HF_HUB_CACHE/models--mlx-community--Qwen3-VL-4B-Instruct-4bit/snapshots/2fd8dacbdb8f1e54b8c005f081ec5bf79c56376b"
if [[ ! -f "$checkpoint/config.json" ]]; then
    print -u2 'The pinned vision checkpoint is missing. Run scripts/setup-local-server.sh first.'
    exit 1
fi
exec .local-server/venv/bin/vllm serve "$checkpoint" \
    --served-model-name glance-vision \
    --host 127.0.0.1 --port 8001 \
    --max-model-len 8192 --max-num-seqs 1 \
    --gpu-memory-utilization 0.4 \
    --limit-mm-per-prompt '{"image":1}'
# vLLM 0.31 logs request bodies only with --enable-log-requests (default: off).
