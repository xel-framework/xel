/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_loading's page: the logo, the clip, the song and their controls. client.luau says when to open,
// when the game is ready and when to stop; this page says when the player goes in, and what
// they chose (volume, mute, keep watching) so that it is theirs next time.
(() => {
  const $ = id => document.getElementById(id);
  const screen = $('screen'), clip = $('clip'), logo = $('logo'), song = new Audio();
  // To client.luau, as XEL's own pages do: a route of the page's own origin.
  const post = (route, data = {}) => fetch(`/${route}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json; charset=UTF-8' },
    body: JSON.stringify(data),
  }).catch(() => {});

  const ICONS = {
    play: '<svg viewBox="0 0 24 24"><path d="M8 5.5v13l10.5-6.5z"/></svg>',
    pause: '<svg viewBox="0 0 24 24"><path d="M7 5h3.5v14H7zM13.5 5H17v14h-3.5z"/></svg>',
    sound: '<svg viewBox="0 0 24 24"><path d="M4 9.5h3.5L12 5.5v13l-4.5-4H4zM15 8.6a4.8 4.8 0 0 1 0 6.8l1.3 1.3a6.6 6.6 0 0 0 0-9.4zM17.6 6a8.4 8.4 0 0 1 0 12l1.3 1.3a10.2 10.2 0 0 0 0-14.6z"/></svg>',
    muted: '<svg viewBox="0 0 24 24"><path d="M4 9.5h3.5L12 5.5v13l-4.5-4H4zM15.2 9.4l1.3-1.3 2.4 2.4 2.4-2.4 1.3 1.3-2.4 2.4 2.4 2.4-1.3 1.3-2.4-2.4-2.4 2.4-1.3-1.3 2.4-2.4z"/></svg>',
    loop: '<svg viewBox="0 0 24 24"><path d="M17 3l3 3-3 3M20 6H8a4 4 0 0 0-4 4v1M7 21l-3-3 3-3M4 18h12a4 4 0 0 0 4-4v-1"/></svg>',
  };

  let words = {};
  let opened = false, ready = false, keep = false, paused = false, muted = false, leaving = false, blocked = false;
  let volume = 0.5, countdown = 0, arrive = 0, alone = 1500, left = 0, timer = null, saving = null;
  let path = null; // of the song's sound, where the game allows one: { ears, low, gain }

  const t = (key, vars = {}) => String(words[key] ?? '').replace(/\{(\w+)\}/g, (all, name) => (name in vars ? vars[name] : all));
  const clamp = (n, lo, hi) => Math.min(hi, Math.max(lo, n));
  // A file of the resource, from its root (the page is in ui/); nothing else.
  const file = path => (typeof path === 'string' && /^[\w-]+(\/[\w-][\w.-]*)*$/.test(path) ? '/' + path : '');
  // The slider goes as the ear hears: half way is a quarter of the power.
  const level = () => (muted ? 0 : volume * volume);
  // How loud the song is: turned down after the waves have heard it, so that a low volume doesn't shrink them.
  function loud(v) {
    if (path) path.gain.gain.setTargetAtTime(v, path.gain.context.currentTime, 0.012);
    else song.volume = v;
  }

  function save() {
    clearTimeout(saving);
    saving = setTimeout(() => post('save', { volume, muted, keep }), 300);
  }

  // ---------------------------------------------------------------- what shows

  // Nothing to watch or hear: the logo alone.
  const bare = () => screen.classList.contains('no-video') && screen.classList.contains('no-music') && !screen.classList.contains('outside');

  function draw() {
    screen.classList.toggle('bare', bare());
    $('enter').textContent = t('enter');
    $('hint').textContent = t('sound');
    $('play').innerHTML = paused ? ICONS.play : ICONS.pause;
    $('play').title = $('play').ariaLabel = paused ? t('play') : t('pause');
    $('mute').innerHTML = muted || volume === 0 ? ICONS.muted : ICONS.sound;
    $('mute').title = $('mute').ariaLabel = muted ? t('unmute') : t('mute');
    $('mute').setAttribute('aria-pressed', String(muted));
    $('volume').value = Math.round(volume * 100);
    $('volume').title = $('volume').ariaLabel = t('volume');
    $('volume').style.setProperty('--fill', `${Math.round(volume * 100)}%`);
    $('keep').hidden = countdown <= 0; // nothing to keep it from going: no button
    $('keep').innerHTML = ICONS.loop;
    $('keep').title = $('keep').ariaLabel = t('keep');
    $('keep').setAttribute('aria-pressed', String(keep));
    // The logo says it loads; and with nothing to watch or hear the screen goes by itself, so no "Ready, Enter".
    $('corner').hidden = (!ready && !line) || (ready && bare());
    $('status').textContent = ready ? t('ready') : t('loading');
    screen.classList.toggle('ready', ready);
    $('count').textContent = ready && !keep && timer ? left : '';
    $('enter').hidden = !ready || bare();
    $('hint').hidden = !blocked || paused || muted;
  }

  // The song's waves round the logo, in the server's colour, as long as there are both.
  let waves = null, waving = true, painted = false, line = false;
  let shape = { radius: 0.262, reach: 0.115, pulse: 1 };
  const colours = ['#4a4d8f', '#c2557d', '#f29cbd', '#ffffff', '#15162b']; // the waves', then the circle's

  // What config.luau says of the looks; client.luau has checked it.
  function dress(look) {
    const css = (name, value) => document.documentElement.style.setProperty(name, value);
    const [middle, half, edge] = look.background;
    css('--ground', half ? `radial-gradient(circle at 50% 46%, ${middle}, ${edge ? `${half} 34%, ${edge}` : half})` : middle);
    css('--logo', look.logoSize);
    css('--circle', look.circleSize);
    // The canvas is as wide as the furthest wave on the strongest beat.
    const radius = 236 * look.circleSize, reach = 104 * look.waveHeight;
    const wide = 2 * (radius * (1 + 0.07 * look.pulse) + reach * 1.5) + 12;
    css('--waves', Math.round(wide));
    shape = { radius: radius / wide, reach: reach / wide, pulse: look.pulse };
    colours[4] = look.circleColour;
    painted = Array.isArray(look.waveColours);
    if (painted) colours.splice(0, 4, ...look.waveColours);
    line = look.loadingLine === true;
    screen.classList.toggle('no-buttons', !look.buttons);
    screen.classList.toggle('no-bars', !look.bars);
  }
  function ring() {
    const wanted = waving && Boolean(path && window.Waves) && !$('cover').hidden && !screen.classList.contains('no-music');
    screen.classList.toggle('song', wanted);
    if (wanted && !waves) {
      waves = Waves($('waves'), path.ears, { colours, ...shape, heard: () => level() > 0, beat: scale => { logo.style.transform = `scale(${scale.toFixed(4)})`; } });
    } else if (!wanted && waves) {
      waves.stop();
      waves = null;
      logo.style.transform = '';
    }
  }

  function theme(accent) {
    if (typeof accent !== 'string' || !/^#[0-9a-f]{6}$/i.test(accent)) return;
    const n = parseInt(accent.slice(1), 16);
    if (!painted) colours[2] = accent;
    if (!painted) colours[1] = `rgb(${[n >> 16, (n >> 8) & 255, n & 255].map((v, i) => Math.round(v * 0.7 + [70, 24, 66][i] * 0.3)).join()})`; // the same, darker
    const light = (0.299 * (n >> 16) + 0.587 * ((n >> 8) & 255) + 0.114 * (n & 255)) / 255;
    document.documentElement.style.setProperty('--accent', accent);
    document.documentElement.style.setProperty('--on-accent', light > 0.6 ? '#23232c' : '#ffffff');
  }

  // ---------------------------------------------------------------- playing

  // The song, as far as the game lets a page play sound by itself: if it doesn't, the first
  // click or key starts it.
  function sing() {
    if (!song.src || paused) return;
    loud(level());
    song.play().then(() => { blocked = false; route(); draw(); }).catch(() => { blocked = true; draw(); });
  }

  function setPaused(on) {
    paused = on;
    post('media', { paused });
    if (paused) {
      clip.pause();
      song.pause();
    } else {
      if (clip.src) clip.play().catch(() => {});
      sing();
    }
    draw();
  }

  function setMuted(on) {
    muted = on;
    loud(level());
    if (!muted) sing();
    save();
    draw();
  }

  function setVolume(v) {
    volume = clamp(Math.round(v * 100) / 100, 0, 1);
    if (volume > 0 && muted) muted = false;
    loud(level());
    sing();
    save();
    draw();
  }

  function setKeep(on) {
    keep = on;
    save();
    if (ready) (keep ? stopCountdown() : startCountdown());
    draw();
  }

  // ---------------------------------------------------------------- ready, and going in

  function stopCountdown() {
    clearInterval(timer);
    timer = null;
  }

  function startCountdown() {
    stopCountdown();
    if (countdown <= 0) return; // it waits for them
    left = countdown;
    timer = setInterval(() => {
      left -= 1;
      if (left <= 0) {
        stopCountdown();
        leave();
      }
      draw();
    }, 1000);
  }

  // The song's path from the start: heard by the waves, then through a filter, wide open, then
  // turned down. On the way in the filter closes, as if the music were further and further away.
  // Made only then, it would cut the song for a moment. Only where the game lets a page make
  // sound this way at once; asleep, it would silence it.
  const FULL = 18000, FAR = 260; // Hz: all of the song, and what is heard of it from afar
  function route() {
    if (path || leaving) return;
    let ctx = null;
    try {
      ctx = new AudioContext();
      if (ctx.state !== 'running') throw new Error('asleep');
      const ears = ctx.createAnalyser(), low = ctx.createBiquadFilter(), gain = ctx.createGain();
      Object.assign(ears, { fftSize: 4096, smoothingTimeConstant: 0.5, minDecibels: -78, maxDecibels: -16 });
      low.type = 'lowpass';
      low.frequency.value = FULL;
      gain.gain.value = level();
      ctx.createMediaElementSource(song).connect(ears).connect(low).connect(gain).connect(ctx.destination);
      song.volume = 1;
      path = { ears, low, gain };
      ctx.addEventListener('statechange', () => { if (ctx.state !== 'running' && ctx.state !== 'closed') ctx.resume().catch(() => {}); });
    } catch {
      ctx?.close().catch(() => {});
    }
    ring();
  }

  // The song from its volume to nothing in `ms`, under the world's own sounds as they come.
  function drift(ms, cinema) {
    const from = level(), start = performance.now();
    const step = now => {
      const k = clamp((now - start) / ms, 0, 1), eased = k * k * (3 - 2 * k);
      if (!gone) loud(from * Math.pow(1 - eased, 0.9) * hurried);
      if (path && cinema) path.low.frequency.value = FULL * Math.pow(FAR / FULL, eased);
      if (k < 1 && !gone) requestAnimationFrame(step);
    };
    requestAnimationFrame(step);
  }

  let gone = false, hurried = 1, since = 0;
  function finish() {
    if (gone) return;
    gone = true;
    clip.pause();
    song.pause();
    post('close');
  }

  // Going in. With `arrive`, one shot: the buttons go, film bars close in, the clip dissolves
  // into the world seen from above while the camera comes down to them; the bars open as it lands.
  function leave() {
    if (leaving) return hurry();
    if (!ready) return;
    leaving = true;
    since = performance.now();
    setTimeout(finish, (arrive > 0 ? arrive : 900) + 50); // first: whatever goes wrong below, they get in
    stopCountdown();
    const cinema = arrive > 0, ms = cinema ? arrive : 900;
    const dissolve = cinema ? Math.min(2600, ms * 0.5) : 900, before = cinema ? Math.min(350, ms * 0.1) : 0;
    screen.style.setProperty('--dissolve', `${dissolve}ms`);
    screen.style.setProperty('--before', `${before}ms`);
    screen.classList.add('leaving');
    if (cinema) screen.classList.add('cinema');
    post('leaving', { ms: dissolve, wait: before });
    drift(ms, cinema);
    if (cinema) setTimeout(() => screen.classList.add('landing'), Math.max(0, ms - 800));
  }

  // Pressed again on the way: straight to the game.
  function hurry() {
    if (gone || performance.now() - since < 600) return; // a double click isn't that
    screen.classList.add('hurry');
    const start = performance.now();
    const quick = now => { hurried = clamp(1 - (now - start) / 300, 0, 1); if (hurried > 0) requestAnimationFrame(quick); };
    requestAnimationFrame(quick);
    setTimeout(finish, 350);
  }

  // ---------------------------------------------------------------- messages from the game

  const on = {
    open(m) {
      words = m.words && typeof m.words === 'object' ? m.words : words;
      volume = clamp(Number(m.volume) || 0, 0, 1);
      muted = m.muted === true;
      keep = m.keep === true;
      countdown = clamp(Math.floor(Number(m.countdown) || 0), 0, 60);
      arrive = clamp(Number(m.arrive) || 0, 0, 10000);
      alone = clamp(Number(m.alone) || 0, 0, 60000);
      if (m.look) dress(m.look);
      theme(m.accent);
      document.documentElement.style.setProperty('--dim', String(clamp(Number(m.dim) || 0, 0, 1)));
      clip.style.objectFit = m.fit === 'contain' ? 'contain' : 'cover';
      if (!opened) {
        opened = true;
        if (file(m.logo)) {
          waving = m.waves !== false;
          logo.src = file(m.logo);
          $('cover').hidden = false;
        }
        if (file(m.video)) {
          clip.src = file(m.video);
          clip.play().catch(() => {});
        } else {
          screen.classList.add('no-video');
        }
        if (file(m.music)) {
          song.src = file(m.music);
          song.loop = true;
          song.preload = 'auto';
          route();
          sing();
        } else {
          screen.classList.add('no-music');
        }
      }
      screen.hidden = false;
      post('hello');
      draw();
    },
    ready() {
      if (ready) return;
      ready = true;
      if (bare()) setTimeout(leave, alone); // nothing to stay for
      else if (!keep) startCountdown();
      draw();
    },
    words(m) {
      if (m.words && typeof m.words === 'object') words = m.words;
      draw();
    },
    theme(m) { theme(m.accent); },
    // The clip plays in parts, on pages under this one: this one's own clip and background give way.
    clip() {
      screen.classList.add('outside');
      clip.pause();
      clip.removeAttribute('src');
      draw();
    },
    // client.luau asks if this page is still there: told nothing, it lets the player go. One that
    // never got as far as showing isn't there.
    alive() { if (!screen.hidden) post('alive', { focus: document.hasFocus() }); },
    stop() {
      stopCountdown();
      clip.pause();
      song.pause();
      waves?.stop();
      screen.hidden = true;
    },
  };

  // ---------------------------------------------------------------- the player's hands

  logo.addEventListener('error', () => { $('cover').hidden = true; ring(); });
  clip.addEventListener('playing', () => screen.classList.add('playing'));
  clip.addEventListener('error', () => { screen.classList.add('no-video'); draw(); });
  song.addEventListener('error', () => { screen.classList.add('no-music'); blocked = false; ring(); draw(); });

  $('play').addEventListener('click', () => setPaused(!paused));
  $('mute').addEventListener('click', () => setMuted(!muted));
  $('volume').addEventListener('input', e => setVolume(Number(e.target.value) / 100));
  $('keep').addEventListener('click', () => setKeep(!keep));
  $('enter').addEventListener('click', leave);
  $('hint').addEventListener('click', sing);
  // A button keeps no focus after a click: Space and Enter are the shortcuts', not its.
  document.addEventListener('click', e => e.target.closest?.('button')?.blur());
  // Any click or key may be the one that lets the song play.
  document.addEventListener('pointerdown', () => { if (leaving) hurry(); else if (blocked) sing(); }, true);

  document.addEventListener('keydown', e => {
    const key = e.key.toLowerCase();
    if (leaving && (key === 'enter' || key === 'escape') && !e.repeat) return hurry();
    if (!opened || leaving) return;
    if (blocked) sing();
    if (key === ' ' || key === 'spacebar') setPaused(!paused);
    else if (key === 'm') setMuted(!muted);
    else if (key === 'arrowup') setVolume(volume + 0.05);
    else if (key === 'arrowdown') setVolume(volume - 0.05);
    else if (key === 'k' && countdown > 0) setKeep(!keep);
    else if ((key === 'enter' || key === 'escape') && ready) leave();
    else return;
    e.preventDefault();
  });

  // Last: a page that broke on the way here hears nothing, answers nothing, and is let go.
  window.addEventListener('message', ({ data }) => {
    if (data && typeof data.action === 'string' && Object.hasOwn(on, data.action)) on[data.action](data);
  });

  post('hello');

  // index.html?demo shows it in a browser, the game ready after six seconds.
  if (/[?&]demo\b/.test(location.search)) {
    on.open({
      words: { loading: 'Loading', ready: 'Ready', enter: 'Enter', keep: 'Keep watching, in a loop', play: 'Play', pause: 'Pause',
        mute: 'Mute', unmute: 'Sound on', volume: 'Volume', sound: 'Click for sound' },
      logo: 'ui/logo.svg', video: 'media/clip.webm', music: 'media/song.ogg', volume: 0.5, countdown: 0, arrive: 5000, dim: 0.2,
    });
    setTimeout(() => on.ready(), 6000);
  }
})();
