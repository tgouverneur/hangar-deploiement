# syntax=docker/dockerfile:1.7
#
# nexus-public, édition CORE (assemblage public/selfhosted/assemblies/nexus-repository-core), construit dans Docker
# comme point de comparaison (D-007). Le code source n'est jamais modifié : il est lu par un contexte nommé « nexus-public »
# (docker build --build-context nexus-public=<chemin de nexus-public>) et cloné dans l'image à un commit figé.
#
# Accès réseau pendant la construction (D-007) : Maven Central (maven-settings.xml redirige tout dépôt vers lui) et
# le registre npm (corepack et yarn). Node, Java et Maven viennent des images de base ; le téléchargement de Node et
# de Yarn par frontend-maven-plugin (nodejs.org, github.com) est désactivé.
#
# Aucun secret par défaut de nexus-public ici : le mot de passe administrateur est tiré au hasard au premier démarrage
# (nexus.security.randompassword, vrai par défaut) et écrit dans /nexus-data/admin.password.

ARG NODE_IMAGE=node:22.19.0-bookworm
ARG MAVEN_IMAGE=maven:3.9.11-eclipse-temurin-21
ARG JRE_IMAGE=eclipse-temurin:21-jre

FROM ${MAVEN_IMAGE} AS outils-java

# ---------------------------------------------------------------------------------------------------------------------
# Construction : image Node (elle contient git), plus le JDK 21 et Maven copiés de l'image Maven.
# ---------------------------------------------------------------------------------------------------------------------
FROM ${NODE_IMAGE} AS construction

COPY --from=outils-java /opt/java/openjdk /opt/java/openjdk
COPY --from=outils-java /usr/share/maven /usr/share/maven
ENV JAVA_HOME=/opt/java/openjdk \
    MAVEN_HOME=/usr/share/maven \
    PATH=/opt/java/openjdk/bin:/usr/share/maven/bin:$PATH

# Commit figé de nexus-public (PROJET.md § 2, alias nexus).
ARG NEXUS_COMMIT=81002aaed3

RUN --mount=type=bind,from=nexus-public,target=/nexus-ro \
    git config --global --add safe.directory '*' \
 && git clone --quiet --no-local /nexus-ro /src \
 && git -C /src checkout --quiet --detach "${NEXUS_COMMIT}" \
 && git -C /src log -1 --format='%H %cs' > /src/.commit-construit \
 && cat /src/.commit-construit

WORKDIR /src

# Dépendances JavaScript : espaces de travail Yarn 4 (corepack), comme le demande le README de nexus-public.
# - .yarnrc.yml désigne .yarn/releases/yarn-4.9.1.cjs, absent du dépôt : corepack télécharge Yarn 4.9.1 depuis le
#   registre npm (champ packageManager de package.json), et sa copie est déposée à cet endroit du clone (les scripts
#   npm-run-all relancent Yarn par ce chemin). YARN_IGNORE_PATH ne sert qu'au premier appel de corepack.
# - YARN_ENABLE_IMMUTABLE_INSTALLS=false : aucun yarn.lock n'est suivi dans nexus-public.
# - enableScripts: false (.yarnrc.yml) reste en vigueur : aucun script d'installation ne télécharge quoi que ce soit.
ENV COREPACK_ENABLE_DOWNLOAD_PROMPT=0 \
    COREPACK_NPM_REGISTRY=https://registry.npmjs.org \
    YARN_NPM_REGISTRY_SERVER=https://registry.npmjs.org \
    YARN_ENABLE_IMMUTABLE_INSTALLS=false \
    YARN_ENABLE_TELEMETRY=0 \
    YARN_ENABLE_PROGRESS_BARS=0
RUN corepack enable && YARN_IGNORE_PATH=1 corepack yarn --version \
 && mkdir -p .yarn/releases \
 && cp "$(find /root/.cache/node/corepack -path '*yarn/4.9.1/yarn.js' | head -1)" .yarn/releases/yarn-4.9.1.cjs \
 && yarn --version && yarn install

# Écrans React et ExtJS : ce que frontend-maven-plugin ferait en phase « compile » avec le profil public
# (npm.build = build-no-lint), lancé ici directement avec le Node de l'image. Les sorties vont dans target/ de chaque
# module, que Maven ne nettoie pas (pas de « clean »).
RUN cd public/common/components/nexus-ui-plugin && yarn run build-no-lint \
 && cd ../nexus-rapture && yarn run build-no-lint \
 && cd ../nexus-coreui-plugin && yarn run build-no-lint

# Serveur et assemblage CORE. Tests non lancés (point de comparaison, pas recette de nexus-public) ;
# clm (Sonatype Lifecycle) désactivé ; Node et Yarn déjà construits ci-dessus.
COPY maven-settings.xml /root/.m2/settings.xml
RUN mvn -B -ntp -Ppublic -Dpublic \
      -DskipTests -Dnpm.skipTests=true \
      -Dskip.installnodeyarn=true -Dskip.installyarn=true -Dskip.yarn=true \
      -Dclm.skip=true -Dmaven.javadoc.skip=true -Dlicense.skip=true -Dspotless.skip=true \
      -pl public/selfhosted/assemblies/nexus-repository-core -am \
      install \
 && test -d public/selfhosted/assemblies/nexus-repository-core/target/assembly/bin \
 && ls public/selfhosted/assemblies/nexus-repository-core/target/assembly/bin

# ---------------------------------------------------------------------------------------------------------------------
# Exécution : JRE 21, utilisateur non privilégié, données dans le volume /nexus-data.
# ---------------------------------------------------------------------------------------------------------------------
FROM ${JRE_IMAGE} AS execution

RUN groupadd --system --gid 2001 nexus \
 && useradd --system --uid 2001 --gid nexus --home-dir /opt/nexus --no-create-home nexus

COPY --from=construction --chown=root:root /src/public/selfhosted/assemblies/nexus-repository-core/target/assembly /opt/nexus
COPY --from=construction --chown=nexus:nexus /src/public/selfhosted/assemblies/nexus-repository-core/target/sonatype-work/nexus3 /nexus-data
COPY --from=construction /src/.commit-construit /opt/nexus/COMMIT
RUN chmod 0755 /opt/nexus/bin/nexus

# Mémoire réduite pour un poste partagé (2703m par défaut dans bin/nexus).
ENV KARAF_DATA=/nexus-data \
    KARAF_LOG=/nexus-data/log \
    JAVA_MIN_MEM=1g \
    JAVA_MAX_MEM=2g \
    DIRECT_MAX_MEM=1g

USER nexus
WORKDIR /opt/nexus
VOLUME /nexus-data
EXPOSE 8081

HEALTHCHECK --interval=15s --timeout=5s --start-period=180s --retries=20 \
  CMD ["curl", "-fsS", "-o", "/dev/null", "http://127.0.0.1:8081/service/rest/v1/status"]

ENTRYPOINT ["/opt/nexus/bin/nexus", "run"]
