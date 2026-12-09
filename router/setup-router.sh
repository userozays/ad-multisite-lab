#!/bin/sh
# RTR01 - Alpine Linux (aarch64, M4'te yerel hızda çalışır, 512 MB RAM yeter)
# eth0 = UTM "Shared Network"  (internet, NAT)
# eth1 = UTM "Host Only"       (lab ağı; tüm Windows VM'ler burada)
# Üç lokasyon aynı L2'de ayrı subnet'ler; tüm lokasyonlar arası trafik bu router'dan geçer
# ve WAN gecikmesi eklenir (İstanbul-Kocaeli ~15 ms, İstanbul-İzmir ~20 ms RTT).
set -eu

apk add --no-cache iptables iproute2 iproute2-tc

cat > /etc/network/interfaces <<'EOF'
auto lo
iface lo inet loopback

auto eth0
iface eth0 inet dhcp

auto eth1
iface eth1 inet static
    address 192.168.10.1/24
    up ip addr add 192.168.20.1/24 dev eth1
    up ip addr add 192.168.30.1/24 dev eth1
EOF

cat > /etc/sysctl.d/90-router.conf <<'EOF'
net.ipv4.ip_forward = 1
# Aynı arayüzden yönlendirme yapıyoruz: ICMP redirect gönderirsek istemciler router'ı atlar
net.ipv4.conf.all.send_redirects = 0
net.ipv4.conf.default.send_redirects = 0
net.ipv4.conf.eth1.send_redirects = 0
EOF
sysctl -p /etc/sysctl.d/90-router.conf

for net in 192.168.10.0/24 192.168.20.0/24 192.168.30.0/24; do
  iptables -t nat -C POSTROUTING -s $net -o eth0 -j MASQUERADE 2>/dev/null \
    || iptables -t nat -A POSTROUTING -s $net -o eth0 -j MASQUERADE
done
/etc/init.d/iptables save
rc-update add iptables default

# WAN simülasyonu: hedef lokasyona göre gecikme
cat > /etc/local.d/wan.start <<'EOF'
#!/bin/sh
IF=eth1
tc qdisc del dev $IF root 2>/dev/null || true
tc qdisc add dev $IF root handle 1: prio bands 6
tc qdisc add dev $IF parent 1:4 handle 40: netem delay 5ms 1ms
tc qdisc add dev $IF parent 1:5 handle 50: netem delay 10ms 2ms rate 100mbit
tc qdisc add dev $IF parent 1:6 handle 60: netem delay 15ms 3ms rate 50mbit loss 0.1%
tc filter add dev $IF parent 1: protocol ip prio 1 u32 match ip dst 192.168.10.0/24 flowid 1:4
tc filter add dev $IF parent 1: protocol ip prio 1 u32 match ip dst 192.168.20.0/24 flowid 1:5
tc filter add dev $IF parent 1: protocol ip prio 1 u32 match ip dst 192.168.30.0/24 flowid 1:6
EOF
chmod +x /etc/local.d/wan.start
rc-update add local default

/etc/init.d/networking restart
/etc/local.d/wan.start
echo "Router hazır. Kontrol: ip -4 addr show eth1 ; tc -s qdisc show dev eth1"
