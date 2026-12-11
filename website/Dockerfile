FROM ruby:3.4.7-slim AS build
WORKDIR /app
ENV BUNDLE_WITHOUT=development:test BUNDLE_FROZEN=1
RUN apt-get update && apt-get install -y --no-install-recommends build-essential libpq-dev libsqlite3-dev pkg-config \
    && rm -rf /var/lib/apt/lists/*
COPY Gemfile Gemfile.lock ./
RUN bundle install

FROM ruby:3.4.7-slim
WORKDIR /app
ENV RAILS_ENV=production BUNDLE_WITHOUT=development:test BUNDLE_FROZEN=1
RUN apt-get update && apt-get install -y --no-install-recommends libpq5 libsqlite3-0 \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --create-home --uid 10001 afterframe
COPY --from=build /usr/local/bundle /usr/local/bundle
COPY --chown=10001:10001 . /app
RUN mkdir -p /app/storage /app/log /app/tmp && chown -R 10001:10001 /app/storage /app/log /app/tmp
USER 10001
EXPOSE 3000
CMD ["sh", "bin/container-start.sh"]
