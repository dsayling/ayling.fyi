# Build stage: resume page from the gist, then the Docusaurus site
FROM node:26 AS build
WORKDIR /app

# Yarn is not in the node:26 image (corepack was unbundled in Node 25+);
# GitHub runners preinstall it, the Docker image needs it installed
RUN npm install -g yarn

ARG RESUME_GIST_ID=1d37721f321070f6018947bfc4a8e9a5

RUN npm install -g resumed jsonresume-theme-kendall

# GH_TOKEN is a build secret (flyctl deploy --build-secret GH_TOKEN=...), never baked into the image
RUN --mount=type=secret,id=GH_TOKEN \
    set -e; \
    if [ -s /run/secrets/GH_TOKEN ]; then \
      curl -fsSL -H "Authorization: Bearer $(cat /run/secrets/GH_TOKEN)" \
        "https://api.github.com/gists/${RESUME_GIST_ID}" -o /tmp/gist.json; \
    else \
      curl -fsSL "https://api.github.com/gists/${RESUME_GIST_ID}" -o /tmp/gist.json; \
    fi; \
    node -e 'const g = require("/tmp/gist.json"); process.stdout.write(g.files["resume.json"].content)' > /tmp/resume.json; \
    rm /tmp/gist.json

COPY package.json yarn.lock ./
RUN yarn install --frozen-lockfile

COPY . .
RUN cd /tmp && resumed --theme jsonresume-theme-kendall && mv /tmp/resume.html /app/static/resume.html
RUN yarn build

# Final stage: static server
FROM caddy:2-alpine
COPY Caddyfile /etc/caddy/Caddyfile
COPY --from=build /app/build /srv
EXPOSE 8080
