import { differenceInCalendarDays, startOfDay } from 'date-fns';

export interface DistributionConfig {
  baseEmission: number;
  startDate: Date;
  decayRate: number; // expressed as decimal e.g. 0.03 for 3%
}

export interface DistributionSlices {
  lpShare: number;
  swapperShare: number;
  referralShare: number;
}

export const DEFAULT_SLICES: DistributionSlices = {
  lpShare: 0.7,
  swapperShare: 0.25,
  referralShare: 0.05
};

const BOOST_WINDOWS = [
  { fromDay: 0, toDay: 13, multiplier: 2 },
  { fromDay: 14, toDay: 44, multiplier: 1.5 }
];

const DECAY_START_DAY = 45; // zero-indexed (day 46)

export function getDayIndex(reference: Date, date: Date): number {
  return differenceInCalendarDays(startOfDay(date), startOfDay(reference));
}

export function getEmissionMultiplier(dayIndex: number): number {
  const boostWindow = BOOST_WINDOWS.find((window) => dayIndex >= window.fromDay && dayIndex <= window.toDay);
  if (boostWindow) {
    return boostWindow.multiplier;
  }

  if (dayIndex <= DECAY_START_DAY) {
    return 1;
  }

  const weeksSinceDecay = Math.floor((dayIndex - DECAY_START_DAY) / 7);
  return Math.pow(1 - 0.03, weeksSinceDecay);
}

export function computeEmission(config: DistributionConfig, date: Date): number {
  const dayIndex = getDayIndex(config.startDate, date);
  if (dayIndex < 0) {
    return 0;
  }

  const multiplier = getEmissionMultiplier(dayIndex);
  const emissionWithBoost = config.baseEmission * multiplier;

  if (dayIndex <= DECAY_START_DAY) {
    return emissionWithBoost;
  }

  const weeksSinceDecay = Math.floor((dayIndex - DECAY_START_DAY) / 7);
  const decayFactor = Math.pow(1 - config.decayRate, weeksSinceDecay);
  return emissionWithBoost * decayFactor;
}

export interface DistributionBreakdown {
  total: number;
  lp: number;
  swappers: number;
  referrals: number;
}

export function breakdownEmission(total: number, slices: DistributionSlices = DEFAULT_SLICES): DistributionBreakdown {
  const lp = total * slices.lpShare;
  const swappers = total * slices.swapperShare;
  const referrals = total * slices.referralShare;
  return { total, lp, swappers, referrals };
}
