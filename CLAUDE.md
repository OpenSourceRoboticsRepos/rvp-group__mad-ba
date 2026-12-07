# CLAUDE.md

## What this is
MAD-BA (RAL 2025): 3D LiDAR bundle adjustment that jointly optimizes scan poses and
planar surfels (with per-point uncertainty) to refine an initial LiDAR odometry
(open-source LOAM) trajectory. Written in C++ on top of the srrg2 framework
(srrg2_core, srrg2_solver), packaged as a ROS Noetic catkin workspace.

## Layout
- `modules/mad_ba/` main package
  - `apps/main_app.cpp` loads a srrg2 `.config` pipeline (rosbag source -> sorted sink -> `PointCloudProc`).
  - `src/mad_ba/point_cloud_proc.cpp` the BA: per-scan kd-tree leaves (surfels), data association
    across scans (`data_association.cpp`), factor graph of pose + surfel variables, `iter_num` outer iterations.
    Writes `/root/share/output/<output_folder>_<n>/tum/optimized_trajectory_<i>.tum` (i=0 is the initial
    LOAM trajectory at the decimated poses, last one the final result) and `pcd/` maps. Output path is hardcoded.
  - `config/{NewerCollege,VBR,KITTI}/*.config` per-sequence parameters (`filename`, `topics`,
    `clouds_to_process`, `decimate_real_data`, `iter_num`, DA thresholds).
  - `dl.conf` list of srrg2 shared libraries loaded at runtime from `/catkin_ws/devel`.
- `modules/srrg/` vendored srrg2 libs; `modules/rviz_visual_tools`, `modules/surfel_cloud_rviz_plugin` (visualisation only).
- `docker_shared/dataset/<dataset>/<seq>/` per sequence: `bag/download_*.sh`, `process_bag.py`
  (re-time-stamps the bag and adds the LOAM trajectory from `init_tum/loam_opensource.tum` as
  `nav_msgs/Odometry` on `/loam_opensource`), `gt/` ground truth.
- No evaluation script is shipped; use evo (installed in the image).

## Build / run (upstream way)
`./build_and_run.sh` builds `Dockerfile` (osrf/ros:noetic-desktop-full + deps) and starts an interactive
container with `docker_shared` mounted at `/root/share`; inside: `cd /catkin_ws && catkin build -DCMAKE_BUILD_TYPE=Release`,
download + `python3 process_bag.py`, `roscore`, `rosrun mad_ba main_app -c config/NewerCollege/quad_easy_fast.config`.

## Docker (replication)
- `Dockerfile` (upstream, unchanged) -> `osrr/rvp-group__mad-ba:upstream`.
- `docker/Dockerfile.demo` -> `osrr/rvp-group__mad-ba:demo`: runs `catkin build -j3` Release and adds
  `docker/run_demo.sh` (default CMD: headless; downloads/preprocesses the bag if missing, starts roscore on
  port 11300+ROS_DOMAIN_ID, runs main_app, evaluates ATE with `docker/evaluate.py`, prints `[demo] RESULT: PASS|FAIL`).
- Mount a copy of `docker_shared` (with the bag) at `/root/share`. `SEQ=quad_easy|spagna`, `CONFIG=` override.
- Data sizes: Newer College quad_easy raw bag 10.8 GB (Google Drive); VBR spagna_train0 is 18 bags, ~190 GB.
