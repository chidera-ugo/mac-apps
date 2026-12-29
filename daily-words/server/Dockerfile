# Build from the repo root: docker build -t app daily-words/server
FROM rust:1-slim AS build
WORKDIR /app
COPY Cargo.toml Cargo.lock ./
COPY src ./src
RUN cargo build --release --locked

FROM debian:stable-slim
COPY --from=build /app/target/release/daily-words /usr/local/bin/
# Mount a volume here, or the texts are lost on every deploy.
ENV WORDS_FILE=/data/texts.json
RUN mkdir /data
EXPOSE 8787
CMD ["daily-words"]
