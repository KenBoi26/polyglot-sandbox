FROM node:20-alpine
RUN addgroup -S appgroup && adduser -S nonroot -G appgroup
USER nonroot
WORKDIR /app