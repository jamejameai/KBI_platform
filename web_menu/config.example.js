// Copy to config.js for each deployment. Both values are PUBLIC by design:
// the anon / publishable key only allows calling the three customer
// functions (get_public_menu, place_order, get_order_status). Never put the
// service-role key here.
window.KBI_CONFIG = {
  supabaseUrl: 'https://YOUR-PROJECT.supabase.co',
  anonKey: 'YOUR-ANON-OR-PUBLISHABLE-KEY',
};
