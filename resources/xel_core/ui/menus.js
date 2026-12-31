/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The list menu and the dialog form.
// After an answer the screen stays until the Luau side closes it or sends the next one: scripts often
// ask again at once, and the screen shouldn't blink in between.
'use strict';

(() => {
  const { t, h, text, list, number } = UI;
  const PATIENCE = 1500; // then it closes by itself
  const SETTLED = 180; // on a row this long: they have stopped there

  // A menu item's `blip`: an icon of the game's map, by its name. blips.js says which picture of blips.webp
  // is whose; only a name it knows draws anything.
  const sheet = typeof BLIPS === 'object' ? BLIPS : { names: [], columns: 1, rows: 1 };
  const blipAt = new Map(sheet.names.map((name, i) => [name, i]));
  function blipPicture(name) {
    const i = blipAt.get(name);
    const x = sheet.columns > 1 ? (i % sheet.columns) / (sheet.columns - 1) * 100 : 0;
    const y = sheet.rows > 1 ? Math.floor(i / sheet.columns) / (sheet.rows - 1) * 100 : 0;
    return h('span', { class: 'blip', 'aria-hidden': 'true', style: `background-size: ${sheet.columns * 100}% ${sheet.rows * 100}%; background-position: ${x}% ${y}%` });
  }

  UI.blipPicture = (name) => (blipAt.has(name) ? blipPicture(name) : null);

  // ---------------------------------------------------------------- list menu

  const menu = document.getElementById('menu');
  let shown = null; // {id, items, cursor, busy, back, free, rows, place, error}
  const menuLayer = UI.layer(menu, 30, { key: onMenuKey, steps: true, focus: () => { if (!shown?.free) UI.focus(menu.querySelector('.rows')); } });

  UI.handlers.menu = (message) => {
    if (!message.open) {
      if (shown && (message.id === undefined || message.id === shown.id)) hideMenu();
      return;
    }
    const items = list(message.items);
    const keep = shown && shown.id === message.id ? shown.cursor : -1;
    // `back`: another menu led here. `free`: the player walks about meanwhile, so the page has neither the
    // keyboard nor the mouse, and asks for neither.
    shown = { id: message.id, items, cursor: -1, busy: false, back: message.back === true, free: message.free === true, tells: message.tells === true };
    if (shown.free) UI.setInput(message.pad ? 'pad' : 'keys');
    const drawn = (item) => Object.hasOwn(ICONS, text(item.icon)) || Object.hasOwn(ART, text(item.icon));
    const blipped = (item) => blipAt.has(text(item.blip));
    const blips = items.some(blipped);
    const pictures = blips || items.some((item) => drawn(item) || text(item.item));
    // `item`: a thing the server has a picture of its own for. Until it is there, the row is as it would be without.
    const plain = (item) => (drawn(item) ? UI.picture(text(item.icon)) : h('span', { class: 'icon', 'aria-hidden': 'true' }));
    shown.rows = items.map((item, i) => h('div', {
      class: 'row', role: 'option', id: `menu-${i}`, 'aria-disabled': String(item.disabled === true),
      onmousemove: () => moveTo(i),
      onclick: () => { if (isOpen(i)) { moveTo(i); choose(); } },
    },
      pictures ? h('span', { class: blips ? 'picture blips' : 'picture' },
        blipped(item) ? blipPicture(text(item.blip)) : text(item.item) ? OwnPictures.draw(text(item.item), () => plain(item)) : drawn(item) ? plain(item) : null) : null,
      h('span', { class: 'words' }, h('span', { class: 'name' }, text(item.label)),
        text(item.description) ? h('span', { class: 'about' }, text(item.description)) : null),
      text(item.right) ? h('span', { class: 'right' }, text(item.right)) : null));
    shown.place = h('span', { class: 'place' });
    shown.error = h('p', { class: 'error', role: 'alert', hidden: true });
    menu.replaceChildren(
      h('header', {}, h('h1', { id: 'menu-title' }, text(message.title)), shown.place, text(message.subtitle) ? h('p', {}, text(message.subtitle)) : null),
      h('div', { class: 'rows', role: 'listbox', tabindex: 0, 'aria-labelledby': 'menu-title' },
        items.length ? shown.rows : h('p', { class: 'say' }, t('menu_empty'))),
      shown.error,
      h('footer', {}, UI.hint('accept', t('menu_select')),
        shown.back ? h('button', { tabindex: -1, 'aria-label': `${t('menu_back')} (${t('key_erase_long')})`, onclick: goBack }, UI.cap('erase'), icon('left'), t('menu_back')) : null,
        h('button', { tabindex: -1, onclick: closeMenu }, shown.back ? UI.cap('escape', t('key_back')) : UI.cap('back'), icon('cross'), t('menu_close'))));
    menuLayer.show();
    if (!shown.free && document.activeElement !== menu.querySelector('.rows') && UI.isFront(menuLayer)) UI.focus(menu.querySelector('.rows'));
    const start = [keep, number(message.at, 0) - 1].find((i) => i >= 0 && isOpen(i));
    moveTo(start ?? items.findIndex((_, i) => isOpen(i)));
  };

  const isOpen = (i) => !!shown.items[i] && shown.items[i].disabled !== true;

  function moveTo(i) {
    if (!shown || shown.busy || !isOpen(i) || i === shown.cursor) return;
    shown.rows[shown.cursor]?.removeAttribute('data-cur');
    shown.cursor = i;
    const row = shown.rows[i];
    row.setAttribute('data-cur', '');
    row.scrollIntoView({ block: 'nearest' });
    menu.querySelector('.rows').setAttribute('aria-activedescendant', row.id);
    shown.place.textContent = t('menu_position', { n: i + 1, max: shown.items.length });
    if (shown.tells) {
      const mine = shown;
      setTimeout(() => { if (shown === mine && !mine.busy && mine.cursor === i) UI.post('menuAt', { id: mine.id, index: i + 1 }); }, SETTLED);
    }
  }

  // The next row that can be chosen, going round at the ends when `by` is one step.
  function walk(by) {
    const total = shown.items.length;
    const round = Math.abs(by) === 1;
    let i = shown.cursor;
    for (let tries = 0; tries < total; tries += 1) {
      i += Math.sign(by) * (tries === 0 ? Math.abs(by) : 1);
      if (round) i = (i + total) % total;
      else if (i < 0 || i >= total) { edge(by > 0 ? total - 1 : 0, by > 0 ? -1 : 1); return; }
      if (isOpen(i)) { moveTo(i); return; }
    }
  }
  function edge(from, by) {
    for (let i = from; i >= 0 && i < shown.items.length; i += by) if (isOpen(i)) { moveTo(i); return; }
  }

  function onMenuKey(action) {
    if (action === 'escape') closeMenu();
    else if (action === 'back' || action === 'erase') goBack();
    else if (action === 'accept') choose();
    else if (action === 'up') walk(-1);
    else if (action === 'down') walk(1);
    else if (action === 'page_up') walk(-8);
    else if (action === 'page_down') walk(8);
    else if (action === 'home') edge(0, 1);
    else if (action === 'end') edge(shown.items.length - 1, -1);
    return true;
  }

  async function choose() {
    const mine = shown;
    if (!mine || mine.busy || !isOpen(mine.cursor)) return;
    mine.busy = true;
    mine.error.hidden = true;
    const answer = await UI.post('menuSelect', { id: mine.id, index: mine.cursor + 1 });
    if (shown !== mine) return; // another menu is already there
    if (answer.ok) { setTimeout(() => { if (shown === mine) hideMenu(); }, PATIENCE); return; }
    mine.busy = false;
    mine.error.textContent = UI.errorText(answer.error);
    mine.error.hidden = false;
  }

  // To the menu before. This one stays until that one comes, so nothing blinks. The first one just closes.
  function goBack() {
    const mine = shown;
    if (mine.busy) return;
    if (!mine.back) { closeMenu(); return; }
    mine.busy = true;
    UI.post('menuBack', { id: mine.id });
    setTimeout(() => { if (shown === mine) hideMenu(); }, PATIENCE);
  }

  // All of it, however deep.
  function closeMenu() {
    if (shown.busy) return; // already answered
    const { id } = shown;
    hideMenu();
    UI.post('menuClose', { id });
  }

  function hideMenu() {
    shown = null;
    menuLayer.hide();
    menu.replaceChildren();
  }

  // ---------------------------------------------------------------- dialog

  const root = document.getElementById('dialog');
  let form = null; // {id, fields, busy, error}
  const dialogLayer = UI.layer(root, 40, {
    key(action, el) {
      if (action === 'back') { closeDialog(); return true; }
      if (action === 'accept' && el && !el.matches('button')) { submit(); return true; } // a field, or a list
      if ((action === 'up' || action === 'down') && el) return walkForm(action === 'down' ? 1 : -1, el);
      return false;
    },
    focus: () => UI.focus(form?.fields[0]?.stop ?? root.querySelector('.button')),
  });

  // A long form scrolls, and what is out of sight is still below: up and down go field by field in their order,
  // from the last one to the buttons and back. The focus brings each into sight.
  function walkForm(by, el) {
    const fields = UI.stops(root.querySelector('.body') ?? root);
    const at = fields.indexOf(el);
    if (at < 0) return by < 0 && !!fields.length && UI.focus(fields[fields.length - 1]); // from the buttons
    const next = fields[at + by];
    return next ? UI.focus(next) : false; // past the last field: to the buttons, as before
  }

  UI.handlers.dialog = (message) => {
    if (!message.open) {
      if (form && (message.id === undefined || message.id === form.id)) hideDialog();
      return;
    }
    const fields = list(message.fields).map(buildField);
    const words = (value, key) => text(value) || t(key);
    form = { id: message.id, fields, busy: false, error: h('p', { class: 'error', role: 'alert', hidden: true }) };
    root.replaceChildren(h('div', { class: 'sheet frame' }, h('div', { class: 'body' },
      h('h1', { id: 'dialog-title' }, text(message.title)),
      text(message.text) ? h('p', { class: 'text' }, text(message.text)) : null,
      fields.map((f) => f.el),
      form.error),
    h('div', { class: 'acts' }, h('div', { class: 'buttons' },
      h('button', { class: 'button primary', onclick: submit }, UI.cap('accept'), words(message.confirm, fields.length ? 'dialog_confirm' : 'dialog_yes')),
      h('button', { class: 'button', onclick: closeDialog }, UI.cap('back'), words(message.cancel, fields.length ? 'dialog_cancel' : 'dialog_no'))))));
    const already = dialogLayer.open;
    dialogLayer.show();
    if (already && UI.isFront(dialogLayer)) dialogLayer.land();
  };

  // Each field gives its element, where the focus lands, and read(): {value} or {error}.
  function buildField(def) {
    const label = text(def.label) || text(def.name);
    const problem = h('p', { class: 'problem', hidden: true });
    const required = def.required === true;
    const min = def.min === undefined ? null : number(def.min, null);
    const max = def.max === undefined ? null : number(def.max, null);
    const wrap = (control, stop, read) => ({
      name: text(def.name), stop, problem, read, el: h('div', { class: 'field' }, h('span', { class: 'label' }, label), control, problem),
    });

    if (def.type === 'check') {
      let on = def.default === true;
      const box = h('button', { class: 'check', role: 'checkbox', onclick: () => { on = !on; problem.hidden = true; box.removeAttribute('aria-invalid'); draw(); } },
        h('span', { class: 'box' }, icon('check')), label);
      const draw = () => box.setAttribute('aria-checked', String(on));
      draw();
      return {
        name: text(def.name), stop: box, problem, el: h('div', { class: 'field' }, box, problem),
        read: () => (required && !on ? { error: t('dialog_required_check') } : { value: on }),
      };
    }
    if (def.type === 'select') {
      const choice = UI.choice({
        options: def.options, value: def.default, label, onchange: () => { problem.hidden = true; choice.stop.removeAttribute('aria-invalid'); },
      });
      return wrap(choice.el, choice.stop, () => (required && choice.value === undefined ? { error: t('dialog_required_choice') } : { value: choice.value }));
    }

    const isNumber = def.type === 'number';
    const input = h('input', {
      type: 'text',
      inputmode: isNumber ? 'decimal' : undefined,
      maxlength: !isNumber && max > 0 ? max : 500,
      placeholder: text(def.placeholder) || undefined,
      value: text(def.default),
      autocomplete: 'off',
      spellcheck: 'false',
      'aria-label': label,
      oninput: () => { problem.hidden = true; input.removeAttribute('aria-invalid'); },
    });
    return wrap(input, input, () => {
      const value = input.value.trim();
      if (!value) return required ? { error: t('dialog_required') } : { value: isNumber ? undefined : '' };
      if (isNumber) {
        const n = Number(value.replace(',', '.'));
        if (!Number.isFinite(n)) return { error: t('dialog_not_number') };
        if (min !== null && n < min) return { error: t('dialog_min', { min: UI.count(min) }) };
        if (max !== null && n > max) return { error: t('dialog_max', { max: UI.count(max) }) };
        return { value: n };
      }
      if (min !== null && value.length < min) return { error: t('dialog_min_length', { min }) };
      if (max !== null && value.length > max) return { error: t('dialog_max_length', { max }) };
      return { value };
    });
  }

  async function submit() {
    const mine = form;
    if (!mine || mine.busy) return;
    const values = {};
    let first = null;
    for (const field of mine.fields) {
      const { value, error } = field.read();
      field.problem.hidden = !error;
      field.problem.textContent = error ?? '';
      field.stop.toggleAttribute('aria-invalid', false);
      if (error) { field.stop.setAttribute('aria-invalid', 'true'); first ??= field; } else if (value !== undefined) values[field.name] = value;
    }
    if (first) { UI.focus(first.stop); return; }
    mine.busy = true;
    mine.error.hidden = true;
    const answer = await UI.post('dialogSubmit', { id: mine.id, values });
    if (form !== mine) return;
    if (answer.ok) { setTimeout(() => { if (form === mine) hideDialog(); }, PATIENCE); return; }
    mine.busy = false;
    mine.error.textContent = UI.errorText(answer.error);
    mine.error.hidden = false;
  }

  function closeDialog() {
    if (!form || form.busy) return;
    const { id } = form;
    hideDialog();
    UI.post('dialogClose', { id });
  }

  function hideDialog() {
    form = null;
    dialogLayer.hide();
    root.replaceChildren();
  }
})();
