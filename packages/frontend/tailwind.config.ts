import type { Config } from 'tailwindcss';

const config: Config = {
  darkMode: 'class',
  content: ['./index.html', './src/**/*.{ts,tsx}'],
  theme: {
    extend: {
      colors: {
        syntra: {
          primary: '#5A52FF',
          accent: '#38E6C7'
        }
      }
    }
  }
};

export default config;
