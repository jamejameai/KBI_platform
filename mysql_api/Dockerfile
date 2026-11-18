FROM node:22-alpine

WORKDIR /app

COPY mysql_api/package.json ./
RUN npm install --omit=dev

COPY mysql_api/src ./src
COPY web_menu ./web_menu

ENV PORT=4000
EXPOSE 4000

CMD ["node", "src/server.mjs"]
