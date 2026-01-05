#!/bin/bash
set -e

echo "###########################################"
echo "#           Set static IP                 #"
echo '###########################################'

# Find the first active interface with an IP address (excluding 'lo')
ip_found=false
for iface in $(ls /sys/class/net/); do
  if [ "$iface" != "lo" ]; then
    # Using 'ip' command as it is more reliable on modern Pi OS
    ip=$(ip -4 addr show "$iface" | grep -oP '(?<=inet\s)\d+(\.\d+){3}' | head -n 1)
    if [ -n "$ip" ]; then
      ip_found=true
      interface_found=$iface
      break
    fi
  fi
done

if [ "$ip_found" = false ]; then
  echo "No valid IPv4 address found. Exiting."
  exit 1
fi

echo "Found IPv4 address on interface: $interface_found"

# FIXED: Get ONLY the connection name using terse mode filtering by the interface
connection_name=$(nmcli -t -f NAME,DEVICE connection show --active | grep ":$interface_found$" | cut -d: -f1)

if [ -z "$connection_name" ]; then
  echo "No valid connection found for interface $interface_found. Exiting."
  exit 1
fi

echo "Found valid connection name: $connection_name"

# Get the gateway IP
gateway_ip=$(ip route show dev "$interface_found" | grep default | awk '{print $3}' | head -n 1)
echo "Found gateway IP: $gateway_ip"

# FIXED: Get only the first DNS IP to prevent multi-line errors
dns_ip=$(grep -m 1 nameserver /etc/resolv.conf | awk '{print $2}')
echo "Found DNS IP: $dns_ip"

echo "Configuring static IP..."
# Apply changes using the clean connection name
sudo nmcli connection modify "$connection_name" ipv4.addresses "$ip/24"
sudo nmcli connection modify "$connection_name" ipv4.gateway "$gateway_ip"
sudo nmcli connection modify "$connection_name" ipv4.dns "$dns_ip"
sudo nmcli connection modify "$connection_name" ipv4.method manual

# Restart the connection
echo "Restarting connection to apply changes..."
sudo nmcli connection down "$connection_name" && sudo nmcli connection up "$connection_name"

echo "--------------------------------------------"
echo "Static IP configuration applied successfully"
echo "IP: $ip | Gateway: $gateway_ip"
echo "--------------------------------------------"
