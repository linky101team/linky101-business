// Include on every protected page, right after js/supabase.js, inside <head>.
// Hides the page until we know the visitor has a session, then reveals it —
// or bounces them to index.html if they don't.
document.documentElement.style.visibility = 'hidden';

// Shown instead of a blank white screen for however long the session check
// takes. It's appended directly to <html> (works even before <body> exists)
// and force-visible so it renders despite the visibility:hidden above.
var lyPageLoader = document.createElement('div');
lyPageLoader.className = 'ly-page-loader';
lyPageLoader.style.visibility = 'visible';
lyPageLoader.innerHTML = '<div class="ly-page-loader-logo">LY</div><div class="ly-spinner"></div>';
document.documentElement.appendChild(lyPageLoader);

function removeLyPageLoader() {
  if (lyPageLoader && lyPageLoader.parentNode) lyPageLoader.parentNode.removeChild(lyPageLoader);
}

requireAuth().then(async function (session) {
  if (!session) { removeLyPageLoader(); return; }
  document.documentElement.style.visibility = 'visible';
  removeLyPageLoader();

  const { data: profile } = await sb.from('profiles').select('*').eq('auth_user_id', session.user.id).maybeSingle();
  renderNavUser(profile);
  renderConnectionsDot(profile);
  renderNotificationBell(profile);
  wireGlobalSearch();
  wireMobileNav();
}).catch(function (err) {
  // If Supabase itself failed to load (CDN blocked, offline, etc.) requireAuth()
  // can throw instead of resolving — without this the page would stay hidden forever.
  console.error('Auth check failed:', err);
  removeLyPageLoader();
  document.documentElement.style.visibility = 'visible';
});
