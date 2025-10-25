import { describe, expect, it } from 'vitest';
import { breakdownEmission, computeEmission, DistributionConfig, getEmissionMultiplier, getDayIndex } from '../distribution.js';

const launchDate = new Date('2024-01-01T00:00:00Z');
const config: DistributionConfig = {
  baseEmission: 10_000_000,
  startDate: launchDate,
  decayRate: 0.03
};

describe('getDayIndex', () => {
  it('returns zero on launch day', () => {
    expect(getDayIndex(launchDate, launchDate)).toBe(0);
  });

  it('returns positive difference for later date', () => {
    expect(getDayIndex(launchDate, new Date('2024-01-02T00:00:00Z'))).toBe(1);
  });
});

describe('getEmissionMultiplier', () => {
  it('applies 2x boost for first two weeks', () => {
    expect(getEmissionMultiplier(5)).toBe(2);
  });

  it('applies 1.5x boost until day 45', () => {
    expect(getEmissionMultiplier(20)).toBe(1.5);
  });

  it('applies decay afterwards', () => {
    expect(getEmissionMultiplier(60)).toBeCloseTo(Math.pow(0.97, 2));
  });
});

describe('computeEmission', () => {
  it('returns zero before launch', () => {
    expect(computeEmission(config, new Date('2023-12-31T00:00:00Z'))).toBe(0);
  });

  it('uses base emission on day 46 before decay kicks in', () => {
    expect(computeEmission(config, new Date('2024-02-15T00:00:00Z'))).toBeCloseTo(10_000_000);
  });

  it('applies decay multiples after week boundaries', () => {
    const value = computeEmission(config, new Date('2024-03-15T00:00:00Z'));
    expect(value).toBeGreaterThan(0);
    expect(value).toBeLessThan(10_000_000);
  });
});

describe('breakdownEmission', () => {
  it('splits emissions according to the default slices', () => {
    const breakdown = breakdownEmission(10_000_000);
    expect(breakdown.lp).toBeCloseTo(7_000_000);
    expect(breakdown.swappers).toBeCloseTo(2_500_000);
    expect(breakdown.referrals).toBeCloseTo(500_000);
  });
});
