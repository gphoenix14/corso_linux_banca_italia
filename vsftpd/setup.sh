#!/usr/bin/env bash
# setup_ftps_shared.sh — Debian FTPS (explicit TLS) con /sharing per luca e gesue
set -euo pipefail

# ========= Parametri personalizzabili =========
FTP_GROUP="ftpusers"
USERS=("luca" "gesue")
PASV_MIN=40000
PASV_MAX=40100
SHARE_DIR="/sharing"
CERT_DAYS=3650

# ========= Rileva IP pubblico (puoi sostituire manualmente) =========
PUBLIC_IP="$(curl -s https://ifconfig.me || true)"
if [[ -z "${PUBLIC_IP}" ]]; then
  echo "Impossibile rilevare IP pubblico automaticamente. Imposta manualmente pasv_address dopo l'installazione." >&2
fi

# ========= Pacchetti =========
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y vsftpd openssl curl acl

# ========= Determina shell 'senza login' sicura e assicurane la validità in /etc/shells =========
SHELL_NL="/usr/sbin/nologin"
if [[ ! -x "${SHELL_NL}" ]]; then
  # Fallback a /bin/false se nologin non esiste nel sistema
  SHELL_NL="/bin/false"
fi

# Assicura che la shell scelta sia in /etc/shells (richiesto da pam_shells)
grep -qxF "${SHELL_NL}" /etc/shells || echo "${SHELL_NL}" >> /etc/shells

# ========= Gruppo e utenti =========
getent group "${FTP_GROUP}" >/dev/null || groupadd "${FTP_GROUP}"

touch /root/ftps_credentials.txt
chmod 600 /root/ftps_credentials.txt

for u in "${USERS[@]}"; do
  if ! id "$u" &>/dev/null; then
    useradd -m -s "${SHELL_NL}" -g "${FTP_GROUP}" "$u"
    PASS="$(openssl rand -base64 18)"
    echo "${u}:${PASS}" | chpasswd
    echo "${u}:${PASS}" >> /root/ftps_credentials.txt
  else
    usermod -s "${SHELL_NL}" -g "${FTP_GROUP}" "$u"
    passwd -u "$u" || true
  fi
done

# ========= Directory condivisa e permessi =========
mkdir -p "${SHARE_DIR}"
chown root:"${FTP_GROUP}" "${SHARE_DIR}"
chmod 2775 "${SHARE_DIR}"
# ACL di default per garantire rwx al gruppo su nuovi file/dir
setfacl -d -m g:"${FTP_GROUP}":rwx "${SHARE_DIR}" || true

# ========= Certificato TLS self-signed (se assente) =========
install -d -m 700 /etc/ssl/private
if [[ ! -f /etc/ssl/private/vsftpd.key || ! -f /etc/ssl/certs/vsftpd.crt ]]; then
  openssl req -x509 -nodes -newkey rsa:4096 \
    -keyout /etc/ssl/private/vsftpd.key \
    -out /etc/ssl/certs/vsftpd.crt \
    -days "${CERT_DAYS}" \
    -subj "/C=IT/ST=Italy/L=Rome/O=FTPS/OU=Ops/CN=${PUBLIC_IP:-ftps.local}"
  chmod 600 /etc/ssl/private/vsftpd.key
fi

# ========= Backup e configurazione vsftpd =========
CONF="/etc/vsftpd.conf"
[[ -f "${CONF}" ]] && cp "${CONF}" "${CONF}.bak.$(date +%F_%T)"

cat > "${CONF}" <<'EOF'
listen=YES
listen_ipv6=NO

# Accesso: solo utenti locali
anonymous_enable=NO
local_enable=YES
write_enable=YES

# Chroot e root condivisa
chroot_local_user=YES
allow_writeable_chroot=YES
local_root=/sharing

# Log dettagliati
xferlog_enable=YES
xferlog_file=/var/log/vsftpd.log
xferlog_std_format=NO
log_ftp_protocol=YES
use_localtime=YES
vsftpd_log_file=/var/log/vsftpd.log

# Permessi file/dir creati dagli utenti (collaborazione)
local_umask=002
file_open_mode=0664

# TLS/SSL (FTPS esplicito)
ssl_enable=YES
ssl_tlsv1=YES
ssl_sslv2=NO
ssl_sslv3=NO
force_local_logins_ssl=YES
force_local_data_ssl=YES
require_ssl_reuse=NO
rsa_cert_file=/etc/ssl/certs/vsftpd.crt
rsa_private_key_file=/etc/ssl/private/vsftpd.key

# Modalità passiva (range ristretto)
pasv_enable=YES
pasv_min_port=40000
pasv_max_port=40100
# pasv_address=<SET_BY_SCRIPT>

# Sicurezza/compatibilità
seccomp_sandbox=NO
pam_service_name=vsftpd
max_clients=50
max_per_ip=10

# Limita l'accesso solo a utenti elencati (whitelist)
userlist_enable=YES
userlist_deny=NO
userlist_file=/etc/vsftpd.userlist

# Banner
ftpd_banner=Welcome to Secure FTPS (vsftpd).
EOF

# Inserisci pasv_address se noto
if [[ -n "${PUBLIC_IP}" ]]; then
  sed -i "s|^# pasv_address=.*|pasv_address=${PUBLIC_IP}|" "${CONF}"
fi

# ========= Whitelist utenti =========
printf "%s\n" "${USERS[@]}" > /etc/vsftpd.userlist
dos2unix /etc/vsftpd.userlist >/dev/null 2>&1 || true
chown root:root /etc/vsftpd.userlist
chmod 600 /etc/vsftpd.userlist

# ========= Prerequisiti runtime =========
mkdir -p /var/run/vsftpd/empty
chown root:root /var/run/vsftpd/empty
chmod 755 /var/run/vsftpd/empty

# ========= Firewall (UFW se presente) =========
if command -v ufw >/dev/null 2>&1; then
  ufw allow 21/tcp || true
  ufw allow ${PASV_MIN}:${PASV_MAX}/tcp || true
fi

# ========= Abilita e avvia vsftpd =========
systemctl enable vsftpd
systemctl restart vsftpd

echo "=========================================="
echo "FTPS pronto. Credenziali utenti in /root/ftps_credentials.txt"
echo "Cartella condivisa: ${SHARE_DIR} (gruppo ${FTP_GROUP}, setgid, umask 002)"
echo "Porte: 21/tcp + ${PASV_MIN}-${PASV_MAX}/tcp"
echo "IP pubblico (pasv_address): ${PUBLIC_IP:-NON IMPOSTATO}"
echo "Shell assegnata: ${SHELL_NL} (presente in /etc/shells)"
echo "=========================================="
