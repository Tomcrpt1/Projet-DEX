import { JsonRpcProvider, Log } from 'ethers';
import { env } from '../config/env.js';
import { logger } from '../config/logger.js';

export type EventHandler = (log: Log) => Promise<void>;

interface ListenerOptions {
  provider?: JsonRpcProvider;
}

export class PoolEventListener {
  private readonly provider: JsonRpcProvider;
  private readonly handlers: Map<string, EventHandler[]> = new Map();

  constructor({ provider }: ListenerOptions = {}) {
    this.provider = provider ?? new JsonRpcProvider(env.RPC_URL);
  }

  on(eventSignature: string, handler: EventHandler) {
    const existing = this.handlers.get(eventSignature) ?? [];
    existing.push(handler);
    this.handlers.set(eventSignature, existing);
  }

  async start(fromBlock?: bigint) {
    const filter = {
      address: [env.FACTORY_ADDRESS, env.REGISTRY_ADDRESS],
      topics: [] as string[]
    };

    this.provider.on(filter, async (log) => {
      await this.dispatch(log);
    });

    if (fromBlock) {
      const logs = await this.provider.getLogs({ ...filter, fromBlock, toBlock: 'latest' });
      for (const log of logs) {
        await this.dispatch(log);
      }
    }

    logger.info({ msg: 'pool listener started' });
  }

  private async dispatch(log: Log) {
    const handlers = this.handlers.get(log.topics[0]);
    if (!handlers?.length) {
      return;
    }

    for (const handler of handlers) {
      try {
        await handler(log);
      } catch (error) {
        logger.error({ err: error, log }, 'handler failure');
      }
    }
  }
}
