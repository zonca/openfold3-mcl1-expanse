#!/bin/bash
# One-time setup of the OpenFold3 environment on SDSC Expanse
#  - creates a micromamba env with python 3.13
#  - installs torch cu126 + openfold3 (native kernels only - NO cuEquivariance /
#    deepspeed extras, which do not support V100 sm_70)
#  - fetches the model parameters matching the installed openfold3 release
#    into OPENFOLD_CACHE (via setup_openfold)
#
# Run this on a LOGIN NODE (long install) or adapt into a batch job.
set -euo pipefail

BASE=/expanse/lustre/scratch/ACCOUNT_PLACEHOLDER/temp_project/openfold3_mcl1
ENV=$BASE/env
export OPENFOLD_CACHE="$BASE/checkpoints"

mkdir -p "$BASE"/{data,config,scripts,outputs,logs,checkpoints}

echo "=== create env ==="
micromamba create -p "$ENV" -c conda-forge python=3.13 pip -y

echo "=== install torch cu126 ==="
micromamba run -p "$ENV" pip install --upgrade pip
micromamba run -p "$ENV" pip install --index-url https://download.pytorch.org/whl/cu126 torch

echo "=== install openfold3 (native kernels) ==="
micromamba run -p "$ENV" pip install openfold3

echo "=== verify ==="
micromamba run -p "$ENV" python - <<'PY'
import openfold3
import torch
print("openfold3 OK; torch", torch.__version__, "cuda", torch.version.cuda)
PY

echo "=== download model parameters (matching the installed release) ==="
mkdir -p "$OPENFOLD_CACHE"
echo "$OPENFOLD_CACHE" > "$OPENFOLD_CACHE/ckpt_root"
# setup_openfold fetches the parameter set matching the installed release
# (OpenBind-0, of3-ob-2025-06-30-174k.pt, for openfold3 >= 0.5.0). It
# downloads into its own default cache (~/.openfold3) and does not follow
# OPENFOLD_CACHE, so the checkpoint is moved into the cache afterwards.
# Do NOT hardcode an older checkpoint (e.g. of3-p2-155k.pt): each parameter
# set is only loadable by a specific range of openfold3 releases
# (of3-p2-155k.pt fails to load on 0.5.1 with a state-dict mismatch).
micromamba run -p "$ENV" setup_openfold --non-interactive
shopt -s nullglob
ckpts=("$HOME"/.openfold3/*.pt)
if [ ${#ckpts[@]} -eq 0 ]; then
  echo "ERROR: setup_openfold left no checkpoint in ~/.openfold3" >&2
  exit 1
fi
mv "${ckpts[@]}" "$OPENFOLD_CACHE/"
ls -la "$OPENFOLD_CACHE"/*.pt

echo "=== setup complete ==="
