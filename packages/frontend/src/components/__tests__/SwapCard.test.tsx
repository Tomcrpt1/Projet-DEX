import { fireEvent, render, screen } from '@testing-library/react';
import { describe, expect, it } from 'vitest';
import { SwapCard } from '../SwapCard.js';

describe('SwapCard', () => {
  it('allows token switch', () => {
    render(<SwapCard />);
    const switchButton = screen.getByRole('button', { name: /intervertir/i });
    fireEvent.click(switchButton);
    const selects = screen.getAllByRole('combobox');
    expect(selects[0]).toHaveValue('WETH');
    expect(selects[1]).toHaveValue('HUSD');
  });
});
