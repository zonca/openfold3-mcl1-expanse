#!/bin/bash
#SBATCH --job-name=of3_mcl1
#SBATCH --output=/expanse/lustre/scratch/ACCOUNT_PLACEHOLDER/temp_project/openfold3_mcl1/logs/run_%j.out
#SBATCH --error=/expanse/lustre/scratch/ACCOUNT_PLACEHOLDER/temp_project/openfold3_mcl1/logs/run_%j.err
#SBATCH --partition=gpu-shared
#SBATCH --account=ACCOUNT_PLACEHOLDER
#SBATCH --qos=gpu-shared-normal
#SBATCH --nodes=1
#SBATCH --ntasks-per-node=1
#SBATCH --cpus-per-task=10
#SBATCH --gpus=1
#SBATCH --mem=64G
#SBATCH --time=04:00:00

# OpenFold3 MCL1 protein–ligand ensemble on 1 Expanse V100 32GB.
# Repo: https://github.com/zonca/openfold3-mcl1-expanse
set -euo pipefail

BASE=/expanse/lustre/scratch/ACCOUNT_PLACEHOLDER/temp_project/openfold3_mcl1
ENV=$BASE/env
export OPENFOLD_CACHE="$BASE/checkpoints"
export HF_HOME="$BASE/checkpoints/hf"

# NOTE: no `module load cuda` needed - torch cu126 wheels bundle the CUDA runtime,
# and the cuda modules are login-node only.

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

# MSA mode: use --use-msa-server=true for ColabFold-server MSAs (better accuracy,
# requires outbound access to the ColabFold server), or false for MSA-free.
MSA_SERVER="${MSA_SERVER:-false}"

echo "=== MCL1 inference (1 GPU), msa_server=$MSA_SERVER ==="
run_openfold predict \
  --query-json "$BASE/data/query_mcl1.json" \
  --output-dir "$BASE/outputs" \
  --runner-yaml "$BASE/config/mcl1_runner_1gpu.yml" \
  --use-msa-server=$MSA_SERVER

echo "=== DONE ==="
ls -lt "$BASE/outputs" | head
