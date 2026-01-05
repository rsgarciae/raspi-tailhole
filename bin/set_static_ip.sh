#!/bin/bash
set -e

echo "###########################################"
echo "#           Set static IP                 #"
echo "###########################################"

# Find the first active interface with an IP address (excluding 'lo')
ip_found=false
for iface in $(ls /sys/class/net/); do
  # Skip loopback interface
  if [ "$iface" != "lo" ]; then
    # Use 'ip' command as 'ifconfig' is deprecated on newer systems
    ip=$(ip -4 addr show $iface | grep -oP '(?<=inet\s)\d+(\.\d+){3}' | head -n 1)
    if [ -n "$ip" ]; then
      ip_found=true
      interface_found=$iface
      break
    fi
  fi
done

# If no interface is found with an IP, exit the script
if [ "$ip_found" = false ]; then
  echo "No valid IPv4 address found on any interface. Exiting."
  exit 1
fi

echo "Found IPv4 address on interface: $interface_found"

# FIXED: Get the connection name safely using terse mode
connection_name=$(nmcli -t -f NAME,DEVICE connection show --active | grep ":$interface_found$" | cut -d: -f1)

# If connection name is not found, exit the script
if [ -z "$connection_name" ]; then
  echo "No valid connection found for interface $interface_found. Exiting."
  exit 1
fi

echo "Found valid connection name: $connection_name"

# Get the gateway IP for the found interface
gateway_ip=$(ip route show dev "$interface_found" | grep default | awk '{print $3}' | head -n 1)

if [ -z "$gateway_ip" ]; then
  echo "Gateway address for $interface_found not found. Exiting."
  exit 1
fi

echo "Found gateway IP: $gateway_ip"

# FIXED: Get only the first DNS IP to avoid passing a multi-line string to nmcli
dns_ip=$(grep -m 1 nameserver /etc/resolv.conf | awk '{print $2}')

if [ -z "$dns_ip" ]; then
  echo "No valid DNS address found. Exiting."
  exit 1
fi

echo "Found DNS IP: $dns_ip"

# Step 5: Set the static IP, gateway, and DNS using nmcli
echo "Configuring static IP..."
# Append /24 if it's missing from the IP variable, though nmcli often handles it
sudo nmcli connection modify "$connection_name" ipv4.addresses "$ip/24"
sudo nmcli connection modify "$connection_name" ipv4.gateway "$gateway_ip"
sudo nmcli connection modify "$connection_name" ipv4.dns "$dns_ip"
sudo nmcli connection modify "$connection_name" ipv4.method manual

# Restart the connection to apply changes
echo "Restarting connection..."
sudo nmcli connection down "$connection_name" && sudo nmcli connection up "$connection_name"

# Print the configuration used
echo ""
echo "Static IP configuration applied successfully:"
echo "--------------------------------------------"
echo "Static IP: $ip"
echo "Gateway IP: $gateway_ip"
echo "DNS IP: $dns_ip"
echo "--------------------------------------------"
