#!/system/bin/sh
PHASE="$1"

ensure_de_dirs() {
  if [ -f /data/system/packages.list ]; then
    while read pkg uid flag path rest; do
      case "$path" in
        /data/user_de/0/*)
          if [ ! -d "$path" ] || [ ! -d "$path/databases" ]; then
            mkdir -p "$path/databases" "$path/files" "$path/shared_prefs" "$path/code_cache" "$path/cache" 2>/dev/null || true
            chown -R "$uid:$uid" "$path" 2>/dev/null || true
            chmod 700 "$path" "$path/files" "$path/shared_prefs" 2>/dev/null || true
            chmod 771 "$path/databases" 2>/dev/null || true
            chmod 2771 "$path/cache" "$path/code_cache" 2>/dev/null || true
            if [ -x /vendor/bin/markdefde ]; then
              /vendor/bin/markdefde "$path" >/dev/null 2>&1 || true
            fi
          fi
          ;;
      esac
    done < /data/system/packages.list
  fi
}

ensure_ipv6() {
  echo 2 > /proc/sys/net/ipv6/conf/eth0/accept_ra 2>/dev/null || true
  if ! ip -6 addr show dev eth0 2>/dev/null | grep -q "scope global"; then
    ip -6 addr add 2001:db8:d0c::2/64 dev eth0 2>/dev/null || true
  fi
  ip -6 route replace default via 2001:db8:d0c::1 dev eth0 table main 2>/dev/null || true
  if ip -6 route show table eth0 >/dev/null 2>&1; then
    ip -6 route replace default via 2001:db8:d0c::1 dev eth0 table eth0 2>/dev/null || true
  fi
  ip -6 rule list 2>/dev/null | grep -q "30000:.*lookup main" || ip -6 rule add from all lookup main pref 30000 2>/dev/null || true
}

if [ "$PHASE" = "post-fs-data" ]; then
  mount -o remount,rw /data 2>/dev/null || true
  ensure_de_dirs
  ensure_ipv6
  setprop persist.logd.size 4M
  setprop persist.logd.size.main 4M
  setprop persist.logd.size.system 4M
  setprop persist.logd.size.crash 4M
  setprop service.adb.tcp.port 5555
elif [ "$PHASE" = "boot" ]; then
  mount -o remount,rw /data 2>/dev/null || true
  ensure_de_dirs
  ensure_ipv6
  /system/bin/logcat -G 4M 2>/dev/null || true
  setprop net.dns1 2001:4860:4860::8888
  setprop net.eth0.dns1 2001:4860:4860::8888
  if ! grep -qi ":15B3 .* 0A " /proc/net/tcp /proc/net/tcp6 2>/dev/null; then
    setprop service.adb.tcp.port 5555
    setprop ctl.restart adbd
  fi
fi
exit 0
