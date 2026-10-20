package api

// UnlockScreenHTML is the self-contained, mobile-first unlock page served to unauthenticated visitors.
const UnlockScreenHTML = `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
  <title>SpinBite &bull; Private Access</title>
  <style>
    :root {
      --bg: #0b0f19;
      --card-bg: rgba(17, 24, 39, 0.92);
      --border: rgba(245, 158, 11, 0.22);
      --gold: #f59e0b;
      --gold-hover: #d97706;
      --text-main: #f9fafb;
      --text-muted: #9ca3af;
      --danger: #ef4444;
      --danger-bg: rgba(239, 68, 68, 0.12);
      --success: #10b981;
    }
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body {
      background-color: var(--bg);
      color: var(--text-main);
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif;
      min-height: 100vh;
      display: flex;
      flex-direction: column;
      align-items: center;
      justify-content: center;
      padding: 1.25rem;
      background-image: 
        radial-gradient(circle at 50% 15%, rgba(245, 158, 11, 0.12), transparent 45%),
        radial-gradient(circle at 85% 85%, rgba(217, 119, 6, 0.08), transparent 40%);
    }
    .card {
      background: var(--card-bg);
      backdrop-filter: blur(12px);
      -webkit-backdrop-filter: blur(12px);
      border: 1px solid var(--border);
      border-radius: 1.25rem;
      padding: 2rem 1.5rem;
      width: 100%;
      max-width: 440px;
      box-shadow: 0 20px 40px -15px rgba(0, 0, 0, 0.6), 0 0 30px -10px rgba(245, 158, 11, 0.15);
      text-align: center;
    }
    .badge {
      display: inline-flex;
      align-items: center;
      gap: 0.35rem;
      background: rgba(245, 158, 11, 0.15);
      color: var(--gold);
      font-size: 0.75rem;
      font-weight: 700;
      letter-spacing: 0.05em;
      text-transform: uppercase;
      padding: 0.3rem 0.75rem;
      border-radius: 9999px;
      border: 1px solid rgba(245, 158, 11, 0.3);
      margin-bottom: 1.25rem;
    }
    .logo {
      font-size: 2rem;
      line-height: 1;
      margin-bottom: 0.5rem;
    }
    h1 {
      font-size: 1.5rem;
      font-weight: 700;
      letter-spacing: -0.02em;
      margin-bottom: 0.5rem;
    }
    p.desc {
      color: var(--text-muted);
      font-size: 0.875rem;
      line-height: 1.45;
      margin-bottom: 1.5rem;
    }
    .input-group {
      position: relative;
      margin-bottom: 1rem;
      text-align: left;
    }
    label {
      display: block;
      font-size: 0.75rem;
      font-weight: 600;
      color: var(--text-muted);
      text-transform: uppercase;
      letter-spacing: 0.04em;
      margin-bottom: 0.35rem;
    }
    .input-wrapper {
      position: relative;
      display: flex;
      align-items: center;
    }
    input[type="password"], input[type="text"] {
      width: 100%;
      background: #1f2937;
      border: 1px solid #374151;
      color: var(--text-main);
      padding: 0.85rem 2.85rem 0.85rem 0.85rem;
      font-size: 0.95rem;
      border-radius: 0.75rem;
      outline: none;
      transition: border-color 0.15s ease, box-shadow 0.15s ease;
      font-family: inherit;
    }
    input:focus {
      border-color: var(--gold);
      box-shadow: 0 0 0 3px rgba(245, 158, 11, 0.25);
    }
    .toggle-vis {
      position: absolute;
      right: 0.75rem;
      background: transparent;
      border: none;
      color: var(--text-muted);
      cursor: pointer;
      font-size: 0.9rem;
      padding: 0.25rem;
    }
    .btn {
      width: 100%;
      display: flex;
      align-items: center;
      justify-content: center;
      gap: 0.5rem;
      padding: 0.85rem 1.25rem;
      font-size: 0.95rem;
      font-weight: 600;
      border-radius: 0.75rem;
      border: none;
      cursor: pointer;
      transition: all 0.15s ease;
      font-family: inherit;
    }
    .btn-primary {
      background: linear-gradient(135deg, var(--gold), var(--gold-hover));
      color: #111827;
      margin-top: 0.5rem;
    }
    .btn-primary:active {
      transform: scale(0.98);
    }
    .btn-secondary {
      background: #1f2937;
      color: var(--text-main);
      border: 1px solid #374151;
      margin-top: 0.75rem;
      font-size: 0.85rem;
      padding: 0.65rem 1rem;
    }
    .btn-secondary:hover {
      background: #374151;
    }
    .alert {
      margin-top: 1rem;
      padding: 0.75rem 1rem;
      border-radius: 0.65rem;
      font-size: 0.85rem;
      display: none;
      text-align: left;
      line-height: 1.4;
    }
    .alert-error {
      background: var(--danger-bg);
      border: 1px solid rgba(239, 68, 68, 0.3);
      color: #fca5a5;
    }
    .alert-info {
      background: rgba(245, 158, 11, 0.1);
      border: 1px solid rgba(245, 158, 11, 0.25);
      color: #fde68a;
    }
    .spinner {
      width: 18px;
      height: 18px;
      border: 2px solid rgba(17, 24, 39, 0.3);
      border-top-color: #111827;
      border-radius: 50%;
      animation: spin 0.8s linear infinite;
    }
    @keyframes spin { to { transform: rotate(360deg); } }
    .footer {
      margin-top: 1.5rem;
      font-size: 0.75rem;
      color: var(--text-muted);
    }
  </style>
</head>
<body>
  <div class="card">
    <div class="badge">&#128274; Gatekeeper Access</div>
    <div class="logo">&#127920;</div>
    <h1>SpinBite Private Web</h1>
    <p class="desc">Enter the 256-character access passphrase to unlock the mobile web client on this device.</p>

    <div id="alertBox" class="alert"></div>

    <form id="authForm">
      <div class="input-group">
        <label for="passphrase">Access Passphrase</label>
        <div class="input-wrapper">
          <input type="password" id="passphrase" name="passphrase" autocomplete="current-password" placeholder="Paste 256-character passphrase" required />
          <button type="button" id="toggleBtn" class="toggle-vis" title="Toggle visibility">&#128065;</button>
        </div>
      </div>

      <button type="submit" id="submitBtn" class="btn btn-primary">
        <span id="btnText">Unlock Session</span>
      </button>

      <button type="button" id="pasteBtn" class="btn btn-secondary">
        &#128203; Paste from Clipboard
      </button>
    </form>

    <div class="footer">Session auto-persists in local storage &bull; Protected by Auth Rate Limiter</div>
  </div>

  <script>
    const STORAGE_KEY = 'spinbite_henry_key';
    const form = document.getElementById('authForm');
    const input = document.getElementById('passphrase');
    const alertBox = document.getElementById('alertBox');
    const submitBtn = document.getElementById('submitBtn');
    const btnText = document.getElementById('btnText');
    const pasteBtn = document.getElementById('pasteBtn');
    const toggleBtn = document.getElementById('toggleBtn');

    toggleBtn.addEventListener('click', () => {
      input.type = input.type === 'password' ? 'text' : 'password';
    });

    pasteBtn.addEventListener('click', async () => {
      try {
        const text = await navigator.clipboard.readText();
        if (text) {
          input.value = text.trim();
          showAlert('Passphrase pasted. Submitting...', 'info');
          performAuth(input.value);
        }
      } catch (err) {
        showAlert('Clipboard access not allowed. Please paste directly into the box.', 'error');
      }
    });

    form.addEventListener('submit', (e) => {
      e.preventDefault();
      const key = input.value.trim();
      if (!key) return;
      performAuth(key);
    });

    function showAlert(msg, type) {
      alertBox.textContent = msg;
      alertBox.className = 'alert ' + (type === 'error' ? 'alert-error' : 'alert-info');
      alertBox.style.display = 'block';
    }

    function hideAlert() {
      alertBox.style.display = 'none';
    }

    async function performAuth(passphrase) {
      hideAlert();
      submitBtn.disabled = true;
      btnText.innerHTML = '<span class="spinner"></span> Verifying...';

      try {
        const resp = await fetch('/auth', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          credentials: 'include',
          body: JSON.stringify({ passphrase })
        });

        if (resp.ok) {
          localStorage.setItem(STORAGE_KEY, passphrase);
          sessionStorage.removeItem('auth_in_progress');
          showAlert('Access granted. Loading SpinBite...', 'info');
          setTimeout(() => {
            window.location.replace('/');
          }, 300);
        } else if (resp.status === 429) {
          showAlert('Too many failed attempts. Locked out for 15 minutes by rate limiter.', 'error');
          submitBtn.disabled = false;
          btnText.textContent = 'Unlock Session';
        } else {
          localStorage.removeItem(STORAGE_KEY);
          sessionStorage.removeItem('auth_in_progress');
          showAlert('Invalid access passphrase. Please verify your secret key.', 'error');
          submitBtn.disabled = false;
          btnText.textContent = 'Unlock Session';
        }
      } catch (err) {
        showAlert('Network connection error. Check backend server status.', 'error');
        submitBtn.disabled = false;
        btnText.textContent = 'Unlock Session';
      }
    }

    // Auto-onboard via ?key= URL parameter or localStorage
    (function init() {
      const urlParams = new URLSearchParams(window.location.search);
      const urlKey = urlParams.get('key');
      if (urlKey) {
        input.value = urlKey.trim();
        window.history.replaceState({}, '', window.location.pathname);
        showAlert('Validating onboarding key...', 'info');
        performAuth(input.value);
        return;
      }

      if (sessionStorage.getItem('auth_in_progress')) {
        sessionStorage.removeItem('auth_in_progress');
        return;
      }

      const savedKey = localStorage.getItem(STORAGE_KEY);
      if (savedKey) {
        input.value = savedKey;
        sessionStorage.setItem('auth_in_progress', '1');
        showAlert('Auto-authenticating with saved passphrase...', 'info');
        performAuth(savedKey);
      }
    })();
  </script>
</body>
</html>
`
