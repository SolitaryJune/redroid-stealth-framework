#!/bin/bash
# (Re)start the redroid11 + KernelSU + TEESimulator + KSU Manager demo.
# === SG adaptation of San Jose /home/ubuntu/redroid11-start.sh (20261121) ===
# Differences vs SJ:
# - IMG uses runtime snapshot redroid11-teesim:snapshot-20261121
#   (build image redroid11-teesim:ksu-fixed-20261116 kept as fallback)
# - SJ relied on host kernel 6.8.12-zksu (built-in KSU); SG host kernel is
#   stock 7.0.0-1013-oracle, KSU comes from loadable module kernelsu.ko
#   (KernelSU-Next v3.3.0, uapi_version 2, rmmod-able). Load before start:
#     sudo insmod /home/ubuntu/ksu_lkm/ksu_src/kernel/kernelsu.ko
# - binder node fix merged from SJ fix_redroid_binder.sh: every restart
#   re-bakes stale /dev/binder nodes (minor 235:x) -> rm + fresh binderfs2
#   mount + symlink trio when /dev/binderfs is not live.
# - ksud link fix: /data/adb/ksud -> /data/local/tmp/ksud (dangling in image).
set -u
NAME=redroid11
IMG=redroid11-teesim:citic-v6-persist

if ! docker ps -a --format "{{.Names}}" | grep -qx "$NAME"; then
  echo "container missing; recreating from $IMG"
  docker run -itd --restart unless-stopped --name "$NAME" --privileged --network redroid-v6 --ip 172.28.0.10 --ip6 2001:db8:d0c::2 -p 127.0.0.1:5556:5555 "$IMG" androidboot.redroid_gpu_mode=guest androidboot.use_memfd=1 androidboot.redroid_width=1080 androidboot.redroid_height=2400 androidboot.redroid_dpi=440 androidboot.redroid_net_dns=2001:4860:4860::8888 >/dev/null
fi
if [ "$(docker inspect -f "{{.State.Running}}" "$NAME" 2>/dev/null)" != "true" ]; then
  # ASSEMBLER R3 20261122: docker stop on a --rm container leaves a short
  # "marked for removal" window; docker start in that window fails and the
  # script used to continue with NO container. Wait out the removal, then
  # recreate from $IMG.
  docker start "$NAME" >/dev/null 2>&1 || {
    echo "start failed (marked-for-removal window); waiting out removal then recreating"
    for i in $(seq 1 15); do
      docker inspect "$NAME" >/dev/null 2>&1 || break
      sleep 2
    done
    docker rm -f "$NAME" >/dev/null 2>&1 || true
    docker run -itd --restart unless-stopped --name "$NAME" --privileged --network redroid-v6 --ip 172.28.0.10 --ip6 2001:db8:d0c::2 -p 127.0.0.1:5556:5555 "$IMG" androidboot.redroid_gpu_mode=guest androidboot.use_memfd=1 androidboot.redroid_width=1080 androidboot.redroid_height=2400 androidboot.redroid_dpi=440 androidboot.redroid_net_dns=2001:4860:4860::8888 >/dev/null
  }
fi

# --- installer 20261122: docker commit of a RUNNING redroid container leaves the
# overlay superblock read-only (per-mount flags still show rw in /proc/mounts, so
# the failure is invisible there). Any new/recreated container from a committed
# image chain may therefore boot with an unwritable /data (dalvik-cache chown
# aborts, zygote crash-loops). Host-side remount rw right after start is the fix;
# re-assert inside the boot-wait loop below as well (first attempt can race the
# daemon mount setup).
MDIR=$(docker inspect -f "{{.GraphDriver.Data.MergedDir}}" "$NAME" 2>/dev/null)
[ -n "$MDIR" ] && sudo mount -o remount,rw "$MDIR" 2>/dev/null

# --- Static-frame camera provider (camhal worker 2026-11-21; 装配员自SJ移植 20261122) ---
# Fresh recreate resets /vendor+/system to image state. Re-push HAL assets
# immediately after container start so the VINTF manifest entry exists BEFORE
# hwservicemanager starts (it caches the manifest at boot).
# ASSEMBLER GUARD: skip entirely when the committed snapshot already has the
# binary in /vendor — avoids direct-start vs init-service double-start race
# (rc is NOT oneshot). Only the degraded old-image path installs here.
CAM_BIN=/home/ubuntu/camerahal-work/out/android.hardware.camera.provider@2.6-service.staticcam
CAM_RC=/home/ubuntu/camerahal-work/etc/android.hardware.camera.provider@2.6-service.staticcam.rc
CAM_MAN=/home/ubuntu/camerahal-work/etc/manifest.xml
# 摄像头施工员 20261122: 存在性检查改为 md5 对比。snapshot-20261121 里
# /vendor 已带旧 binary(format-0 bug, StreamConfigurationMap 抛异常→DevCheck
# 相机列表空), 只查存在会在每次 recreate 后保留旧 binary。与 baseband 块
# 同构: md5 不同即重推(覆盖 /vendor + /data/local/tmp staging), 幂等。
CAM_PRESENT=0
WANT_CAM_MD5=$(md5sum "$CAM_BIN" 2>/dev/null | cut -d" " -f1)
for i in 1 2 3; do
  GOT_CAM_MD5=$(docker exec "$NAME" md5sum /vendor/bin/hw/android.hardware.camera.provider@2.6-service.staticcam 2>/dev/null | cut -d" " -f1)
  if [ -n "$GOT_CAM_MD5" ] && [ "$GOT_CAM_MD5" = "$WANT_CAM_MD5" ]; then CAM_PRESENT=1; break; fi
  sleep 1
done
if [ -f "$CAM_BIN" ] && [ "$CAM_PRESENT" != "1" ]; then
  docker exec "$NAME" mkdir -p /data/local/tmp/camerahal >/dev/null 2>&1 || true
  docker cp "$CAM_BIN" "$NAME":/data/local/tmp/camerahal/ >/dev/null 2>&1 || true
  docker cp "$CAM_RC" "$NAME":/data/local/tmp/camerahal/ >/dev/null 2>&1 || true
  docker cp "$CAM_MAN" "$NAME":/data/local/tmp/camerahal/manifest.xml >/dev/null 2>&1 || true
  docker cp /home/ubuntu/camerahal-work/etc/install_in_container.sh "$NAME":/data/local/tmp/camerahal/ >/dev/null 2>&1 || true
  docker exec "$NAME" sh -c "/system/bin/sh /data/local/tmp/camerahal/install_in_container.sh >/data/local/tmp/camerahal/install.log 2>&1" || true
fi

# --- T3 fixer 20261122 (IMEI/ICCID): drop stale telephony.db BEFORE the
# telephony provider opens it. Canonical /home/ubuntu/ril-kit/at-daemon/atterd
# (md5 ed47bbf85963430e38f18b14d4201bcd) now serves the BCD wire form so the
# framework-visible ICCID is 89860032910288674503 (E.118 8986/CMCC, Luhn-valid);
# IMEI served on AT+CGSN is 865894030261572 (15 digits, Luhn-valid). A leftover
# siminfo row with the OLD ICCID 98680032910288674503 would reappear in
# dumpsys isub; removing the db makes the provider rebuild it and the
# subscription re-derive from UICC. Idempotent (grep guard). Also mirrored in
# /data/adb/modules/envsim/post-fs-data.sh section [6].
docker exec "$NAME" sh -c '
  TDB=/data/user_de/0/com.android.providers.telephony/databases/telephony.db
  if [ -f "$TDB" ] && grep -q 98680032910288674503 "$TDB" 2>/dev/null; then
    rm -f "$TDB" "$TDB-journal" "$TDB-wal" "$TDB-shm"
    echo "T3: removed telephony.db with stale ICCID"
  fi' || true

# --- ASSEMBLER R3 20261122: repair /data/user_de DE dirs wiped by an earlier
# phase (observed missing: com.android.phone + com.android.providers.telephony/
# databases). Missing dirs make com.android.phone crash-loop
# (CarrierIdProvider SQLiteCantOpenDatabaseException) -> no SIM records ->
# empty dumpsys isub / no iccId. Idempotent; only creates when absent.
docker exec "$NAME" sh -c '
  for D in /data/user_de/0/com.android.phone /data/user_de/0/com.android.providers.telephony/databases; do
    mkdir -p "$D"
  done
  chown 1001:1001 /data/user_de/0/com.android.phone /data/user_de/0/com.android.providers.telephony /data/user_de/0/com.android.providers.telephony/databases 2>/dev/null
  chmod 755 /data/user_de/0/com.android.phone /data/user_de/0/com.android.providers.telephony /data/user_de/0/com.android.providers.telephony/databases 2>/dev/null
' || true

# --- BB-T3r2 修复员-基带 20261122: telephony DE 免迁移(user.default xattr) ---
# 病灶: installd migrateAppData(AOSP11 InstalldNativeService.cpp) 对
# com.android.providers.telephony 每次执行 delete_dir_contents_and_dir(DE)+
# rename(/data/data/X -> /data/user_de/0/X); CE 在 overlay lower 层且与 DE 跨
# 挂载点, rename 必 EXDEV(code18) -> DE 目录(骨架/telephony.db)每 boot 必被删
# -> siminfo 打不开(subId=-1) -> dumpsys isub 空(T3)/registry OUT_OF_SERVICE(T2)。
# xattr user.default 在位 = 迁移成功后的自然状态, migrateAppData 检测到即整体
# 跳过。宿主正本 /home/ubuntu/ril-kit/tools/(markdefde.c, 静态 aarch64)。
# 容器内挂点: envsim post-fs-data.sh [BB-T3r2] 段; 本段兜底 recreate 场景。
# 裸 recreate 首段 /data ro(remount-rw.sh 自愈, 实测 ~10-15s), 故先等 rw。
if [ -f /home/ubuntu/ril-kit/tools/markdefde ]; then
  for i in 1 2 3 4 5 6; do
    if docker exec "$NAME" sh -c 'touch /data/local/tmp/.bbt3rw && rm -f /data/local/tmp/.bbt3rw' >/dev/null 2>&1; then break; fi
    sleep 5
  done
  docker exec "$NAME" mkdir -p /data/adb/modules/envsim/bin >/dev/null 2>&1 || true
  docker cp /home/ubuntu/ril-kit/tools/markdefde "$NAME":/data/adb/modules/envsim/bin/markdefde >/dev/null 2>&1 || true
  docker cp /home/ubuntu/ril-kit/tools/bb_t3_deguard.sh "$NAME":/data/adb/modules/envsim/bin/bb_t3_deguard.sh >/dev/null 2>&1 || true
  docker exec "$NAME" sh -c 'chmod 755 /data/adb/modules/envsim/bin/markdefde /data/adb/modules/envsim/bin/bb_t3_deguard.sh 2>/dev/null; sh /data/adb/modules/envsim/bin/bb_t3_deguard.sh' >/dev/null 2>&1 || true
fi

fix_binder() {
  # ASSEMBLER 20261122: if the CURRENT /dev/binder target is alive, do nothing —
  # prevents mid-boot flip between binderfs and binderfs2 instances that splits
  # servicemanager (old instance) from everyone else (new symlink target).
  docker exec "$NAME" sh -c "
    if [ -e /dev/binder ] && [ -e /dev/binderfs/binder ]; then
      exit 0
    fi
    if dd if=/dev/binder bs=1 count=0 >/dev/null 2>&1; then
      exit 0
    fi
    if dd if=/dev/binderfs/binder bs=1 count=0 >/dev/null 2>&1; then
      BFSDIR=/dev/binderfs
    else
      if ! dd if=/dev/binderfs2/binder bs=1 count=0 >/dev/null 2>&1; then
        mkdir -p /dev/binderfs2
        mount -t binder binder /dev/binderfs2 >/dev/null 2>&1 || true
        chmod 666 /dev/binderfs2/binder /dev/binderfs2/hwbinder /dev/binderfs2/vndbinder 2>/dev/null || true
      fi
      BFSDIR=/dev/binderfs2
    fi
    [ -e \$BFSDIR/binder ] || exit 0
    if [ \"\$(readlink /dev/binder)\" != \"\$BFSDIR/binder\" ]; then
      rm -f /dev/binder /dev/hwbinder /dev/vndbinder
      ln -s \$BFSDIR/binder    /dev/binder
      ln -s \$BFSDIR/hwbinder  /dev/hwbinder
      ln -s \$BFSDIR/vndbinder /dev/vndbinder
      echo binder-links-point-to-\$BFSDIR
    fi
  " 2>/dev/null
}

for i in $(seq 1 90); do
  OUT=$(fix_binder)
  [ -n "$OUT" ] && echo "$OUT"
  [ -n "$MDIR" ] && sudo mount -o remount,rw "$MDIR" 2>/dev/null
  # 摄像头施工员 20261122: /data overlay 是独立 mount 实例, 宿主 MDIR remount
  # 覆盖不到(实测 snapshot-20261121 recreate 后 /data ro, zygote 每5s crash-loop,
  # boot_completed 90次轮询全空)。容器内补 remount, 幂等。
  docker exec "$NAME" mount -o remount,rw /data >/dev/null 2>&1 || true
  [ "$(docker exec "$NAME" getprop sys.boot_completed 2>/dev/null | tr -d "\r")" = "1" ] && break
  sleep 2
done

# --- KSU Manager compatibility shims -----------------------------------------
docker exec "$NAME" /system/bin/setprop debug.hwui.renderer skiagl >/dev/null 2>&1 || true
docker exec "$NAME" /system/bin/setprop wrap.com.rifsxd.ksunext /data/local/tmp/ksu-fdwrap >/dev/null 2>&1 || true
APPID=$(docker exec "$NAME" sh -c ". /data/local/tmp/android-env.sh; dumpsys package com.rifsxd.ksunext 2>/dev/null" 2>/dev/null | sed -n "s/.*userId=\([0-9][0-9]*\).*/\1/p" | head -1)
[ -n "${APPID:-}" ] || APPID=10117
docker exec "$NAME" /data/local/tmp/ksuset manager "$APPID" >/dev/null 2>&1 || true
# LKM reports 33214; keep the same 33188 override as SJ for identical state.
docker exec "$NAME" /data/local/tmp/ksuset version 33188 >/dev/null 2>&1 || true

# --- ksud link fix (dangling in snapshot) ------------------------------------
docker exec "$NAME" sh -c "ln -sf /data/local/tmp/ksud /data/adb/ksud" >/dev/null 2>&1 || true

# --- KernelSU boot stages ----------------------------------------------------
if ! docker exec "$NAME" pidof TEESimulator >/dev/null 2>&1; then
  docker exec "$NAME" sh -c ". /data/local/tmp/android-env.sh; exec /data/adb/ksud post-fs-data" >/dev/null 2>&1 || true
  docker exec "$NAME" sh -c ". /data/local/tmp/android-env.sh; exec /data/adb/ksud services"     >/dev/null 2>&1 || true
  docker exec "$NAME" sh -c ". /data/local/tmp/android-env.sh; exec /data/adb/ksud boot-completed" >/dev/null 2>&1 || true
  sleep 3
fi

# --- envsim post-fs-data stage (sysprop 施工员 20261121): SG 无内核 KSU，
# ksud post-fs-data 为 no-op，这里显式执行 envsim 的 post-fs-data.sh，
# 使 ro.build.type=user / ro.debuggable=1 在每次启动后生效 ---
docker exec "$NAME" sh -c "[ -f /data/adb/modules/envsim/post-fs-data.sh ] && sh /data/adb/modules/envsim/post-fs-data.sh" >/dev/null 2>&1 || true

# --- KSU substitute: run each module service.sh -------------------------------
# On SJ, KernelSU boot stages execute /data/adb/modules/*/service.sh. Without a
# KSU kernel on SG (see KSU LKM note above) ksud stages are no-ops, so run the
# module scripts here to reach the same state (tricky_store -> TEESimulator,
# envsim -> airplane/wifi/SIM props; envsim battery block is SANITIZED, see
# /data/adb/modules/envsim/service.sh vs service.sh.orig).
# NOTE installer 20261122: magiskd service-stage is intentionally NOT triggered on
# this device (no ro.crypto.state -> nonencrypted never fires), so module service.sh
# stays executed here exactly as on the golden snapshot; no double-run.
# ASSEMBLER 20261122 (PLAYBOOK 4.0.4/5.3 magiskd guard): when magiskd is up it
# runs module service.sh itself in its late_start service stage, so the
# substitute loop would double-run them (tricky_store/TEESimulator two daemons).
# Guard: skip loop when magiskd is alive; loop stays the sole runner otherwise.
if docker exec "$NAME" pidof magiskd >/dev/null 2>&1; then
  echo "magiskd up: module substitute loop skipped (magisk late_start runs service.sh)"
else
  for MOD in $(docker exec "$NAME" ls /data/adb/modules 2>/dev/null); do
    timeout 600 docker exec "$NAME" sh -c "[ -f /data/adb/modules/$MOD/service.sh ] && . /data/local/tmp/android-env.sh && sh /data/adb/modules/$MOD/service.sh" >/dev/null 2>&1 || true
  done
fi

# Fallback if KSU did not start the module. NOTE: /data/local/tmp/run-teesim.sh
# points at a nonexistent /data/adb/modules/teesim/daemon; the real TEESimulator
# lives in tricky_store (supervisor ./daemon), which KSU would start via that
# module service.sh. KSU-substitute loop below starts it; this fallback is a
# second chance guarded by pidof.
if ! docker exec "$NAME" pidof TEESimulator >/dev/null 2>&1; then
  docker exec -d "$NAME" /system/bin/sh -c ". /data/local/tmp/android-env.sh; cd /data/adb/modules/tricky_store && exec ./supervisor ./daemon /data/adb/modules/tricky_store >/data/local/tmp/teesim-run.log 2>&1"
  sleep 2
fi

# --- ASSEMBLER 20261122: final prop re-assert (some boot-phase agent can
# zero ro.debuggable after the module loop; re-assert sysprop worker values
# last so the boot ends in the crew-verified state) ---
docker exec "$NAME" sh -c ". /data/local/tmp/android-env.sh; /data/adb/ksu/bin/resetprop ro.build.type user; /data/adb/ksu/bin/resetprop ro.debuggable 1" >/dev/null 2>&1 || true

adb connect 127.0.0.1:5556 >/dev/null 2>&1 || true
echo "boot_completed: $(docker exec "$NAME" getprop sys.boot_completed 2>/dev/null | tr -d "\r")"
echo "manager appid:  ${APPID:-?}"
echo "version now:    $(docker exec "$NAME" /data/adb/ksud debug info 2>/dev/null | sed -n "s/^version: //p")"
echo "teesim pid:     $(docker exec "$NAME" pidof TEESimulator 2>/dev/null)"
echo "keystore pid:   $(docker exec "$NAME" pidof keystore 2>/dev/null)"
echo "adb:            adb -s 127.0.0.1:5556"
# --- Static-frame camera provider verification (装配员 20261122) ---
echo "staticcam pid:  $(docker exec "$NAME" pidof android.hardware.camera.provider@2.6-service.staticcam 2>/dev/null)"
echo "camera ids:     $(docker exec "$NAME" dumpsys media.camera 2>/dev/null | grep -E 'Camera ID [0-9]+' | head -3)"

# --- camera metadata fix reload (摄像头修复员 K2 20261122) ------------------
# At boot the provider may run the snapshot old binary before the md5-guard
# re-push replaces the file; restart the provider service (service-level,
# NOT container-level) so it loads the on-disk binary.
if [ "$(docker exec "$NAME" pidof android.hardware.camera.provider@2.6-service.staticcam 2>/dev/null)" != "" ]; then
  docker exec "$NAME" setprop ctl.restart vendor.camera-provider-staticcam >/dev/null 2>&1 || true
  sleep 3
fi
echo "staticcam md5:  $(docker exec "$NAME" md5sum /vendor/bin/hw/android.hardware.camera.provider@2.6-service.staticcam 2>/dev/null | cut -d" " -f1)"

# --- DevCheck camera-card patch guard (摄像头施工员 S3 20261122) -----------
# DevCheck 4.60 patched (smali): per-camera cards render (HAL sensor >=0.6MP),
# front/rear labels AOSP-correct, tamper-exit NOPed, ground-grind signature.
# Keep the installed copy in sync with the round-dir apk across recreates.
DC_APK=/home/ubuntu/camerahal-work/round-s3-20261122/devcheck-s3-final-signed.apk
DC_MD5=$(md5sum "$DC_APK" 2>/dev/null | cut -d" " -f1)
DC_PATH=$(docker exec "$NAME" pm path flar2.devcheck 2>/dev/null | sed "s/package://" | head -1)
DC_CUR=$(docker exec "$NAME" md5sum "$DC_PATH" 2>/dev/null | cut -d" " -f1)
if [ -n "$DC_MD5" ] && [ "$DC_CUR" != "$DC_MD5" ]; then
  docker exec "$NAME" pm uninstall flar2.devcheck >/dev/null 2>&1 || true
  docker cp "$DC_APK" "$NAME":/data/local/tmp/devcheck-s3.apk >/dev/null 2>&1 || true
  docker exec "$NAME" pm install /data/local/tmp/devcheck-s3.apk >/dev/null 2>&1 || true
  docker exec "$NAME" pm grant flar2.devcheck android.permission.CAMERA >/dev/null 2>&1 || true
  rm -f /data/local/tmp/devcheck-s3.apk 2>/dev/null
  echo "devcheck patched: $(docker exec "$NAME" dumpsys package flar2.devcheck 2>/dev/null | grep lastUpdateTime)"
fi

# --- GPS mock location app autostart (GPS worker 20261121) ---
# envsim service.sh already invokes /data/adb/modules/envsim/gps-start.sh via
# the KSU-substitute module loop above; this explicit second chance guards
# against silent module-loop failures. Idempotent (gps-start.sh checks state).
docker exec "$NAME" sh -c ". /data/local/tmp/android-env.sh; sh /data/adb/modules/envsim/gps-start.sh" >/dev/null 2>&1 || true

# --- Baseband self-heal (基带施工员 20261121) --------------------------------
# Canonical virtual-baseband artifacts live in /home/ubuntu/ril-kit:
#   reference-ril/libreference-ril-patched.so  (fixed: signal-strength 56B
#       RIL_SignalStrength_v10, radio-power datalen assert, mainLoop unix-socket
#       order before isInEmulator, qemu_pipe/requestToString stubs)
#   at-daemon/atterd                           (fixed: chained COPS 3-line answer,
#       per-file GET RESPONSE FCI satisfying AOSP IccFileHandler, file-not-found
#       for unknown EFs, COPS=? ordering)
#   rc/baseband.rc rc/rild.rc rc/rild.rc.orig  (service definitions)
# If a recreated container lost /vendor changes (snapshot predates them), push
# the canonical files back and let init restart rild/atterd. Idempotent.
if docker exec "$NAME" test -d /vendor/lib64 2>/dev/null; then
  SO_MD5=$(docker exec "$NAME" md5sum /vendor/lib64/libreference-ril-patched.so 2>/dev/null | cut -d" " -f1)
  AT_MD5=$(docker exec "$NAME" md5sum /vendor/bin/atterd 2>/dev/null | cut -d" " -f1)
  WANT_SO=$(md5sum /home/ubuntu/ril-kit/reference-ril/libreference-ril-patched.so | cut -d" " -f1)
  WANT_AT=$(md5sum /home/ubuntu/ril-kit/at-daemon/atterd | cut -d" " -f1)
  if [ "$SO_MD5" != "$WANT_SO" ] || [ "$AT_MD5" != "$WANT_AT" ]; then
    echo "baseband: pushing canonical ril artifacts (so:$SO_MD5->$WANT_SO atterd:$AT_MD5->$WANT_AT)"
    docker exec "$NAME" test -f /vendor/etc/init/baseband.rc || \
      docker cp /home/ubuntu/ril-kit/rc/baseband.rc "$NAME":/vendor/etc/init/baseband.rc
    docker exec "$NAME" test -f /vendor/etc/init/rild.rc.orig || \
      docker cp /home/ubuntu/ril-kit/rc/rild.rc.orig "$NAME":/vendor/etc/init/rild.rc.orig
    if ! docker exec "$NAME" grep -q "libreference-ril-patched" /vendor/etc/init/rild.rc 2>/dev/null; then
      docker cp /home/ubuntu/ril-kit/rc/rild.rc "$NAME":/vendor/etc/init/rild.rc
    fi
    docker cp /home/ubuntu/ril-kit/reference-ril/libreference-ril-patched.so "$NAME":/vendor/lib64/libreference-ril-patched.so
    docker cp /home/ubuntu/ril-kit/at-daemon/atterd "$NAME":/vendor/bin/atterd
    docker exec "$NAME" chown radio:radio /vendor/lib64/libreference-ril-patched.so /vendor/bin/atterd
    docker exec "$NAME" chmod 644 /vendor/lib64/libreference-ril-patched.so
    docker exec "$NAME" chmod 755 /vendor/bin/atterd
    docker exec "$NAME" sh -c "kill \$(pidof rild) \$(pidof atterd) 2>/dev/null" >/dev/null 2>&1 || true
    sleep 5
  fi
fi

# --- S1 fixer 20261122: default boot state = synthetic sensor stream ---
# inject/sensor/values.json (Agent scenario channel, relay SPEC §7.5) must not
# persist across boots: a stale static pin (e.g. {"accel":[0.12,-0.03,9.79]})
# overrides the fake HAL's synthetic model -> dumpsys accel constant -> S1
# "two samples differ" fails. Delete at every start; the running HAL switches
# back to synthetic within ~1s (injPoll), no sensors service restart needed.
if [ "$(docker inspect -f "{{.State.Running}}" "$NAME" 2>/dev/null)" = "true" ]; then
  docker exec "$NAME" rm -f /data/local/tmp/rpcap-relay/inject/sensor/values.json >/dev/null 2>&1 || true
  docker exec "$NAME" chmod 777 /data/local/tmp/rpcap-relay/state /data/local/tmp/rpcap-relay/report >/dev/null 2>&1 || true
fi

# --- fake sensors HAL (sensor-HAL worker 20261121): ensure installed ---
# The container image's /vendor ships the original all-zero mock HAL. The
# simulated-data ISensors 2.1 HAL (built in /home/ubuntu/hal-work/sensors2,
# NDK r29 linux-aarch64) is kept at /data/adb/modules/envsim/bin/ (survives
# image snapshot) and mirrored on the host at
# /home/ubuntu/hal-work/sensors2/deploy_chain/. Install is idempotent; the
# sensors service is restarted only when the binary was swapped.
if [ "$(docker inspect -f "{{.State.Running}}" "$NAME" 2>/dev/null)" = "true" ]; then
  docker exec "$NAME" test -f /data/adb/modules/envsim/bin/sensors-service.mock >/dev/null 2>&1 || \
    docker cp /home/ubuntu/hal-work/out/android.hardware.sensors@2.1-service.mock "$NAME":/data/adb/modules/envsim/bin/sensors-service.mock
  docker exec "$NAME" test -f /data/adb/modules/envsim/bin/install_sensors.sh >/dev/null 2>&1 || \
    { docker cp /home/ubuntu/hal-work/sensors2/deploy_chain/install_sensors.sh "$NAME":/data/adb/modules/envsim/bin/install_sensors.sh; \
      docker cp /home/ubuntu/hal-work/sensors2/deploy_chain/init.sensors-fake.rc "$NAME":/data/adb/modules/envsim/bin/init.sensors-fake.rc; \
      docker cp /home/ubuntu/hal-work/sensors2/deploy_chain/post-fs-data.sh "$NAME":/data/adb/modules/envsim/post-fs-data.sh; }
  docker exec "$NAME" sh -c '
    SRC=/data/adb/modules/envsim/bin/sensors-service.mock
    DST=/vendor/bin/hw/android.hardware.sensors@2.1-service.mock
    if [ -f "$SRC" ] && ! cmp -s "$SRC" "$DST"; then
      sh /data/adb/modules/envsim/bin/install_sensors.sh || true
      setprop ctl.restart vendor.sensors-hal-2-1-mock 2>/dev/null || true
      echo sensors-fake-hal-installed
    else
      echo sensors-fake-hal-ok
    fi' || true
fi

# --- S1 fixer (系统伪装) 20261122: DevCheck 首页设备卡名 = 小米12 ---
# 根因 (修复员-系统伪装 排查): DevCheck 将首页设备名缓存在其加密偏好
# prefdevicename2 (键哈希 GmMVwT6jf15i7DKkss25my9PqBLPexemd6vOwPcezqE=,
# AES-128-CBC(iv:mac:ct)+HmacSHA256, 密钥由 android_id/serial 派生, 跨启动稳定)。
# 伪装前旧计算残留 "Redroid11 Arm64", 而重算路径 (SplashActivity->e2->f2)
# 在本机从未成功回写, 旧缓存跨启动存续 -> 设备卡标题恒为 Redroid11 Arm64。
# 修复 = 以 DevCheck 自身加密方案写入 小米12 (密文用 app 堆内真实密钥生成,
# 明文已在进程堆 g4.a 卡与 BoringLayout 双向验证)。幂等: 值不同才改写。
# 注: app 任意偏好写回会整文件重写, 但重写取内存明文(小米12), 幂等不受影响。
DC_PREF=/data/data/flar2.devcheck/shared_prefs/flar2.devcheck_preferences.xml
DC_KEY="GmMVwT6jf15i7DKkss25my9PqBLPexemd6vOwPcezqE="
DC_BLOB="AAECAwQFBgcICQoLDA0ODw==:WIjsiZCcjgsMy9QYzNaUS7hOEl4RCPTFSobe47LaH5Y=:YvtSX3vewOM41XkFXTifnw=="
if docker exec "$NAME" test -f "$DC_PREF" 2>/dev/null; then
  if ! docker exec "$NAME" grep -qF "$DC_BLOB" "$DC_PREF" 2>/dev/null; then
    DC_OWN=$(docker exec "$NAME" stat -c "%U:%G" "$DC_PREF" 2>/dev/null)
    docker exec "$NAME" sh -c "sed -i \"s|<string name=\\\"$DC_KEY\\\">[^<]*</string>|<string name=\\\"$DC_KEY\\\">$DC_BLOB</string>|\" $DC_PREF" \
      && docker exec "$NAME" sh -c "chown \"${DC_OWN:-u0_a128:u0_a128}\" $DC_PREF && chmod 660 $DC_PREF" \
      && echo "devcheck devname pref re-asserted -> xiaomi12" || true
  else
    echo "devcheck devname pref ok (xiaomi12)"
  fi
fi
