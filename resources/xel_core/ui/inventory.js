/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The inventory: your slots on the left, the open container's on the right, and between them the
// character, with a card at the bottom for the chosen item and what can be done with it.
// The page never changes a slot by itself: it asks, and draws the `inventory` message that comes back.
'use strict';

(() => {
  const { t, h, text, list, number } = UI;
  const root = document.getElementById('inventory');
  const dragLayer = document.getElementById('drag');
  // Tiles in a row, as the layout of main.css has them.
  const columns = () => (document.documentElement.dataset.layout === 'belt' ? 10 : 5);

  let data = null; // {player, other, worn, nearby, drop}
  let outfit = false; // whether what they wear is on show, over the pockets. As they left it, the next time too
  const trays = {}; // side -> {el, grid, slots, ...}
  let details = null;
  let at = { side: 'player', slot: 1 }; // the chosen slot
  let panel = ''; // '', split, give, drop, destroy
  let amount = 1;
  let carry = null; // {side, slot, count}: picked up with the keyboard or a controller
  let drag = null;
  let pending = false;
  let asked = null; // {side, slot}: where the thing was that was just moved, in case it stays there
  let error = '';

  const layer = UI.layer(root, 10, { key: onKey, letter: onLetter, focus: () => focusSlot() });

  const inv = (side) => (side === 'player' ? data?.player : data?.[side]);
  const itemAt = (side, slot) => inv(side)?.items.find((i) => i.slot === slot) ?? null;
  const chosen = () => itemAt(at.side, at.slot);
  const real = (side, slot) => inv(side)?.real?.[slot - inv(side).pockets - 1] ?? slot; // see read
  const otherSide = (side) => (side === 'player' ? 'other' : 'player');

  // ---------------------------------------------------------------- trays

  function buildTray(side) {
    const tray = {
      title: h('h2'),
      used: h('span', { class: 'used' }),
      fill: h('i'),
      grid: h('div', { class: 'slots', role: 'group' }),
      slots: [],
      drawn: [],
    };
    tray.gauge = h('div', { class: 'track', 'aria-hidden': 'true' }, tray.fill);
    // The gear: for the mouse. With the keys there is /ui.
    const gear = side === 'player' && UI.custom?.allowed
      ? h('button', { class: 'cog', tabindex: -1, title: t('edit_open'), 'aria-label': t('edit_open'), onclick: () => UI.post('editOpen', { scene: 'inventory' }) }, icon('gear')) : null;
    // What they wear: a small shirt by the gear, which opens one line of places over the pockets.
    const shirt = side === 'player' && data.worn
      ? h('button', { class: 'cog shirt', tabindex: -1, title: text(data.worn.label), 'aria-label': text(data.worn.label), 'aria-pressed': String(outfit), onclick: () => showWorn(!outfit) }, icon('shirt')) : null;
    tray.el = h('section', { class: 'tray panel', 'data-side': side },
      h('header', {}, tray.title, tray.used, shirt || gear ? h('span', { class: 'cogs' }, shirt, gear) : null, tray.gauge), tray.grid);
    return tray;
  }

  // The line of what they wear, in the box of the pockets.
  function buildWorn() {
    const grid = h('div', { class: 'places', role: 'group', 'aria-label': text(data.worn.label) });
    const el = h('div', { class: 'worn', 'data-side': 'worn', hidden: !outfit }, grid);
    trays.player.el.insertBefore(el, trays.player.grid);
    return { el, grid, slots: [], drawn: [] };
  }

  function showWorn(on) {
    if (outfit === on || !trays.worn) return;
    outfit = on;
    endDrag();
    trays.worn.el.hidden = !on;
    trays.player.el.querySelector('.shirt').setAttribute('aria-pressed', String(on));
    if (!on && carry?.side === 'worn') carry = null;
    if (!on && at.side === 'worn') { at = { side: 'player', slot: 1 }; panel = ''; error = ''; }
    drawAll();
    focusSlot();
  }

  function buildSlot(side, slot) {
    const button = h('button', { class: 'tile empty', 'data-side': side, 'data-slot': slot });
    button.addEventListener('focus', () => pick(side, slot));
    button.addEventListener('click', (e) => onSlotClick(e, side, slot));
    button.addEventListener('dblclick', () => { if (side === 'player') use(); else if (side === 'worn') takeOff(at.slot); });
    button.addEventListener('contextmenu', (e) => { e.preventDefault(); pick(side, slot); focusActions(); });
    button.addEventListener('pointerdown', (e) => onGrab(e, side, slot));
    return button;
  }

  const contents = (item, n) => [
    UI.itemPicture(text(item.name)),
    h('span', { class: 'name' }, text(item.label) || text(item.name)),
    ...(n > 1 ? [h('span', { class: 'count' }, UI.count(n))] : [])];
  // An item in the hand: under the pointer, or over the slot it would go to.
  const badge = (item) => (item.drawn || item.worn ? h('span', { class: 'drawn' }, t(item.worn ? 'inventory_worn' : 'inventory_drawn')) : null);
  const lifted = (item, n) => h('span', { class: 'tile lifted', 'data-kind': itemKind(item) }, contents(item, n));

  function drawTray(side) {
    const tray = trays[side];
    const box = inv(side);
    if (side !== 'worn') {
      tray.title.textContent = text(box.label) || t('inventory_title');
      tray.used.textContent = t('inventory_weight', { used: UI.weight(box.weight), max: UI.weight(box.maxWeight) });
      const load = box.maxWeight > 0 ? Math.min(1, box.weight / box.maxWeight) : 0;
      tray.fill.style.width = `${load * 100}%`;
      tray.gauge.dataset.level = load >= 0.98 ? 'full' : load >= 0.85 ? 'high' : 'fine';
    }
    while (tray.slots.length < box.slots) {
      const button = buildSlot(side, tray.slots.length + 1);
      tray.slots.push(button);
      tray.grid.append(button);
    }
    while (tray.slots.length > box.slots) { tray.slots.pop().remove(); tray.drawn.length = tray.slots.length; }
    tray.slots.forEach((button, i) => {
      const item = itemAt(side, i + 1);
      const left = item && carry?.side === side && carry.slot === i + 1 ? item.count - carry.count : item?.count;
      const place = box.places?.[i];
      const key = !item ? (place ? `${UI.style}|${text(place.item)}` : '') : `${UI.style}|${item.name}|${item.kind}|${item.label}|${left}|${item.usable}|${item.drawn}|${item.worn}`;
      button.toggleAttribute('data-apart', i >= (box.pockets ?? box.slots));
      if (tray.drawn[i] === key) return;
      tray.drawn[i] = key;
      button.replaceChildren(...(place ? [UI.itemPicture(text(item?.name ?? place.item))] : item ? [...contents(item, left), badge(item)].filter(Boolean) : []));
      if (place) button.title = text(place.label);
      button.classList.toggle('empty', !item);
      if (item) button.dataset.kind = itemKind(item);
      else delete button.dataset.kind;
      tray.unfit = true;
      button.setAttribute('aria-label', item ? `${text(item.label)}, ${item.count}` : place ? `${text(place.label)}, ${t('inventory_slot_empty')}` : t('inventory_slot_empty'));
      button.toggleAttribute('data-gone', left === 0);
    });
  }

  // A name is never cut. The game skin prints it on one strip, smaller when it is long, on two lines when it
  // would get too small to read; glass has two lines from the start. Sizes are in rem, so they hold when the
  // window changes.
  function fitNames(all) {
    const rem = parseFloat(getComputedStyle(document.documentElement).fontSize);
    for (const tray of Object.values(trays)) {
      if (!tray.unfit && !all) continue;
      tray.unfit = false;
      for (const name of tray.grid.querySelectorAll('.tile > .name')) fitName(name, rem);
    }
  }

  function fitName(name, rem) {
    name.removeAttribute('style');
    delete name.dataset.lines;
    if (!name.clientWidth) return; // not on screen yet
    const fits = () => name.scrollHeight <= name.clientHeight + 1 && name.scrollWidth <= name.clientWidth;
    if (fits()) return;
    let size = parseFloat(getComputedStyle(name).fontSize) / rem;
    if (UI.style === 'game') {
      const one = size * (name.clientWidth / name.scrollWidth) * 0.99;
      if (one >= 0.78) { name.style.fontSize = `${one}rem`; return; }
      name.dataset.lines = '2';
      size = 0.84;
    }
    do { size -= 0.04; name.style.fontSize = `${size}rem`; } while (!fits() && size > 0.3);
  }
  document.fonts.addEventListener('loadingdone', () => { if (layer.open) fitNames(true); });

  let hand = null; // {el, key}: made once for what is carried, then moved from slot to slot
  function drawMarks() {
    const key = carry ? `${carry.side}|${carry.slot}|${carry.count}` : '';
    if (hand?.key !== key) {
      hand?.el.remove();
      hand = carry ? { key, el: lifted(itemAt(carry.side, carry.slot), carry.count) } : null;
    }
    for (const side of Object.keys(trays)) {
      trays[side].slots.forEach((button, i) => {
        const here = at.side === side && at.slot === i + 1;
        if (button.hasAttribute('data-cur') !== here) button.toggleAttribute('data-cur', here);
        if (here && hand && hand.el.parentNode !== button) button.append(hand.el);
      });
    }
  }

  // ---------------------------------------------------------------- the card

  // What can be done with the chosen item: [key, words, picture, run], the main things first.
  function actions() {
    const item = chosen();
    if (!item) return { main: [], minor: [] };
    const there = data[otherSide(at.side)];
    if (at.side === 'worn') return { main: [['send', t('inventory_take_off'), 'check', () => takeOff(at.slot)]], minor: [] };
    const move = ['secondary', t('inventory_move'), 'move', pickUp];
    const split = item.count > 1 ? ['split', t('inventory_split'), 'split', () => openPanel('split', Math.floor(item.count / 2))] : null;
    if (at.side === 'other') {
      return { main: [['send', t('inventory_take'), 'check', () => send(item.count)]], minor: [move, split].filter(Boolean) };
    }
    return {
      main: [
        item.usable ? ['use', t(item.held ? 'inventory_put_away' : item.worn ? 'inventory_take_off' : item.wear ? 'inventory_put_on' : 'inventory_use'), 'check', use] : null,
        item.partoff ? ['partoff', t('inventory_partoff'), 'tool', () => request('inventoryPartoff', {})] : null,
        ['give', t('inventory_give'), 'people', () => openPanel('give', 1)],
        data.drop ? ['drop', t('inventory_drop'), 'parcel', () => (item.count > 1 ? openPanel('drop', item.count) : drop(1))] : null,
        ['destroy', t('inventory_destroy'), 'trash', () => openPanel('destroy', item.count)]].filter(Boolean),
      minor: [
        there ? ['send', t('inventory_put_in', { label: text(there.label) }), 'send', () => send(item.count)] : null,
        move, split].filter(Boolean),
    };
  }

  function drawDetails() {
    if (!panel) keys(false);
    const item = chosen();
    const warning = error ? h('p', { class: 'error', role: 'alert' }, error) : null;
    let body;
    let acts;
    if (carry) {
      const held = itemAt(carry.side, carry.slot);
      body = [describe(held, carry.count), h('p', { class: 'say' }, t('inventory_moving', { label: text(held.label) }))];
      acts = [h('div', { class: 'buttons' }, big(['secondary', t('inventory_place'), 'check', putDown], true), big(['back', t('inventory_back'), 'cross', dropCarry]))];
    } else if (!item) {
      const place = at.side === 'worn' ? data.worn.places[at.slot - 1] : null;
      body = [h('p', { class: 'say alone' }, place ? `${text(place.label)}: ${t('inventory_slot_empty')}` : t('inventory_pick'))];
      acts = [h('div', { class: 'minor' }, shut())];
    } else if (panel) {
      const { inside, buttons } = drawPanel(item);
      body = [describe(item, item.count), ...inside];
      acts = [h('div', { class: 'buttons' }, buttons, big(['back', t('inventory_back'), 'left', closePanel]))];
    } else {
      const { main, minor } = actions();
      body = [describe(item, item.count)];
      acts = [h('div', { class: 'buttons' }, main.map((a) => big(a, a[0] === 'use' || a[0] === 'send'))), h('div', { class: 'minor' }, minor.map(small), shut())];
    }
    const kind = carry ? itemAt(carry.side, carry.slot) : item;
    details.replaceChildren(h('div', { class: 'body', 'data-kind': kind ? itemKind(kind) : null }, body, warning), h('div', { class: 'acts' }, acts));
  }

  const big = ([key, label, picture, run], primary) => h('button', {
    class: `button action${primary ? ' primary' : ''}`, 'data-action': key, onclick: run,
  }, UI.cap(key), icon(picture), label);
  const small = ([key, label, picture, run]) => h('button', { class: 'action', 'data-action': key, onclick: run }, UI.cap(key), icon(picture), label);
  const shut = () => h('button', { class: 'action last', 'data-action': 'back', onclick: close },
    UI.cap('back', text(UI.keys.inventory)), icon('cross'), t('inventory_close'));

  // Picture, name, kind, description, amount and weight: each skin lays them out its own way.
  function describe(item, n) {
    const kind = itemKind(item);
    return h('div', { class: 'what' },
      h('span', { class: 'portrait chosen' }, UI.itemPicture(text(item.name))),
      h('h2', {}, text(item.label) || text(item.name)),
      h('span', { class: 'kind' }, t(`kind_${kind}`)),
      text(item.description) ? h('p', { class: 'about' }, text(item.description)) : null,
      extras(item.metadata).map(([name, value]) => h('div', { class: 'fact' }, h('span', {}, name), h('b', { class: 'tab' }, value))),
      h('div', { class: 'fact amount' },
        h('span', { class: 'times' }, n > 1 ? `× ${UI.count(n)}` : ''),
        h('span', { class: 'count-word' }, `${t('inventory_count')} ${UI.count(n)}`),
        item.weight > 0 ? h('b', { class: 'tab' }, UI.weight(item.weight * n)) : null));
  }

  // Item data a script put there, such as a serial number. Only plain values, and only those with a
  // string `meta_<key>`: the rest is the script's own business.
  function extras(metadata) {
    if (!metadata || typeof metadata !== 'object') return [];
    return Object.entries(metadata)
      .filter(([key, value]) => UI.has(`meta_${key}`) && ['string', 'number'].includes(typeof value))
      .slice(0, 6).map(([key, value]) => [t(`meta_${key}`), String(value)]);
  }

  // Words with the amount in them. They follow it while it is typed: nothing is drawn again under the player's
  // hands, so the field keeps its caret and a click on a button lands.
  let follow = [];
  function words(make) {
    const node = document.createTextNode('');
    const write = () => { node.data = make(UI.count(amount)); };
    follow.push(write);
    write();
    return node;
  }

  // Split, give or destroy: what goes in the card, and the buttons.
  function drawPanel(item) {
    const there = data[otherSide(at.side)];
    const button = (kind, label, run, disabled = false) => h('button', { class: `button action ${kind}`, onclick: run, disabled }, kind ? UI.cap('accept') : null, label);
    follow = [];
    if (panel === 'split') {
      const free = freeSlot(at.side);
      return {
        inside: [stepper(item.count - 1), free ? null : h('p', { class: 'say' }, t('inventory_no_room', { label: text(inv(at.side).label) }))],
        buttons: [
          button('primary', words((n) => t('inventory_split_do', { n })), splitOff, !free),
          there ? button('', words((n) => (at.side === 'player'
            ? t('inventory_put_in_n', { n, label: text(there.label) }) : t('inventory_take_n', { n }))), () => send(amount)) : null],
      };
    }
    const steps = item.count > 1 ? stepper(item.count) : null;
    if (panel === 'drop') {
      return {
        inside: [steps, h('p', { class: 'say' }, t('inventory_drop_text'))],
        buttons: [button('primary', words((n) => t('inventory_drop_do', { n })), () => drop(amount))],
      };
    }
    if (panel === 'destroy') {
      return {
        inside: [steps, h('p', { class: 'say' }, t('inventory_destroy_text'))],
        buttons: [button('danger', words((n) => t('inventory_destroy_do', { n })), destroy)],
      };
    }
    if (!data.nearby.length) return { inside: [h('p', { class: 'say' }, t('inventory_give_nobody'))], buttons: [] };
    return {
      inside: [steps, h('p', { class: 'say' }, words((n) => t('inventory_give_to', { n }))),
        h('div', { class: 'people' }, data.nearby.map((person) => h('button', { class: 'row action', onclick: () => give(person.id) },
          h('span', { class: 'name' }, text(person.name)), h('span', { class: 'aside' }, t('hud_id', { id: text(person.id) })))))],
      buttons: [],
    };
  }

  // An amount from 1 to max. Left and right change it on the field itself, so a controller can too.
  function stepper(max) {
    const read = () => Math.max(1, Math.min(max, parseInt(field.value, 10) || 1));
    const take = (n) => { amount = Math.max(1, Math.min(max, n)); for (const write of follow) write(); };
    const set = (n) => { take(n); field.value = String(amount); };
    const field = h('input', {
      type: 'text', inputmode: 'numeric', maxlength: 7, value: String(amount), 'data-step': 'field', 'aria-label': t('inventory_count'),
      oninput: () => take(read()),
      onchange: () => set(read()),
      onfocus: () => field.select(),
    });
    field.onAct = (act) => {
      const by = { left: -1, right: 1, page_up: 10, page_down: -10 }[act];
      if (by) { set(read() + by); field.select(); } else if (act === 'accept') {
        set(read());
        UI.step(details, 'down');
      } else if (act === 'secondary' && UI.input === 'pad') return UI.board(field);
      else return false;
      return true;
    };
    const turn = (sign, label, by) => h('button', { class: 'turn', 'aria-label': label, tabindex: -1, onclick: () => { set(read() + by); UI.focus(field); } }, sign);
    return h('div', { class: 'stepper' },
      turn('−', t('inventory_less'), -1), field, turn('+', t('inventory_more'), 1),
      h('button', { class: 'all', 'data-step': 'all', onclick: () => set(max) }, t('inventory_all')));
  }

  // ---------------------------------------------------------------- choosing

  function pick(side, slot) {
    if (at.side === side && at.slot === slot) return;
    at = { side, slot };
    if (!pending) error = '';
    panel = '';
    drawMarks();
    if (!carry) drawDetails(); // what is carried stays the same wherever it goes
  }

  function focusSlot() {
    UI.focus(trays[at.side]?.slots[at.slot - 1]);
  }

  function focusActions() {
    if (!UI.focus(details.querySelector('.acts .action'))) focusSlot();
  }

  function openPanel(name, n) {
    if (!chosen()) return;
    error = '';
    panel = name;
    amount = Math.max(1, n);
    drawDetails();
    UI.focus(details.querySelector('[data-step="field"]') ?? details.querySelector('.action'));
  }

  function closePanel() {
    const last = panel;
    panel = '';
    error = '';
    drawDetails();
    UI.focus(details.querySelector(`[data-action="${last}"]`) ?? details.querySelector('.action'));
  }

  // ---------------------------------------------------------------- requests

  async function request(route, body, then) {
    if (pending) return;
    pending = true;
    error = '';
    root.dataset.pending = '';
    const answer = await UI.post(route, body);
    pending = false;
    delete root.dataset.pending;
    if (!layer.open) return;
    if (answer.ok) { panel = ''; then?.(); } else error = UI.errorText(answer.error);
    drawAll();
  }

  function use() {
    const item = chosen();
    if (at.side !== 'player' || !item?.usable) return;
    request('inventoryUse', { slot: real('player', item.slot) });
  }

  function give(target) {
    request('inventoryGive', { slot: real('player', at.slot), count: amount, target });
  }

  function destroy() {
    request('inventoryDestroy', { slot: real('player', at.slot), count: amount });
  }

  // On the ground where they stand.
  function drop(n, slot = at.slot) {
    request('inventoryDrop', { slot: real('player', slot), count: n });
  }

  // What they wear: a thing put there is put on, wherever it is let go of, and one taken from there is taken off. The server
  // knows both as using it.
  function putOn(slot) {
    const item = itemAt('player', slot);
    if (item?.worn) return;
    if (item?.wear && data.worn?.places.some((p) => p.part === item.wear)) request('inventoryUse', { slot: real('player', slot) });
    else { error = t('inventory_no_wear', { label: text(item?.label) }); drawDetails(); }
  }
  function takeOff(place) {
    const item = itemAt('worn', place);
    if (!item) return;
    if (item.whole) request('inventoryFold', {});
    else request('inventoryUse', { slot: item.from });
  }

  function move(from, to, n, follow) {
    if (from.side === to.side && from.slot === to.slot) return;
    if (from.side === 'worn') { if (to.side !== 'worn') takeOff(from.slot); return; }
    if (to.side === 'worn') {
      if (from.side === 'player') { putOn(from.slot); return; }
      to = { side: 'player', slot: 0 }; // out of a box: to the pockets first
      follow = false;
    }
    request('inventoryMove', { from: from.side, fromSlot: real(from.side, from.slot), to: to.side, toSlot: real(to.side, to.slot), count: n },
      () => { if (follow) { asked = { side: from.side, slot: from.slot }; at = { side: to.side, slot: to.slot }; } });
  }

  function freeSlot(side) {
    const box = inv(side);
    const taken = new Set(box.items.map((i) => i.slot));
    for (let slot = 1; slot <= (box.pockets ?? box.slots); slot += 1) if (!taken.has(slot)) return slot;
    return 0;
  }

  // To the other side, wherever it fits: the server chooses the slot (0), as it alone knows which things are alike.
  function send(n, from = at) {
    const item = itemAt(from.side, from.slot);
    const side = otherSide(from.side);
    if (from.side === 'worn') { takeOff(from.slot); return; }
    if (!item || !data[side]) return;
    if (freeSlot(side) || inv(side).items.some((i) => i.name === item.name)) move({ ...from }, { side, slot: 0 }, n, false);
    else { error = t('inventory_no_room', { label: text(inv(side).label) }); drawDetails(); }
  }

  function splitOff() {
    const slot = freeSlot(at.side);
    if (slot) move({ ...at }, { side: at.side, slot }, amount, true);
  }

  // ---------------------------------------------------------------- carrying with the keyboard or a controller

  function pickUp() {
    const item = chosen();
    if (!item || pending) return;
    carry = { ...at, count: item.count };
    panel = '';
    error = '';
    drawAll();
    focusSlot();
    fitNames();
  }

  function dropCarry() {
    if (!carry) return;
    at = { side: carry.side, slot: carry.slot };
    carry = null;
    drawAll();
    focusSlot();
  }

  function putDown() {
    const from = carry;
    if (!from) return;
    carry = null;
    const to = { ...at };
    drawAll();
    focusSlot();
    move(from, to, from.count, true);
  }

  // ---------------------------------------------------------------- mouse

  function onSlotClick(e, side, slot) {
    pick(side, slot);
    if (carry) putDown();
    else if (e.shiftKey && itemAt(side, slot)) send(itemAt(side, slot).count);
  }

  // Own drag and drop on pointer events: the browser's is not reliable in a page composed over a game.
  function onGrab(e, side, slot) {
    const item = itemAt(side, slot);
    if (e.button !== 0 || !item || carry || pending) return;
    drag = { side, slot, x: e.clientX, y: e.clientY, count: e.shiftKey ? Math.ceil(item.count / 2) : item.count, live: false, over: null };
  }

  function dropTarget(x, y) {
    const el = document.elementFromPoint(x, y);
    const slot = el?.closest?.('[data-slot]');
    if (slot) return { side: slot.dataset.side, slot: Number(slot.dataset.slot), el: slot };
    const tray = el?.closest?.('.worn, .tray');
    if (tray) return { side: tray.dataset.side, slot: 0, el: tray };
    // Let go of outside of everything: on the ground.
    return data.drop && drag.side === 'player' && !(el && details.contains(el)) ? { side: 'ground', slot: 0, el: root } : null;
  }

  function endDrag() {
    drag?.over?.el.removeAttribute('data-over');
    if (drag?.live) trays[drag.side]?.slots[drag.slot - 1]?.removeAttribute('data-dragged');
    dragLayer.replaceChildren();
    drag = null;
  }

  window.addEventListener('pointermove', (e) => {
    if (!drag) return;
    if (!drag.live) {
      if (Math.hypot(e.clientX - drag.x, e.clientY - drag.y) < 6) return;
      const item = itemAt(drag.side, drag.slot);
      if (!item) { endDrag(); return; }
      drag.live = true;
      const from = trays[drag.side].slots[drag.slot - 1];
      from.setAttribute('data-dragged', '');
      pick(drag.side, drag.slot);
      drag.ghost = lifted(item, drag.count);
      dragLayer.replaceChildren(drag.ghost);
    }
    drag.ghost.style.transform = `translate(${e.clientX}px, ${e.clientY}px) translate(-50%, -50%)`;
    const over = dropTarget(e.clientX, e.clientY);
    if (over?.el !== drag.over?.el) {
      drag.over?.el.removeAttribute('data-over');
      over?.el.setAttribute('data-over', '');
      drag.over = over;
    }
    // Near the top or bottom of a long tray: scroll it.
    const grid = over && trays[over.side]?.grid;
    if (grid) {
      const box = grid.getBoundingClientRect();
      if (e.clientY < box.top + 24) grid.scrollTop -= 12;
      else if (e.clientY > box.bottom - 24) grid.scrollTop += 12;
    }
  });

  window.addEventListener('pointerup', (e) => {
    if (!drag) return;
    const { live, side, slot, count } = drag;
    const over = live ? dropTarget(e.clientX, e.clientY) : null;
    endDrag();
    if (!live) return;
    // A drag that ends where it began is followed by a click at once; don't let it act as well.
    const swallow = (click) => click.stopPropagation();
    window.addEventListener('click', swallow, { capture: true });
    setTimeout(() => window.removeEventListener('click', swallow, { capture: true }), 0);
    if (!over) return;
    if (over.side === 'ground') drop(count, slot);
    else if (over.slot) move({ side, slot }, over, count, true);
    else if (over.side !== side) send(count, { side, slot });
  });
  window.addEventListener('pointercancel', endDrag);

  // ---------------------------------------------------------------- keyboard and controller

  const inCard = (el) => !!el && details.contains(el);

  function onKey(act, el) {
    if (act === 'back') {
      if (drag) endDrag();
      else if (carry) dropCarry();
      else if (panel) closePanel();
      else if (inCard(el) && UI.input !== 'mouse' && chosen()) focusSlot();
      else close();
      return true;
    }
    const onSlot = el?.dataset.slot !== undefined;
    // What they wear, without the mouse: page up from the first row opens it, page down closes it.
    if (act === 'page_up' && onSlot && data.worn && (at.side === 'worn' || (at.side === 'player' && at.slot <= columns()))) {
      showWorn(true);
      if (at.side !== 'worn') UI.focus(trays.worn.slots[0]);
      return true;
    }
    if (act === 'page_down' && at.side === 'worn') { if (carry) dropCarry(); showWorn(false); return true; }
    if (act === 'tertiary') { if (onSlot && !carry) { if (at.side === 'worn') takeOff(at.slot); else use(); } return true; }
    if (act === 'secondary') {
      if (!onSlot) return UI.input === 'pad';
      if (carry) putDown(); else pickUp();
      return true;
    }
    if (act === 'delete') { if (onSlot && !carry && at.side === 'player' && chosen()) openPanel('destroy', chosen().count); return true; }
    if (!el) { if (act !== 'accept') focusSlot(); return act !== 'accept'; }
    if (!onSlot) {
      // Off the edge of the card, the arrows lead back to the slot.
      if (!['up', 'down', 'left', 'right'].includes(act)) return false;
      if (!UI.step(details, act)) focusSlot();
      return true;
    }
    if (act === 'accept') {
      if (carry) putDown();
      else if (chosen()) focusActions();
      return true;
    }
    return walk(act);
  }

  // What lies on that side of the tray, wherever the player has put things: the other tray, or else the card.
  function beyond(side, way) {
    const from = trays[side].el.getBoundingClientRect();
    const slack = 24; // they may overlap a little
    const lies = (el, anywhere) => {
      const to = el.getBoundingClientRect();
      const level = anywhere || Math.min(from.bottom, to.bottom) - Math.max(from.top, to.top) > 0;
      const above = anywhere || Math.min(from.right, to.right) - Math.max(from.left, to.left) > 0;
      return { left: level && to.right <= from.left + slack, right: level && to.left >= from.right - slack,
        up: above && to.bottom <= from.top + slack, down: above && to.top >= from.bottom - slack }[way];
    };
    const other = otherSide(side);
    const open = trays[other] && data[other];
    if (open && lies(trays[other].el)) return other;
    if (lies(details)) return 'card';
    // Not straight that way, but that way: with the arrows alone there must be a way over.
    return open && way !== 'down' && lies(trays[other].el, true) ? other : '';
  }

  // Slots sit in rows. Over the edge of a tray the arrows go on to what lies there.
  function walk(act) {
    const total = inv(at.side).slots;
    if (at.side === 'worn' && !['left', 'right', 'up', 'down', 'home', 'end'].includes(act)) return false;
    const row = at.side === 'worn' ? total : columns();
    const column = (at.slot - 1) % row;
    let { side, slot } = at;
    const way = act === 'left' && column === 0 ? act
      : act === 'right' && (column === row - 1 || slot === total) ? act
        : act === 'up' && slot <= row ? act
          : act === 'down' && slot + row > total ? act : '';
    // The line of what they wear lies between the head of the pockets and their first row.
    const share = (n, of, into_) => Math.round((n / Math.max(1, of - 1)) * (into_ - 1));
    if (way === 'up' && side === 'player' && outfit && trays.worn) {
      side = 'worn';
      slot = share(column, row, data.worn.slots) + 1;
    } else if (way === 'down' && side === 'worn') {
      side = 'player';
      slot = into('player', share(column, row, columns()), way);
    } else if (way) {
      const to = beyond(side === 'worn' ? 'player' : side, way);
      // Down always ends at what can be done with the thing.
      if (to === 'card' || (!to && way === 'down')) { if (!carry) focusActions(); return true; }
      if (!to) return true;
      side = to;
      slot = way === 'left' || way === 'right' ? across(at.side, to, way === 'left' ? row - 1 : 0) : into(to, column, way);
    } else if (act === 'left') slot -= 1;
    else if (act === 'right') slot += 1;
    else if (act === 'up') slot -= row;
    else if (act === 'down') slot += row;
    else if (act === 'page_up') slot = Math.max(column + 1, slot - row * 5);
    else if (act === 'page_down') slot = Math.min(total, slot + row * 5);
    else if (act === 'home') slot = 1;
    else if (act === 'end') slot = total;
    else return false;
    UI.focus(trays[side].slots[within(slot, 1, inv(side).slots) - 1]);
    return true;
  }

  const within = (n, low, high) => Math.max(low, Math.min(high, n));

  // The slot straight across, as seen on screen: either tray may be scrolled.
  function across(from, to, column) {
    const y = trays[from].slots[at.slot - 1].getBoundingClientRect().top;
    let best = 1;
    let off = Infinity;
    trays[to].slots.forEach((el, i) => {
      if (i % columns() !== column) return;
      const d = Math.abs(el.getBoundingClientRect().top - y);
      if (d < off) { off = d; best = i + 1; }
    });
    return best;
  }

  // The first row in sight, coming from above; the last one, coming from below.
  function into(to, column, way) {
    const box = trays[to].grid.getBoundingClientRect();
    const seen = trays[to].slots.map((el, i) => [i + 1, el.getBoundingClientRect()])
      .filter(([n, r]) => (n - 1) % columns() === column && r.top >= box.top - 2 && r.bottom <= box.bottom + 2);
    return (way === 'up' ? seen.at(-1) : seen[0])?.[0] ?? Math.min(column + 1, trays[to].slots.length);
  }

  // With `free` the player walks meanwhile and the keys are the game's. Only a field that is clicked asks for them.
  let free = false;
  let typing = false;
  function keys(on) {
    if (typing === on || (on && !free)) return; // given back in any case
    typing = on;
    UI.post('inventoryKeys', { on });
  }
  root.addEventListener('pointerdown', (e) => keys(!!e.target.closest?.('input')), true);
  // The page had no keyboard until now: what is typed replaces what is there.
  const whole = () => { const el = document.activeElement; if (typing && root.contains(el) && el.matches('input')) el.select(); };
  root.addEventListener('click', whole);
  window.addEventListener('focus', () => setTimeout(whole, 50));

  function onLetter(key) {
    if (free && !UI.isKey(key, 'inventory')) return false;
    const pressed = key.toLowerCase();
    const is = (name) => t(`key_${name}`).toLowerCase() === pressed;
    if (UI.isKey(key, 'inventory')) { close(); return true; }
    if (carry || panel) return false;
    const { main, minor } = actions();
    const hit = [...main, ...minor].find(([name]) => ['use', 'send', 'split', 'give', 'drop'].includes(name) && is(name));
    if (!hit) return false;
    hit[3]();
    return true;
  }

  function close() {
    hide();
    UI.post('inventoryClose');
  }

  function hide() {
    endDrag();
    carry = null;
    panel = '';
    error = '';
    data = null;
    layer.hide();
    root.replaceChildren();
    for (const side of Object.keys(trays)) delete trays[side];
  }

  // ---------------------------------------------------------------- messages

  function drawAll() {
    if (!data) return;
    for (const side of Object.keys(trays)) drawTray(side);
    drawMarks();
    const typing = details.contains(document.activeElement);
    const key = document.activeElement?.dataset?.action ?? document.activeElement?.dataset?.step;
    drawDetails();
    // Redrawing the details removes the focused button: put the focus back, or on the slot it was about.
    if (typing && layer.open) UI.focus((key && details.querySelector(`[data-action="${key}"], [data-step="${key}"]`)) || trays[at.side].slots[at.slot - 1]);
    else if (layer.open && UI.isFront(layer) && document.activeElement?.dataset.slot !== undefined) focusSlot();
  }

  function read(box) {
    if (!box || typeof box !== 'object' || Array.isArray(box)) return null;
    // What somebody has on them is not in their pockets: its slots have numbers of their own. Here those things follow the
    // pockets, one after the other, and `real` has the number the server knows.
    const pockets = Math.max(0, Math.min(500, Math.round(number(box.slots))));
    const real = [];
    const spots = new Map();
    for (const room of list(box.rooms)) {
      for (const i of list(box.items).filter((i) => i.slot >= room.first && i.slot < room.first + room.slots).sort((a, b) => a.slot - b.slot)) {
        real.push(i.slot);
        spots.set(i.slot, pockets + real.length);
      }
    }
    return {
      id: box.id,
      label: box.label,
      slots: pockets + real.length,
      pockets,
      real,
      weight: number(box.weight),
      maxWeight: number(box.maxWeight),
      // `weight` comes for the whole stack; here it is that of one.
      items: list(box.items).map((i) => {
        const count = Math.max(1, number(i.count, 1));
        return { ...i, slot: spots.get(i.slot) ?? number(i.slot), count, weight: number(i.weight) / count };
      }),
    };
  }

  // What they wear: a slot for each place, with the thing of the pockets that is there. Their clothes are always there,
  // and leave as one thing.
  function wornBox(player, wear) {
    const places = list(wear).filter((p) => p && typeof p === 'object');
    if (!places.length) return null;
    const items = places.map((p, i) => {
      if (p.part === 'clothes') return { name: text(p.item), label: t('inventory_clothes'), description: t('inventory_clothes_text'), kind: undefined, slot: i + 1, count: 1, weight: 0, whole: true };
      const item = player.items.find((x) => x.worn && x.wear === p.part);
      return item && { ...item, slot: i + 1, from: item.slot, count: 1 };
    }).filter(Boolean);
    return { label: t('inventory_outfit'), slots: places.length, places, items };
  }

  // While the player arranges their screen: what is really open, or something to look at, with a container in any case.
  const thing = (slot, name, count = 1) => ({ slot, name, label: t('edit_sample_item'), count, weight: 500 * count });
  const example = (name, label, slots) => ({ id: name, label, slots, weight: 4000, maxWeight: 30000, items: [thing(1, 'phone'), thing(2, 'water', 3), thing(3, 'bread', 2), thing(7, 'medkit')] });
  let open = null; // the last message of one that is open
  let previewing = false;
  const previewed = () => ({ open: true, nearby: [], drop: true, player: open?.player ?? example('pockets', t('edit_pockets'), 30), other: open?.other ?? example('example', t('edit_container'), 30) });

  // true: to be arranged; false: out of the way of the HUD; null: over, back to how it was.
  UI.inventoryPreview = (on) => {
    previewing = on !== null;
    if (on) show(previewed());
    else if (on === null) show(open ?? { open: false });
    root.hidden = on === false || !layer.open;
  };

  UI.handlers.inventory = (message) => {
    open = message.open ? message : null;
    if (!previewing) show(message);
    else if (!root.hidden) show(previewed());
  };

  function show(message) {
    if (!message.open) { if (layer.open) hide(); return; }
    const player = read(message.player);
    if (!player) return;
    const other = read(message.other);
    const worn = wornBox(player, message.wear);
    const fresh = !layer.open || String(data?.other?.id) !== String(other?.id) || !!data?.other !== !!other || !!data?.worn !== !!worn;
    if (!layer.open) typing = false;
    free = message.free === true;
    root.toggleAttribute('data-free', free);
    const before = chosen();
    data = { player, other, worn, nearby: list(message.nearby), drop: message.drop === true };
    if (fresh) {
      endDrag();
      carry = null;
      panel = '';
      error = '';
      at = { side: 'player', slot: Math.min(...player.items.map((i) => i.slot), player.slots) || 1 };
      for (const side of Object.keys(trays)) delete trays[side];
      trays.player = buildTray('player');
      if (worn) trays.worn = buildWorn();
      if (other) trays.other = buildTray('other');
      details = h('aside', { class: 'details frame' });
      root.replaceChildren(...[trays.player.el, trays.other?.el, details].filter(Boolean));
    } else {
      // The server said no: back to where it still is.
      if (asked && !itemAt(at.side, at.slot) && itemAt(asked.side, asked.slot)) at = asked;
      if (carry) {
        const held = itemAt(carry.side, carry.slot);
        if (!held) carry = null;
        else carry.count = Math.min(carry.count, held.count);
      }
      if (drag && !itemAt(drag.side, drag.slot)) endDrag();
      if (!itemAt(at.side, at.slot) || itemAt(at.side, at.slot).name !== before?.name) panel = '';
      if (at.slot > inv(at.side).slots) at.slot = 1;
      if (panel) amount = Math.max(1, Math.min(amount, chosen().count - (panel === 'split' ? 1 : 0)));
      if (panel === 'split' && chosen().count < 2) panel = '';
    }
    asked = null;
    drawAll();
    if (fresh) { if (layer.open) focusSlot(); else layer.show(); }
    fitNames();
  }

  UI.onInit.push(() => { if (layer.open) { drawAll(); fitNames(true); } });
})();
