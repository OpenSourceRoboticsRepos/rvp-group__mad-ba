#!/bin/bash
# Headless MAD-BA demo: (download +) preprocess bag, run main_app, evaluate ATE with evo.
set -o pipefail
SEQ=${SEQ:-quad_easy}
export ROS_DOMAIN_ID=${ROS_DOMAIN_ID:-366}
PORT=$((11300 + ROS_DOMAIN_ID))
export ROS_MASTER_URI=http://localhost:$PORT ROS_HOSTNAME=localhost
export OMP_NUM_THREADS=${OMP_NUM_THREADS:-3}
source /opt/ros/noetic/setup.bash; source /catkin_ws/devel/setup.bash
case $SEQ in
  quad_easy) D=/root/share/dataset/NewerCollege/quad_easy; RAW=$D/bag/2021-07-01-10-37-38-quad-easy.bag; BAG=$D/bag/quad_easy.bag
             CFG_DEF=/catkin_ws/src/mad_ba/config/NewerCollege/quad_easy_fast.config; GT=$D/gt/gt-nc-quad-easy.tum; OUT=quad_easy
             FETCH="cd $D/bag && bash download_quad.sh";;
  spagna)    D=/root/share/dataset/VBR/Spagna; RAW=$D/bag/spagna_train0_00.bag; BAG=$D/bag/spagna_train0.bag
             CFG_DEF=/catkin_ws/src/mad_ba/config/VBR/spagna.config; GT=$D/gt/spagna_train0_gt.txt; OUT=spagna
             FETCH="cd $D/bag && bash download_spagna.sh";;
  *) echo "[demo] unknown SEQ=$SEQ"; echo "[demo] RESULT: FAIL"; exit 1;;
esac
CFG=${CONFIG:-$CFG_DEF}
[ -f "$D/gt/$(basename $GT)" ] || { echo "[demo] missing $GT: mount a copy of the repo's docker_shared at /root/share"; echo "[demo] RESULT: FAIL"; exit 1; }
if [ ! -s "$BAG" ]; then
  [ -s "$RAW" ] || { echo "[demo] downloading raw bag"; bash -c "$FETCH" || { echo "[demo] RESULT: FAIL"; exit 1; }; }
  echo "[demo] preprocessing bag (process_bag.py)"; (cd $D && python3 process_bag.py) || { echo "[demo] RESULT: FAIL"; exit 1; }
fi
roscore -p $PORT > /tmp/roscore.log 2>&1 &
RC=$!
for i in $(seq 30); do rosnode list >/dev/null 2>&1 && break; sleep 1; done
before=$(ls -d /root/share/output/${OUT}_* 2>/dev/null)
echo "[demo] running main_app -c $CFG  (OMP_NUM_THREADS=$OMP_NUM_THREADS)"
T0=$(date +%s)
cd /catkin_ws/src/mad_ba && /catkin_ws/devel/lib/mad_ba/main_app -c $CFG > /tmp/main_app.log 2>&1
rc=$?; T1=$(date +%s)
grep -v "message no\." /tmp/main_app.log | tail -15
echo "[demo] main_app exit=$rc, wall time $((T1-T0)) s, load: $(cat /proc/loadavg)"
kill $RC 2>/dev/null; wait $RC 2>/dev/null
NEW=$(comm -13 <(echo "$before" | tr ' ' '\n' | sort) <(ls -d /root/share/output/${OUT}_* | sort) | tail -1)
[ -n "$NEW" ] || { echo "[demo] no output folder"; echo "[demo] RESULT: FAIL"; exit 1; }
cp /tmp/main_app.log $NEW/main_app.log
echo "[demo] output: $NEW ($(ls $NEW/tum | wc -l) tum, $(ls $NEW/pcd | wc -l) pcd)"
python3 /opt/demo/evaluate.py $GT $NEW/tum $D/init_tum/loam_opensource.tum | tee $NEW/eval.txt
[ $? -eq 0 ] && echo "[demo] RESULT: PASS" || echo "[demo] RESULT: FAIL"
