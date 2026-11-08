/** @type {import('tailwindcss').Config} */
export default {
  content: [
    "./index.html",
    "./src/**/*.{js,ts,jsx,tsx}",
  ],
  theme: {
    extend: {
      colors: {
        angkor: {
          white: '#FFFFFF',
          dark: '#171A18',
          gray: '#858C87',
          'light-gray': '#F3F5F3',
          green: '#A9D2B4',
          'pale-green': '#DCEBDD',
          border: '#E5E9E5',
        }
      },
      fontFamily: {
        sans: ['"Kantumruy Pro"', '-apple-system', 'BlinkMacSystemFont', 'sans-serif'],
      }
    },
  },
  plugins: [],
}
