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
