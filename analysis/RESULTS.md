# OpenFold3 MCL1 ensemble — results and analysis

Run: 1x V100 32GB (gpu-shared), OpenFold3 0.4.5, official MCL1 protein–ligand
example, real MSAs (ColabFold server), 4 seeds x 5 diffusion samples = **20 predictions**.
Total compute: 24 min 13 s on one V100.

## Key results

- All 20 predictions completed (exit 0), avg_plddt ~75–77 with real MSAs
  (vs ~47 MSA-free smoke test).
- `analyze_ensemble.py` superposes each complex onto the top-ranked prediction
  (protein Cα) and measures ligand RMSD (HETATM chains F/G/H = ATP, Z = small
  molecule inhibitor).

| metric (20 preds) | value |
|---|---|
| avg_plddt | 75.3–76.6 |
| ptm | 0.29–0.35 |
| iptm | 0.12–0.19 |
| sample_ranking_score | 0.156–0.226 |
| protein Cα RMSD to reference | mean 31 Å (large; the 4 identical MCL1 copies re-arrange/permute between samples) |
| ligand RMSD to reference | median 17 Å, range 0–34 Å |
| corr(sample_ranking_score, ligand RMSD) | **−0.58** |

## Interpretation

- **Confidence ranking correlates with ligand-pose consistency** (r ≈ −0.58):
  higher-ranked predictions place the ligand more consistently. This supports
  the Cybershuttle/OpenFold hypothesis that ranking can identify better
  poses, though the effect is moderate.
- The large protein RMSD is driven by the input model having **4 identical
  MCL1 copies (chains A–D)** which are arranged/permuted differently across
  samples — an artifact of the official example's redundant copies, not a
  folding failure (per-chain pTM is high, e.g. chain A pTM ≈ 0.87 in the
  top-ranked prediction).
- Insight for downstream: for a real MCL1/5FDR ligand-placement study, use a
  **single MCL1 chain + ligand** query to avoid copy permutation noise, then
  cluster ligand poses and cross-check with per-chain confidence.

## Files

- `mcl1_ensemble_metrics.csv` — per-prediction confidence + RMSD table
- `analyze_ensemble.py` — reproducible analysis script
- full predictions: `outputs/mcl1/seed_{42,1337,2024,2026}/`
