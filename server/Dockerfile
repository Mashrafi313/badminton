FROM dart:stable AS build
WORKDIR /app
COPY . .
RUN dart pub get && dart compile exe bin/relay.dart -o /relay

FROM scratch
COPY --from=build /runtime/ /
COPY --from=build /relay /relay
EXPOSE 8080
CMD ["/relay"]
