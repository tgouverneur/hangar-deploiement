# Mandataire de sortie de Hangar (D-003) : n'ouvre que les registres publics de autorises.txt, en lecture.
FROM alpine:3.21.3
RUN apk add --no-cache squid=6.12-r0 \
 && mkdir -p /var/cache/squid /run/squid && chown -R squid:squid /var/cache/squid /run/squid
COPY squid.conf /etc/squid/squid.conf
COPY autorises.txt /etc/squid/autorises.txt
COPY hote-ajoute.sh /usr/local/bin/hote-ajoute.sh
# RG-SOCLE-132 : dossier de la liste des hôtes ajoutés par un administrateur, volume partagé avec les serveurs, qui
# l'écrivent (utilisateur 10001 de hangar-backend) ; la sortie le lit seulement. Un volume neuf prend ce propriétaire.
RUN mkdir -p /var/lib/hangar-sortie && chown 10001 /var/lib/hangar-sortie && chmod 755 /var/lib/hangar-sortie \
 && chmod 755 /usr/local/bin/hote-ajoute.sh
EXPOSE 3128
USER squid
CMD ["squid", "-N", "-d", "1", "-f", "/etc/squid/squid.conf"]
