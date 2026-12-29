# Builds only daily-words/server. It sits at the top so that hosts find it.
FROM rust:1-slim AS build
WORKDIR /app
COPY daily-words/server/Cargo.toml daily-words/server/Cargo.lock ./
COPY daily-words/server/src ./src
RUN cargo build --release --locked

FROM debian:stable-slim
COPY --from=build /app/target/release/daily-words /usr/local/bin/
# Mount a volume here, or the texts are lost on every deploy.
ENV WORDS_FILE=/data/texts.json
RUN mkdir /data
EXPOSE 8787
CMD ["daily-words"]
