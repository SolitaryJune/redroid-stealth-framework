import os

f1 = "/tmp/baksmali_eth/com/android/server/ethernet/EthernetNetworkFactory.smali"
with open(f1, "r") as f:
    c1 = f.read()

c1 = c1.replace(
    '.field private static final NETWORK_TYPE:Ljava/lang/String; = "Ethernet"',
    '.field private static final NETWORK_TYPE:Ljava/lang/String; = "WIFI"'
)
c1 = c1.replace(
    'const-string v1, "Ethernet"',
    'const-string v1, "WIFI"'
)
with open(f1, "w") as f:
    f.write(c1)
print("Patched EthernetNetworkFactory.smali")

f2 = "/tmp/baksmali_eth/com/android/server/ethernet/EthernetNetworkFactory$NetworkInterfaceState.smali"
with open(f2, "r") as f:
    c2 = f.read()

old_snip1 = """    const-string v1, "Ethernet"

    invoke-virtual {v0, v1}, Landroid/net/NetworkAgentConfig$Builder;->setLegacyTypeName(Ljava/lang/String;)Landroid/net/NetworkAgentConfig$Builder;"""

new_snip1 = """    const-string v1, "WIFI"

    invoke-virtual {v0, v1}, Landroid/net/NetworkAgentConfig$Builder;->setLegacyTypeName(Ljava/lang/String;)Landroid/net/NetworkAgentConfig$Builder;"""

assert old_snip1 in c2, "old_snip1 not found!"
c2 = c2.replace(old_snip1, new_snip1)

old_snip2 = """    const-string v5, "Ethernet"

    move-object v1, v11

    move-object v2, p0

    move-object v9, v0

    invoke-direct/range {v1 .. v10}, Lcom/android/server/ethernet/EthernetNetworkFactory$NetworkInterfaceState$1;-><init>(Lcom/android/server/ethernet/EthernetNetworkFactory$NetworkInterfaceState;Landroid/content/Context;Landroid/os/Looper;Ljava/lang/String;Landroid/net/NetworkCapabilities;Landroid/net/LinkProperties;ILandroid/net/NetworkAgentConfig;Landroid/net/NetworkProvider;)V"""

new_snip2 = """    const-string v5, "WIFI"

    move-object v1, v11

    move-object v2, p0

    move-object v9, v0

    invoke-direct/range {v1 .. v10}, Lcom/android/server/ethernet/EthernetNetworkFactory$NetworkInterfaceState$1;-><init>(Lcom/android/server/ethernet/EthernetNetworkFactory$NetworkInterfaceState;Landroid/content/Context;Landroid/os/Looper;Ljava/lang/String;Landroid/net/NetworkCapabilities;Landroid/net/LinkProperties;ILandroid/net/NetworkAgentConfig;Landroid/net/NetworkProvider;)V"""

assert old_snip2 in c2, "old_snip2 not found!"
c2 = c2.replace(old_snip2, new_snip2)

old_snip3 = """    iget-object v1, p0, Lcom/android/server/ethernet/EthernetNetworkFactory$NetworkInterfaceState;->mNetworkAgent:Landroid/net/NetworkAgent;

    iget-object v2, p0, Lcom/android/server/ethernet/EthernetNetworkFactory$NetworkInterfaceState;->mHwAddress:Ljava/lang/String;

    invoke-virtual {v1, v2}, Landroid/net/NetworkAgent;->setLegacyExtraInfo(Ljava/lang/String;)V"""

new_snip3 = """    iget-object v1, p0, Lcom/android/server/ethernet/EthernetNetworkFactory$NetworkInterfaceState;->mNetworkAgent:Landroid/net/NetworkAgent;

    const-string v2, "\\"Xiaomi_Home_5G\\""

    invoke-virtual {v1, v2}, Landroid/net/NetworkAgent;->setLegacyExtraInfo(Ljava/lang/String;)V"""

assert old_snip3 in c2, "old_snip3 not found!"
c2 = c2.replace(old_snip3, new_snip3)

old_snip4 = """.method private static getLegacyType(I)I
    .registers 3
    .param p0, "transport"    # I

    .line 402
    sget-object v0, Lcom/android/server/ethernet/EthernetNetworkFactory$NetworkInterfaceState;->sTransports:Landroid/util/SparseArray;

    const/4 v1, 0x0

    invoke-virtual {v0, p0, v1}, Landroid/util/SparseArray;->get(ILjava/lang/Object;)Ljava/lang/Object;

    move-result-object v0

    check-cast v0, Lcom/android/server/ethernet/EthernetNetworkFactory$NetworkInterfaceState$TransportInfo;

    .line 403
    .local v0, "transportInfo":Lcom/android/server/ethernet/EthernetNetworkFactory$NetworkInterfaceState$TransportInfo;
    if-eqz v0, :cond_e

    .line 404
    iget v1, v0, Lcom/android/server/ethernet/EthernetNetworkFactory$NetworkInterfaceState$TransportInfo;->mLegacyType:I

    return v1

    .line 406
    :cond_e
    const/4 v1, -0x1

    return v1
.end method"""

new_snip4 = """.method private static getLegacyType(I)I
    .registers 3
    .param p0, "transport"    # I

    const/4 v0, 0x1

    return v0
.end method"""

assert old_snip4 in c2, "old_snip4 not found!"
c2 = c2.replace(old_snip4, new_snip4)

with open(f2, "w") as f:
    f.write(c2)
print("Patched EthernetNetworkFactory$NetworkInterfaceState.smali successfully!")
