import { Pool } from 'pg';
import { env } from '../config/env.js';

export const pgPool = new Pool({ connectionString: env.DATABASE_URL });

pgPool.on('error', (error) => {
  // eslint-disable-next-line no-console
  console.error('Unexpected database error', error);
});
