/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The page's core: strings, theme, the link to the Luau side, input routing, and the small things
// that sit over the game (HUD, notifications, prompt, progress, death). The big screens have their
// own files.
// The contract is docs/dev/contracts.md, section 6.
'use strict';

// Every string the page shows. `init.locale` replaces them by key; {words} are filled in here.
const DEFAULT_STRINGS = {
  "locale_code": "en-US",
  "dob_order": "mdy",

  "unit_g": "{n} g",
  "unit_kg": "{n} kg",

  "key_accept": "Enter",
  "key_back": "Esc",
  "key_erase": "⌫",
  "key_erase_long": "Backspace",
  "key_secondary": "Space",
  "key_use": "U",
  "key_split": "S",
  "key_give": "G",
  "key_send": "T",
  "key_destroy": "Del",
  "key_drop": "D",

  "hud_cash": "Cash",
  "hud_bank": "Bank",
  "hud_dirty": "Marked cash",
  "hud_society": "Company money",
  "inventory_drawn": "Out",
  "inventory_worn": "Worn",
  "inventory_outfit": "Outfit",
  "inventory_clothes": "Clothes",
  "inventory_clothes_text": "What you wear, folded into one thing in your pockets. You keep simple clothes on.",
  "inventory_no_wear": "{label} can't be worn.",
  "hud_off_duty": "Off duty",
  "hud_id": "ID {id}",
  "hud_health": "Health",
  "hud_hunger": "Hunger",
  "hud_thirst": "Thirst",
  "hud_height": "Altitude",

  "progress_cancel": "Cancel",

  "death_title": "You are down",
  "death_wait": "Another player can still revive you.",
  "death_ready": "Wait for help, or go to the hospital.",
  "death_timer": "Time left",
  "death_respawn": "Go to the hospital",
  "death_respawn_fee": "Go to the hospital for {fee}",

  "characters_title": "Choose a character",
  "characters_count": "{used} of {max}",
  "characters_new": "New character",
  "characters_play": "Play",
  "characters_choose": "Select",
  "characters_loading": "Loading {name}",
  "characters_wait": "You can play again in {seconds} s",
  "characters_look": "Getting your character ready",
  "characters_look_wait": "Getting your character ready: {seconds} s",
  "characters_delete": "Delete",
  "characters_look_change": "Change look",
  "characters_delete_title": "Delete {name}?",
  "characters_delete_text": "Money, items and job go too. This can't be undone.",
  "characters_delete_confirm": "Delete",
  "characters_delete_keep": "Keep",
  "characters_deleting": "Deleting {name}",
  "characters_last_played": "Last played",
  "characters_never_played": "Never",

  "character_id": "Citizen ID",
  "character_firstname": "First name",
  "character_lastname": "Last name",
  "character_dob": "Date of birth",
  "character_sex": "Sex",
  "character_nationality": "Nationality",
  "character_look": "Style",
  "character_way": "Look",
  "look_own": "Make my own",
  "look_ready": "Ready-made",
  "look_own_hint": "Face, hair, body and clothes: you choose them right after.",
  "character_outfit": "Person",
  "outfit_n": "Person {n}",
  "outfit_picking": "Finding someone…",
  "outfit_none": "—",
  "outfit_random": "Another person",
  "person_coming": "Loading character…",
  "world_loading": "Entering the city…",
  "sex_m": "Male",
  "sex_f": "Female",
  "dob_day": "Day",
  "dob_month": "Month",
  "dob_year": "Year",

  "create_title": "New character",
  "create_submit": "Create character",
  "create_busy": "Creating character",
  "create_back": "Back",
  "create_need_firstname": "Enter a first name.",
  "create_need_lastname": "Enter a last name.",
  "create_need_dob": "Enter a real date of birth, with a four-digit year.",
  "create_need_nationality": "Enter a nationality.",

  "inventory_title": "Inventory",
  "inventory_weight": "{used} of {max}",
  "inventory_pick": "Pick an item to see what you can do with it.",
  "inventory_slot_empty": "Empty slot",
  "inventory_count": "Amount",
  "inventory_use": "Use",
  "inventory_partoff": "Take a part off",
  "inventory_put_away": "Put away",
  "inventory_put_on": "Put on",
  "inventory_take_off": "Take off",
  "inventory_move": "Move",
  "inventory_place": "Put down",
  "inventory_moving": "Choose a slot for {label}.",
  "inventory_put_in": "Put in {label}",
  "inventory_take": "Take",
  "inventory_split": "Split",
  "inventory_split_do": "Split off {n}",
  "inventory_put_in_n": "Put {n} in {label}",
  "inventory_take_n": "Take {n}",
  "inventory_give": "Give",
  "inventory_give_to": "Give {n} to",
  "inventory_give_nobody": "Nobody is close enough. Stand next to the player and try again.",
  "inventory_drop": "Drop",
  "inventory_drop_do": "Drop {n}",
  "inventory_drop_text": "It stays on the ground, for anyone to pick up.",
  "inventory_destroy": "Destroy",
  "inventory_destroy_text": "Destroyed items are gone for good.",
  "inventory_destroy_do": "Destroy {n}",
  "inventory_back": "Back",
  "inventory_all": "All",
  "inventory_less": "One less",
  "inventory_more": "One more",
  "kind_food": "Food",
  "kind_drink": "Drink",
  "kind_care": "Care",
  "kind_weapon": "Weapon",
  "kind_gear": "Gear",
  "kind_other": "Other",
  "meta_name": "Name",
  "meta_dob": "Date of birth",
  "meta_citizenid": "Citizen ID",
  "meta_serial": "Serial number",
  "meta_style": "Style",
  "meta_armour": "Protection",
  "meta_plate": "Plate",
  "meta_purity": "Purity (%)",
  "meta_effects": "Effects",
  "inventory_close": "Close",
  "inventory_no_room": "There is no free slot in {label}.",

  "edit_title": "Your screen",
  "edit_help": "Drag a piece to move it, its corner to size it.",
  "edit_help_keys": "Space goes to the piece and back. There the arrows move it, Page Up and Page Down size it.",
  "edit_open": "Arrange your screen",
  "edit_tab_inventory": "Inventory",
  "edit_tab_hud": "HUD",
  "edit_tab_map": "Map",
  "map_help": "Choose what you want to see. Only your own map changes.",
  "options_help": "Only your own screen changes. Done keeps it.",
  "map_here": "On this server",
  "map_off": "Off",
  "map_on": "On",
  "map_always": "Always",
  "map_always_help": "On: you see one when you come close. Always: all of them stay at the edge of the small map, however far away.",
  "map_nearest": "Keep the nearest of each kind at the edge too",
  "map_all": "Show all",
  "map_none": "Hide all",
  "edit_layout": "Layout",
  "edit_layout_stacked": "Stacked",
  "edit_layout_belt": "Belt",
  "edit_layout_sides": "Sides",
  "edit_pockets": "Pockets",
  "edit_container": "Trunk or stash",
  "edit_card": "Chosen item",
  "edit_status": "Status bars",
  "edit_money": "Money and job",
  "edit_drive": "Speedometer",
  "edit_prompt": "Button prompt",
  "edit_notes": "Notifications",
  "edit_news": "Items you get",
  "edit_show": "Show",
  "edit_show_auto": "When needed",
  "edit_show_always": "Always",
  "edit_show_never": "Never",
  "edit_show_yes": "Yes",
  "edit_previous": "Previous piece",
  "edit_next": "Next piece",
  "edit_size": "Size",
  "edit_solid": "Opacity",
  "edit_look": "Look",
  "edit_bars": "Bars",
  "edit_rings": "Rings",
  "edit_dial": "Dial",
  "edit_way": "Direction",
  "edit_down": "Down",
  "edit_across": "Across",
  "edit_unit": "Unit",
  "edit_health": "Health too. The game shows its own as well when you are hurt",
  "edit_reset": "Reset",
  "edit_cancel": "Cancel",
  "edit_done": "Done",
  "edit_sample_note": "A message looks like this.",
  "edit_sample_prompt": "Open the trunk",
  "edit_sample_item": "Item",
  "menu_select": "Select",
  "menu_back": "Back",
  "menu_close": "Close",
  "menu_position": "{n} of {max}",
  "menu_empty": "Nothing to choose here.",

  "dialog_confirm": "Confirm",
  "dialog_cancel": "Cancel",
  "dialog_yes": "Yes",
  "dialog_no": "No",
  "dialog_choose": "Choose one",
  "dialog_required": "Fill this in.",
  "dialog_required_choice": "Pick an option to continue.",
  "dialog_required_check": "Tick this to continue.",
  "dialog_not_number": "Enter a number.",
  "dialog_min": "Enter {min} or more.",
  "dialog_max": "Enter {max} or less.",
  "dialog_min_length": "Use at least {min} characters.",
  "dialog_max_length": "Use {max} characters or fewer.",

  "error_generic": "That didn't work. Try again.",
  "error_no_answer": "The server didn't answer. Try again."
};

// The skin a server gets without choosing one in `theme.style`: "game" or "glass".
const DEFAULT_STYLE = 'game';

const UI = (() => {
  let strings = { ...DEFAULT_STRINGS };
  let currency = '$';
  let keys = { inventory: '', interact: '', hud: '', cancel: '' };

  // ---------------------------------------------------------------- values from Luau

  // Luau can't tell an empty list from an empty table: anything that isn't an array is an empty list.
  const list = (value) => (Array.isArray(value) ? value.filter((v) => v !== null && v !== undefined) : []);
  const number = (value, fallback = 0) => {
    const n = value === null || (typeof value === 'string' && value.trim() === '') ? NaN : Number(value);
    return Number.isFinite(n) ? n : fallback;
  };
  const text = (value) => {
    if (value === null || value === undefined) return '';
    return typeof value === 'object' ? text(value.label ?? value.name) : String(value);
  };

  // ---------------------------------------------------------------- strings

  function t(key, vars) {
    const raw = strings[key] ?? key;
    return vars ? raw.replace(/\{(\w+)\}/g, (all, name) => (Object.hasOwn(vars, name) ? String(vars[name]) : all)) : raw;
  }
  const has = (key) => Object.hasOwn(strings, key);

  function format(make) {
    try { return make(t('locale_code')); } catch { return make('en-US'); }
  }
  const count = (n) => format((code) => new Intl.NumberFormat(code, { maximumFractionDigits: 2 }).format(n));
  // Written as the game writes it in every language, and as XEL.money does on the server: $334,580.
  const money = (n) => (n < 0 ? '-' : '') + currency + new Intl.NumberFormat('en-US').format(Math.abs(Math.round(n)));
  const weight = (grams) => (Math.abs(grams) < 1000
    ? t('unit_g', { n: count(Math.round(grams)) })
    : t('unit_kg', { n: count(Math.round(grams / 10) / 100) }));

  // A date as YYYY-MM-DD, an ISO date and time, or Unix time in seconds or milliseconds.
  function date(value) {
    if (value === null || value === undefined || value === '') return '';
    const plain = /^(\d{4})-(\d\d)-(\d\d)$/.exec(String(value));
    let day;
    if (plain) day = new Date(+plain[1], +plain[2] - 1, +plain[3]);
    else if (Number.isFinite(Number(value))) day = new Date(Number(value) * (Number(value) > 1e11 ? 1 : 1000));
    else day = new Date(String(value).replace(' ', 'T'));
    if (Number.isNaN(day.getTime())) return text(value);
    return format((code) => new Intl.DateTimeFormat(code, { year: 'numeric', month: '2-digit', day: '2-digit' }).format(day));
  }

  // ---------------------------------------------------------------- theme

  // `init.theme` may set style, accent, surface, text, glass, radius, font, displayFont, logo and name.
  // What it leaves out comes from main.css, where each skin has its own defaults. Every value is checked; one that fails is
  // left out. The colours that have to stay readable on others are worked out here, by WCAG contrast.
  const HEX = /^#[0-9a-f]{6}$/i;
  const rgb = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));
  const css = (color) => `rgb(${color.map(Math.round).join(' ')})`;
  const mix = (a, b, share) => a.map((v, i) => v + (b[i] - v) * share);
  const BLACK = [0, 0, 0];
  const WHITE = [255, 255, 255];

  function contrast(a, b) {
    const [x, y] = [a, b].map((color) => {
      const [r, g, bl] = color.map((v) => (v / 255 <= 0.04045 ? v / 255 / 12.92 : ((v / 255 + 0.055) / 1.055) ** 2.4));
      return 0.2126 * r + 0.7152 * g + 0.0722 * bl + 0.05;
    });
    return Math.max(x, y) / Math.min(x, y);
  }

  // The colour itself when it reads on the surface, else the closest mix with the text that does.
  function inkOn(surface, ink, color) {
    for (let share = 0; share < 1; share += 0.05) {
      const tried = mix(color, ink, share);
      if (contrast(tried, surface) >= 4.5) return tried;
    }
    return ink;
  }

  // A file inside the page's folder, such as fonts/mine.woff2. Anything else is no file.
  function ownFile(value, kinds) {
    const path = text(value);
    return new RegExp(`^[\\w-][\\w.-]*(/[\\w-][\\w.-]*)*\\.(${kinds})$`, 'i').test(path) && !path.includes('..') ? path : '';
  }

  let brand = { logo: '', name: '' };
  let displayFont = null;

  function applyTheme(given) {
    const theme = given && typeof given === 'object' ? given : {};
    const root = document.documentElement;
    root.removeAttribute('style');
    root.dataset.style = ['game', 'glass'].includes(theme.style) ? theme.style : DEFAULT_STYLE;
    const sheet = getComputedStyle(root);
    const own = (name) => sheet.getPropertyValue(`--${name}`).trim();
    const pick = (name) => [theme[name], own(name), '#808080'].find((v) => HEX.test(v));
    const set = (name, value) => root.style.setProperty(`--${name}`, value);
    const within = (value, low, high) => typeof value === 'number' && value >= low && value <= high;

    const glass = within(theme.glass, 0, 1) ? theme.glass : number(own('glass'), 0.72);
    const surface = rgb(pick('surface'));
    const dark = contrast(WHITE, surface) >= contrast(BLACK, surface);
    // Through glass the game shows: judge colours on the surface as a fairly bright (or dark) view leaves it.
    const behind = root.dataset.style === 'glass' ? mix(surface, dark ? WHITE : BLACK, (1 - glass) * 0.6) : surface;
    let ink = rgb(pick('text'));
    if (contrast(ink, behind) < 4.5) ink = dark ? WHITE : mix(BLACK, surface, 0.12); // also when only the surface was given
    const accent = rgb(pick('accent'));
    const deep = dark ? mix(surface, accent, 0.1) : ink; // a dark of the same family, for text on the accent
    const textOn = (color) => (contrast(WHITE, color) >= contrast(deep, color) ? WHITE : deep);

    root.dataset.tone = dark ? 'dark' : 'light';
    root.style.colorScheme = root.dataset.tone;
    set('glass', glass);
    set('surface', css(surface));
    set('text', css(ink));
    set('accent', css(accent));
    set('on-accent', css(textOn(accent)));
    set('accent-ink', css(inkOn(behind, ink, accent)));
    for (const name of ['danger', 'warning', 'success']) {
      const color = rgb(pick(name));
      set(`${name}-ink`, css(inkOn(behind, ink, color)));
      if (name === 'danger') set('on-danger', css(textOn(color)));
    }

    if (within(theme.radius, 0, 40)) set('radius', `${theme.radius / 16}rem`); // pixels at 1080p; grows with the page
    if (typeof theme.font === 'string' && /^[\p{L}\p{N} ,'"_-]{1,200}$/u.test(theme.font)) set('font', `${theme.font}, ${own('font')}`);
    useDisplayFont(ownFile(theme.displayFont, 'woff2?|ttf|otf'), own('display'));
    brand = { logo: ownFile(theme.logo, 'png|jpe?g|webp|gif|svg'), name: text(theme.name).trim().slice(0, 60) };
  }

  // The server's own font for money. It is set at its own width: the squeeze is made for the one we ship.
  function useDisplayFont(path, fallback) {
    if (displayFont) document.fonts.delete(displayFont);
    displayFont = null;
    if (!path) return;
    const face = new FontFace('Server display', `url("${path}")`);
    displayFont = face;
    face.load().then(() => {
      if (displayFont !== face) return;
      document.fonts.add(face);
      document.documentElement.style.setProperty('--display', `"Server display", ${fallback}`);
      document.documentElement.style.setProperty('--squeeze', '1');
    }).catch(() => console.warn(`theme.displayFont: ${path} can't be loaded`));
  }

  // ---------------------------------------------------------------- elements

  // h('button', {class, onclick, disabled, 'aria-label'}, children...). Strings become text nodes.
  function h(tag, props = {}, ...children) {
    const el = document.createElement(tag);
    if (tag === 'button') el.type = 'button';
    for (const [key, value] of Object.entries(props)) {
      if (value === undefined || value === null || value === false) continue;
      if (key.startsWith('on')) el.addEventListener(key.slice(2), value);
      else if (key === 'class') el.className = value;
      else if (key === 'value') el.value = value;
      else el.setAttribute(key, value === true ? '' : String(value));
    }
    el.append(...children.flat().filter((c) => c !== null && c !== undefined && c !== false)
      .map((c) => (c instanceof Node ? c : String(c))));
    return el;
  }

  // A key cap that follows the input in use: the keyboard's name, or the controller's letter. With the
  // mouse it is gone, and the icon right after it shows instead.
  const PAD = { accept: 'A', back: 'B', erase: 'B', secondary: 'X', use: 'Y' };
  const cap = (action, key) => h('span', { class: PAD[action] ? 'cap' : 'cap no-pad', 'aria-hidden': 'true' },
    h('kbd', { class: 'on-keys' }, key || t(`key_${action}`)),
    PAD[action] ? h('kbd', { class: 'on-pad' }, PAD[action]) : null);
  // The picture of an item: the game skin has drawings, the other one the glyph. `name` is an item's, or
  // one of the pictures' own.
  function picture(name) {
    const known = Object.hasOwn(ICONS, name);
    const drawn = Object.hasOwn(ART, name) ? name : known ? '' : itemArt(name);
    if (drawn && document.documentElement.dataset.style === 'game') return art(drawn);
    return icon(known ? name : itemIcon(name));
  }
  const usualPicture = (name) => (document.documentElement.dataset.style === 'game' && itemShot(name)) || picture(name);
  const itemPicture = (name) => OwnPictures.draw(name, () => usualPicture(name)); // the server's own first
  const hint = (action, label) => h('span', { class: 'hint' }, cap(action), label);

  // ---------------------------------------------------------------- the Luau side

  async function post(route, body = {}) {
    try {
      const response = await fetch(`/${route}`, {
        method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body),
      });
      const answer = await response.json();
      return { ok: answer?.ok !== false, error: answer?.error };
    } catch {
      return { ok: false, error: 'no_answer' };
    }
  }

  // `error` is a short code with a string of its own, or already a sentence.
  function errorText(error) {
    const code = text(error);
    if (has(`error_${code}`)) return t(`error_${code}`);
    return /\s/.test(code) ? code : t('error_generic');
  }

  const handlers = {};
  const onInit = [];

  // The page's own files against their sizes in this version of XEL (files.luau), once a visit: one missing or
  // shorter, as a hosting panel that stops uploads at a size leaves it, is told back to be named in the
  // server's console. A copy with CRLF line ends is only bigger, so it isn't one.
  handlers.files = async ({ files }) => {
    if (!files || typeof files !== 'object') return;
    const bad = [];
    for (const [file, size] of Object.entries(files)) {
      if (!/^ui\/[\w./-]+$/.test(file) || file.includes('..')) continue;
      let got = -1;
      try {
        const response = await fetch(`/${file}`);
        if (response.ok) got = (await response.arrayBuffer()).byteLength;
      } catch {}
      if (got < size) bad.push({ file, size: got });
    }
    if (bad.length) post('files', { bad });
  };

  handlers.pictures = () => OwnPictures.reset();

  // ---------------------------------------------------------------- layers and input

  // The open layer with the highest z gets the keys; the ones below it are inert.
  const layers = [];
  let front = null;

  // `steps`: it tells one step back from closing (a menu). For the others Escape is simply the way back.
  function layer(el, z, { key, letter, focus: land, steps = false }) {
    const self = { el, z, key, letter, land, steps, open: false };
    layers.push(self);
    layers.sort((a, b) => a.z - b.z);
    self.show = () => { el.hidden = false; self.open = true; refresh(); };
    self.hide = () => { el.hidden = true; self.open = false; refresh(); };
    return self;
  }

  function refresh() {
    const next = layers.findLast((l) => l.open) ?? null;
    for (const l of layers) l.el.inert = l.open && l !== next;
    if (next === front) return;
    front = next;
    wanted = null;
    mark(null);
    if (front) front.land?.();
    else document.activeElement?.blur?.();
    insist();
  }

  // A screen opens on its first field, so the player can type at once. But the platform may give this page
  // the keyboard only after it has opened, when asking for the focus did nothing yet, and may drop the focus
  // on the body just after we got it. So the page remembers where the focus belongs and puts it back: a few
  // times after a screen opens, when the window gets the focus, and when it falls on nothing. What the player
  // chose since is where it belongs, and nothing happens while no screen is open.
  const AGAIN = [30, 80, 200, 500, 1000];
  let wanted = null;
  let insisting = [];
  let returned = []; // when it was last put back: two sides pulling at it must not go on for ever
  const visited = new WeakSet(); // fields that had the focus, and so a caret to keep

  // While the game is behind another window, or has only just come back, the browser turns every request for the focus
  // down without a word. The keys still come then (the Luau side hands them over), and they need a place to
  // start from: the control that should have had the focus is marked, looks and counts as if it had, until one really has.
  let marked = null;
  function mark(el) {
    if (el === marked) return;
    marked?.removeAttribute('data-at');
    marked = el;
    if (!el) return;
    el.setAttribute('data-at', '');
    el.dispatchEvent(new FocusEvent('focus'));
  }
  // The control the keys are on.
  function current() {
    const active = document.activeElement;
    if (active && active !== document.body) return active;
    return [marked, wanted].find((el) => el && front?.el.contains(el) && isUsable(el)) ?? active;
  }

  function insist() {
    for (const timer of insisting) clearTimeout(timer);
    insisting = front ? AGAIN.map((ms) => setTimeout(giveBack, ms)) : [];
  }

  function giveBack() {
    const active = document.activeElement;
    // Never window.focus() here: the page would say it has the keyboard without having it, and leave the keys
    // that the Luau side hands over.
    if (!front || (active && active !== document.body)) return;
    const now = performance.now();
    returned = returned.filter((at) => now - at < 1000);
    if (returned.length >= 12) return;
    returned.push(now);
    const el = wanted;
    if (!el?.isConnected || !front.el.contains(el) || !isUsable(el)) { front.land?.(); return; }
    const caret = isTyping(el) && visited.has(el) ? [el.selectionStart, el.selectionEnd] : null;
    el.focus({ preventScroll: true });
    mark(document.activeElement === el ? null : el);
    if (caret) el.setSelectionRange(...caret);
  }

  document.addEventListener('focusin', ({ target }) => {
    mark(null);
    if (!front?.el.contains(target)) return;
    wanted = target;
    visited.add(target);
  });
  // Nothing took it over: look again once whatever moved it is done.
  document.addEventListener('focusout', ({ relatedTarget }) => { if (front && !relatedTarget) setTimeout(giveBack, 0); });
  window.addEventListener('focus', () => { if (front) { giveBack(); insist(); } });

  function setInput(mode) {
    if (document.documentElement.dataset.input !== mode) document.documentElement.dataset.input = mode;
  }

  const isKey = (pressed, name) => !!text(keys[name]) && pressed.toLowerCase() === text(keys[name]).toLowerCase();
  const isTyping = (el) => !!el?.matches?.('input, textarea');
  const isUsable = (el) => !el.disabled && !el.closest('[inert], [hidden]') && el.getClientRects().length > 0;
  const stops = (root) => [...root.querySelectorAll('button, input, [tabindex="0"]')]
    .filter((el) => el.tabIndex >= 0 && isUsable(el));

  function focus(el) {
    if (!el) return false;
    if (front?.el.contains(el)) wanted = el;
    el.focus({ preventScroll: true });
    mark(document.activeElement !== el && front?.el.contains(el) && isUsable(el) ? el : null);
    el.scrollIntoView({ block: 'nearest', inline: 'nearest' });
    return true;
  }

  // Moves the focus to the closest control that lies in that direction, if there is one. What sits straight ahead
  // wins over what is merely close: sideways distance costs three times as much. Between two that are
  // equally near, the one that starts on the same line wins, so a form leads to its main button.
  function step(root, direction) {
    const all = stops(root);
    const from = current();
    if (!all.includes(from)) return focus(all[0]);
    const vertical = direction === 'up' || direction === 'down';
    const forward = direction === 'down' || direction === 'right';
    const span = (el) => {
      const r = el.getBoundingClientRect();
      return vertical ? { a: r.top, b: r.bottom, c: r.left, d: r.right } : { a: r.left, b: r.right, c: r.top, d: r.bottom };
    };
    const here = span(from);
    let best = null;
    let bestCost = Infinity;
    for (const el of all) {
      if (el === from) continue;
      const there = span(el);
      const ahead = forward ? there.a - here.b : here.a - there.b;
      if (ahead < -2) continue;
      const aside = Math.max(0, there.c - here.d, here.c - there.d);
      const cost = ahead + aside * 3 + Math.abs(there.c - here.c) * 0.1;
      if (cost < bestCost) { best = el; bestCost = cost; }
    }
    return focus(best);
  }

  // The platform's board to write with a controller. False without one.
  function board(el) {
    if (!isTyping(el) || !window.SixMPad?.openKeyboard) return false;
    window.SixMPad.openKeyboard(el);
    return true;
  }

  // One action from any device. True when something took it.
  function act(action) {
    if (!front) return false;
    if (!front.steps) {
      if (action === 'erase') return false;
      if (action === 'escape') action = 'back';
    }
    const active = current();
    const el = active !== front.el && front.el.contains(active) ? active : null;
    // The field first: one for an amount goes on with A, else the board would come back each time it is closed.
    if (el?.onAct?.(action)) return true;
    if (action === 'accept' && document.documentElement.dataset.input === 'pad' && board(el)) return true;
    if (front.key?.(action, el)) return true;
    if (action === 'accept') {
      if (!el) focus(stops(front.el)[0]);
      else if (!isTyping(el)) el.click();
      return true;
    }
    if (['up', 'down', 'left', 'right'].includes(action)) { step(front.el, action); return true; }
    return false;
  }

  const KEYS = {
    ArrowUp: 'up', ArrowDown: 'down', ArrowLeft: 'left', ArrowRight: 'right', Enter: 'accept', Escape: 'escape', Backspace: 'erase',
    ' ': 'secondary', PageUp: 'page_up', PageDown: 'page_down', Home: 'home', End: 'end', Delete: 'delete',
  };
  const ONCE = ['accept', 'back', 'escape', 'erase', 'secondary', 'tertiary', 'delete'];
  const TEXT_KEYS = ['ArrowLeft', 'ArrowRight', ' ', 'Home', 'End', 'Delete', 'Backspace'];

  // The key that opened a screen may still be down when we get the keyboard: its repeats are not for us, or
  // they would be typed in the first field.
  const held = new Set();
  window.addEventListener('keydown', (e) => {
    if (!e.repeat) held.add(e.code);
    else if (!held.has(e.code)) { e.preventDefault(); e.stopImmediatePropagation(); }
  }, true);
  window.addEventListener('keyup', (e) => held.delete(e.code), true);
  window.addEventListener('blur', () => held.clear());

  window.addEventListener('keydown', (e) => {
    if (e.defaultPrevented || e.isComposing || e.ctrlKey || e.altKey || e.metaKey) return;
    setInput('keys');
    const el = current();
    const typing = isTyping(el);
    const action = Object.hasOwn(KEYS, e.key) ? KEYS[e.key] : null;
    if (!action || (typing && TEXT_KEYS.includes(e.key))) {
      // A field made for one small number turns left and right into steps.
      if (action && el.onAct?.(action)) e.preventDefault();
      else if (!action && !typing && !e.repeat && (isKey(e.key, 'cancel') && cancelProgress() || front?.letter?.(e.key))) e.preventDefault();
      return;
    }
    if (e.repeat && ONCE.includes(action)) { e.preventDefault(); return; }
    if (act(action)) e.preventDefault();
  });
  for (const type of ['pointerdown', 'wheel']) {
    window.addEventListener(type, () => setInput('mouse'), { capture: true, passive: true });
  }

  // Keys the Luau side read for us. Only when the page has no keyboard of its own: else they come twice.
  // `free`: a menu the player walks about with. The page was never given the keyboard, whatever it believes.
  const HANDED = {
    left: 'left', right: 'right', up: 'up', down: 'down', home: 'home', end: 'end', delete: 'delete', tab: 'down',
    page_up: 'page_up', page_down: 'page_down', accept: 'accept', back: 'back', close: 'escape',
  };
  function write(el, put, back) {
    let [from, to] = [el.selectionStart ?? el.value.length, el.selectionEnd ?? el.value.length];
    if (back && from === to) from = Math.max(0, from - 1);
    if (put && el.maxLength >= 0 && el.value.length - (to - from) + put.length > el.maxLength) return;
    el.setRangeText(put, from, to, 'end');
    el.dispatchEvent(new Event('input', { bubbles: true }));
  }
  // A screen is open and this page isn't the one with the keyboard: the Luau side can ask for it again.
  setInterval(() => { if (front && !document.hasFocus()) post('unfocused', { pressed: false }); }, 700);

  // It can also be told that it has the keyboard and get no key: seen after xel_core was stopped and started. A page that has had one
  // since it got the focus is believed. Until then, a key handed over that hasn't come by itself a moment later counts.
  let heard = false;
  window.addEventListener('keydown', ({ isTrusted }) => { if (isTrusted) heard = true; }, true);
  window.addEventListener('focus', () => { heard = false; });

  handlers.typed = (message) => {
    if (!front) return;
    if (message.free) { take(message); return; }
    if (!text(message.text) && !list(message.keys).length) return;
    const on = front;
    const late = () => { if (front !== on || heard) return; post('unfocused', { pressed: true }); take(message); };
    if (!document.hasFocus()) { post('unfocused', { pressed: true }); take(message); } else if (!heard) setTimeout(late, 250);
  };
  const take = (message) => {
    const field = () => [document.activeElement, wanted].find((el) => isTyping(el) && front?.el.contains(el) && isUsable(el));
    setInput(message.pad ? 'pad' : 'keys');
    for (const c of text(message.text)) {
      const el = field();
      if (c === '\r' || c === '\n') act('accept');
      else if (c === '\x1b') act('escape');
      else if (c === '\b') { if (el) write(el, '', true); else act('erase'); }
      else if (c >= ' ' && el) write(el, c, false);
      else if (c === ' ') act('secondary');
      else if (c > ' ') front?.letter?.(c);
    }
    for (const key of list(message.keys)) {
      const el = field();
      if (el && ['left', 'right', 'home', 'end'].includes(key) && !el.onAct) {
        const at = { left: el.selectionStart - 1, right: el.selectionEnd + 1, home: 0, end: el.value.length }[key];
        el.setSelectionRange(Math.max(0, at), Math.max(0, at));
      } else if (Object.hasOwn(HANDED, key)) act(HANDED[key]);
    }
  };

  function fromPad(action, source) {
    if (source !== 'keyboard') setInput('pad');
    act(action);
  }

  // ---------------------------------------------------------------- one choice out of a few

  // Two looks for the same job: side by side when everything fits, otherwise one value with arrows
  // that opens into a list. Left and right change it, space opens the list.
  // Enter is for the form around it: there, space, the arrows and the mouse change the value.
  function choice({ options, value, label, onchange }) {
    const all = list(options);
    let index = all.findIndex((o) => o.value === value);
    let draw = () => {};
    const set = (next) => {
      if (next < 0 || next >= all.length || next === index) return;
      index = next;
      draw();
      onchange?.(all[index].value);
    };
    const turn = (by) => { if (all.length) set(index < 0 ? 0 : (index + by + all.length) % all.length); };
    const result = (el, stop) => { draw(); return { el, stop, get value() { return all[index]?.value; } }; };

    if (all.length > 0 && all.length <= 3 && all.reduce((n, o) => n + text(o.label).length, 0) <= 26) {
      const segments = all.map((o, i) => h('span', { class: 'segment', role: 'radio', onclick: () => set(i) }, text(o.label)));
      const el = h('div', { class: 'segments', role: 'radiogroup', tabindex: 0, 'aria-label': label }, segments);
      draw = () => segments.forEach((s, i) => s.setAttribute('aria-checked', String(i === index)));
      el.onAct = (action) => {
        if (action === 'left' && index > 0) set(index - 1);
        else if (action === 'right' && index < all.length - 1) set(index + 1);
        else if (action === 'secondary') turn(1);
        else return false;
        return true;
      };
      return result(el, el);
    }

    const shown = h('span', { class: 'shown' });
    const arrow = (picture, by) => h('span', { class: 'turn', onclick: (e) => { e.stopPropagation(); turn(by); } }, icon(picture));
    const button = h('div', {
      class: 'choose', role: 'combobox', tabindex: 0, 'aria-label': label, 'aria-haspopup': 'listbox', 'aria-expanded': 'false',
    }, arrow('left', -1), shown, arrow('right', 1));
    const rows = h('div', { class: 'choices', role: 'listbox', hidden: true });
    let mark = 0;
    const point = () => [...rows.children].forEach((row, i) => {
      row.toggleAttribute('data-cur', i === mark);
      if (i === mark) row.scrollIntoView({ block: 'nearest' });
    });
    // The list is drawn over everything, at the box, so a panel that clips what sticks out of
    // it (the character screen's) can't cut it off; upwards when there is no room below.
    const place = () => {
      const box = button.getBoundingClientRect();
      const gap = 6;
      Object.assign(rows.style, { position: 'fixed', left: `${box.left}px`, width: `${box.width}px`, right: 'auto', zIndex: 50 });
      const tall = Math.min(rows.scrollHeight, 240);
      const below = window.innerHeight - box.bottom - gap;
      const up = below < tall && box.top - gap > below;
      Object.assign(rows.style, up
        ? { top: 'auto', bottom: `${window.innerHeight - box.top + gap}px`, maxHeight: `${Math.max(80, box.top - gap * 2)}px` }
        : { top: `${box.bottom + gap}px`, bottom: 'auto', maxHeight: `${Math.max(80, below - gap)}px` });
    };
    const shut = () => open(false);
    const moved = (e) => { if (e.target !== rows) open(false); }; // the list's own scrolling isn't a move
    const open = (yes) => {
      rows.hidden = !yes;
      button.setAttribute('aria-expanded', String(yes));
      if (yes) {
        place();
        mark = Math.max(0, index);
        point();
        window.addEventListener('resize', shut);
        document.addEventListener('scroll', moved, { capture: true });
      } else {
        window.removeEventListener('resize', shut);
        document.removeEventListener('scroll', moved, { capture: true });
      }
    };
    rows.append(...all.map((o, i) => h('div', {
      class: 'option',
      role: 'option',
      onmousemove: () => { if (mark !== i) { mark = i; point(); } },
      onclick: () => { set(i); open(false); },
    }, text(o.label))));
    button.addEventListener('click', () => open(rows.hidden));
    button.addEventListener('blur', () => open(false));
    rows.addEventListener('pointerdown', (e) => e.preventDefault()); // keeps the focus on the button
    draw = () => {
      shown.textContent = index < 0 ? t('dialog_choose') : text(all[index].label);
      button.toggleAttribute('data-empty', index < 0);
    };
    button.onAct = (action) => {
      if (rows.hidden) {
        if (action === 'left') turn(-1);
        else if (action === 'right') turn(1);
        else if (action === 'secondary' || (action === 'accept' && document.documentElement.dataset.input === 'pad')) open(true);
        else return false;
        return true;
      }
      if (action === 'up' || action === 'down') {
        mark = Math.max(0, Math.min(all.length - 1, mark + (action === 'up' ? -1 : 1)));
        point();
      } else if (action === 'accept' || action === 'secondary') {
        set(mark);
        open(false);
      } else if (action === 'back') open(false);
      return true;
    };
    return result(h('div', { class: 'choice' }, button, rows), button);
  }

  // ---------------------------------------------------------------- HUD

  // The game's own HUD, carried on: hunger and thirst under its three bars, money and job on the other
  // side. Like the game's, it stays away until there is something to see. init.hudMode: "auto" (a change,
  // a need running low, or the player holding the show key), "always", or "off".
  const hud = document.getElementById('hud');
  const SHOW = 6000;
  const SHOW_NEED = 4000;
  const LOW = 25;
  const PURSES = { bank: 'bank', cash: 'wallet', dirty: 'cash', society: 'work' };
  const NEEDS = { health: 'heart', hunger: 'food', thirst: 'drop' };
  const JOBS = [
    [/medic|ambul|doctor|m[ée]dec|nurse|hospital/i, 'medkit'],
    [/police|sheriff|officer|trooper|marshal/i, 'star'],
    [/mechan|m[ée]can|tow|garage/i, 'tool'],
    [/taxi|driver|chauffeur|truck|courier/i, 'car'],
  ];
  const real = {}; // what the Luau side says
  const rows = {}; // what the HUD is made of
  const timers = {}; // rows that are up for a moment
  const sums = {}; // what came and went while a money line was up
  let hudMode = 'auto';
  // Shown while the player arranges their screen (edit.js), where there is nothing to see otherwise.
  const SAMPLE = { cash: 1240, bank: 18300, job: 'Mechanic', onDuty: true, health: 82, hunger: 64, thirst: 38 };

  function svg(tag, props, ...children) {
    const el = document.createElementNS('http://www.w3.org/2000/svg', tag);
    for (const [key, value] of Object.entries(props)) el.setAttribute(key, String(value));
    el.append(...children);
    return el;
  }

  // A disc of the game's: the large one has a band that carries the arc.
  function disc(picture, size) {
    const c = size / 2;
    const ring = (name, r) => svg('circle', { class: name, cx: c, cy: c, r });
    const mark = svg('path', { class: 'mark', d: ICONS[picture], 'fill-rule': 'evenodd', transform: `translate(${c - 7.5} ${c - 7.5}) scale(.625)` });
    const el = svg('svg', { class: 'disc', viewBox: `0 0 ${size} ${size}`, 'aria-hidden': 'true' });
    if (size < 30) el.append(ring('plate', c), mark);
    else {
      const arc = ring('arc', c - 2);
      arc.setAttribute('pathLength', '100');
      arc.setAttribute('transform', `rotate(-90 ${c} ${c})`);
      el.append(ring('band', c), ring('middle', c - 5), arc, mark);
    }
    return el;
  }

  function buildHud() {
    const line = (key, picture, words, extra = '') => {
      const round = picture ? disc(picture, 33) : null;
      return { el: h('div', { class: `line ${extra}`, 'data-line': key }, words, round), words, round };
    };
    for (const [key, picture] of Object.entries(PURSES)) {
      rows[key] = line(key, picture, h('b', { class: 'money outlined', 'aria-label': t(`hud_${key}`) }));
      rows[`${key}Diff`] = line(key, picture, h('b', { class: 'money outlined' }), 'diff');
    }
    rows.job = line('job', 'work', h('span', { class: 'caps outlined' }));
    rows.gang = line('gang', '', h('span', { class: 'caps outlined' }));
    rows.id = line('id', '', h('span', { class: 'caps outlined' }));
    for (const [key, picture] of Object.entries(NEEDS)) {
      const fill = h('i');
      const el = h('div', { class: 'need', 'data-need': key, role: 'meter', 'aria-label': t(`hud_${key}`), 'aria-valuemin': 0, 'aria-valuemax': 100 },
        disc(picture, 24), h('span', { class: 'gauge-bar' }, fill), disc(picture, 33));
      rows[key] = { el, fill };
    }
    hud.replaceChildren(h('div', { id: 'status' }, Object.keys(NEEDS).map((key) => rows[key].el)), h('div', { id: 'lines' },
      ...Object.keys(PURSES).flatMap((key) => [rows[key].el, rows[`${key}Diff`].el]), rows.job.el, rows.gang.el, rows.id.el));
  }


  function drawHud() {
    const arranging = UI.editing === 'hud';
    const state = arranging ? { ...SAMPLE, ...Object.fromEntries(Object.entries(real).filter(([, v]) => v !== undefined && v !== '')) } : real;
    hud.hidden = !(state.visible || arranging) || hudMode === 'off';
    const peek = state.peek === true;
    const glass = state.glass === true; // over the frosted picture: all of it, as the game does
    // The player's own choice for each side, or the server's for all of it.
    const always = (piece) => peek || glass || state.along === true || arranging || (UI.custom?.show(piece) ?? hudMode) === 'always';
    let all = always('money');
    const on = (key, yes) => rows[key].el.toggleAttribute('data-on', !!yes);
    for (const key of Object.keys(PURSES)) {
      const value = number(state[key]);
      rows[key].words.textContent = money(value);
      on(key, typeof state[key] === 'number' && (timers[key] || (all && (key !== 'dirty' || value > 0 || peek))));
      const sum = timers[key] ? sums[key] : 0;
      on(`${key}Diff`, sum);
      if (sum) {
        rows[`${key}Diff`].words.textContent = (sum > 0 ? '+' : '') + money(sum);
        rows[`${key}Diff`].el.dataset.sign = sum > 0 ? 'up' : 'down';
      }
    }
    const job = text(state.job);
    const off = state.onDuty === false;
    const picture = JOBS.find(([words]) => words.test(job))?.[1] ?? 'work';
    rows.job.words.replaceChildren(job, ...(off ? [h('small', {}, t('hud_off_duty'))] : []));
    rows.job.round.querySelector('.mark').setAttribute('d', ICONS[picture]);
    rows.job.el.toggleAttribute('data-off', off);
    on('job', job && (all || timers.job));
    const gang = text(state.gang);
    rows.gang.words.textContent = gang;
    on('gang', gang && (all || timers.job));
    rows.id.words.textContent = t('hud_id', { id: text(state.id) });
    on('id', peek && state.id !== undefined);
    const status = document.getElementById('status');
    const look = UI.custom?.status ?? {};
    status.dataset.look = look.look ?? 'bars';
    status.toggleAttribute('data-row', look.row === true);
    all = always('status');
    for (const key of Object.keys(NEEDS)) {
      if (key === 'health') rows[key].el.hidden = !look.health || state.health === undefined;
      const value = Math.max(0, Math.min(100, Math.round(number(state[key], 100))));
      rows[key].el.setAttribute('aria-valuenow', value);
      rows[key].fill.style.width = `${value}%`;
      rows[key].el.style.setProperty('--left', 100 - value);
      rows[key].fill.toggleAttribute('data-full', value >= 100 || value <= 0);
      on(key, state[key] !== undefined && (all || timers[key] || value < (key === 'health' ? 100 : LOW)));
    }
  }

  // Puts a row up for a while. On the money side the arc of its disc empties with the time left.
  function reveal(key, ms) {
    clearTimeout(timers[key]);
    timers[key] = setTimeout(() => { delete timers[key]; delete sums[key]; drawHud(); }, ms);
    const arc = rows[key].round?.querySelector('.arc');
    if (!arc) return;
    for (const old of arc.getAnimations()) old.cancel();
    const still = matchMedia('(prefers-reduced-motion: reduce)').matches;
    arc.animate([{ opacity: 1, strokeDashoffset: 0 }, { opacity: 1, strokeDashoffset: still ? 0 : 100 }], ms);
  }

  handlers.hud = (message) => {
    // Only what changes in front of the player is news: not the first values, nor those of another character.
    const before = real.visible ? { ...real } : {};
    for (const [key, value] of Object.entries(message)) if (key !== 'action') real[key] = value;
    for (const key of Object.keys(PURSES)) {
      const by = typeof before[key] !== 'number' || typeof real[key] !== 'number' ? 0 : Math.round(number(real[key]) - number(before[key]));
      if (by) { sums[key] = (sums[key] ?? 0) + by; reveal(key, SHOW); }
    }
    const changed = (key) => before[key] !== undefined && text(before[key]) !== text(real[key]);
    if (changed('job') || changed('onDuty') || changed('gang')) reveal('job', SHOW);
    for (const key of Object.keys(NEEDS)) if (number(real[key]) > number(before[key], Infinity)) reveal(key, SHOW_NEED);
    drawHud();
  };

  // While the player arranges the HUD: one of each, to have something to move.
  function samples(on) {
    for (const el of document.querySelectorAll('#notes > [data-sample], #news > [data-sample]')) el.remove();
    if (on) {
      notes.append(h('div', { class: 'note card', 'data-type': 'info', 'data-sample': true }, h('span', { class: 'badge' }, icon('info')), h('div', { class: 'body' }, h('p', {}, t('edit_sample_note')))));
      news.append(h('div', { class: 'got', 'data-sign': 'up', 'data-sample': true }, itemPicture('water'), h('b', { class: 'by' }, '+1'), h('span', { class: 'name' }, t('edit_sample_item'))));
      drawPrompt({ visible: true, text: t('edit_sample_prompt') });
    } else drawPrompt(lastPrompt);
  }

  // ---------------------------------------------------------------- notifications

  const notes = document.getElementById('notes');
  const NOTE_ICONS = { info: 'info', success: 'check', warning: 'alert', error: 'cross' };
  const waiting = [];
  const onScreen = [];

  function notify(message) {
    const note = {
      text: text(message.text),
      title: text(message.title),
      type: Object.hasOwn(NOTE_ICONS, message.type) ? message.type : 'info',
      ms: Math.max(1000, number(message.ms, 5000)),
      tag: typeof message.tag === 'string' ? message.tag : '',
      times: 1,
    };
    const same = [...onScreen, ...waiting].find((n) => n.tag === note.tag && n.text === note.text && n.title === note.title && n.type === note.type);
    if (same) {
      same.times += 1;
      if (same.el) { same.again.textContent = `×${same.times}`; expire(same); }
      return;
    }
    waiting.push(note);
    nextNote();
  }

  // Beside an open menu, over the free middle of the inventory. They move out of the way of what opens, and stay there until the last
  // one has gone: from one menu to the next, they would jump there and back.
  const beside = ['inventory', 'menu'].map((id) => document.getElementById(id));
  function place() {
    const by = beside.find((el) => !el.hidden);
    if (by) notes.dataset.beside = by.id;
    else if (!notes.childElementCount) delete notes.dataset.beside;
  }
  for (const el of beside) new MutationObserver(place).observe(el, { attributes: true, attributeFilter: ['hidden'] });

  // Three at once, the newest at the bottom. The rest wait their turn.
  function nextNote() {
    while (waiting.length && onScreen.length < 3) {
      const note = waiting.shift();
      note.again = h('span', { class: 'again' }, note.times > 1 ? `×${note.times}` : '');
      note.el = h('div', { class: 'note card', 'data-type': note.type },
        h('span', { class: 'badge' }, icon(NOTE_ICONS[note.type])),
        h('div', { class: 'body' }, note.title ? h('strong', {}, note.title) : null, h('p', {}, note.text)),
        note.again);
      onScreen.push(note);
      notes.append(note.el);
      expire(note);
    }
  }

  function expire(note) {
    clearTimeout(note.timer);
    note.timer = setTimeout(() => {
      onScreen.splice(onScreen.indexOf(note), 1);
      note.el.dataset.leaving = '';
      setTimeout(() => { note.el.remove(); place(); nextNote(); }, 180);
    }, note.ms);
  }

  handlers.notify = notify;

  // A notice taken off before its time (its `tag`): the one waiting is dropped, the one on screen leaves.
  handlers.notify_close = (message) => {
    const tag = text(message.tag);
    if (!tag) return;
    for (let i = waiting.length - 1; i >= 0; i--) if (waiting[i].tag === tag) waiting.splice(i, 1);
    for (const note of onScreen.filter((n) => n.tag === tag)) { note.ms = 0; expire(note); }
  };

  // A sound that goes on until it is told to stop, such as a phone that rings: ours are in sounds/. Nothing shows. It is
  // said again every moment (client/page.luau); when that ends without a word, it stops by itself.
  const SOUNDS = ['ring', 'tone'];
  const speaker = new Audio();
  speaker.loop = true;
  let sounding = '';
  let soundEnd = 0;
  handlers.sound = (message) => {
    clearTimeout(soundEnd);
    const name = SOUNDS.includes(message.name) ? message.name : '';
    if (!name) {
      sounding = '';
      speaker.pause();
      return;
    }
    speaker.volume = Math.max(0, Math.min(1, number(message.volume)));
    if (name !== sounding) {
      sounding = name;
      speaker.src = `sounds/${name}.ogg`;
    }
    if (speaker.paused) speaker.play().catch(() => {}); // tried again the next time it is said
    soundEnd = setTimeout(handlers.sound, 5000, {});
  };

  // What came into the pockets and what left them: a tile each, for a moment. The same thing again
  // within that moment counts on the tile that is there.
  const news = document.getElementById('news');
  const tiles = new Map(); // name and sign -> {el, by, count, timer}
  handlers.items = (message) => {
    for (const item of list(message.list)) {
      const by = Math.trunc(number(item.by));
      if (!by) continue;
      const key = `${text(item.name)}${by > 0 ? '+' : '-'}`;
      let tile = tiles.get(key);
      if (!tile) {
        tile = { by: 0, sum: h('b', { class: 'by' }) };
        tile.el = h('div', { class: 'got', 'data-sign': by > 0 ? 'up' : 'down' },
          itemPicture(text(item.name)), tile.sum, h('span', { class: 'name' }, text(item.label) || text(item.name)));
        tiles.set(key, tile);
        news.append(tile.el);
        while (news.children.length > 6) news.firstChild.remove();
      }
      tile.by += by;
      tile.sum.textContent = `${tile.by > 0 ? '+' : '−'}${Math.abs(tile.by)}`;
      clearTimeout(tile.timer);
      tile.timer = setTimeout(() => {
        tiles.delete(key);
        tile.el.dataset.leaving = '';
        setTimeout(() => tile.el.remove(), 200);
      }, 3200);
    }
  };

  // ---------------------------------------------------------------- the work in hand

  // In the HUD's own hand, under the money: its name, what to do now, how much is done and the time left.
  const taskBox = document.getElementById('task');
  let taskClock = 0;
  handlers.task = (message) => {
    clearInterval(taskClock);
    taskBox.hidden = !message.open;
    if (!message.open) return;
    const line = (name, ...children) => h('div', { class: `line ${name}`, 'data-line': 'job', 'data-on': true }, ...children);
    const caps = (value) => h('span', { class: 'caps outlined' }, value);
    const of = number(message.count);
    const done = Math.max(0, Math.min(of, number(message.done)));
    const clock = caps('');
    const under = [
      message.note ? caps(text(message.note)) : null,
      typeof message.seconds === 'number' ? clock : null,
      of > 1 ? caps(`${done}/${of}`) : null,
      of > 1 ? h('span', { class: 'gauge-bar' }, h('i', { style: `width:${done / of * 100}%`, 'data-full': done === 0 || done === of })) : null,
    ].filter(Boolean);
    taskBox.replaceChildren(line('what', caps(text(message.title)), disc('work', 33)),
      message.text ? line('now', caps(text(message.text))) : '', under.length ? line('far', ...under) : '');
    const until = performance.now() + number(message.seconds) * 1000;
    const tick = () => {
      const left = Math.max(0, Math.ceil((until - performance.now()) / 1000));
      clock.textContent = `${Math.floor(left / 60)}:${String(left % 60).padStart(2, '0')}`;
      clock.toggleAttribute('data-late', left <= 10);
    };
    if (typeof message.seconds === 'number') { tick(); taskClock = setInterval(tick, 250); }
  };

  // ---------------------------------------------------------------- prompt

  // In the style of the game's own button prompts, in the row above them.
  const prompt = document.getElementById('prompt');
  let lastPrompt = { visible: false };
  handlers.prompt = (message) => {
    lastPrompt = message;
    if (UI.editing !== 'hud') drawPrompt(message);
  };
  function drawPrompt(message) {
    prompt.hidden = !message.visible;
    if (!message.visible) return;
    const key = text(message.key) || text(keys.interact);
    prompt.replaceChildren(h('span', { class: 'caps outlined' }, text(message.text)), ...(key ? [h('kbd', {}, key)] : []));
  }

  // ---------------------------------------------------------------- names over the world

  // The text of the prompt, standing over points of the world. `worldLabels` gives the texts, `worldLabelsAt` three
  // numbers for each, as often as thirty times a second: from the middle of the screen in half-heights, right and up,
  // and how solid (0: not shown).
  const labels = document.getElementById('labels');
  handlers.worldLabels = (message) => {
    const list = Array.isArray(message.list) ? message.list : [];
    labels.replaceChildren(...list.map(t => h('span', { class: 'caps outlined', style: 'opacity: 0' }, text(t))));
  };
  handlers.worldLabelsAt = (message) => {
    const at = Array.isArray(message.at) ? message.at : [];
    const half = window.innerHeight / 2, middle = window.innerWidth / 2;
    [...labels.children].forEach((el, i) => {
      const [x, y, a] = [at[i * 3], at[i * 3 + 1], at[i * 3 + 2]].map(Number);
      const shown = a > 0 && Number.isFinite(x) && Number.isFinite(y);
      el.style.opacity = shown ? String(Math.min(a, 1)) : '0';
      if (shown) el.style.transform = `translate(${(middle + x * half).toFixed(1)}px, ${(half - y * half).toFixed(1)}px) translate(-50%, -100%)`;
    });
  };

  // ---------------------------------------------------------------- the walls of a zone

  // What a member of the staff draws with /zone, over the picture: `faces` and `lines` are lists of [x, y, x, y, ...],
  // from the middle of the screen in half-heights, right and up, as often as thirty times a second.
  const walls = document.getElementById('walls');
  const SVG = 'http://www.w3.org/2000/svg';
  handlers.zoneWalls = (message) => {
    const half = window.innerHeight / 2, middle = window.innerWidth / 2;
    const path = (list, closed) => (Array.isArray(list) ? list : []).filter(Array.isArray).map(flat => {
      let d = '';
      for (let i = 0; i + 1 < flat.length; i += 2) d += `${i ? 'L' : 'M'}${(middle + Number(flat[i]) * half).toFixed(1)} ${(half - Number(flat[i + 1]) * half).toFixed(1)}`;
      return closed ? d + 'Z' : d;
    });
    const all = [...path(message.faces, true).map(d => ['face', d]), ...path(message.lines, false).map(d => ['line', d])];
    // The same elements from one picture to the next: only what they draw changes.
    while (walls.children.length > all.length) walls.lastChild.remove();
    while (walls.children.length < all.length) walls.append(document.createElementNS(SVG, 'path'));
    all.forEach(([kind, d], i) => { walls.children[i].setAttribute('class', kind); walls.children[i].setAttribute('d', d); });
  };

  // ---------------------------------------------------------------- progress

  // It takes no focus: the player goes on playing, and the Luau side listens for the cancel key. The page
  // only does so itself while another screen has the keyboard.
  const progress = document.getElementById('progress');
  let running = null;

  function endProgress() {
    if (!running) return;
    clearTimeout(running.timer);
    running = null;
    progress.hidden = true;
  }

  function cancelProgress() {
    if (!running?.cancel) return false;
    const { id } = running;
    endProgress();
    post('progressCancel', { id });
    return true;
  }

  handlers.progress = (message) => {
    if (!message.open) {
      if (running && (message.id === undefined || message.id === running.id)) endProgress();
      return;
    }
    endProgress();
    const ms = Math.max(0, number(message.ms));
    const fill = h('i');
    running = { id: message.id, cancel: message.cancel === true };
    progress.setAttribute('aria-label', text(message.label));
    progress.replaceChildren(
      h('div', { class: 'text' }, h('span', {}, text(message.label)),
        running.cancel ? h('span', { class: 'stop' }, t('progress_cancel'), text(keys.cancel) ? h('kbd', {}, text(keys.cancel)) : null) : null),
      h('div', { class: 'track' }, fill));
    progress.hidden = false;
    fill.animate([{ transform: 'scaleX(0)' }, { transform: 'scaleX(1)' }], { duration: ms, fill: 'forwards' });
    // The Luau side closes it. This only covers a close that never comes.
    running.timer = setTimeout(endProgress, ms + 500);
  };

  // ---------------------------------------------------------------- death

  // `seconds` is what is left when the message leaves; the page counts down between messages. The page may
  // not have the mouse here, so the button names the interact key, which works from the game as well.
  const death = document.getElementById('death');
  let down = null;
  const deathLayer = layer(death, 20, {
    key: (action) => action === 'back',
    letter: (key) => isKey(key, 'interact') && !down?.button.hidden && (respawn(), true),
    focus: () => focus(down?.button.hidden ? null : down?.button),
  });

  handlers.death = (message) => {
    clearInterval(down?.tick);
    if (!message.visible) { down = null; deathLayer.hide(); return; }
    const fee = number(message.fee);
    down = {
      until: performance.now() + Math.max(0, number(message.seconds)) * 1000,
      allowed: message.canRespawn === true,
      timer: h('b', { role: 'timer' }),
      line: h('p'),
      button: h('button', { class: 'button primary', onclick: respawn, hidden: true },
        text(message.key) || text(keys.interact) ? h('kbd', {}, text(message.key) || text(keys.interact)) : null,
        fee > 0 ? t('death_respawn_fee', { fee: money(fee) }) : t('death_respawn')),
    };
    down.clock = h('div', { class: 'clock' }, h('span', {}, t('death_timer')), down.timer);
    death.replaceChildren(h('div', { class: 'downed frame' },
      h('div', { class: 'body' }, h('div', { class: 'words' }, h('h1', {}, t('death_title')), down.line), down.clock),
      h('div', { class: 'acts' }, down.button)));
    down.tick = setInterval(drawDeath, 250);
    drawDeath();
    deathLayer.show();
  };

  function drawDeath() {
    if (!down) return;
    const left = Math.max(0, Math.ceil((down.until - performance.now()) / 1000));
    const ready = down.allowed && left === 0;
    down.timer.textContent = `${Math.floor(left / 60)}:${String(left % 60).padStart(2, '0')}`;
    down.line.textContent = t(ready ? 'death_ready' : 'death_wait');
    down.clock.hidden = left === 0;
    const appears = ready && down.button.hidden;
    down.button.hidden = !ready;
    if (appears && front === deathLayer) focus(down.button);
  }

  async function respawn() {
    const mine = down;
    if (!mine || mine.button.disabled) return;
    mine.button.disabled = true;
    const answer = await post('respawn');
    if (down !== mine || answer.ok) return;
    mine.button.disabled = false;
    notify({ type: 'error', text: errorText(answer.error) });
    focus(mine.button);
  }

  // ---------------------------------------------------------------- start

  let lastLook = '';
  let lastDash = '';

  handlers.init = (message) => {
    if (message.keys && typeof message.keys === 'object') keys = { ...keys, ...message.keys };
    // It comes again whenever the player moves their HUD: only start over when the words or the look changed.
    const look = JSON.stringify([message.locale, message.currency, message.theme]);
    const fresh = look !== lastLook;
    lastLook = look;
    if (fresh) {
      strings = { ...DEFAULT_STRINGS };
      for (const [key, value] of Object.entries(message.locale ?? {})) if (typeof value === 'string') strings[key] = value;
      if (message.currency !== undefined) currency = text(message.currency);
      document.documentElement.lang = t('locale_code');
      applyTheme(message.theme);
    }
    hudMode = ['always', 'off'].includes(message.hudMode) ? message.hudMode : 'auto';
    const drive = UI.custom ? UI.custom.load(message) : message.drive;
    // How far the player moved the game's HUD inwards (0 to 1, up to a tenth of the height), and how far
    // down our money starts where the game shows its own.
    const root = document.documentElement.style;
    root.setProperty('--safe', `${Math.max(0, Math.min(1, number(message.safeZone))) * 10}vh`);
    root.setProperty('--shift', `calc(var(--u) * ${Math.max(0, Math.min(800, number(message.hudShift)))})`);
    const dash = JSON.stringify(drive ?? null);
    if (fresh) buildHud();
    if (fresh || dash !== lastDash) UI.drive?.(drive);
    lastDash = dash;
    drawHud();
    if (fresh) for (const redraw of onInit) redraw();
  };

  function start() {
    applyTheme();
    buildHud();
    const pad = window.SixMPad; // the platform's controller helper, with its on-screen keyboard
    if (pad?.bind) pad.bind(document.body, { handle: (action, _el, source) => { fromPad(action, source); return true; } });
    window.addEventListener('message', ({ data }) => {
      if (!data || typeof data !== 'object') return;
      if (data.type === 'sixm-controller') {
        if (!pad?.bind) fromPad(data.action, data.input);
      } else if (typeof data.action === 'string' && Object.hasOwn(handlers, data.action)) handlers[data.action](data);
    });
    post('ready');
  }

  // index.html?demo shows the page in an ordinary browser with made-up data. The game never asks for it.
  document.addEventListener('DOMContentLoaded', () => {
    if (!new URLSearchParams(location.search).has('demo')) start();
    else document.head.append(h('script', { src: 'demo.js', onload: start }));
  });

  return {
    t, has, list, number, text, count, money, weight, date, h, cap, picture, itemPicture, hint, post, errorText, handlers, onInit,
    layer, focus, current, stops, step, board, choice, notify, setInput, svg, disc,
    redrawHud: drawHud, samples,
    get hudOff() { return hudMode === 'off'; },
    get hudMode() { return hudMode; },
    get hasHealth() { return real.health !== undefined; },
    isFront: (l) => front === l,
    get keys() { return keys; },
    isKey,
    get brand() { return brand; },
    get style() { return document.documentElement.dataset.style; },
    get input() { return document.documentElement.dataset.input; },
  };
})();
