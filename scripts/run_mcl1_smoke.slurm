#!/bin/bash
#SBATCH --job-name=of3_smoke
#SBATCH --output=/expanse/lustre/scratch/ACCOUNT_PLACEHOLDER/temp_project/openfold3_mcl1/logs/smoke_%j.out
#SBATCH --error=/expanse/lustre/scratch/ACCOUNT_PLACEHOLDER/temp_project/openfold3_mcl1/logs/smoke_%j.err
#SBATCH --partition=gpu-debug
#SBATCH --account=ACCOUNT_PLACEHOLDER
#SBATCH --qos=gpu-debug-normal
#SBATCH --nodes=1
#SBATCH --ntasks-per-node=1
#SBATCH --cpus-per-task=10
#SBATCH --gpus=1
#SBATCH --mem=64G
#SBATCH --time=00:30:00

# OpenFold3 MCL1 SMOKE TEST: verify V100 can run OpenFold3 inference (quickest).
set -euo pipefail

BASE=/expanse/lustre/scratch/ACCOUNT_PLACEHOLDER/temp_project/openfold3_mcl1
ENV=$BASE/env
export OPENFOLD_CACHE="$BASE/checkpoints"
export HF_HOME="$BASE/checkpoints/hf"

eval "$(micromamba shell hook --shell bash 2>/dev/null || source /expanse/lustre/scratch/ACCOUNT_PLACEHOLDER/micromamba/etc/profile.d/micromamba.sh)"
micromamba activate "$ENV"

cd "$BASE"

echo "=== node/GPU check ==="
hostname
python - <<'PY'
import torch
print("torch", torch.__version__, "cuda", torch.version.cuda, "available", torch.cuda.is_available())
print("devices", torch.cuda.device_count(), "sm", torch.cuda.get_device_capability(0))
PY

echo "=== SMOKE: MCL1 1 seed, MSA-free ==="
run_openfold predict \
  --query-json "$BASE/data/query_mcl1.json" \
  --output-dir "$BASE/outputs_smoke" \
  --runner-yaml "$BASE/config/mcl1_smoke.yml" \
  --use-msa-server=false

echo "=== SMOKE DONE ==="
ls -lt "$BASE/outputs_smoke" | head
