#!/bin/bash

set -e

CA_KEY="rootCA.key"
CA_CERT="rootCA.pem"
SERVER_KEY="server.key"
SERVER_CSR="server.csr"
SERVER_CERT="server.crt"
CONFIG="openssl-san.cnf"

# ввод имени (CN) и SAN
read -p "Введите IP или домен для сертификата (например, 192.168.1.100 или vault.local): " CN

echo "Что вы хотите сгенерировать?"
echo "1. Всё (CA + ключ + сертификат)"
echo "2. Только новый ключ + сертификат"
read -p "Выбор [1/2]: " choice

# генерация конфига
cat > $CONFIG <<EOF
[ req ]
default_bits       = 2048
default_md         = sha256
default_keyfile    = $SERVER_KEY
distinguished_name = req_distinguished_name
req_extensions     = req_ext
prompt             = no

[ req_distinguished_name ]
C  = RU
ST = RU
L  = RU
O  = Vaultwarden
OU = Local
CN = $CN

[ req_ext ]
subjectAltName = @alt_names

[ alt_names ]
EOF

# добавляем IP или DNS в SAN
if [[ $CN =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "IP.1 = $CN" >> $CONFIG
else
    echo "DNS.1 = $CN" >> $CONFIG
fi

# генерация CA
if [[ "$choice" == "1" ]]; then
    echo "[*] Генерация корневого CA..."
    openssl genrsa -out $CA_KEY 4096
    openssl req -x509 -new -nodes -key $CA_KEY -sha256 -days 3650 -out $CA_CERT \
        -subj "/C=RU/ST=RU/L=RU/O=Vaultwarden/CN=RootCA"
fi

# генерация ключа и CSR
echo "[*] Генерация ключа и CSR..."
openssl genrsa -out $SERVER_KEY 2048
openssl req -new -key $SERVER_KEY -out $SERVER_CSR -config $CONFIG

# подпись
echo "[*] Подпись сертификата..."
openssl x509 -req -in $SERVER_CSR -CA $CA_CERT -CAkey $CA_KEY -CAcreateserial \
    -out $SERVER_CERT -days 825 -sha256 -extensions req_ext -extfile $CONFIG

echo "[+] Сертификат успешно сгенерирован:"
echo " -> $SERVER_CERT"
echo " -> $SERVER_KEY"
echo "[*] Если клиенту нужен rootCA, не забудь импортировать rootCA.pem в доверенные центры."
