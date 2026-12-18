# ---------- Stage 1: build (JDK + Maven) ----------
FROM maven:3.9-eclipse-temurin-17 AS build
WORKDIR /workspace
COPY maven-settings.xml /root/.m2/settings.xml
COPY pom.xml .
RUN mvn -q -B dependency:go-offline
COPY src ./src
RUN mvn -q -B package -DskipTests && cp target/food-api-*.jar app.jar

# ---------- Stage 2: runtime (JRE only, non-root) ----------
FROM eclipse-temurin:17-jre-alpine
WORKDIR /app
RUN addgroup -S spring && adduser -S spring -G spring
COPY --from=build /workspace/app.jar app.jar
USER spring
EXPOSE 8080
ENTRYPOINT ["java","-XX:MaxRAMPercentage=75","-jar","/app/app.jar"]
