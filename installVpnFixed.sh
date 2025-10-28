#!/bin/bash

# Обновление пакетов и установка OpenVPN
sudo apt update
sudo apt install -y openvpn easy-rsa iptables-persistent

# Создание директории для Easy-RSA
make-cadir ~/openvpn-ca
cd ~/openvpn-ca

# Настройка переменных
cat <<EOF > vars
set_var EASYRSA_REQ_COUNTRY    "US"
set_var EASYRSA_REQ_PROVINCE   "California"
set_var EASYRSA_REQ_CITY       "San Francisco"
set_var EASYRSA_REQ_ORG        "MyOrg"
set_var EASYRSA_REQ_EMAIL      "email@example.com"
set_var EASYRSA_REQ_OU         "MyOrgUnit"
EOF

# Инициализация PKI и создание CA
./easyrsa init-pki
echo -e "\n\n\n\n\n\n" | ./easyrsa build-ca nopass

# Серверный сертификат
echo -e "\n\n\n\n\n\n" | ./easyrsa gen-req server nopass
echo -e "yes\n" | ./easyrsa sign-req server server

# DH и ключи
./easyrsa gen-dh
openvpn --genkey --secret ta.key

# Клиентский сертификат
echo -e "\n\n\n\n\n\n" | ./easyrsa gen-req client1 nopass
echo -e "yes\n" | ./easyrsa sign-req client client1

# Копирование файлов
sudo cp pki/ca.crt pki/private/server.key pki/issued/server.crt pki/dh.pem ta.key /etc/openvpn/

# Конфиг OpenVPN сервера
sudo tee /etc/openvpn/server.conf > /dev/null <<EOF
port 1194
proto udp
dev tun
ca ca.crt
cert server.crt
key server.key
dh dh.pem
auth SHA256
tls-auth ta.key 0
topology subnet
server 10.8.0.0 255.255.255.0
ifconfig-pool-persist ipp.txt
push "redirect-gateway def1 bypass-dhcp"
push "dhcp-option DNS 8.8.8.8"
push "dhcp-option DNS 8.8.4.4"
keepalive 10 120
cipher AES-256-CBC
user nobody
group nogroup
persist-key
persist-tun
status openvpn-status.log
verb 3
EOF

# Включение IP forwarding
sudo sed -i 's/^#*net.ipv4.ip_forward=.*/net.ipv4.ip_forward=1/' /etc/sysctl.conf
sudo sysctl -p

# Определение интерфейса
IFACE=$(ip route | grep '^default' | awk '{print $5}')
echo "[*] Обнаружен интерфейс: $IFACE"

# Настройка iptables
sudo iptables -t nat -A POSTROUTING -s 10.8.0.0/24 -o $IFACE -j MASQUERADE
sudo iptables -A FORWARD -m state --state RELATED,ESTABLISHED -j ACCEPT
sudo iptables -A FORWARD -s 10.8.0.0/24 -j ACCEPT

# Сохранение правил
sudo netfilter-persistent save

# Запуск OpenVPN
sudo systemctl enable openvpn@server
sudo systemctl start openvpn@server

echo "OpenVPN установлен и настроен. NAT и FORWARD правила добавлены."

