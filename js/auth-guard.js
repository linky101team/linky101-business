// Include on every protected page, right after js/supabase.js, inside <head>.
// Hides the page until we know the visitor has a session, then reveals it —
// or bounces them to index.html if they don't.
document.documentElement.style.visibility = 'hidden';
requireAuth().then(function (session) {
  if (session) document.documentElement.style.visibility = 'visible';
});
