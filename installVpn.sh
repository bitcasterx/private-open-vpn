#!/bin/bash

# Обновление и установка необходимых пакетов
sudo apt update
sudo apt install -y openvpn easy-rsa

# Создание директории для Easy-RSA
make-cadir ~/openvpn-ca
cd ~/openvpn-ca

# Настройка переменных для Easy-RSA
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

# Создание серверного сертификата и ключа
echo -e "\n\n\n\n\n\n" | ./easyrsa gen-req server nopass
echo -e "yes\n" | ./easyrsa sign-req server server

# Создание диффи-хеллман параметров
./easyrsa gen-dh

# Создание ключа HMAC для TLS
openvpn --genkey --secret ta.key

# Создание клиентского сертификата и ключа
echo -e "\n\n\n\n\n\n" | ./easyrsa gen-req client1 nopass
echo -e "yes\n" | ./easyrsa sign-req client client1

# Копирование файлов в директорию OpenVPN
sudo cp pki/ca.crt pki/private/server.key pki/issued/server.crt pki/dh.pem ta.key /etc/openvpn/

# Создание конфигурационного файла для сервера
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

# Включение пересылки IP
sudo sed -i 's/#net.ipv4.ip_forward=1/net.ipv4.ip_forward=1/' /etc/sysctl.conf
sudo sysctl -p

# Настройка брандмауэра
sudo ufw allow 1194/udp
sudo ufw allow OpenSSH
sudo ufw disable
echo "y" | sudo ufw enable

# Добавление правил NAT
#sudo sed -i '1s/^/*nat\n:POSTROUTING ACCEPT [0:0]\n-A POSTROUTING -s 10.8.0.0\/8 -o eth0 -j MASQUERADE\nCOMMIT\n/' /etc/ufw/before.rules
#sudo iptables -t nat -A POSTROUTING -s 10.8.0.0/24 -o eth0 -j MASQUERADE
EXT_IF=$(ip route get 8.8.8.8 | awk '{print $5; exit}')
iptables -t nat -C POSTROUTING -s 10.8.0.0/24 -o "$EXT_IF" -j MASQUERADE 2>/dev/null || \
iptables -t nat -A POSTROUTING -s 10.8.0.0/24 -o "$EXT_IF" -j MASQUERADE
sudo ufw route allow in on tun0 out on "$EXT_IF"
sudo ufw route allow in on "$EXT_IF" out on tun0
sudo ufw default allow outgoing
sudo ufw disable
sudo ufw enable

sed -i 's/^#\?net\.ipv4\.ip_forward=.*/net.ipv4.ip_forward=1/' /etc/sysctl.conf
echo "net.ipv4.ip_forward=1" > /etc/sysctl.d/99-forwarding.conf
sysctl --system >/dev/null

sudo apt install iptables-persistent -y


# Запуск и включение OpenVPN сервера
sudo systemctl start openvpn@server
sudo systemctl enable openvpn@server

# Создание клиентского конфигурационного файла
CLIENT_CONFIG=~/client1.ovpn
cat <<EOF > $CLIENT_CONFIG
client
dev tun
proto udp
remote your_server_ip 1194
resolv-retry infinite
nobind
persist-key
persist-tun
remote-cert-tls server
auth SHA256
cipher AES-256-CBC
key-direction 1
verb 3
<ca>
$(cat pki/ca.crt)
</ca>
<cert>
$(cat pki/issued/client1.crt)
</cert>
<key>
$(cat pki/private/client1.key)
</key>
<tls-auth>
$(cat ta.key)
</tls-auth>
EOF

# Сохранение правил iptables для автозагрузки
sudo apt install -y iptables-persistent
sudo netfilter-persistent save
sudo systemctl enable netfilter-persistent

echo "OpenVPN сервер настроен. Клиентский конфигурационный файл создан: $CLIENT_CONFIG"
