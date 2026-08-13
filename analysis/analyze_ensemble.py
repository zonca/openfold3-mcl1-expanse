#!/usr/bin/env python3
"""
Analyze the OpenFold3 MCL1 protein-ligand ensemble on SDSC Expanse.

Reads the 20 predictions (4 seeds x 5 diffusion samples) and:
  1. Aggregates confidence metrics from *_confidences_aggregated.json
  2. Ranks predictions by sample_ranking_score
  3. Evaluates ligand-pose consistency:
     - superpose each complex onto the best-ranked one using protein Ca
     - compute ligand RMSD (chains F,G,H = ATP; chain Z = small molecule)
     - test whether higher confidence correlates with pose consistency
  4. Writes a summary table (CSV) + JSON + prints a short report.
"""
import json, csv, glob, os, sys
import numpy as np

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(ROOT, "outputs", "mcl1")

def parse_pdb(path):
    """Return (ca, all_atoms) dicts keyed by (chain, resnum): coords and bfactor."""
    ca, atoms = {}, {}
    with open(path) as fh:
        for line in fh:
            if line.startswith(("ATOM", "HETATM")):
                chain = line[21]
                res = int(line[22:26])
                name = line[12:16].strip()
                x, y, z = (float(line[30:38]), float(line[38:46]), float(line[46:54]))
                b = float(line[60:66])
                atoms[(chain, res, name)] = np.array([x, y, z])
                if line.startswith("ATOM") and name == "CA":
                    ca[(chain, res)] = (np.array([x, y, z]), b)
    return ca, atoms

def rigid(pts):
    cen = pts.mean(axis=0)
    return pts - cen, cen

def kabsch(P, Q):
    """Find R,t mapping Q->P (P reference, Q moving), returns RMSD."""
    Pc, pc = rigid(P); Qc, qc = rigid(Q)
    H = Qc.T @ Pc
    V, S, Wt = np.linalg.svd(H)
    d = np.sign(np.linalg.det(V @ Wt))
    D = np.diag([1, 1, d])
    R = V @ D @ Wt
    Qr = (Qc @ R.T) + pc
    rmsd = np.sqrt(np.mean(np.sum((Pc - Qr + pc - pc)**2, axis=1)))
    return rmsd, R, qc, pc

def ligand_atoms(atoms):
    """Return dict chain->coords for HETATM chains."""
    lig = {}
    for (chain, res, name), c in atoms.items():
        if chain in "FGHZ":
            lig.setdefault(chain, []).append(c)
    return {k: np.array(v) for k, v in lig.items()}

def main():
    metrics = []
    pdb = glob.glob(os.path.join(OUT, "seed_*", "mcl1_*_model.pdb"))
    for p in sorted(pdb):
        name = os.path.basename(p).replace("_model.pdb", "")
        agg = p.replace("_model.pdb", "_confidences_aggregated.json")
        with open(agg) as fh:
            a = json.load(fh)
        ca, atoms = parse_pdb(p)
        lig = ligand_atoms(atoms)
        rec = {
            "id": name, "seed": name.split("_seed_")[1].split("_")[0],
            "sample": int(name.split("_sample_")[1]),
            "avg_plddt": a["avg_plddt"], "ptm": a["ptm"], "iptm": a["iptm"],
            "bespoke_iptm": a.get("bespoke_iptm"), "disorder": a.get("disorder", 0),
            "has_clash": a.get("has_clash", 0), "gpde": a.get("gpde", None),
            "sample_ranking_score": a["sample_ranking_score"],
            "n_lig_atoms": sum(len(v) for v in lig.values()),
            "lig_rmsd_ref": np.nan, "prot_rmsd_ref": np.nan,
        }
        metrics.append((p, rec))

    # Reference = best by sample_ranking_score
    metrics.sort(key=lambda x: x[1]["sample_ranking_score"], reverse=True)
    ref_path = metrics[0][0]
    _, ref_ca, ref_atoms = None, None, None
    ref_ca, ref_atoms = parse_pdb(ref_path)[0], parse_pdb(ref_path)[1]
    ref_lig = ligand_atoms(ref_atoms)
    ref_ca_coords = np.array([v[0] for v in ref_ca.values()])
    ref_pc = rigid(ref_ca_coords)[0]

    for p, rec in metrics:
        ca, atoms = parse_pdb(p)
        lig = ligand_atoms(atoms)
        # protein superposition
        keys = [k for k in ca if k in ref_ca]
        if len(keys) < 10: continue
        P = np.array([ref_ca[k][0] for k in keys]); Q = np.array([ca[k][0] for k in keys])
        rmsd_prot, R, qc, pc = kabsch(P, Q)
        rec["prot_rmsd_ref"] = round(rmsd_prot, 3)
        # ligand RMSD after applying same transform, using common chains
        rmsds = []
        for ch in lig:
            if ch not in ref_lig: continue
            n = min(len(lig[ch]), len(ref_lig[ch]))
            if n < 3: continue
            Ql = (lig[ch][:n] - qc) @ R.T + pc
            rl = np.sqrt(np.mean(np.sum((ref_lig[ch][:n] - Ql)**2, axis=1)))
            rmsds.append(rl)
        rec["lig_rmsd_ref"] = round(float(np.mean(rmsds)), 3) if rmsds else np.nan

    # Sort back by ranking for output clarity
    metrics.sort(key=lambda x: x[1]["sample_ranking_score"], reverse=True)
    rows = [r for _, r in metrics]

    with open(os.path.join(ROOT, "mcl1_ensemble_metrics.csv"), "w", newline="") as fh:
        w = csv.DictWriter(fh, fieldnames=list(rows[0].keys()))
        w.writeheader(); w.writerows(rows)

    with open(os.path.join(ROOT, "mcl1_ensemble_metrics.json"), "w") as fh:
        json.dump(rows, fh, indent=2)

    rank = [r["sample_ranking_score"] for r in rows]
    ligr = [r["lig_rmsd_ref"] for r in rows if np.isfinite(r["lig_rmsd_ref"])]
    print("="*70)
    print(f"OpenFold3 MCL1 ensemble: {len(rows)} predictions")
    print("="*70)
    print(f"{'id':38s}{'rank':>7}{'plddt':>7}{'ptm':>6}{'iptm':>6}{'ligRMSD':>9}")
    for r in rows:
        lr = f"{r['lig_rmsd_ref']:.2f}" if np.isfinite(r['lig_rmsd_ref']) else "  -"
        print(f"{r['id']:38s}{r['sample_ranking_score']:7.3f}{r['avg_plddt']:7.1f}{r['ptm']:6.2f}{r['iptm']:6.2f}{lr:>9}")
    print("-"*70)
    if ligr:
        corr = np.corrcoef(rank[:len(ligr)], ligr)[0,1]
        print(f"ligand RMSD vs reference (mean over chains): {np.mean(ligr):.2f} A (n={len(ligr)})")
        print(f"corr(sample_ranking_score, ligRMSD) = {corr:+.3f}   (consistent poses -> smaller RMSD; negative corr = higher confidence -> more consistent)")
    print("Wrote mcl1_ensemble_metrics.csv / .json")

if __name__ == "__main__":
    main()
