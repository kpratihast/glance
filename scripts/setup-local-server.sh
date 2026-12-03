#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
export UV_CACHE_DIR="$PWD/.local-server/uv-cache"
export UV_PYTHON_INSTALL_DIR="$PWD/.local-server/python"
mkdir -p .local-server
if [[ ! -x .local-server/venv/bin/python ]]; then
    uv venv --python 3.12 .local-server/venv
fi
uv pip install --python .local-server/venv/bin/python \
    'https://github.com/vllm-project/vllm/releases/download/v0.31.0/vllm-0.31.0%2Bcpu-cp312-cp312-macosx_11_0_arm64.whl' \
    'https://github.com/vllm-project/vllm-metal/releases/download/v0.31.0/vllm_metal-0.31.0-cp312-cp312-macosx_15_0_arm64.whl'
export HF_HOME="$PWD/.local-server/huggingface"
export HF_HUB_CACHE="$PWD/.local-server/huggingface/hub"
export HF_HUB_DISABLE_TELEMETRY=1
export HF_HUB_DISABLE_IMPLICIT_TOKEN=1
.local-server/venv/bin/hf download mlx-community/Qwen3-VL-4B-Instruct-4bit \
    --revision 2fd8dacbdb8f1e54b8c005f081ec5bf79c56376b
print 'Installed local runtime and vision checkpoint. Start it with scripts/start-local-server.sh.'
