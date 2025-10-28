#!/bin/bash

REMOTE_USER=root
REMOTE_HOST=185.164.163.51
CLIENT_NAME="$1"

if [ -z "$CLIENT_NAME" ]; then
  echo "Укажи имя клиента как аргумент:"
  read -p "Введите имя клиента: " CLIENT_NAME
fi

if [ -z "$CLIENT_NAME" ]; then
  echo "Имя клиента не указано!"
  exit 1
fi

REMOTE_OVPN_PATH="/root/client-configs/${CLIENT_NAME}.ovpn"
SSH_OPTS="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null"

echo "Создаем новый ключ для клиента: ${CLIENT_NAME}"

# Автоматически нажимаем Enter через echo
ssh $SSH_OPTS ${REMOTE_USER}@${REMOTE_HOST} "echo | bash /root/makenewkey.sh ${CLIENT_NAME}"

echo "Скачиваем новый ключ для клиента..."
scp $SSH_OPTS ${REMOTE_USER}@${REMOTE_HOST}:${REMOTE_OVPN_PATH} ./

if [ $? -eq 0 ]; then
  echo "Файл ${CLIENT_NAME}.ovpn успешно скачан."
else
  echo "Ошибка при скачивании файла."
fi

