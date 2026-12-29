# Builds only the server in server/; the Mac apps are not part of the image.
FROM rust:1-slim AS build
WORKDIR /app
COPY server/Cargo.toml server/Cargo.lock ./
COPY server/src ./src
RUN cargo build --release --locked

FROM debian:stable-slim
COPY --from=build /app/target/release/daily-words /usr/local/bin/
# Mount a volume here, or the texts are lost on every deploy.
ENV WORDS_FILE=/data/texts.json
RUN mkdir /data
EXPOSE 8787
CMD ["daily-words"]
