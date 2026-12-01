# A imagem de build tambem executa os testes antes de gerar o artefato.
FROM eclipse-temurin:25-jdk AS build
WORKDIR /app
COPY gradlew build.gradle settings.gradle ./
COPY gradle gradle
RUN chmod +x gradlew && ./gradlew dependencies --no-daemon
COPY src src
RUN ./gradlew bootJar --no-daemon

FROM eclipse-temurin:25-jre
# curl e usado pelo healthcheck do docker compose (GET /saude).
RUN apt-get update && apt-get install -y --no-install-recommends curl && rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY --from=build /app/build/libs/*.jar app.jar
ENV DATA_DIR=/dados
VOLUME ["/dados"]
ENTRYPOINT ["java", "-jar", "/app/app.jar"]
