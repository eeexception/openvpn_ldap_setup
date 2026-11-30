#!/bin/sh
set -eu

CONF=/etc/openldap/slapd.conf
DATA_DIR=/var/lib/openldap/openldap-data
SEED_LDIF=${LDAP_SEED_LDIF:-/ldap/ldap-data.ldif}

: "${LDAP_ADMIN_PASSWORD:?LDAP_ADMIN_PASSWORD is required}"
: "${LDAP_MANAGER_PASSWORD:?LDAP_MANAGER_PASSWORD is required}"

mkdir -p "$DATA_DIR" /run/openldap

HASH=$(slappasswd -s "$LDAP_ADMIN_PASSWORD")
sed -i "s|__LDAP_ADMIN_PASSWORD_HASH__|$HASH|" "$CONF"

# The database is restored from the LDIF only when the data directory is empty.
if [ ! -f "$DATA_DIR/data.mdb" ]; then
    echo "Restoring the LDAP database from $SEED_LDIF"
    # slapadd does not accept the "version: 1" header that is separated from
    # the first entry, so it is skipped here and the LDIF file stays untouched.
    if ! grep -v '^version:' "$SEED_LDIF" | slapadd -f "$CONF"; then
        echo "The restore failed, the incomplete database is removed" >&2
        rm -f "$DATA_DIR/data.mdb" "$DATA_DIR/lock.mdb"
        exit 1
    fi

    # The read-only service account is not a part of the exported data.
    slapadd -f "$CONF" <<LDIF
dn: cn=manager,dc=vpn,dc=example
objectClass: top
objectClass: organizationalRole
objectClass: simpleSecurityObject
cn: manager
description: Read-only service account
userPassword: $(slappasswd -s "$LDAP_MANAGER_PASSWORD")
LDIF
fi

chown -R ldap:ldap "$DATA_DIR" /run/openldap

# The test web server answers with the hostname on TCP port 80 like the test hosts.
if [ -n "${DEFAULT_GATEWAY:-}" ]; then
    ip route replace default via "$DEFAULT_GATEWAY"
fi
(
    while true; do
        printf 'HTTP/1.0 200 OK\r\n\r\n%s\n' "$(hostname)" | nc -lv -p 80 >/dev/null 2>>/var/log/access.log
    done
) &

exec slapd -f "$CONF" -h "ldap:///" -u ldap -g ldap -d stats
