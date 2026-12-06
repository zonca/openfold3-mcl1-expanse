# OpenFold3 MCL1 protein–ligand ensemble on SDSC Expanse

Run a **Cybershuttle-runnable OpenFold3** use case on a single SDSC Expanse GPU
node: the official **MCL1 protein–ligand example**, generating an ensemble of
independent predictions across different seeds and diffusion samples.

This is a companion repo to
[proteinfold-on-expanse](https://github.com/zonca/proteinfold-on-expanse)
(AlphaFold3 via nf-core) — this one runs **OpenFold3** (open model, Apache-2.0)
semi-directly, without Nextflow, using Slurm + a micromamba env.

## Data availability

- **Hugging Face dataset** (20 predicted structures + confidences + metrics):
  [hf.co/datasets/zonca/openfold3-mcl1-expanse](https://huggingface.co/datasets/zonca/openfold3-mcl1-expanse)
- **Zenodo archive** (predictions tarballs + metrics + script):
  [doi:10.5281/zenodo.21926058](https://doi.org/10.5281/zenodo.21926058)
  (concept DOI, always the latest version; v1.1 has the corrected analysis,
  v1.0 [doi:10.5281/zenodo.21926059](https://doi.org/10.5281/zenodo.21926059)
  keeps the original files for provenance)
- **Results/Analysis**: `analysis/RESULTS.md`, `analysis/mcl1_ensemble_metrics.csv`,
  `analysis/analyze_ensemble.py`

## Why OpenFold3 / why one V100

- OpenFold3 is a fully open, bitwise-oriented reproduction of AlphaFold3
  (AlQuraishi lab / OpenFold consortium), Apache-2.0 licensed — no gated
  weights download.
- Expanse GPU node = 4× NVIDIA V100 32 GB (sm_70). OpenFold3 needs ≥ CUDA 12.1
  and ≥ 32 GB GPU memory, so each V100 is exactly at the memory floor. We
  validate on 1 V100 first, then scale to 4 GPUs as independent workers.
- Scientific goal: with enough independent predictions (different seeds), does
  the model's own confidence ranking identify consistent/good ligand poses?

## What this repo provides

| File | Purpose |
|------|---------|
| `scripts/setup_openfold3_env.sh` | One-time env install (micromamba + torch cu126 + openfold3) and model-param download |
| `scripts/run_mcl1_smoke_repro.slurm` | Smoke-test reproduction job (2026-12-05, openfold3 0.5.1 + OpenBind-0) |
| `scripts/run_miniset.slurm` | Pre-registered mini-benchmark job (2026-12-06, MSA-free per amendment 2) |
| `env_freeze_2026-12-05.txt` | pip freeze of the validated reproduction environment |
| `analysis/analyze_miniset.py` | Mini-benchmark analysis: evaluates the pre-registered criteria |
| `analysis/miniset_preregistration.md` | The pre-registration with both dated amendments |
| `analysis/miniset_metrics.csv` | Per-prediction mini-benchmark table (3 targets x 5 samples) |
| `analysis/verify_results.py` | Independent verification: biotite superposition, Hungarian ligand RMSD, Kabsch rotation recovery |
| `analysis/joblogs/` | Slurm logs of the successful runs and the four instructive failed attempts |
| `scripts/run_mcl1_1gpu.slurm` | Slurm job: MCL1 ensemble on 1× V100 |
| `config/mcl1_smoke.yml` | Minimal 1-seed smoke-test runner |
| `config/mcl1_runner_1gpu.yml` | 4-seed ensemble runner (1 GPU) |
| `config/mcl1_runner_4gpu.yml` | Same runner but `devices: 4` for a full GPU node |
| `data/query_mcl1.json` | Official OpenFold3 MCL1 input (protein chains A–D + ATP ligands + SMILES ligand) |

Replace `ACCOUNT_PLACEHOLDER` with your Expanse charge account.

## Step-by-step

### 1. Create paths

```bash
export ACCOUNT=abc123   # <-- your Expanse account
mkdir -p /expanse/lustre/scratch/$USER/temp_project/openfold3_mcl1
```

Clone this repo there (or copy the files).

### 2. Set up the environment (login node, one-time)

```bash
cd /expanse/lustre/scratch/$USER/temp_project/openfold3_mcl1
bash scripts/setup_openfold3_env.sh
```

This:
- creates a micromamba env (`python 3.13`),
- installs `torch` CUDA 12.6 wheels (works on V100 sm_70) and `openfold3`,
- fetches the model parameters **matching the installed openfold3 release**
  (`setup_openfold --non-interactive`; OpenBind-0 `of3-ob-2025-06-30-174k.pt`
  for openfold3 >= 0.5.0) into `$OPENFOLD_CACHE`.

> **V100 compatibility**: install **plain `openfold3`** (native PyTorch kernels).
> Do NOT install `openfold3[cuequivariance]` or `openfold3[deepspeed]` —
> those kernels are not supported on V100 (sm_70).

### 3. (Optional) Smoke test on the debug queue

Quickest possible GPU validation (1 seed, 1 sample, MSA-free, 30-min debug window):

```bash
sbatch scripts/run_mcl1_smoke.slurm
squeue -u $USER
```

Expected: 5 structures under `outputs_smoke/mcl1/seed_42/` in ~3–4 min
(measured 195.9 s for 5 samples, MSA-free, on a V100).

### 4. Run the ensemble on 1 GPU

```bash
sbatch scripts/run_mcl1_1gpu.slurm
tail -f logs/run_*.out
```

The runner uses `experiment_settings.seeds: [42, 1337, 2024, 2026]` × 5
diffusion samples = **20 predictions** (1 GPU, MSA-free). Set
`MSA_SERVER=true` when submitting to use ColabFold-server MSAs (requires
outbound access to the ColabFold server; not available from all compute nodes).

### 5. Analyze

Output per seed under `outputs/<query>/seed_<n>/`:
`<query>_seed_<n>_sample_<k>_model.pdb` + `*_confidences.json` +
`*_confidences_aggregated.json` (avg_plddt, ptm, iptm, bespoke_iptm,
sample_ranking_score, has_clash) + `timing.json`.

To rank the ensemble by confidence and compare ligand-pose consistency
(5FDR / MCL1), collect `sample_ranking_score` and `bespoke_iptm` across all
seeds/samples and cluster RMSD of the ligand between the top-ranked
predictions.

## Scaling to a full GPU node (4 V100s)

Use `config/mcl1_runner_4gpu.yml` (`pl_trainer_args: {devices: 4}`) in a job
that requests `--gpus=4` and ~90 GB RAM; the 4 GPUs act as independent
inference workers on the batch of query/seed combinations.

## Reproduction with the current release (2026-12-05)

After the Expanse scratch purge forced a from-scratch re-provisioning, the
smoke test was re-run on the same hardware with the current release instead
of the August versions:

| | August 2026 (original) | 2026-12-05 (reproduction) |
|---|---|---|
| openfold3 | 0.4.5 | 0.5.1 |
| parameters | of3-p2-155k.pt (preview2) | of3-ob-2025-06-30-174k.pt (OpenBind-0) |
| runtime, 5 samples MSA-free | 195.9 s | 207.4 s (+5.9%) |
| MSA-free avg_plddt | about 47 | 55.7 to 63.0 |
| Slurm job | 53383743 (gpu-shared) | 56265204 (gpu-debug) |

5 of 5 structures, 0 failed queries. The environment is frozen in
`env_freeze_2026-12-05.txt` (openfold3 pins none of its dependencies, so the
freeze is the reproducible artifact) and the job script is
`scripts/run_mcl1_smoke_repro.slurm`. The original run's numbers in
`analysis/RESULTS.md` refer to openfold3 0.4.5 with preview2 weights.

Recorded in the Cybershuttle AI4Science Foundry as benchmark record
`openfold3-expanse-v100-mcl1`, part of the pull request "Add OpenFold 3
(protein-ligand) with a validated recipe, benchmark record and Expanse V100
resource profile".

## Mini-benchmark (2026-12-06)

A second, pre-registered run on three further targets (ubiquitin vs 1UBQ,
T4 lysozyme + toluene vs 7L39, single-chain MCL1 vs 5FDR), 15 predictions
in 11 min on one V100, MSA-free after the ColabFold server proved
unreachable from Expanse (both pre-registration amendments committed
before the run). Outcome, reported as declared: 3 of 5 criteria pass;
MSA-free mode folds ubiquitin well (lDDT 0.81) but fails its accuracy
criteria on lysozyme and MCL1, while the same MCL1 protein reaches
per-chain lDDT 0.939 with real MSAs. Full details, the criteria
scorecard and the honest failure analysis are in `analysis/RESULTS.md`;
the results were independently verified with biotite and scipy
(`analysis/verify_results.py`, all checks pass).

## Notes / gotchas (learned the hard way)

- **No `module load cuda` on compute nodes**: the CUDA modules on Expanse are
  login-node-only and torch's cu126 wheels bundle their own CUDA runtime.
- **Model-param download is interactive by default**: it asks
  `(yes/no)` and aborts in batch. Use `setup_openfold --non-interactive`
  (as `setup_openfold3_env.sh` does); it resolves the parameter set for the
  installed release and downloads it to `~/.openfold3`, from where the setup
  script moves it into `$OPENFOLD_CACHE`.
- **Version/parameter pairing (verified 2026-12-05)**: each parameter set is
  only loadable by a specific range of openfold3 releases, and openfold3
  pins none of its dependencies. `of3-p2-155k.pt` (preview2, used by the
  August 2026 run on 0.4.5) fails to load on 0.5.1 with a state-dict
  mismatch; 0.4.5 itself crashes under `pytorch-lightning` 2.6.x. Pin the
  environment (see `env_freeze_2026-12-05.txt`) and let `setup_openfold`
  pick the parameters.
- **`OPENFOLD_CACHE`**: create a `ckpt_root` file pointing to the cache dir so
  `run_openfold` finds the parameters without prompting.
- **MSA-free gets a dummy MSA** (warns `Expected MSA file ... no MSA files
  found`); accuracy is lower than with real MSAs. Use `--use-msa-server=true`
  where outbound access exists for better quality.
- **Expanse Slurm**: request `--nodes=1`, `--ntasks-per-node=1`, and use
  `--gpus=N` (not `--gres=gpu:N`).

## Cost estimate (1 GPU, MSA-free)

| Phase | Time |
|-------|------|
| Env setup (one-time) | ~10–20 min |
| Model params download (one-time) | ~2 min at ~20 MB/s |
| Smoke test (1 seed, 5 samples) | ~3–4 min |
| Ensemble (4 seeds × 5 samples = 20 preds) | ~15–30 min on 1 V100 |
| Queue wait `gpu-shared` | ~1–2 h avg |

## License

Scripts/configs: MIT. OpenFold3 model is Apache-2.0 (weights included in the
open checkpoints); cite OpenFold3 and AlphaFold3 if you use it in
research, see the References section below for the exact citations.

## References

If you use this work in research, cite OpenFold3 as software (the citation
requested upstream) and also cite AlphaFold 3, as the upstream project
requests:

- The OpenFold3 Team. OpenFold3-preview. Zenodo.
  `doi 10.5281/zenodo.19001000` (software citation;
  https://github.com/aqlaboratory/openfold-3)
- Abramson et al. Accurate structure prediction of biomolecular
  interactions with AlphaFold 3. Nature 630, 493-500 (2024).
  `doi 10.1038/s41586-024-07487-w`
- OpenFold3-preview2 technical description:
  https://portal.openfold.omsf.io/reports/of3p2_technical_report.pdf
- OpenBind-0 (the default parameters since openfold3 0.5.0), announcement:
  https://openbind.uk/news/blog-openbind-0-advancing-open-molecular-structure-prediction/
- Ahdritz et al. OpenFold: retraining AlphaFold2 yields new insights into
  its learning mechanisms and capacity for generalization. Nature Methods
  21, 1514-1524 (2024). `doi 10.1038/s41592-024-02272-z` (the published
  CAMEO lDDT-C-alpha evaluation used as the metric-family comparison)
- Documentation: https://openfold-3.readthedocs.io/en/latest/
  (installation, inference, parameters reference)
- Official examples: the open example inputs at
  https://github.com/aqlaboratory/openfold-3/tree/main/examples/example_inference_inputs
  (the HuggingFace model repository carrying the same examples requires
  access approval)
