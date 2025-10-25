import Redis from 'ioredis';
import { env } from './env.js';

export const redis = new Redis(env.REDIS_URL, {
  maxRetriesPerRequest: 2,
  enableReadyCheck: true
});

redis.on('error', (error) => {
  // eslint-disable-next-line no-console
  console.error('Redis connection error', error);
});
