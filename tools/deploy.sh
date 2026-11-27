#!/bin/bash
set -e

echo "=== 1. Assembling classes2.dex ==="
smali assemble /home/ubuntu/work/services_smali2 -o /home/ubuntu/work/classes2.dex

echo "=== 2. Updating services_final.jar ==="
cd /home/ubuntu/work
zip -u services_final.jar classes2.dex

echo "=== 3. Deploying to container ==="
docker cp /home/ubuntu/work/services_final.jar redroid11:/system/framework/services.jar
docker exec redroid11 chmod 644 /system/framework/services.jar

echo "=== 4. Restarting system_server ==="
docker exec redroid11 pkill -9 system_server || true
sleep 12

echo "=== 5. Waiting for boot completion ==="
adb -s 127.0.0.1:5556 wait-for-device
for i in {1..25}; do
    BC=$(adb -s 127.0.0.1:5556 shell getprop sys.boot_completed 2>/dev/null | tr -d "\r\n")
    if [ "$BC" = "1" ]; then
        echo "BOOT COMPLETED on attempt $i"
        break
    fi
    sleep 2
done

echo "=== 6. Re-applying IPv6 network rules ==="
docker exec redroid11 ip -6 addr add fd00:d0c::2/64 dev eth0 2>/dev/null || true
docker exec redroid11 ip -6 route replace default via fd00:d0c::1 dev eth0 table eth0 2>/dev/null || true
docker exec redroid11 ip -6 rule add from all lookup main pref 30000 2>/dev/null || true
docker exec redroid11 ip rule add from all lookup main pref 30000 2>/dev/null || true
docker exec redroid11 setprop net.dns1 2001:4860:4860::8888
docker exec redroid11 setprop net.eth0.dns1 2001:4860:4860::8888

echo "=== 7. Verify IPv6 ping ==="
docker exec redroid11 ping6 -c 2 2001:4860:4860::8888

echo "DEPLOY SUCCESSFUL!"
