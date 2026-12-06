# Uma imagem por serviço: docker build --build-arg SERVICE=quiz .
# --- build ---
FROM node:22-alpine AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY tsconfig.json nest-cli.json ./
COPY src ./src
RUN npx tsc -p tsconfig.json

# --- execução ---
FROM node:22-alpine
WORKDIR /app
ENV NODE_ENV=production
COPY package.json package-lock.json ./
RUN npm ci --omit=dev && npm cache clean --force
ARG SERVICE
# Cada imagem leva só o código comum e o do próprio serviço.
COPY --from=build /app/dist/shared ./dist/shared
COPY --from=build /app/dist/apps/${SERVICE} ./dist/apps/${SERVICE}
COPY seed ./seed
ENV SERVICE_NAME=$SERVICE
EXPOSE 3000
USER node
CMD ["sh", "-c", "exec node dist/apps/$SERVICE_NAME/main.js"]
