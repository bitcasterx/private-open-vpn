#!/bin/bash

# Проверка наличия аргумента или запрос имени клиента
if [ -z "$1" ]; then
  read -p "Введите имя клиента: " CLIENT_NAME
else
  CLIENT_NAME=$1
fi

EASYRSA_DIR=~/openvpn-ca
OUTPUT_DIR=~/client-configs
CLIENT_CONFIG=$OUTPUT_DIR/$CLIENT_NAME.ovpn

# Перейти в директорию Easy-RSA
cd $EASYRSA_DIR

# Создание клиентского сертификата и ключа
./easyrsa gen-req $CLIENT_NAME nopass
echo -e "yes\n" | ./easyrsa sign-req client $CLIENT_NAME

# Создание клиентской конфигурации
mkdir -p $OUTPUT_DIR
cat <<EOF > $CLIENT_CONFIG
client
dev tun
proto udp
remote 185.164.163.51 1194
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
$(cat $EASYRSA_DIR/pki/ca.crt)
</ca>
<cert>
$(cat $EASYRSA_DIR/pki/issued/$CLIENT_NAME.crt)
</cert>
<key>
$(cat $EASYRSA_DIR/pki/private/$CLIENT_NAME.key)
</key>
<tls-auth>
$(cat $EASYRSA_DIR/ta.key)
</tls-auth>
EOF

echo "Клиентский конфигурационный файл создан: $CLIENT_CONFIG"

cd ~

