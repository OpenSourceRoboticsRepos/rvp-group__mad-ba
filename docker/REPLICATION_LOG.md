---
venue: RAL
year: 2025
repo: rvp-group__mad-ba
url: https://github.com/rvp-group/mad-ba
commit: 36f1a12
paper: "MAD-BA: 3D LiDAR Bundle Adjustment – From Uncertainty Modelling to Structure Optimization"
languages: C++, Python
ros: ROS 1 Noetic
upstream_docker: Dockerfile works
replication_files: CLAUDE.md, docker/Dockerfile.demo, docker/run_demo.sh, docker/evaluate.py
base_image: osrf/ros:noetic-desktop-full
gpu_required: "no"
data: downloaded Newer College quad_easy Ouster bag (10.8 GB, public Google Drive); VBR Spagna not downloaded (~190 GB)
demo: preprocess quad_easy bag, run MAD-BA (10 BA iterations, 199 poses) headless, ATE vs ground truth with evo
run_command: docker build -f Dockerfile -t osrr/rvp-group__mad-ba:upstream . && docker build -f docker/Dockerfile.demo -t osrr/rvp-group__mad-ba:demo . && docker run --rm --cpus=3 -e ROS_DOMAIN_ID=366 -v <share>:/root/share osrr/rvp-group__mad-ba:demo
result: partial
result_detail: "quad_easy: ATE RMS/MAX 0.098/0.216 m (LOAM init) -> 0.084/0.176 m after MAD-BA (paper: 0.098/0.218 -> 0.083/0.177), RESULT: PASS; Spagna not run (~190 GB of bags)"
fixes: none needed in the upstream Dockerfile; added headless non-interactive run script (roscore on port 11666, no rviz) and evo-based ATE script (repo ships none); catkin build -j3
image_size: 6.2 GB
build_minutes: 16
work_minutes: 55
date: "2026-12-07"
---

## Summary
MAD-BA (LiDAR bundle adjustment of poses + surfels with uncertainty, srrg2-based, ROS Noetic) builds with the
unmodified upstream Dockerfile plus a `catkin build -j3` layer, and runs fully headless and CPU-only.
On the Newer College quad_easy sequence (the README's first example, LOAM initial trajectory) it refines the
trajectory from ATE RMS 0.098 m to 0.084 m (MAX 0.216 -> 0.176 m), matching the paper's Table I
(LOAM 0.098/0.218, MAD-BA with uncertainty 0.083/0.177). The second README example, VBR Spagna, was not run:
`vbr download spagna_train0` fetches 18 rosbags totalling ~190 GB, well beyond a modest download.
Result `partial` only because of the second sequence; the quad_easy part reproduces the paper.

## Repository
- `modules/mad_ba` (main package: `apps/main_app.cpp`, `src/mad_ba/point_cloud_proc.cpp`, configs per sequence),
  vendored srrg2 libraries, rviz plugins (unused here).
- `docker_shared/dataset/...`: download scripts, `process_bag.py` (re-stamps bag, injects LOAM odometry from
  `init_tum/loam_opensource.tum` as `/loam_opensource`), ground truth. Output path `/root/share/output` is hardcoded.
- Upstream `Dockerfile` + `build_and_run.sh` (interactive, `--privileged --network=host`, xhost).
- No evaluation scripts and no BA baselines (BALM2, HBA) are bundled; evo is installed in the image.

## Steps
1. Built upstream `Dockerfile` unchanged as `osrr/rvp-group__mad-ba:upstream` (3 min, cached base image): OK.
2. `docker/Dockerfile.demo` on top: `catkin build -j3 -p1 -DCMAKE_BUILD_TYPE=Release` -> "All 12 packages succeeded" (~12.5 min, host load ~10).
3. Data: quad_easy raw bag from the Google Drive id in `download_quad.sh` (fetched with curl, same file as gdown; 10,775,549,922 bytes, ~22 min).
   VBR Spagna: inspected vbr-devkit manifest: `spagna_train0` = 18 x ~10.7 GB bags (~190 GB) -> skipped.
4. `run_demo.sh` (default CMD): runs `process_bag.py` if the processed bag is missing (17 GB output bag), starts
   `roscore -p 11666`, runs `main_app -c config/NewerCollege/quad_easy_fast.config` (1991 clouds, decimation 10 -> 199 poses,
   10 iterations), then `evaluate.py` (evo, timestamp association, Horn/Umeyama SE(3) alignment, translation ATE RMS/MAX as in the paper).
   main_app ignores rviz absence (markers just publish to nobody); exits by itself after the last iteration.
5. Sanity check of the evaluation: full LOAM trajectory vs GT gives 0.099/0.223 m, paper reports 0.098/0.218 m.

## Result
Wall time of main_app: 1134 s with --cpus=3 / OMP_NUM_THREADS=3 (host load average 8.9 at start, 7.4-9.8 at end; ~25 s per
Gauss-Newton solve with ~516k variable dims / 4.26M factors, peak RAM ~5-6 GB).
```
[demo] main_app exit=0, wall time 1134 s, load: 7.43 9.65 9.79 7/1079 1323
[demo] output: /root/share/output/quad_easy_0 (11 tum, 10 pcd)
[eval] LOAM init (all poses)              ATE RMS 0.099 m  MAX 0.223 m  (1988 poses)
[eval] iter 0 (= LOAM init, decimated)    ATE RMS 0.098 m  MAX 0.216 m  (199 poses)
[eval] iter 1                             ATE RMS 0.101 m  MAX 0.209 m  (199 poses)
[eval] iter 2                             ATE RMS 0.086 m  MAX 0.182 m  (199 poses)
[eval] iter 3                             ATE RMS 0.084 m  MAX 0.176 m  (199 poses)
...
[eval] iter 10                            ATE RMS 0.084 m  MAX 0.176 m  (199 poses)
[eval] SUMMARY init_rms=0.098 final_rms=0.084 improvement=14.6%
[eval] paper Table I quad-easy: LOAM 0.098/0.218, BALM2 0.093/0.249, HBA 0.131/0.801, MAD-BA 0.083/0.177 (RMS/MAX m)
[demo] RESULT: PASS
```
| quad-easy ATE (m), RMS/MAX | LOAM init | BALM2 | HBA | MAD-BA |
|---|---|---|---|---|
| paper Table I | 0.098/0.218 | 0.093/0.249 | 0.131/0.801 | 0.083/0.177 |
| this replication | 0.098/0.216 | not bundled | not bundled | 0.084/0.176 |

Paper Spagna (not reproduced): LOAM 0.963/1.912, MAD-BA 0.155/0.522.

## How to reproduce
```bash
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/rvp-group__mad-ba.git
cd rvp-group__mad-ba
docker build -f Dockerfile -t osrr/rvp-group__mad-ba:upstream .
docker build -f docker/Dockerfile.demo -t osrr/rvp-group__mad-ba:demo .
cp -r docker_shared <share>          # gt + LOAM init trajectories; ~30 GB free needed for quad_easy
# optional: pre-download the raw bag (otherwise run_demo.sh runs download_quad.sh with gdown)
curl -L -o <share>/dataset/NewerCollege/quad_easy/bag/2021-07-01-10-37-38-quad-easy.bag \
  "https://drive.usercontent.google.com/download?id=1hF2h83E1THbFAvs7wpR6ORmrscIHxKMo&export=download&confirm=t"
docker run --rm --cpus=3 --name osrr_madba -e ROS_DOMAIN_ID=366 -v <share>:/root/share osrr/rvp-group__mad-ba:demo
# Spagna (~190 GB download): add -e SEQ=spagna
```
Outputs: `<share>/output/quad_easy_<n>/{tum,pcd,eval.txt,main_app.log}`.

## Limitations / notes
- VBR Spagna not run: the documented `vbr download spagna_train0` is ~190 GB (18 bags); `SEQ=spagna` is wired in run_demo.sh but untested.
- Map metrics (Table II: accuracy/completion/Chamfer/F-score) not computed: needs the Newer College ground-truth map, not shipped.
- BALM2/HBA baselines are not in the repo; only the paper's numbers are quoted.
- The README's `quad_easy_fast.config` (decimation 10, 199 poses) was used; it reproduces Table I values, suggesting the paper used the same setting.
- Upstream `build_and_run.sh` was not used (interactive, xhost, privileged, host network); the replication mounts a copy of `docker_shared`.
- CPU only (GPU down on the host; the code does not need it: `SRRG_ENABLE_CUDA OFF`).
