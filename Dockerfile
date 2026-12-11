# Multi-stage: Vite build → nginx static SPA (+ Nexus Bank APK)
FROM node:20-bookworm-slim AS builder

WORKDIR /app

COPY package*.json ./
RUN npm ci

COPY . .

# Prefer a pre-bundled APK under public/downloads; otherwise fetch at build time.
ARG APK_URL=https://expo.dev/artifacts/eas/9ALYdsqw7evKPon-RsrAo-QMOMSTFo0zf8w8Pivb91Y.apk
ARG APK_NAME=nexus-bank-0.0.1.apk
RUN mkdir -p public/downloads \
  && if [ -s "public/downloads/${APK_NAME}" ]; then \
       echo "Using checked-in APK ${APK_NAME}"; \
     elif [ -s public/downloads/nexus-bank.apk ]; then \
       cp public/downloads/nexus-bank.apk "public/downloads/${APK_NAME}"; \
     else \
       apt-get update \
       && apt-get install -y --no-install-recommends curl ca-certificates \
       && curl -fsSL -o "public/downloads/${APK_NAME}" "${APK_URL}" \
       && rm -rf /var/lib/apt/lists/*; \
     fi \
  && cp "public/downloads/${APK_NAME}" public/downloads/nexus-bank.apk \
  && test -s "public/downloads/${APK_NAME}"

ARG PRO_APK_URL=https://expo.dev/artifacts/eas/XiSwH0jKQQX5M1exhEfz21KTisR6j9iKmiVuWbhZUdw.apk
ARG PRO_APK_NAME=nexus-bank-pro-0.0.1.apk
RUN if [ -s "public/downloads/${PRO_APK_NAME}" ]; then \
      echo "Using checked-in APK ${PRO_APK_NAME}"; \
    elif [ -s public/downloads/nexus-bank-pro.apk ]; then \
      cp public/downloads/nexus-bank-pro.apk "public/downloads/${PRO_APK_NAME}"; \
    elif [ -n "${PRO_APK_URL}" ]; then \
      apt-get update \
      && apt-get install -y --no-install-recommends curl ca-certificates \
      && curl -fsSL -o "public/downloads/${PRO_APK_NAME}" "${PRO_APK_URL}" \
      && rm -rf /var/lib/apt/lists/*; \
    else \
      echo "PRO_APK_URL is required when the professional APK is not in the build context" >&2; \
      exit 1; \
    fi \
  && cp "public/downloads/${PRO_APK_NAME}" public/downloads/nexus-bank-pro.apk \
  && test -s "public/downloads/${PRO_APK_NAME}"

RUN npm run build

FROM nginx:1.27-alpine

COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=builder /app/dist /usr/share/nginx/html

RUN test -s /usr/share/nginx/html/downloads/nexus-bank-0.0.1.apk \
  && test -s /usr/share/nginx/html/downloads/nexus-bank.apk \
  && test -s /usr/share/nginx/html/downloads/nexus-bank-pro-0.0.1.apk \
  && test -s /usr/share/nginx/html/downloads/nexus-bank-pro.apk

EXPOSE 8080

CMD ["nginx", "-g", "daemon off;"]
