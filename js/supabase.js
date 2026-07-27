// ===== LinkY101 — Supabase Config =====
const SUPABASE_URL = 'https://xjptxinpsqzljuwqavas.supabase.co';
const SUPABASE_KEY = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InhqcHR4aW5wc3F6bGp1d3FhdmFzIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODMxMDExODMsImV4cCI6MjA5ODY3NzE4M30.Lj9V-aFulhPDdYtOLF-L7QDtTs8FDUZeh2pGYIj-f8s';

let sb;

function initSupabase() {
  const { createClient } = window.supabase || supabase;
  sb = createClient(SUPABASE_URL, SUPABASE_KEY);
  return sb;
}

// ===== SMALL UI HELPERS (shared across pages with a form + loading/error UI) =====
function escapeHtml(s) {
  return String(s == null ? '' : s).replace(/[&<>"']/g, function (c) {
    return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c];
  });
}

// Shared "this list is loading" / "this list failed to load" markup, so a
// Supabase error never silently renders identically to a genuinely empty
// list. retryFnName, if given, must be a globally-reachable function name
// (e.g. the page's own loadX() function) that re-runs the failed fetch.
function loadingStateHTML(label) {
  return '<div class="ly-loading-state"><div class="ly-spinner"></div><div>' + escapeHtml(label || 'Loading…') + '</div></div>';
}
function errorStateHTML(retryFnName, message) {
  return '<div class="ly-error-state">' +
    '<div class="ly-error-icon">⚠️</div>' +
    '<div class="ly-error-title">Something went wrong</div>' +
    '<div class="ly-error-sub">' + escapeHtml(message || "We couldn't load this. Check your connection and try again.") + '</div>' +
    (retryFnName ? '<button class="ly-retry-btn" onclick="' + retryFnName + '()">↻ Try again</button>' : '') +
  '</div>';
}

function showError(id, message) {
  const el = document.getElementById(id);
  if (!el) return;
  el.textContent = message;
  el.classList.add('show');
}
function clearError(id) {
  const el = document.getElementById(id);
  if (!el) return;
  el.textContent = '';
  el.classList.remove('show');
}
function setLoading(btn, loading, loadingText) {
  if (loading) {
    btn.dataset.originalText = btn.innerHTML;
    btn.disabled = true;
    btn.innerHTML = '<span class="spinner"></span>' + (loadingText || 'Please wait…');
  } else {
    btn.disabled = false;
    if (btn.dataset.originalText) btn.innerHTML = btn.dataset.originalText;
  }
}

// ===== POSTS =====
async function getPosts(category) {
  let query = sb.from('posts').select('*').order('created_at', { ascending: false });
  if (category && category !== 'All') {
    query = query.eq('category', category);
  }
  const { data, error } = await query;
  if (error) { console.error('Error fetching posts:', error); return { posts: [], error: true }; }
  return { posts: data || [], error: false };
}

async function createPost(postData) {
  const { data, error } = await sb.from('posts').insert([postData]).select();
  if (error) { console.error('Error creating post:', error); return null; }
  return data ? data[0] : null;
}

// ===== USERS =====
async function getUsers(role) {
  let query = sb.from('users').select('*');
  if (role) {
    query = query.eq('role', role);
  }
  const { data, error } = await query;
  if (error) { console.error('Error fetching users:', error); return []; }
  return data || [];
}

async function getUsersByRoles(roles) {
  const { data, error } = await sb.from('users').select('*').in('role', roles);
  if (error) { console.error('Error fetching users:', error); return []; }
  return data || [];
}

// ===== AUTH =====
async function signUpAccount(email, password, profileData) {
  const { data, error } = await sb.auth.signUp({ email, password });
  if (error) return { error };

  const authUserId = data.user ? data.user.id : null;
  const needsConfirmation = !data.session;
  const row = Object.assign({ email, auth_user_id: authUserId }, profileData);

  if (needsConfirmation) {
    // No active session yet (email confirmation required) — stash the profile
    // and create it for real on first login, once we have a session to insert under.
    localStorage.setItem('linky_pending_profile_' + email.toLowerCase(), JSON.stringify(row));
    return { needsConfirmation: true };
  }

  const { error: profileError } = await sb.from('profiles').insert([row]);
  if (profileError) return { error: profileError };
  return { data: row };
}

async function signInAccount(email, password) {
  const { data, error } = await sb.auth.signInWithPassword({ email, password });
  if (error) return { error };

  const userId = data.user.id;
  let profile = null;
  const { data: existing } = await sb.from('profiles').select('*').eq('auth_user_id', userId).maybeSingle();
  profile = existing;

  if (!profile) {
    const pendingKey = 'linky_pending_profile_' + email.toLowerCase();
    const pending = localStorage.getItem(pendingKey);
    if (pending) {
      const row = JSON.parse(pending);
      row.auth_user_id = userId;
      const { data: created } = await sb.from('profiles').insert([row]).select().maybeSingle();
      profile = created;
      localStorage.removeItem(pendingKey);
    }
  }

  return { data: { user: data.user, profile } };
}

// Counts accepted connections between profileId and founder-role profiles.
async function countFoundersHelped(profileId) {
  const connRes = await sb.from('connections').select('requester_id,recipient_id')
    .or('requester_id.eq.' + profileId + ',recipient_id.eq.' + profileId)
    .eq('status', 'accepted');
  const connections = connRes.data || [];
  const counterpartIds = connections.map(c => c.requester_id === profileId ? c.recipient_id : c.requester_id);
  if (!counterpartIds.length) return 0;
  const cpRes = await sb.from('profiles').select('id,role').in('id', counterpartIds);
  return (cpRes.data || []).filter(cp => cp.role === 'founder').length;
}

// Redirects to index.html if there's no active session. Call on every protected page.
async function requireAuth() {
  initSupabase();
  const { data } = await sb.auth.getSession();
  if (!data.session) {
    window.location.replace('index.html');
    return null;
  }
  return data.session;
}

// Fetches the logged-in user's profile and redirects away if their role doesn't match.
// Assumes requireAuth()/auth-guard.js already ran, so a session is expected to exist.
async function requireRole(role, redirectTo) {
  const sessionRes = await sb.auth.getSession();
  const session = sessionRes.data.session;
  if (!session) return null; // auth-guard.js already handles the no-session case

  const res = await sb.from('profiles').select('*').eq('auth_user_id', session.user.id).maybeSingle();
  const profile = res.data;
  if (!profile || profile.role !== role) {
    window.location.replace(redirectTo || 'feed.html');
    return null;
  }
  return profile;
}

async function logout() {
  if (sb) await sb.auth.signOut();
  window.location.href = 'index.html';
}

function friendlyAuthError(error) {
  if (!error) return 'Something went wrong. Please try again.';
  const msg = (error.message || '').toLowerCase();
  if (msg.includes('already registered') || msg.includes('already exists')) {
    return 'That email is already registered. Try logging in instead.';
  }
  if (msg.includes('invalid login credentials')) {
    return 'Incorrect email or password.';
  }
  if (msg.includes('password') && (msg.includes('character') || msg.includes('short') || msg.includes('length'))) {
    return 'Password must be at least 6 characters.';
  }
  if (msg.includes('valid email') || msg.includes('invalid email')) {
    return 'Please enter a valid email address.';
  }
  if (msg.includes('rate limit')) {
    return 'Too many attempts. Please wait a moment and try again.';
  }
  return error.message || 'Something went wrong. Please try again.';
}

// ===== HELPER: Render a post card =====
function renderPostHTML(post) {
  const categoryColors = {
    'Idea Drop': { bg: '#e0f2fe', color: '#0369a1', emoji: '💡' },
    'Need Help': { bg: '#fce7f3', color: '#9d174d', emoji: '🆘' },
    'Win': { bg: '#fef3c7', color: '#92400e', emoji: '🏆' },
    'Getting Started': { bg: '#d1fae5', color: '#065f46', emoji: '🚀' },
    'Would You Invest?': { bg: '#ede9fe', color: '#6d28d9', emoji: '💰' },
  };

  const cat = categoryColors[post.category] || { bg: '#fef3c7', color: '#92400e', emoji: '💬' };
  const reactions = post.reactions || {};
  const totalReactions = Object.values(reactions).reduce((a, b) => a + b, 0);
  const comments = post.comments || [];
  const borderColors = ['#ff6b9d', '#4ade80', '#38bdf8', '#eab308', '#a78bfa', '#f97316'];
  const borderColor = borderColors[Math.floor(Math.random() * borderColors.length)];
  const timeAgo = getTimeAgo(post.created_at);

  return `
    <div class="post-card" style="border-left-color:${borderColor}">
      <div class="post-header">
        <div class="post-avatar" style="background:${post.av_color || '#0f172a'};color:white">${post.initials || '??'}</div>
        <div class="post-meta">
          <div class="post-name">${post.author || 'Anonymous'} <span class="badge badge-green" style="font-size:10px">${getRoleBadge(post.role)}</span></div>
          <div class="post-info">📍 NEL · ${timeAgo}</div>
        </div>
      </div>
      ${post.category ? `<div class="post-tag" style="background:${cat.bg};color:${cat.color}">${cat.emoji} ${post.category}</div>` : ''}
      <div class="post-body">${post.text || ''}</div>
      <div class="post-actions">
        <button>🔥 ${totalReactions}</button>
        <button>💬 ${comments.length}</button>
        <button>🔄 Share</button>
      </div>
    </div>
  `;
}

function getRoleBadge(role) {
  switch (role) {
    case 'founder': return '🚀 Founder';
    case 'rising': return '🌱 Rising';
    case 'mentor': return '🤝 Mentor';
    case 'ambassador': return '🌟 Ambassador';
    case 'school': return '🏫 School';
    default: return '🚀 Founder';
  }
}

// Populates the #nav-user avatar/name/role in the top nav from a profiles row.
function renderNavUser(profile) {
  const avatar = document.getElementById('nav-user-avatar');
  const name = document.getElementById('nav-user-name');
  const role = document.getElementById('nav-user-role');
  if (!avatar || !name || !role) return;

  if (!profile) {
    avatar.textContent = '?';
    name.textContent = 'Your Account';
    role.textContent = '';
    return;
  }

  avatar.textContent = profile.initials || initialsOf(profile.name || '');
  avatar.style.background = profile.role_color || '#0f172a';
  name.textContent = profile.name || 'Your Account';
  role.textContent = getRoleBadge(profile.role);

  const navUser = document.getElementById('nav-user');
  if (navUser && profile.id) {
    navUser.style.cursor = 'pointer';
    navUser.title = 'View your profile';
    navUser.onclick = function () { window.location.href = 'profile.html?id=' + profile.id; };
  }
}

// Shows a small red dot on the nav avatar when the user has pending
// incoming connection requests. Safe to call on any page — no-ops if
// #nav-user isn't present, and works even if connections.html isn't
// linked from that page's nav.
async function renderConnectionsDot(profile) {
  if (!profile) return;
  const navUser = document.getElementById('nav-user');
  if (!navUser) return;

  const res = await sb.from('connections').select('id').eq('recipient_id', profile.id).eq('status', 'pending');
  const count = (res.data || []).length;

  let dot = document.getElementById('nav-connections-dot');
  if (count > 0) {
    if (!dot) {
      dot = document.createElement('span');
      dot.id = 'nav-connections-dot';
      dot.style.cssText = 'position:absolute;top:0;right:0;width:11px;height:11px;border-radius:50%;background:#ef4444;border:2px solid white;cursor:pointer;z-index:5;';
      navUser.style.position = 'relative';
      navUser.appendChild(dot);
    }
    dot.title = count + ' pending connection request' + (count > 1 ? 's' : '');
    dot.onclick = function (e) { e.stopPropagation(); window.location.href = 'connections.html'; };
  } else if (dot) {
    dot.remove();
  }
}

// Reuses a page's existing .bell-btn if it has one (repointing it at
// notifications.html instead of the old hardcoded dropdown), or creates one
// next to the nav avatar if the page doesn't have a bell at all. Shows the
// real unread count as a numeric badge.
async function renderNotificationBell(profile) {
  if (!profile) return;
  const navUser = document.getElementById('nav-user');
  if (!navUser) return;

  const res = await sb.from('notifications').select('id').eq('profile_id', profile.id).eq('read', false);
  const count = (res.data || []).length;

  let bell = document.querySelector('.bell-btn');
  if (!bell) {
    bell = document.createElement('button');
    bell.type = 'button';
    bell.className = 'bell-btn';
    bell.innerHTML = '🔔';
    navUser.parentNode.insertBefore(bell, navUser);
  }
  bell.style.position = 'relative';
  bell.onclick = function (e) { e.stopPropagation(); window.location.href = 'notifications.html'; };

  const oldDot = bell.querySelector('.bell-dot');
  if (oldDot) oldDot.style.display = 'none';

  let badge = bell.querySelector('.bell-count-badge');
  if (count > 0) {
    if (!badge) {
      badge = document.createElement('span');
      badge.className = 'bell-count-badge';
      badge.style.cssText = 'position:absolute;top:-4px;right:-4px;min-width:16px;height:16px;padding:0 4px;border-radius:99px;background:#ef4444;color:white;font-size:10px;font-weight:800;display:flex;align-items:center;justify-content:center;line-height:1;';
      bell.appendChild(badge);
    }
    badge.textContent = count > 9 ? '9+' : String(count);
    bell.title = count + ' unread notification' + (count > 1 ? 's' : '');
  } else {
    if (badge) badge.remove();
    bell.title = 'Notifications';
  }
}

// Searches profiles, posts, opportunities, and lessons for `term`.
// Matching is done client-side (tables are small, pilot-scale) so any
// characters the user types are safe — no PostgREST filter-string escaping
// to worry about. Excludes under-16 founders still pending consent.
async function performGlobalSearch(term, limitPerType) {
  limitPerType = limitPerType || 30;
  const q = (term || '').trim().toLowerCase();
  if (!q) return { people: [], posts: [], opportunities: [], lessons: [], error: false };

  let profilesRes, postsRes, oppsRes, lessonsRes;
  try {
    [profilesRes, postsRes, oppsRes, lessonsRes] = await Promise.all([
      sb.from('profiles').select('id,name,role,role_color,initials,bio,location,skills').neq('status', 'pending_consent'),
      sb.from('posts').select('id,text,author,initials,av_color,created_at').order('created_at', { ascending: false }).limit(300),
      sb.from('opportunities').select('id,title,organisation,description,type'),
      sb.from('lessons').select('id,title,description,category,emoji')
    ]);
  } catch (e) {
    console.error('Search failed:', e);
    return { people: [], posts: [], opportunities: [], lessons: [], error: true };
  }

  // All four run independently — one table having an issue shouldn't blank out
  // the others, but we still want to know a full result set wasn't returned.
  const anyError = !!(profilesRes.error || postsRes.error || oppsRes.error || lessonsRes.error);

  function matches(str) { return !!str && String(str).toLowerCase().includes(q); }

  const people = (profilesRes.data || []).filter(function (p) {
    return matches(p.name) || matches(p.bio) || matches(p.location) || (Array.isArray(p.skills) && p.skills.some(matches));
  }).slice(0, limitPerType);

  const posts = (postsRes.data || []).filter(function (p) {
    return matches(p.text) || matches(p.author);
  }).slice(0, limitPerType);

  const opportunities = (oppsRes.data || []).filter(function (o) {
    return matches(o.title) || matches(o.description) || matches(o.organisation);
  }).slice(0, limitPerType);

  const lessons = (lessonsRes.data || []).filter(function (l) {
    return matches(l.title) || matches(l.description) || matches(l.category);
  }).slice(0, limitPerType);

  return { people: people, posts: posts, opportunities: opportunities, lessons: lessons, error: anyError };
}

function renderSearchDropdownHTML(results, term) {
  const total = results.people.length + results.posts.length + results.opportunities.length + results.lessons.length;

  function section(label, items, renderItem) {
    if (!items.length) return '';
    return '<div class="gsd-section-label">' + label + '</div>' + items.slice(0, 3).map(renderItem).join('');
  }

  let html = '';
  html += section('👤 People', results.people, function (p) {
    return '<a class="gsd-item" href="profile.html?id=' + p.id + '">' +
      '<span class="gsd-avatar" style="background:' + (p.role_color || '#0f172a') + '">' + escapeHtml(p.initials || '??') + '</span>' +
      '<span class="gsd-text"><span class="gsd-title">' + escapeHtml(p.name || 'Unnamed') + '</span><span class="gsd-sub">' + getRoleBadge(p.role) + '</span></span></a>';
  });
  html += section('📝 Posts', results.posts, function (p) {
    const snippet = (p.text || '').slice(0, 60) + ((p.text || '').length > 60 ? '…' : '');
    return '<a class="gsd-item" href="feed.html">' +
      '<span class="gsd-avatar" style="background:' + (p.av_color || '#0f172a') + '">' + escapeHtml(p.initials || '??') + '</span>' +
      '<span class="gsd-text"><span class="gsd-title">' + escapeHtml(p.author || 'Post') + '</span><span class="gsd-sub">' + escapeHtml(snippet) + '</span></span></a>';
  });
  html += section('💼 Opportunities', results.opportunities, function (o) {
    return '<a class="gsd-item" href="opportunities.html">' +
      '<span class="gsd-avatar" style="background:#e0f2fe">💼</span>' +
      '<span class="gsd-text"><span class="gsd-title">' + escapeHtml(o.title) + '</span><span class="gsd-sub">' + escapeHtml(o.organisation || o.type || '') + '</span></span></a>';
  });
  html += section('📚 Lessons', results.lessons, function (l) {
    return '<a class="gsd-item" href="learn.html">' +
      '<span class="gsd-avatar" style="background:#fce7f3">' + (l.emoji || '📚') + '</span>' +
      '<span class="gsd-text"><span class="gsd-title">' + escapeHtml(l.title) + '</span><span class="gsd-sub">' + escapeHtml(l.category || '') + '</span></span></a>';
  });

  if (total === 0) html = '<div class="gsd-empty">No results for "' + escapeHtml(term) + '"</div>';
  html += '<a class="gsd-see-all" href="search-results.html?q=' + encodeURIComponent(term) + '">See all results for "' + escapeHtml(term) + '" →</a>';
  return html;
}

// Wires up the .topnav-search input for sitewide search: Enter goes to
// search-results.html, typing shows a live dropdown preview. Leaves
// discover.html's search input alone — it already does its own local
// person-card filtering, which this would otherwise clobber.
function wireGlobalSearch() {
  const input = document.querySelector('.topnav-search input');
  if (!input || input.id === 'discover-search' || input.dataset.searchWired) return;
  input.dataset.searchWired = '1';

  const wrap = input.closest('.topnav-search');
  wrap.style.position = 'relative';

  const dropdown = document.createElement('div');
  dropdown.className = 'global-search-dropdown';
  wrap.appendChild(dropdown);

  let debounceTimer = null;

  function goToResults() {
    const q = input.value.trim();
    if (!q) return;
    window.location.href = 'search-results.html?q=' + encodeURIComponent(q);
  }

  input.addEventListener('keydown', function (e) {
    if (e.key === 'Enter') { e.preventDefault(); goToResults(); }
    else if (e.key === 'Escape') { dropdown.style.display = 'none'; input.blur(); }
  });

  input.addEventListener('input', function () {
    clearTimeout(debounceTimer);
    const q = input.value.trim();
    if (q.length < 2) { dropdown.style.display = 'none'; return; }
    debounceTimer = setTimeout(async function () {
      const results = await performGlobalSearch(q, 30);
      dropdown.innerHTML = renderSearchDropdownHTML(results, q);
      dropdown.style.display = 'block';
    }, 250);
  });

  document.addEventListener('click', function (e) {
    if (!wrap.contains(e.target)) dropdown.style.display = 'none';
  });
}

// Injects a hamburger button that toggles .topnav-links into a dropdown
// menu below the 768px breakpoint (see the matching CSS in styles.css).
// Safe to call on any page — no-ops if there's no .topnav-links to control
// (the public marketing pages only have a bare logo + CTA, nothing to collapse).
function wireMobileNav() {
  const topnav = document.querySelector('.topnav');
  const links = document.querySelector('.topnav-links');
  if (!topnav || !links || topnav.querySelector('.hamburger-btn')) return;

  // Move the search box (global search, or discover.html's local one) into
  // the dropdown instead of just hiding it — otherwise search is unreachable
  // on any screen narrow enough to trigger the hamburger. On desktop this
  // still renders as the first item in the links row, same as before.
  const searchBox = document.querySelector('.topnav-search');
  if (searchBox) links.insertBefore(searchBox, links.firstChild);

  const btn = document.createElement('button');
  btn.type = 'button';
  btn.className = 'hamburger-btn';
  btn.setAttribute('aria-label', 'Menu');
  btn.textContent = '☰';
  topnav.insertBefore(btn, links);

  function closeMenu() {
    links.classList.remove('open');
    btn.textContent = '☰';
  }

  btn.onclick = function (e) {
    e.stopPropagation();
    const isOpen = links.classList.toggle('open');
    btn.textContent = isOpen ? '✕' : '☰';
  };

  links.querySelectorAll('a').forEach(function (a) {
    a.addEventListener('click', closeMenu);
  });

  document.addEventListener('click', function (e) {
    if (links.classList.contains('open') && !links.contains(e.target) && e.target !== btn) closeMenu();
  });
}

function initialsOf(name) {
  return name.split(' ').filter(Boolean).map(w => w[0]).join('').toUpperCase().slice(0, 2);
}

function getTimeAgo(dateStr) {
  if (!dateStr) return 'Just now';
  const now = new Date();
  const then = new Date(dateStr);
  const diff = Math.floor((now - then) / 1000);
  if (diff < 60) return 'Just now';
  if (diff < 3600) return Math.floor(diff / 60) + 'm ago';
  if (diff < 86400) return Math.floor(diff / 3600) + 'h ago';
  if (diff < 604800) return Math.floor(diff / 86400) + 'd ago';
  return then.toLocaleDateString();
}
