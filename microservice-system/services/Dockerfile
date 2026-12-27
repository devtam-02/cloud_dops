# syntax=docker/dockerfile:1
# Builds one service of the microservice repository from source.
# `src` is the root of that repository, see additional_contexts in docker-compose.yml.

FROM maven:3.9-eclipse-temurin-21 AS build
ARG MODULE
WORKDIR /src
COPY --from=src pom.xml ./
COPY --from=src --exclude=**/target --exclude=**/*.bak shared shared
COPY --from=src --exclude=**/target --exclude=**/*.bak modules modules
# The build packs resources/ into the jar: leave the private keys out of the image
COPY --from=src --exclude=keys --exclude=firebase-* resources resources
# Only the module itself is repackaged: the shared libraries have no main class.
# The cache is locked because both services install the same libraries into it.
RUN --mount=type=cache,target=/root/.m2,sharing=locked \
    mvn -B -ntp -pl "modules/$MODULE" -am -Dmaven.test.skip=true install \
 && mvn -B -ntp -pl "modules/$MODULE" -Dmaven.test.skip=true package spring-boot:repackage \
 && cp "modules/$MODULE"/target/*.jar /app.jar

FROM eclipse-temurin:21-jre
RUN useradd --system --uid 10001 app \
 && mkdir -p /app/logs && chown app /app/logs
WORKDIR /app
# logging.config of the services is relative to the working directory
COPY --from=src resources/logback-spring.xml resources/logback-spring.xml
COPY --from=build /app.jar app.jar
USER app
ENTRYPOINT ["java", "-jar", "app.jar"]
