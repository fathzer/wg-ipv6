#!/bin/bash
set -e

WG_CONF_DIR="/etc/wireguard"
CLIENT_CONF_DIR="/client-config"
mkdir -p "$WG_CONF_DIR" "$CLIENT_CONF_DIR"

SERVER_PRIV_KEY_FILE="$WG_CONF_DIR/server_private.key"
SERVER_PUB_KEY_FILE="$WG_CONF_DIR/server_public.key"
CLIENT_PRIV_KEY_FILE="$WG_CONF_DIR/client_private.key"
CLIENT_PUB_KEY_FILE="$WG_CONF_DIR/client_public.key"
WG_CONF_FILE="$WG_CONF_DIR/wg0.conf"
CLIENT_CONF_FILE="$CLIENT_CONF_DIR/client.conf"

# Generate server keys if missing
if [ ! -f "$SERVER_PRIV_KEY_FILE" ]; then
  wg genkey | tee "$SERVER_PRIV_KEY_FILE" | wg pubkey > "$SERVER_PUB_KEY_FILE"
  echo "Generated server keys."
fi

# Generate client keys if missing
if [ ! -f "$CLIENT_PRIV_KEY_FILE" ]; then
  wg genkey | tee "$CLIENT_PRIV_KEY_FILE" | wg pubkey > "$CLIENT_PUB_KEY_FILE"
  echo "Generated client keys."
fi

SERVER_PRIV_KEY=$(cat "$SERVER_PRIV_KEY_FILE")
SERVER_PUB_KEY=$(cat "$SERVER_PUB_KEY_FILE")
CLIENT_PRIV_KEY=$(cat "$CLIENT_PRIV_KEY_FILE")
CLIENT_PUB_KEY=$(cat "$CLIENT_PUB_KEY_FILE")

# Detect container IPv6 on eth0
SERVER_IPV6_CIDR=$(ip -6 addr show dev eth0 scope global | grep inet6 | head -n1 | awk '{print $2}')
if [ -z "$SERVER_IPV6_CIDR" ]; then
  echo "Error: Could not detect global IPv6 address on eth0"
  exit 1
fi

SERVER_IP_NO_CIDR=${SERVER_IPV6_CIDR%/*}

# Calculate client IPv6 as the next address in subnet (simple approach)
# Assuming /64 subnet and address format xxxx:xxxx:xxxx:xxxx::/64
# We'll increment the last block by 1

# Extract the first 4 blocks of the address (hextets)
IFS=':' read -r -a blocks <<< "$SERVER_IP_NO_CIDR"

# Compose base prefix (first 4 hextets) with trailing ::
BASE_PREFIX="${blocks[0]}:${blocks[1]}:${blocks[2]}:${blocks[3]}::"

# Client IP = base prefix + 2 (assuming server is ::1)
CLIENT_IPV6="${BASE_PREFIX}2/64"

# Create wg0.conf server config
cat > "$WG_CONF_FILE" <<EOF
[Interface]
Address = $SERVER_IPV6_CIDR
ListenPort = 51820
PrivateKey = $SERVER_PRIV_KEY

PostUp = ip6tables -A FORWARD -i wg0 -j ACCEPT; ip6tables -A FORWARD -o wg0 -j ACCEPT
PostDown = ip6tables -D FORWARD -i wg0 -j ACCEPT; ip6tables -D FORWARD -o wg0 -j ACCEPT

[Peer]
PublicKey = $CLIENT_PUB_KEY
AllowedIPs = 0.0.0.0/0, ::/0
EOF

# Create client config
cat > "$CLIENT_CONF_FILE" <<EOF
[Interface]
PrivateKey = $CLIENT_PRIV_KEY
Address = $CLIENT_IPV6
DNS = $SERVER_IP_NO_CIDR

[Peer]
PublicKey = $SERVER_PUB_KEY
Endpoint = [$SERVER_IP_NO_CIDR]:51820
AllowedIPs = 0.0.0.0/0, ::/0
PersistentKeepalive = 25
EOF

# Show client config for easy copy/paste
echo
echo "=== Client WireGuard configuration ==="
cat "$CLIENT_CONF_FILE"
echo "======================================"
echo

# Enable forwarding and NAT as before
sysctl -w net.ipv6.conf.all.forwarding=1
sysctl -w net.ipv4.ip_forward=1
iptables -t nat -A POSTROUTING -s 192.0.2.0/24 -j MASQUERADE

# Start supervisord (tayga, unbound, wireguard)
exec /usr/bin/supervisord -c /etc/supervisor/conf.d/supervisord.conf
