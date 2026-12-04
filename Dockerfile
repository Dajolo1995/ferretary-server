# Development image for the API
FROM node:22-alpine

WORKDIR /app

# Copy dependency manifests first to take advantage of layer caching
COPY package*.json ./
RUN npm ci

# Copy the rest of the source code
COPY . .

EXPOSE 3000

# Start nodemon with polling so hot reload works with bind mounts
CMD ["npm", "run", "dev:docker"]
