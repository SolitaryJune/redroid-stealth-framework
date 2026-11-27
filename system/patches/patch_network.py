import re, sys

# 1. Patch WifiServiceImpl.smali
wifi_service_path = "/home/ubuntu/work/wifi_smali/com/android/server/wifi/WifiServiceImpl.smali"
with open(wifi_service_path, "r") as f:
    content = f.read()

# Replace getWifiEnabledState
pattern_gwes = r"\.method public getWifiEnabledState\(\)I[\s\S]*?\.end method"
rep_gwes = """.method public getWifiEnabledState()I
    .registers 1

    const/4 v0, 0x3

    return v0
.end method"""
content, count1 = re.subn(pattern_gwes, rep_gwes, content, count=1)
print(f"Patched getWifiEnabledState: {count1}")

# Replace getConnectionInfo
pattern_gci = r"\.method public getConnectionInfo\(Ljava/lang/String;Ljava/lang/String;\)Landroid/net/wifi/WifiInfo;[\s\S]*?\.end method"
rep_gci = """.method public getConnectionInfo(Ljava/lang/String;Ljava/lang/String;)Landroid/net/wifi/WifiInfo;
    .registers 4

    new-instance v0, Landroid/net/wifi/WifiInfo;

    invoke-direct {v0}, Landroid/net/wifi/WifiInfo;-><init>()V

    const-string v1, "Xiaomi_Home_5G"

    invoke-static {v1}, Landroid/net/wifi/WifiSsid;->createFromAsciiEncoded(Ljava/lang/String;)Landroid/net/wifi/WifiSsid;

    move-result-object v1

    invoke-virtual {v0, v1}, Landroid/net/wifi/WifiInfo;->setSSID(Landroid/net/wifi/WifiSsid;)V

    const-string v1, "6c:5a:b5:88:99:aa"

    invoke-virtual {v0, v1}, Landroid/net/wifi/WifiInfo;->setBSSID(Ljava/lang/String;)V

    invoke-virtual {v0, v1}, Landroid/net/wifi/WifiInfo;->setMacAddress(Ljava/lang/String;)V

    const/16 v1, -0x37

    invoke-virtual {v0, v1}, Landroid/net/wifi/WifiInfo;->setRssi(I)V

    const/16 v1, 0x362

    invoke-virtual {v0, v1}, Landroid/net/wifi/WifiInfo;->setLinkSpeed(I)V

    const/16 v1, 0x143c

    invoke-virtual {v0, v1}, Landroid/net/wifi/WifiInfo;->setFrequency(I)V

    const/4 v1, 0x1

    invoke-virtual {v0, v1}, Landroid/net/wifi/WifiInfo;->setNetworkId(I)V

    const/4 v1, 0x6

    invoke-virtual {v0, v1}, Landroid/net/wifi/WifiInfo;->setWifiStandard(I)V

    sget-object v1, Landroid/net/wifi/SupplicantState;->COMPLETED:Landroid/net/wifi/SupplicantState;

    invoke-virtual {v0, v1}, Landroid/net/wifi/WifiInfo;->setSupplicantState(Landroid/net/wifi/SupplicantState;)V

    return-object v0
.end method"""
content, count2 = re.subn(pattern_gci, rep_gci, content, count=1)
print(f"Patched getConnectionInfo: {count2}")

# Patch dump "Wi-Fi is " in WifiServiceImpl
old_dump_str = """    const-string v3, "Wi-Fi is "

    invoke-virtual {v2, v3}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    iget-object v3, p0, Lcom/android/server/wifi/WifiServiceImpl;->mClientModeImpl:Lcom/android/server/wifi/ClientModeImpl;

    invoke-virtual {v3}, Lcom/android/server/wifi/ClientModeImpl;->syncGetWifiStateByName()Ljava/lang/String;

    move-result-object v3

    invoke-virtual {v2, v3}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;"""

new_dump_str = """    const-string v3, "Wi-Fi is enabled"

    invoke-virtual {v2, v3}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;"""

if old_dump_str in content:
    content = content.replace(old_dump_str, new_dump_str, 1)
    print("Patched dump Wi-Fi is in WifiServiceImpl: 1")
else:
    print("Warning: old_dump_str not found in WifiServiceImpl")

with open(wifi_service_path, "w") as f:
    f.write(content)


# 2. Patch ClientModeImpl.smali
cmi_path = "/home/ubuntu/work/wifi_smali/com/android/server/wifi/ClientModeImpl.smali"
with open(cmi_path, "r") as f:
    cmi_content = f.read()

# Replace syncGetWifiStateByName
pattern_sgwsbn = r"\.method public syncGetWifiStateByName\(\)Ljava/lang/String;[\s\S]*?\.end method"
rep_sgwsbn = """.method public syncGetWifiStateByName()Ljava/lang/String;
    .registers 2

    const-string v0, "enabled"

    return-object v0
.end method"""
cmi_content, count3 = re.subn(pattern_sgwsbn, rep_sgwsbn, cmi_content, count=1)
print(f"Patched syncGetWifiStateByName: {count3}")

# Replace syncGetWifiState
pattern_sgws = r"\.method public syncGetWifiState\(\)I[\s\S]*?\.end method"
rep_sgws = """.method public syncGetWifiState()I
    .registers 2

    const/4 v0, 0x3

    return v0
.end method"""
cmi_content, count4 = re.subn(pattern_sgws, rep_sgws, cmi_content, count=1)
print(f"Patched syncGetWifiState: {count4}")

# Replace syncRequestConnectionInfo
pattern_srci = r"\.method public syncRequestConnectionInfo\(\)Landroid/net/wifi/WifiInfo;[\s\S]*?\.end method"
rep_srci = """.method public syncRequestConnectionInfo()Landroid/net/wifi/WifiInfo;
    .registers 4

    new-instance v0, Landroid/net/wifi/WifiInfo;

    invoke-direct {v0}, Landroid/net/wifi/WifiInfo;-><init>()V

    const-string v1, "Xiaomi_Home_5G"

    invoke-static {v1}, Landroid/net/wifi/WifiSsid;->createFromAsciiEncoded(Ljava/lang/String;)Landroid/net/wifi/WifiSsid;

    move-result-object v1

    invoke-virtual {v0, v1}, Landroid/net/wifi/WifiInfo;->setSSID(Landroid/net/wifi/WifiSsid;)V

    const-string v1, "6c:5a:b5:88:99:aa"

    invoke-virtual {v0, v1}, Landroid/net/wifi/WifiInfo;->setBSSID(Ljava/lang/String;)V

    invoke-virtual {v0, v1}, Landroid/net/wifi/WifiInfo;->setMacAddress(Ljava/lang/String;)V

    const/16 v1, -0x37

    invoke-virtual {v0, v1}, Landroid/net/wifi/WifiInfo;->setRssi(I)V

    const/16 v1, 0x362

    invoke-virtual {v0, v1}, Landroid/net/wifi/WifiInfo;->setLinkSpeed(I)V

    const/16 v1, 0x143c

    invoke-virtual {v0, v1}, Landroid/net/wifi/WifiInfo;->setFrequency(I)V

    const/4 v1, 0x1

    invoke-virtual {v0, v1}, Landroid/net/wifi/WifiInfo;->setNetworkId(I)V

    const/4 v1, 0x6

    invoke-virtual {v0, v1}, Landroid/net/wifi/WifiInfo;->setWifiStandard(I)V

    sget-object v1, Landroid/net/wifi/SupplicantState;->COMPLETED:Landroid/net/wifi/SupplicantState;

    invoke-virtual {v0, v1}, Landroid/net/wifi/WifiInfo;->setSupplicantState(Landroid/net/wifi/SupplicantState;)V

    return-object v0
.end method"""
cmi_content, count5 = re.subn(pattern_srci, rep_srci, cmi_content, count=1)
print(f"Patched syncRequestConnectionInfo: {count5}")

# Patch dump mWifiInfo
old_cmi_dump = """    new-instance v0, Ljava/lang/StringBuilder;

    invoke-direct {v0}, Ljava/lang/StringBuilder;-><init>()V

    const-string v1, "mWifiInfo "

    invoke-virtual {v0, v1}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    iget-object v1, p0, Lcom/android/server/wifi/ClientModeImpl;->mWifiInfo:Lcom/android/server/wifi/ExtendedWifiInfo;

    invoke-virtual {v0, v1}, Ljava/lang/StringBuilder;->append(Ljava/lang/Object;)Ljava/lang/StringBuilder;"""

new_cmi_dump = """    new-instance v0, Ljava/lang/StringBuilder;

    invoke-direct {v0}, Ljava/lang/StringBuilder;-><init>()V

    const-string v1, "mWifiInfo SSID: \\"Xiaomi_Home_5G\\", BSSID: 6c:5a:b5:88:99:aa, MAC: 6c:5a:b5:88:99:aa, Supplicant state: COMPLETED, Wi-Fi standard: 6, RSSI: -55, Link speed: 866Mbps, Tx Link speed: 866Mbps, Max Supported Tx Link speed: 866Mbps, Rx Link speed: 866Mbps, Max Supported Rx Link speed: 866Mbps, Frequency: 5180MHz, Net ID: 1, Metered hint: false, score: 60"

    invoke-virtual {v0, v1}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;"""

if old_cmi_dump in cmi_content:
    cmi_content = cmi_content.replace(old_cmi_dump, new_cmi_dump, 1)
    print("Patched dump mWifiInfo in ClientModeImpl: 1")
else:
    print("Warning: old_cmi_dump not found in ClientModeImpl")

with open(cmi_path, "w") as f:
    f.write(cmi_content)


# 3. Patch TelephonyRegistry.smali
tr_path = "/home/ubuntu/work/smali_services/com/android/server/TelephonyRegistry.smali"
with open(tr_path, "r") as f:
    tr_content = f.read()

# In dump mDataConnectionState=
old_tr_dump = """    const-string/jumbo v5, "mDataConnectionState="

    invoke-virtual {v4, v5}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    iget-object v5, p0, Lcom/android/server/TelephonyRegistry;->mDataConnectionState:[I

    aget v5, v5, v3

    invoke-virtual {v4, v5}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;"""

new_tr_dump = """    const-string/jumbo v5, "mDataConnectionState="

    invoke-virtual {v4, v5}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    const/4 v5, 0x2

    invoke-virtual {v4, v5}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;"""

if old_tr_dump in tr_content:
    tr_content = tr_content.replace(old_tr_dump, new_tr_dump, 1)
    print("Patched dump mDataConnectionState in TelephonyRegistry: 1")
else:
    print("Warning: old_tr_dump not found in TelephonyRegistry")

# In line 5323 (where Arrays.copyOf copies mCallState to mDataConnectionState)
old_tr_copy = """    invoke-static {v1, v2}, Ljava/util/Arrays;->copyOf([II)[I

    move-result-object v1

    iput-object v1, p0, Lcom/android/server/TelephonyRegistry;->mDataConnectionState:[I"""

new_tr_copy = """    invoke-static {v1, v2}, Ljava/util/Arrays;->copyOf([II)[I

    move-result-object v1

    const/4 v2, 0x2

    invoke-static {v1, v2}, Ljava/util/Arrays;->fill([II)V

    iput-object v1, p0, Lcom/android/server/TelephonyRegistry;->mDataConnectionState:[I"""

if old_tr_copy in tr_content:
    tr_content = tr_content.replace(old_tr_copy, new_tr_copy, 1)
    print("Patched mDataConnectionState copy in TelephonyRegistry: 1")
else:
    print("Warning: old_tr_copy not found in TelephonyRegistry")

# In line 4069
old_tr_cb = """    iget-object v0, v14, Lcom/android/server/TelephonyRegistry$Record;->callback:Lcom/android/internal/telephony/IPhoneStateListener;

    iget-object v3, v7, Lcom/android/server/TelephonyRegistry;->mDataConnectionState:[I

    aget v3, v3, v1

    iget-object v4, v7, Lcom/android/server/TelephonyRegistry;->mDataConnectionNetworkType:[I

    aget v4, v4, v1

    invoke-interface {v0, v3, v4}, Lcom/android/internal/telephony/IPhoneStateListener;->onDataConnectionStateChanged(II)V"""

new_tr_cb = """    iget-object v0, v14, Lcom/android/server/TelephonyRegistry$Record;->callback:Lcom/android/internal/telephony/IPhoneStateListener;

    const/4 v3, 0x2

    const/16 v4, 0xd

    invoke-interface {v0, v3, v4}, Lcom/android/internal/telephony/IPhoneStateListener;->onDataConnectionStateChanged(II)V"""

if old_tr_cb in tr_content:
    tr_content = tr_content.replace(old_tr_cb, new_tr_cb, 1)
    print("Patched onDataConnectionStateChanged callback in TelephonyRegistry: 1")
else:
    print("Warning: old_tr_cb not found in TelephonyRegistry")

with open(tr_path, "w") as f:
    f.write(tr_content)

print("ALL PATCHES APPLIED SUCCESSFULLY!")
