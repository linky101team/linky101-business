// ===== LinkY101 — Supabase Config =====
const SUPABASE_URL = 'https://xjptxinpsqzljuwqavas.supabase.co';
const SUPABASE_KEY = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InhqcHR4aW5wc3F6bGp1d3FhdmFzIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODMxMDExODMsImV4cCI6MjA5ODY3NzE4M30.Lj9V-aFulhPDdYtOLF-L7QDtTs8FDUZeh2pGYIj-f8s';

let sb;

function initSupabase() {
  const { createClient } = window.supabase || supabase;
  sb = createClient(SUPABASE_URL, SUPABASE_KEY);
  return sb;
}

// ===== POSTS =====
async function getPosts(category) {
  let query = sb.from('posts').select('*').order('created_at', { ascending: false });
  if (category && category !== 'All') {
    query = query.eq('category', category);
  }
  const { data, error } = await query;
  if (error) { console.error('Error fetching posts:', error); return []; }
  return data || [];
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
    case 'ambassador': return '🌟 Ambassador';
    case 'school': return '🏫 School';
    default: return '🚀 Founder';
  }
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
