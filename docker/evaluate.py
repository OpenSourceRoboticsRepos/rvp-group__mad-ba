#!/usr/bin/env python3
"""ATE (Horn SE(3) alignment, translation RMS / MAX, metres) of MAD-BA outputs vs ground truth, using evo.
usage: evaluate.py <gt.tum> <out_dir/tum> [<full_init.tum>]
Prints one line per trajectory and the paper's Table I reference when known."""
import sys, glob, os, re, copy
from evo.tools import file_interface
from evo.core import sync, metrics

def ate(gt_path, est_path):
    gt = file_interface.read_tum_trajectory_file(gt_path)
    est = file_interface.read_tum_trajectory_file(est_path)
    gt, est = sync.associate_trajectories(gt, est, max_diff=0.02)
    est = copy.deepcopy(est)
    est.align(gt, correct_scale=False)  # Horn / Umeyama SE(3)
    m = metrics.APE(metrics.PoseRelation.translation_part)
    m.process_data((gt, est))
    s = m.get_all_statistics()
    return s["rmse"], s["max"], len(est.timestamps)

gt, tumdir = sys.argv[1], sys.argv[2]
files = sorted(glob.glob(os.path.join(tumdir, "optimized_trajectory_*.tum")),
               key=lambda f: int(re.findall(r"_(\d+)\.tum$", f)[0]))
rows = []
if len(sys.argv) > 3:
    rows.append(("LOAM init (all poses)", sys.argv[3]))
rows += [("iter %s%s" % (re.findall(r"_(\d+)\.tum$", f)[0],
                         " (= LOAM init, decimated)" if f.endswith("_0.tum") else ""), f) for f in files]
res = {}
for name, f in rows:
    r, mx, n = ate(gt, f)
    res[name] = r
    print("[eval] %-34s ATE RMS %.3f m  MAX %.3f m  (%d poses)" % (name, r, mx, n))
init = res[[k for k in res if k.startswith("iter 0")][0]]
final = res[[k for k in res if k.startswith("iter ")][-1]]
print("[eval] SUMMARY init_rms=%.3f final_rms=%.3f improvement=%.1f%%" % (init, final, 100 * (init - final) / init))
print("[eval] paper Table I quad-easy: LOAM 0.098/0.218, BALM2 0.093/0.249, HBA 0.131/0.801, MAD-BA 0.083/0.177 (RMS/MAX m)")
sys.exit(0 if final < init else 1)
