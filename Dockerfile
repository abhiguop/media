# Production Dockerfile for Node.js Express backend
FROM node:18-alpine AS base

WORKDIR /usr/src/app

# Install dependencies (only production deps)
COPY package*.json ./
RUN npm ci --omit=dev || npm install --only=production

# Copy application source
COPY backend ./backend

# Expose port
ENV PORT=4000
EXPOSE 4000

# Start the application
CMD ["node", "backend/server.js"]
