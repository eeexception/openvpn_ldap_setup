FROM alpine:3.22

RUN apk add --no-cache openldap openldap-back-mdb openldap-clients

COPY slapd.conf /etc/openldap/slapd.conf
COPY vpn.schema /etc/openldap/schema/vpn.schema
COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

EXPOSE 389
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
