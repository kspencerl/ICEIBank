# A imagem de build tambem executa os testes antes de gerar o artefato.
FROM eclipse-temurin:25-jdk AS build
WORKDIR /app
COPY gradlew build.gradle settings.gradle ./
COPY gradle gradle
RUN chmod +x gradlew && ./gradlew dependencies --no-daemon
COPY src src
RUN ./gradlew bootJar --no-daemon

FROM eclipse-temurin:25-jre
WORKDIR /app
COPY --from=build /app/build/libs/*.jar app.jar
EXPOSE 4000
ENV ESTADO_ARQUIVO=/dados/estado.json
VOLUME ["/dados"]
ENTRYPOINT ["java", "-jar", "/app/app.jar"]
