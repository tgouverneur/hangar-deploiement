# Mandataire de sortie de Hangar (D-003) : n'ouvre que les registres publics de autorises.txt, en lecture.
FROM alpine:3.21.3
RUN apk add --no-cache squid=6.12-r0 \
 && mkdir -p /var/cache/squid /run/squid && chown -R squid:squid /var/cache/squid /run/squid
COPY squid.conf /etc/squid/squid.conf
COPY autorises.txt /etc/squid/autorises.txt
EXPOSE 3128
USER squid
CMD ["squid", "-N", "-d", "1", "-f", "/etc/squid/squid.conf"]
