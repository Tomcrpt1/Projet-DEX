import 'dotenv/config';
import { z } from 'zod';

const envSchema = z.object({
  PORT: z.coerce.number().min(1).max(65535).default(3001),
  RPC_URL: z.string().url(),
  REGISTRY_ADDRESS: z.string().min(1),
  FACTORY_ADDRESS: z.string().min(1),
  FEE_VAULT_ADDRESS: z.string().min(1),
  DATABASE_URL: z.string().url(),
  REDIS_URL: z.string().url(),
  START_DATE: z.string().min(4)
});

const parsed = envSchema.safeParse(process.env);

if (!parsed.success) {
  // eslint-disable-next-line no-console
  console.error('Invalid environment configuration', parsed.error.format());
  throw new Error('Invalid environment configuration');
}

export const env = parsed.data;
