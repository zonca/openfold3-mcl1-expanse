#!/bin/bash
#SBATCH --job-name=of3_miniset
#SBATCH --output=/expanse/lustre/scratch/ACCOUNT_PLACEHOLDER/temp_project/openfold3_mcl1/logs/miniset_%j.out
#SBATCH --error=/expanse/lustre/scratch/ACCOUNT_PLACEHOLDER/temp_project/openfold3_mcl1/logs/miniset_%j.err
#SBATCH --partition=gpu-debug
#SBATCH --account=ACCOUNT_PLACEHOLDER
#SBATCH --qos=gpu-debug-normal
#SBATCH --nodes=1
#SBATCH --ntasks-per-node=1
#SBATCH --cpus-per-task=10
#SBATCH --gpus=1
#SBATCH --mem=64G
#SBATCH --time=00:25:00

# Mini-benchmark: ubiquitin (1UBQ), T4 lysozyme + toluene (7L39), single-chain
# MCL1 (5FDR protein). Success criteria pre-registered in
# analysis/miniset_preregistration.md (2026-12-05, before submission).
# Modern setup: openfold3 0.5.1 + OpenBind-0 (of3-ob-2025-06-30-174k.pt).
# MSA-free per pre-registration amendment 2 (ColabFold server unreachable).
set -euo pipefail

BASE=/expanse/lustre/scratch/ACCOUNT_PLACEHOLDER/temp_project/openfold3_mcl1
ENV=$BASE/env
export OPENFOLD_CACHE="$BASE/checkpoints"
export HF_HOME="$BASE/checkpoints/hf"

export PATH="$BASE/micromamba/bin:$PATH"
eval "$(micromamba shell hook --shell bash)"
micromamba activate "$ENV"

cd "$BASE"

echo "=== node/GPU check ==="
hostname
python - <<'PY'
import torch
print("torch", torch.__version__, "cuda", torch.version.cuda, "available", torch.cuda.is_available())
print("devices", torch.cuda.device_count(), "sm", torch.cuda.get_device_capability(0))
PY

echo "=== MINI-SET: 3 queries x 5 samples, MSA-free (amendment 2) ==="
run_openfold predict \
  --query-json "$BASE/data/miniset_queries.json" \
  --output-dir "$BASE/outputs_miniset" \
  --runner-yaml "$BASE/config/miniset_runner.yml" \
  --use-msa-server=false

echo "=== MINI-SET DONE ==="
ls -lt "$BASE/outputs_miniset" | head
