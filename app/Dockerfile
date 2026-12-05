# Dockerfile utilise dans le fork LouaySaidani/Netflix-clone.
# Modification par rapport a l'original : node:16 -> node:18 et --ignore-engines,
# car une dependance (node-releases) exige desormais Node >= 18.
# La cle TMDB est passee au build par Jenkins (--build-arg), jamais ecrite ici.

FROM node:18-alpine as builder
WORKDIR /app
COPY ./package.json .
COPY ./yarn.lock .
RUN yarn install --ignore-engines
COPY . .
ARG TMDB_V3_API_KEY
ENV VITE_APP_TMDB_V3_API_KEY=${TMDB_V3_API_KEY}
ENV VITE_APP_API_ENDPOINT_URL="https://api.themoviedb.org/3"
RUN yarn build

FROM nginx:stable-alpine
WORKDIR /usr/share/nginx/html
RUN rm -rf ./*
COPY --from=builder /app/dist .
EXPOSE 80
ENTRYPOINT ["nginx", "-g", "daemon off;"]
