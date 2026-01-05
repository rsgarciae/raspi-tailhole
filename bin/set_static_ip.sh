#!/bin/bash
set -e

echo "###########################################"
echo "#    Setting Static IP (Pi 4/5 Fix)       #"
echo "###########################################"

# 1. Identify active interface reliably
interface_found=$(ip route get 8.8.8.8 | awk -- '{print $5; exit}')
ip=$(ip -4 addr show "$interface_found" | grep -oP '(?<=inet\s)\d+(\.\d+){3}' | head -n 1)

if [ -z "$interface_found" ]; then
  echo "No active network interface found. Exiting."
  exit 1
fi

echo "Using interface: $interface_found with IP: $ip"

# 2. FIXED: Get CLEAN connection name using 'terse' mode
connection_name=$(nmcli -t -f NAME,DEVICE connection show --active | grep ":$interface_found$" | cut -d: -f1)

if [ -z "$connection_name" ]; then
  echo "Could not find NetworkManager connection name for $interface_found. Exiting."
  exit 1
fi

echo "Found connection name: $connection_name"

# 3. Get Gateway and DNS (Fixing multi-line DNS issue)
gateway_ip=$(ip route show dev "$interface_found" | grep default | awk '{print $3}' | head -n 1)
dns_ip=$(grep -m 1 nameserver /etc/resolv.conf | awk '{print $2}')

# 4. Apply Static Config
echo "Configuring static IP..."
sudo nmcli connection modify "$connection_name" ipv4.addresses "$ip/24" ipv4.gateway "$gateway_ip" ipv4.dns "$dns_ip" ipv4.method manual

# 5. Restart connection
echo "Restarting network to apply changes..."
sudo nmcli connection down "$connection_name" && sudo nmcli connection up "$connection_name"

echo "Static IP configuration complete."
